import AVFoundation
import LiveKit

enum MediaSignal: Sendable {
    case packet(Data)
    case video(RemoteVideoTrack?)
    case audio(RemoteAudioTrack?)
    case recovering(Bool)
    case disconnected
}

@MainActor
protocol CallMedia: AnyObject {
    var signals: AsyncStream<MediaSignal> { get }
    func connect(url: String, token: String) async throws
    func microphone(_ enabled: Bool) async throws
    func camera(_ enabled: Bool) async throws -> LocalVideoTrack?
    func speak(_ instructions: String) async throws
    func requestClose() async throws
    func disconnect() async
}

@MainActor
final class LiveMedia: CallMedia {
    private let room: Room
    private let receiver: Receiver
    let signals: AsyncStream<MediaSignal>

    init() {
        let pipe = AsyncStream.makeStream(of: MediaSignal.self)
        signals = pipe.stream
        receiver = Receiver(pipe.continuation)
        room = Room(delegate: receiver)
    }

    func connect(url: String, token: String) async throws {
        guard ["wss", "https"].contains(URL(string: url)?.scheme) else { throw Issue.connection }
        // Nuance's SDP can carry WebRTC UUIDs that differ from the signalled TR_ IDs.
        // v9 asks for the publication ID in the stream name, which Swift can match.
        try await room.connect(url: url, token: token, connectOptions: .init(protocolVersion: .v9))
        try Task.checkCancellation()
        try await microphone(true)
    }

    func microphone(_ enabled: Bool) async throws {
        try await room.localParticipant.setMicrophone(enabled: enabled, captureOptions: AudioCaptureOptions(echoCancellation: true))
    }

    func camera(_ enabled: Bool) async throws -> LocalVideoTrack? {
        let publication = try await room.localParticipant.setCamera(enabled: enabled,
                                                                   captureOptions: .init(position: .front))
        guard enabled else { return nil }
        guard let track = publication?.track as? LocalVideoTrack else { throw Issue.camera }
        return track
    }

    func speak(_ instructions: String) async throws {
        let payload = try JSONSerialization.data(withJSONObject: [
            "type": "response.create", "response": ["instructions": instructions]
        ])
        try await room.localParticipant.publish(data: payload, options: .init(topic: "nuance_live", reliable: true))
    }

    func requestClose() async throws {
        try await room.localParticipant.publish(data: Data(#"{"type":"session.close"}"#.utf8),
                                                 options: .init(topic: "nuance_live", reliable: true))
    }

    func disconnect() async {
        receiver.pipe.finish()
        await room.disconnect()
    }
}

// Deliver clock replies immediately, independently of rendering or the HTTP event loop.
private final class Receiver: NSObject, RoomDelegate {
    let pipe: AsyncStream<MediaSignal>.Continuation

    init(_ pipe: AsyncStream<MediaSignal>.Continuation) { self.pipe = pipe }

    func room(_ room: Room, participant: RemoteParticipant?, didReceiveData data: Data,
              forTopic topic: String, encryptionType: EncryptionType) {
        if topic == "clock-sync" {
            let time = Date().timeIntervalSince1970
            Task(priority: .high) {
                guard let response = ClockSync.pong(for: data, received: time) else { return }
                try? await room.localParticipant.publish(data: response,
                                                         options: .init(topic: "clock-sync", reliable: true))
            }
        } else if topic == "nuance_live" {
            pipe.yield(.packet(data))
        }
    }

    func room(_ room: Room, participant: RemoteParticipant, didSubscribeTrack publication: RemoteTrackPublication) {
        if let video = publication.track as? RemoteVideoTrack { pipe.yield(.video(video)) }
        if let audio = publication.track as? RemoteAudioTrack { pipe.yield(.audio(audio)) }
    }

    func room(_ room: Room, participant: RemoteParticipant, didUnsubscribeTrack publication: RemoteTrackPublication) {
        if publication.kind == .video { pipe.yield(.video(nil)) }
        if publication.kind == .audio { pipe.yield(.audio(nil)) }
    }

    func room(_ room: Room, didStartReconnectWithMode reconnectMode: ReconnectMode) { pipe.yield(.recovering(true)) }
    func room(_ room: Room, didCompleteReconnectWithMode reconnectMode: ReconnectMode) { pipe.yield(.recovering(false)) }
    func room(_ room: Room, didDisconnectWithError error: LiveKitError?) { pipe.yield(.disconnected) }
}
