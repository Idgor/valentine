import Foundation

/// The chat, the memory, preferences and notifications of one user (Docs/Backend.md, «Чат и память»). Errors keep the
/// server's code (`ServiceFailure`): what to do depends on it. A conversation is never written to a log.
protocol PersonalAPI: Sendable {
    func messages(before: UUID?) async throws -> ChatPage
    func send(_ message: ChatSend) async throws -> ChatAnswer
    func deleteMessages() async throws
    func memories() async throws -> [MemoryNote]
    func update(_ id: UUID, _ change: MemoryChange) async throws -> MemoryNote
    func deleteMemory(_ id: UUID) async throws
    func deleteMemories() async throws
    func preferences() async throws -> PersonalPreferences
    func update(_ change: PersonalChange) async throws -> PersonalPreferences
    func setPush(device: UUID, token: String) async throws
    func deletePush(device: UUID) async throws
}

struct ChatSend: Codable, Sendable {
    let clientMessageID: UUID
    let text: String
    var tone = Preferences.Tone.warm
    var length = Preferences.Length.natural
    var timezone = TimeZone.current.identifier
}

struct ChatMessage: Codable, Equatable, Identifiable, Sendable {
    enum Role: String, Codable { case user, assistant, call }
    enum Source: String, Codable { case chat, checkIn = "check_in", voice, video }
    enum Status: String, Codable { case done, generating, failed, refused }
    struct Call: Codable, Equatable, Sendable {
        let seconds: Int
        var topic: String?
    }
    let id: UUID
    let role: Role
    let source: Source
    let text: String
    var status: Status
    let createdAt: Int64
    var clientMessageID: UUID?
    var call: Call?
}

struct ChatPage: Codable, Sendable {
    let messages: [ChatMessage]
    let hasMore: Bool
}

struct ChatAnswer: Codable, Sendable {
    let message: ChatMessage
    let reply: ChatMessage
    // Keep an otherwise complete reply if an unmetered deployment omits this field.
    let remaining: Int?
}

struct MemoryNote: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let fact: String
    let source: String
    var eventDate: String?  // the user's local day, "2026-12-25"
    let updatedAt: Int64
    let expiresAt: Int64
    let version: Int

    /// A day without a time, the same in every time zone.
    static let day: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd"
        return format
    }()
    var date: Date? { eventDate.flatMap(Self.day.date(from:)) }
}

struct MemoryChange: Encodable, Sendable {
    let version: Int
    let fact: String
    let eventDate: String?

    private enum Key: CodingKey { case version, fact, eventDate }
    func encode(to encoder: any Encoder) throws {
        var out = encoder.container(keyedBy: Key.self)
        try out.encode(version, forKey: .version)
        try out.encode(fact, forKey: .fact)
        try out.encode(eventDate, forKey: .eventDate)  // null clears the date; left out, the server might keep it
    }
}

/// What the user can agree to, each on its own. The raw value is the server's name for it.
enum Consent: String, CaseIterable, Sendable {
    case chat, memory, checkIns
    /// Notes from the memory may go to the provider of a voice (ElevenLabs) or a video (Nuance) call.
    case voice, video

    /// Of the texts in this build. Raise it, and the server's (personal.VERSIONS), when a text changes its meaning.
    static let version = 1
}

struct PersonalPreferences: Codable, Equatable, Sendable {
    var consents: [String: Int]
    var requiredConsents: [String: Int]
    var memoryEnabled: Bool
    var checkInsEnabled: Bool
    var checkInsPerWeek: Int
    var quietStart: Int  // minutes after midnight
    var quietEnd: Int
    var timezone: String

    func agreed(_ consent: Consent) -> Bool {
        consents[consent.rawValue, default: 0] >= max(1, requiredConsents[consent.rawValue] ?? 1)
    }
}

/// Only what changes is sent. A consent of nil withdraws it (null).
struct PersonalChange: Encodable, Sendable {
    var consents: [String: Int?]?
    var memoryEnabled: Bool?
    var checkInsEnabled: Bool?
    var checkInsPerWeek: Int?
    var quietStart: Int?
    var quietEnd: Int?
    var timezone: String?

    static func consents(_ values: [Consent], given: Bool = true) -> [String: Int?] {
        Dictionary(uniqueKeysWithValues: values.map { ($0.rawValue, given ? Consent.version : nil) })
    }
}

extension UserClient: PersonalAPI {
    /// The server binds the secret when the app connects. If that request was lost, it is made again here.
    private func personal<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem] = [],
                                        body: (any Encodable & Sendable)? = nil, timeout: TimeInterval = 32) async throws -> T {
        do {
            return try await request(method, path, query: query, body: body, timeout: timeout)
        } catch let failure as ServiceFailure where failure.code == "user_token_required" && secret != nil {
            try await InstallationClient(baseURL: baseURL, signer: signer, http: http, secret: secret).update(userID)
            return try await request(method, path, query: query, body: body, timeout: timeout)
        }
    }

    private func request<T: Decodable>(_ method: String, _ path: String, query: [URLQueryItem],
                                       body: (any Encodable & Sendable)?, timeout: TimeInterval) async throws -> T {
        var url = baseURL.appending(path: "v1/" + path)
        if !query.isEmpty { url.append(queryItems: query) }
        return try await http.request(url, bearer: signer.token(), method: method,
                                      body: body.map { try JSONEncoder().encode($0) }, headers: headers, timeout: timeout)
    }

    func messages(before: UUID?) async throws -> ChatPage {
        try await personal("GET", "chat/messages",
                           query: before.map { [.init(name: "before", value: $0.uuidString.lowercased())] } ?? [])
    }
    /// The server gives the model 28 seconds; it must be the one to give up first.
    func send(_ message: ChatSend) async throws -> ChatAnswer {
        try await personal("POST", "chat/messages", body: message, timeout: 40)
    }
    func deleteMessages() async throws { let _: NoContent = try await personal("DELETE", "chat/messages") }

    func memories() async throws -> [MemoryNote] {
        struct List: Decodable { let memories: [MemoryNote] }
        let list: List = try await personal("GET", "memories")
        return list.memories
    }
    func update(_ id: UUID, _ change: MemoryChange) async throws -> MemoryNote {
        try await personal("PATCH", "memories/" + id.uuidString.lowercased(), body: change)
    }
    func deleteMemory(_ id: UUID) async throws {
        let _: NoContent = try await personal("DELETE", "memories/" + id.uuidString.lowercased())
    }
    func deleteMemories() async throws { let _: NoContent = try await personal("DELETE", "memories") }

    func preferences() async throws -> PersonalPreferences { try await personal("GET", "preferences") }
    func update(_ change: PersonalChange) async throws -> PersonalPreferences {
        try await personal("PATCH", "preferences", body: change)
    }

    func setPush(device: UUID, token: String) async throws {
        let _: NoContent = try await personal("PUT", "devices/\(device.uuidString.lowercased())/push",
                                              body: ["token": token])
    }
    func deletePush(device: UUID) async throws {
        let _: NoContent = try await personal("DELETE", "devices/\(device.uuidString.lowercased())/push")
    }
}
