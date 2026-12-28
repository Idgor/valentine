import AVFoundation
import Observation
import UIKit

/// A call without video, with an ElevenLabs agent. It shares the reservation and the settlement with video calls
/// (ManagedUser) and nothing of Nuance's protocol: no video track, no `session.started`, no first cue to send.
/// It never asks for the camera.
@MainActor @Observable
final class VoiceSession {
    enum Phase: Equatable {
        case idle, requesting, preparing, joining, live, closing, finished
    }

    private(set) var phase: Phase = .idle
    private(set) var startedAt: Date?
    private(set) var expiresAt: Date?
    private(set) var endedDuration: Int?
    private(set) var speaking = false
    private(set) var muted = false
    private(set) var changingMic = false
    private(set) var interrupted = false
    private(set) var issue: Issue?
    let topic: Topic?
    let warningSeconds: Int

    @ObservationIgnored private let user: ManagedUser
    @ObservationIgnored private let media: any VoiceMedia
    @ObservationIgnored private let plan: ConversationPlan
    @ObservationIgnored private let permission: @MainActor () async -> Bool
    @ObservationIgnored private let interruptionLimit: Duration
    @ObservationIgnored private let requestID = UUID()
    @ObservationIgnored private var seconds = 0
    @ObservationIgnored private var opening = false
    @ObservationIgnored private var gone = false
    @ObservationIgnored private var signals: Task<Void, Never>?
    @ObservationIgnored private var deadline: Task<Void, Never>?
    @ObservationIgnored private var silence: Task<Void, Never>?
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    init(user: ManagedUser, media: any VoiceMedia = ElevenLabsAgent(), plan: ConversationPlan, topic: Topic? = nil,
         policy: AppPolicy, interruptionLimit: Duration = .seconds(15),
         permission: @escaping @MainActor () async -> Bool = { await AVCaptureDevice.requestAccess(for: .audio) }) {
        self.user = user
        self.media = media
        self.plan = plan
        self.topic = topic
        self.interruptionLimit = interruptionLimit
        self.permission = permission
        warningSeconds = policy.warningSeconds ?? 30
    }

    var active: Bool { phase != .idle && phase != .finished }
    private var running: Bool { active && phase != .closing }

    /// iOS keeps an app talking in the background only with the audio background mode in its Info.plist. A build
    /// without it must end the call: suspended, it would be silent while the minutes go on.
    static let backgroundAudio = (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?
        .contains("audio") == true

    func enteredBackground(allowed: Bool = VoiceSession.backgroundAudio) {
        if phase != .live || !allowed { finish() }
    }

    func start() {
        guard phase == .idle else { return }
        phase = .requesting
        Task {
            do {
                // Before the reservation: a refusal must not hold any seconds.
                let allowed = await permission()
                guard running else { return }
                guard allowed else { throw Issue.voiceMicrophone }
                phase = .preparing
                let grant: VoiceGrant
                do {
                    opening = true
                    defer { opening = false }
                    grant = try await user.openVoice(id: requestID, plan: plan)
                }
                guard running else {
                    await user.close(id: requestID)
                    return
                }
                seconds = grant.grantedSeconds
                signals = Task { await receive() }
                phase = .joining
                try await media.connect(token: grant.token, variables: grant.agentVariables)
                guard running else { return }
                begin()
            } catch {
                if running { finish(error as? Issue ?? .voiceConnection) }
            }
        }
    }

    private func begin() {
        startedAt = Date()
        expiresAt = Date().addingTimeInterval(Double(seconds))
        phase = .live
        observeInterruptions()
        if gone { return finish(.connection) }
        // The agent ends the call at its own limit. This is for an end that never reaches the phone.
        deadline = Task {
            try? await Task.sleep(for: .seconds(seconds + 3))
            if !Task.isCancelled { finish(.timeUp) }
        }
    }

    private func receive() async {
        for await signal in media.signals {
            guard !Task.isCancelled, running else { return }
            switch signal {
            case .speaking(let value): speaking = value
            case .ended(let failed):
                // While connecting, `connect` usually throws and reports it. If it returns all the same, begin() ends the call.
                guard phase == .live else { gone = true; continue }
                let atLimit = expiresAt.map { $0.timeIntervalSinceNow < 3 } ?? false
                finish(atLimit ? .timeUp : failed ? .connection : nil)
            }
        }
    }

    func toggleMic() {
        guard phase == .live, !changingMic else { return }
        changingMic = true
        Task {
            defer { changingMic = false }
            do {
                try await media.microphone(muted)
                if running { muted.toggle() }
            } catch {
                if running { finish(Issue("Microphone unavailable", "The call ended because the microphone could not switch.")) }
            }
        }
    }

    // MARK: Interruptions

    private func observeInterruptions() {
        observers = [NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                                            object: nil, queue: .main) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let began = raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .began
            MainActor.assumeIsolated { self?.interruption(began: began) }
        }]
    }

    /// A phone call or Siri has the microphone. The conversation goes on and costs time, so a long one ends it.
    func interruption(began: Bool) {
        guard phase == .live else { return }
        silence?.cancel()
        interrupted = began
        guard began else { return }
        silence = Task {
            try? await Task.sleep(for: interruptionLimit)
            if !Task.isCancelled, interrupted {
                finish(Issue("Call ended", "Another call or app was using the microphone, so we ended this call to save your minutes."))
            }
        }
    }

    // MARK: End

    func finish(_ notice: Issue? = nil) {
        guard running else { return }
        phase = .closing
        if let startedAt { endedDuration = min(seconds, max(1, Int(ceil(Date().timeIntervalSince(startedAt))))) }
        deadline?.cancel()
        silence?.cancel()
        interrupted = false
        speaking = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        // Without this a call ended from the lock screen could be suspended before the server hears of it.
        var background = UIBackgroundTaskIdentifier.invalid
        let release: @MainActor () -> Void = {
            guard background != .invalid else { return }
            UIApplication.shared.endBackgroundTask(background)
            background = .invalid
        }
        background = UIApplication.shared.beginBackgroundTask(withName: "End voice call") {
            MainActor.assumeIsolated { release() }
        }
        Task {
            await media.disconnect()
            signals?.cancel()
            signals = nil
            issue = notice
            phase = .finished
            // Also a call that never connected. A start still on its way closes itself when it arrives.
            if !opening { await user.close(id: requestID) }
            release()
        }
    }
}

extension Issue {
    static let voiceMicrophone = Issue("Microphone required", "Allow microphone access in Settings so your companion can hear you.", settings: true)
    static let voiceConnection = Issue("Couldn’t connect", "The voice call didn’t connect. Check your connection and try again.")
    static let timeUp = Issue("Time’s up", "This call reached its time limit.")
}
