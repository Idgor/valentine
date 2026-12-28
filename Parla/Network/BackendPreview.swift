#if DEBUG && targetEnvironment(simulator)
import Foundation

extension AppPolicy {
    static var experience: Self {
        var policy = Self.demo
        policy.voiceEnabled = true
        policy.voiceCapsSeconds = [60, 90, 120, 300]
        policy.chatEnabled = true
        policy.chatUnlimited = true
        policy.memoryEnabled = true
        policy.checkInsEnabled = true
        policy.minutesInfo = nil
        return policy
    }
}

/// A disconnected user used to review a different catalog, feature flags
/// and wallet. It cannot reach Qonversion, the microphone or Nuance.
struct BackendPreview: UserAPI, PersonalAPI {
    static let messageID = UUID(uuidString: "00000000-0000-4000-8000-000000000002")!
    private let personal: PersonalPreview
    private let voiceBalance: Balance?
    init(simulateFailures: Bool = true, voiceBalance: Balance? = nil) {
        personal = PersonalPreview(simulateFailures: simulateFailures)
        self.voiceBalance = voiceBalance
    }
    let userID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!

    func state() async throws -> UserState {
        if let voiceBalance { return snapshot(voiceBalance) }
        var policy = AppPolicy.demo
        policy.callsEnabled = false
        policy.purchasesEnabled = false
        policy.camera = false
        policy.captions = false
        policy.personalization = false
        policy.introduction = false
        policy.ratings = false
        policy.trialSeconds = 45
        policy.maxCallSeconds = 120
        policy.minutesInfo = nil
        // --voice: the home screen with both call buttons. Tests stop before a call: reserving always fails here.
        if ProcessInfo.processInfo.arguments.contains("--voice") {
            policy.callsEnabled = true
            policy.voiceEnabled = true
            policy.voiceCapsSeconds = [60, 90, 120]
        }
        // --chat: the chat, the memory and check-ins, with PersonalPreview as their server.
        if ProcessInfo.processInfo.arguments.contains("--chat") {
            policy.chatEnabled = true
            policy.chatUnlimited = false
            policy.memoryEnabled = true
            policy.checkInsEnabled = true
        }
        policy.topics = [Topic("market", .english, "basket", "A morning market",
                              "Order fruit at the market", "Ask which fruit they want.")]
        policy.catalog = Offer.catalog.map(StoreItem.init)
        policy.message = "Offline account preview"
        return UserState(schema: 1, userID: userID, revision: 1,
                            balance: .init(trial: 45, included: 0, extra: 1200), policy: policy)
    }

    func reserve(_ request: CallRequest) async throws -> CallGrant { throw Issue.paused }
    func snapshot(_ balance: Balance) -> UserState {
        UserState(schema: 1, userID: userID, revision: 1, balance: balance, policy: .experience)
    }

    func reserveVoice(_ request: CallRequest) async throws -> VoiceGrant {
        guard let voiceBalance, let limit = AppPolicy.experience.voiceLimit(balance: voiceBalance.total) else {
            throw Issue.paused
        }
        return VoiceGrant(requestID: request.requestID, userID: userID, conversationID: "preview",
                          token: "offline", grantedSeconds: limit, variables: [:])
    }
    func finish(_ requestID: UUID) async throws -> UserState {
        guard let voiceBalance else { throw Issue.paused }
        return snapshot(voiceBalance) // Minutes owns the isolated ledger and debits the elapsed time.
    }

    func messages(before: UUID?) async throws -> ChatPage { await personal.page() }
    func send(_ message: ChatSend) async throws -> ChatAnswer { try await personal.send(message) }
    func deleteMessages() async throws { await personal.deleteMessages() }
    func memories() async throws -> [MemoryNote] { await personal.notes }
    func update(_ id: UUID, _ change: MemoryChange) async throws -> MemoryNote { try await personal.edit(id, change) }
    func deleteMemory(_ id: UUID) async throws { await personal.forget(id) }
    func deleteMemories() async throws { await personal.forget(nil) }
    func preferences() async throws -> PersonalPreferences { await personal.preferences }
    func update(_ change: PersonalChange) async throws -> PersonalPreferences { await personal.change(change) }
    func setPush(device: UUID, token: String) async throws {}
    func deletePush(device: UUID) async throws {}
}

