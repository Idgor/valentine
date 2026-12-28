import AVFoundation
import LiveKit
import Observation
import UIKit

@MainActor @Observable
final class CallSession {
    enum Phase: Equatable {
        case idle, requesting, preparing, joining, live, closing, finished
    }

    private(set) var phase: Phase = .idle
    private(set) var recovering = false
    private(set) var startedAt: Date?
    private(set) var expiresAt: Date?
    private(set) var endedDuration: Int?
    private(set) var reachedTimeLimit = false
    private(set) var localVideo: LocalVideoTrack?
    private(set) var remoteVideo: RemoteVideoTrack?
    private(set) var remoteAudio: RemoteAudioTrack?
    private(set) var muted = false
    private(set) var changingMic = false
    private(set) var changingCamera = false
    private(set) var caption = ""
    var showCaptions = false
    var issue: Issue?

    @ObservationIgnored private let api: any ConversationAPI
    @ObservationIgnored private let media: any CallMedia
    @ObservationIgnored private var seconds: Int
    @ObservationIgnored private let user: ManagedUser
    @ObservationIgnored private let requestID = UUID()
    @ObservationIgnored private var opening = false
    @ObservationIgnored private var firstLine: String
    let topic: Topic?
    let cameraAllowed: Bool
    let captionsAllowed: Bool
    let warningSeconds: Int
    let plan: ConversationPlan
    private let startCamera: Bool
    @ObservationIgnored private var greeting: Task<Void, Never>?
    @ObservationIgnored private let permission: @MainActor (AVMediaType) async -> Bool
    @ObservationIgnored private var call: Conversation?
    @ObservationIgnored private var events: Task<Void, Never>?
    @ObservationIgnored private var signals: Task<Void, Never>?
    @ObservationIgnored private var join: Task<Void, Never>?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var captionClear: Task<Void, Never>?
    @ObservationIgnored private var newReply = true
    @ObservationIgnored private var connected = false
    @ObservationIgnored private var serverEnded = false

    /// A call of this user: the app server reserves its time and creates the conversation (`user.open`),
    /// and settles it when the call is closed (`user.close`).
    init(user: ManagedUser, api: any ConversationAPI = NuanceAPI(),
         media: any CallMedia = LiveMedia(), plan: ConversationPlan = ConversationPlan(), preferences: Preferences = Preferences(),
         topic: Topic? = nil, policy: AppPolicy = .demo,
         permission: @escaping @MainActor (AVMediaType) async -> Bool = { await AVCaptureDevice.requestAccess(for: $0) }) {
        self.api = api
        self.media = media
        self.plan = plan
        self.seconds = plan.seconds
        self.user = user
        self.topic = topic ?? plan.starter
        self.firstLine = topic?.opening ?? plan.firstLine  // the grant's firstLine replaces it
        self.cameraAllowed = policy.camera
        self.captionsAllowed = policy.captions
        self.warningSeconds = policy.warningSeconds ?? 30
        self.showCaptions = policy.captions && preferences.captions
        self.startCamera = policy.camera && preferences.camera
        self.permission = permission
    }

    var active: Bool { phase != .idle && phase != .finished }
    private var running: Bool { active && phase != .closing }

    func start() {
        guard phase == .idle else { return }
        phase = .requesting
        Task {
            do {
                let allowed = await permission(.audio)
                guard running else { return }
                guard allowed else { throw Issue.microphone }
                phase = .preparing
                let created: Conversation
                do {
                    // A late response still belongs to this request. If cancelled,
                    // release the server reservation after creation has resolved.
                    opening = true
                    defer { opening = false }
                    let grant = try await user.open(id: requestID, plan: plan)
                    seconds = grant.grantedSeconds
                    firstLine = grant.firstLine ?? firstLine
                    created = Conversation(id: grant.conversationID, token: grant.token)
                }
                guard running else {
                    await user.close(id: requestID)
                    return
                }
                call = created
                signals = Task { await receive() }
                events = Task { await follow(created) }
                watchdog = Task {
                    try? await Task.sleep(for: .seconds(65))
                    if !Task.isCancelled, phase != .live {
                        finish(Issue("No answer", "Mira took too long to connect. Try calling again."))
                    }
                }
            } catch {
                if running { finish(.describe(error)) }
            }
        }
    }

