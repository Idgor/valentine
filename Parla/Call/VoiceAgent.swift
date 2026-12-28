import AVFoundation
import Combine
import ElevenLabs

enum VoiceSignal: Sendable {
    case speaking(Bool)
    case ended(failed: Bool)
}

/// The audio transport of a voice call. VoiceSession has the rules; this has the SDK.
@MainActor
protocol VoiceMedia: AnyObject {
    var signals: AsyncStream<VoiceSignal> { get }
    /// Returns once the agent is ready to talk.
    func connect(token: String, variables: [String: String]) async throws
    func microphone(_ enabled: Bool) async throws
    /// Ends the conversation, also one still connecting, and releases the microphone.
    func disconnect() async
}

/// ElevenLabs Swift SDK 4: one ConversationClient per call. It owns the LiveKit room and, through LiveKit, the
/// AVAudioSession, so nothing else here may configure that session.
@MainActor
final class ElevenLabsAgent: VoiceMedia {
    let signals: AsyncStream<VoiceSignal>
    private let pipe: AsyncStream<VoiceSignal>.Continuation
    private let client: ConversationClient
    private var speaking: AnyCancellable?

    init() {
        let (signals, pipe) = AsyncStream.makeStream(of: VoiceSignal.self)
        self.signals = signals
        self.pipe = pipe
        client = ConversationClient(callbacks: .init(onDisconnect: { reason in
            switch reason {
            case .userEnded: break
            case .agentEnded: pipe.yield(.ended(failed: false))
            case .error: pipe.yield(.ended(failed: true))
            }
        }), logLevel: .error)
        speaking = client.$agentState.map { $0 == .speaking }.removeDuplicates().sink { pipe.yield(.speaking($0)) }
    }

    func connect(token: String, variables: [String: String]) async throws {
        // The SDK's 3 and 5 seconds are short for a phone network.
        let config = ConversationConfig(dynamicVariables: variables.mapValues { .string($0) },
                                        startupConfiguration: .init(agentReadyTimeout: 12, initiationMetadataTimeout: 12))
        _ = try await client.startVoiceConversation(.conversationToken(token), config: config)
    }

    func microphone(_ enabled: Bool) async throws {
        try await client.setMicMuted(!enabled)
    }

    func disconnect() async {
        await client.endConversation()
        speaking = nil
        pipe.finish()
    }
}