/// Exercises the actual voice screen and session lifecycle, without an SDK connection or audio capture.
@MainActor
final class SilentVoicePreview: VoiceMedia {
    let (signals, pipe) = AsyncStream.makeStream(of: VoiceSignal.self)
    func connect(token: String, variables: [String: String]) async throws { pipe.yield(.speaking(true)) }
    func microphone(_ enabled: Bool) async throws {}
    func disconnect() async { pipe.finish() }
}

/// A chat and notes in memory. The first message fails once, "limit" uses up the day's messages.
actor PersonalPreview {
    private var messages: [ChatMessage] = []
    private let simulateFailures: Bool
    private var failed = false
    private(set) var notes: [MemoryNote] = []
    private(set) var preferences = PersonalPreferences(
        consents: [:], requiredConsents: Dictionary(uniqueKeysWithValues: Consent.allCases.map { ($0.rawValue, 1) }),
        memoryEnabled: false, checkInsEnabled: false, checkInsPerWeek: 2, quietStart: 1260, quietEnd: 540, timezone: "UTC")

    private var now: Int64 { Int64(Date().timeIntervalSince1970) }

    init(simulateFailures: Bool) {
        self.simulateFailures = simulateFailures
        let now = Int64(Date().timeIntervalSince1970)
        messages = [ChatMessage(id: UUID(), role: .call, source: .video, text: "", status: .done, createdAt: now - 90_000,
                                call: .init(seconds: 95, topic: "market")),
                    ChatMessage(id: BackendPreview.messageID, role: .assistant, source: .checkIn, text: "How did last night go?", status: .done,
                                createdAt: now - 600)]
        notes = [MemoryNote(id: UUID(), fact: "The user has a second date on Friday.", source: "chat", eventDate: "2026-12-25",
                            updatedAt: now, expiresAt: now + 2_592_000, version: 1)]
    }

    private var pages = 0
    func page() -> ChatPage {
        pages += 1
        if pages == 2, ProcessInfo.processInfo.arguments.contains("--incoming-preview") {
            messages.append(ChatMessage(id: UUID(), role: .assistant, source: .checkIn,
                                        text: "How was your coffee date?", status: .done, createdAt: now))
        }
        return ChatPage(messages: messages, hasMore: false)
    }

    func send(_ message: ChatSend) async throws -> ChatAnswer {
        if ProcessInfo.processInfo.arguments.contains("--incoming-preview") {
            try await Task.sleep(for: .seconds(3))
        }
        if simulateFailures && message.text == "limit" {
            throw ServiceFailure(429, data: Data(#"{"code":"chat_quota","retry_after_seconds":3600}"#.utf8))
        }
        guard !simulateFailures || failed else { failed = true; throw ServiceFailure(503, data: Data(#"{"code":"service_unavailable"}"#.utf8)) }
        let mine = ChatMessage(id: UUID(), role: .user, source: .chat, text: message.text, status: .done, createdAt: now,
                               clientMessageID: message.clientMessageID)
        let reply = ChatMessage(id: UUID(), role: .assistant, source: .chat, text: "Oh, nice! Tell me more.", status: .done,
                                createdAt: now)
        messages += [mine, reply]
        return ChatAnswer(message: mine, reply: reply, remaining: simulateFailures ? 4 : nil)
    }

    func deleteMessages() { messages = [] }

    func edit(_ id: UUID, _ change: MemoryChange) throws -> MemoryNote {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { throw ServiceFailure(404, data: Data()) }
        notes[index] = MemoryNote(id: id, fact: change.fact, source: "user", eventDate: change.eventDate, updatedAt: now,
                                  expiresAt: now + 2_592_000, version: change.version + 1)
        return notes[index]
    }

    func forget(_ id: UUID?) { notes.removeAll { id == nil || $0.id == id } }

    func change(_ change: PersonalChange) -> PersonalPreferences {
        for (name, version) in change.consents ?? [:] { preferences.consents[name] = version }
        preferences.memoryEnabled = change.memoryEnabled ?? preferences.memoryEnabled
        preferences.checkInsEnabled = change.checkInsEnabled ?? preferences.checkInsEnabled
        preferences.checkInsPerWeek = change.checkInsPerWeek ?? preferences.checkInsPerWeek
        preferences.quietStart = change.quietStart ?? preferences.quietStart
        preferences.quietEnd = change.quietEnd ?? preferences.quietEnd
        preferences.timezone = change.timezone ?? preferences.timezone
        return preferences
    }
}
#endif