    private func follow(_ conversation: Conversation) async {
        var after: Int64 = 0
        var failures = 0
        var lastSuccess = Date()
        while !Task.isCancelled {
            do {
                let page = try await api.events(for: conversation, after: after)
                guard !Task.isCancelled else { return }
                failures = 0
                lastSuccess = Date()
                for event in page where event.id > after {
                    after = event.id
                    if event.type == "ended" {
                        remoteEnd(event.reason)
                        return
                    }
                    guard running else { continue }
                    switch event.type {
                    case "admitted" where join == nil:
                        guard let url = event.livekit_url, let token = event.token else {
                            throw Issue.connection
                        }
                        phase = .joining
                        join = Task {
                            do {
                                try await media.connect(url: url, token: token)
                                guard running else {
                                    await media.disconnect()
                                    return
                                }
                                connected = true
                            } catch {
                                if running { finish(.describe(error)) }
                            }
                        }
                    case "started":
                        if let left = event.seconds_remaining {
                            let deadline = Date().addingTimeInterval(Double(max(0, min(left, seconds))))
                            expiresAt = min(expiresAt ?? deadline, deadline)
                        }
                    default: break
                    }
                }
            } catch {
                guard running, !Task.isCancelled else { return }
                failures += 1
                let status = (error as? ServiceFailure)?.status ?? 0
                if error is Issue || [400, 401, 403, 404].contains(status)
                    || (join == nil && failures >= 6) || Date().timeIntervalSince(lastSuccess) > 75 {
                    finish(.describe(error))
                    return
                }
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func receive() async {
        var reader = EventReader()
        for await signal in media.signals {
            guard !Task.isCancelled else { return }
            if case .packet(let data) = signal {
                guard let event = reader.read(data) else { continue }
                if event.type == "session.closed" {
                    remoteEnd(event.reason, message: event.message)
                    return
                }
                if running { handle(event) }
                continue
            }
            guard running else { continue }
            switch signal {
            case .video(let track):
                remoteVideo = track
                if phase == .live, track == nil { watchMedia() }
            case .audio(let track):
                remoteAudio = track
                if phase == .live, track == nil { watchMedia() }
            case .recovering(let value): recovering = value
            case .disconnected:
                // Allow the events route to deliver an authoritative end reason first.
                recovering = true
                try? await Task.sleep(for: .seconds(2))
                if running { finish(.connection) }
            case .packet: break
            }
        }
    }

    private func watchMedia() {
        // A working data channel doesn't guarantee working WebRTC subscriptions.
        watchdog?.cancel()
        watchdog = Task {
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, running else { return }
            if remoteAudio == nil || remoteVideo == nil {
                finish(Issue("Media unavailable", "Mira’s audio or video didn’t connect. The call has ended."))
            }
        }
    }

    private func handle(_ event: LiveEvent) {
        switch event.type {
        case "session.started":
            connected = true
            guard startedAt == nil else { return }
            startedAt = Date()
            if expiresAt == nil { expiresAt = Date().addingTimeInterval(Double(seconds)) }
            phase = .live
            watchMedia()
            greeting = Task {
                guard running else { return }
                // The system prompt also contains the topic if this one-shot cue is lost.
                do { try await media.speak(firstLine) }
                catch {
                    if running { issue = Issue("Say hello", "Mira couldn’t start the conversation. You can speak first.") }
                }
            }
            #if !targetEnvironment(simulator)
            if startCamera { toggleCamera() }
            #endif
        case "session.output_transcript.delta":
            guard let text = event.delta else { return }
            captionClear?.cancel()
            if newReply { caption = "" }
            newReply = false
            caption = String((caption + text).suffix(250))
        case "session.output_audio.done":
            newReply = true
            captionClear = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { caption = "" }
            }
        default: break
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

    func toggleCamera() {
        guard cameraAllowed, phase == .live, !changingCamera else { return }
        let enable = localVideo == nil
        changingCamera = true
        Task {
            defer { changingCamera = false }
            if enable {
                #if targetEnvironment(simulator)
                issue = Issue("Camera off", "The simulator can show Mira’s video. Use an iPhone to share your own camera.")
                return
                #else
                let allowed = await permission(.video)
                guard running else { return }
                guard allowed else { issue = .camera; return }
                #endif
            }
            do {
                let track = try await media.camera(enable)
                guard running else {
                    _ = try? await media.camera(false)
                    return
                }
                localVideo = track
            } catch {
                let notice = Issue("Camera unavailable", "Check your camera and try again.")
                if running { finish(notice) }
            }
        }
    }

    private func remoteEnd(_ reason: String?, message: String? = nil) {
        serverEnded = true
        guard running else { return }
        reachedTimeLimit = reason == "time_limit" || reason == "expired"
        finish(.ending(reason, message: message))
    }

    func finish(_ notice: Issue? = nil) {
        guard running else { return }
        phase = .closing
        if let startedAt { endedDuration = min(seconds, max(1, Int(ceil(Date().timeIntervalSince(startedAt))))) }
        watchdog?.cancel()
        greeting?.cancel()
        greeting = nil
        join?.cancel()
        captionClear?.cancel()
        let stopCamera = localVideo != nil
        localVideo = nil
        remoteVideo = nil
        remoteAudio = nil
        caption = ""
        let background = UIApplication.shared.beginBackgroundTask(withName: "End call")
        Task {
            defer {
                if background != .invalid { UIApplication.shared.endBackgroundTask(background) }
            }
            if !serverEnded, connected {
                let send = Task { try? await media.requestClose() }
                let silence = Task {
                    try? await media.microphone(false)
                    if stopCamera { _ = try? await media.camera(false) }
                }
                for _ in 0..<30 where !serverEnded {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                send.cancel()
                silence.cancel()
            }
            events?.cancel()
            signals?.cancel()
            await media.disconnect()
            call = nil
            events = nil
            signals = nil
            join = nil
            watchdog = nil
            issue = notice
            phase = .finished
            // The server ends the conversation at Nuance, also one that never started, and charges what it ran.
            if !opening { await user.close(id: requestID) }
        }
    }
}
