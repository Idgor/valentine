import Foundation

struct CallRequest: Codable, Sendable {
    let requestID: UUID
    let revision: Int64
    let plan: ConversationPlan
    let timezone: String
}

/// The app server already created the conversation with the authorized duration.
/// Never issue a second POST /conversation from a managed client.
struct CallGrant: Codable, Sendable {
    let requestID: UUID
    let userID: UUID
    let conversationID: UUID
    let token: String
    let grantedSeconds: Int
    var firstLine: String?

    func validate(owner: UUID, request: CallRequest) throws {
        guard userID == owner, requestID == request.requestID,
              grantedSeconds > 0, grantedSeconds <= request.plan.seconds,
              (firstLine?.count ?? 1) > 0, (firstLine?.count ?? 1) <= 2000 else { throw Issue.invalidState }
        _ = try SessionTicket(token: token).validated()
    }
}

/// A voice call with an ElevenLabs agent. Unlike Nuance's, its conversation ID is any string and its token is a WebRTC
/// token, so none of SessionTicket's checks apply. The agent itself ends the call after `grantedSeconds`.
struct VoiceGrant: Codable, Sendable {
    let requestID: UUID
    let userID: UUID
    let conversationID: String
    let token: String
    let grantedSeconds: Int
    let variables: [String: String]
    var context: String?

    func validate(owner: UUID, request: CallRequest) throws {
        guard userID == owner, requestID == request.requestID, !conversationID.isEmpty, !token.isEmpty,
              grantedSeconds >= 60, grantedSeconds <= request.plan.seconds else { throw Issue.invalidState }
    }

    /// The agent's prompt expects every variable, so a call without notes says so.
    var agentVariables: [String: String] {
        variables.merging(["conversation_context": context ?? "None."]) { $1 }
    }
}

/// Finish was accepted, but the provider has not confirmed how long a voice call lasted (HTTP 202).
struct Settling: Error {
    let retryAfter: Int
}

protocol UserAPI: Sendable {
    var userID: UUID { get }
    func state() async throws -> UserState
    func reserve(_ request: CallRequest) async throws -> CallGrant
    func reserveVoice(_ request: CallRequest) async throws -> VoiceGrant
    /// Throws `Settling` while a voice call's time is not confirmed.
    func finish(_ requestID: UUID) async throws -> UserState
}

/// The app server's routes for one user (Installation.connect). Every call carries the app's own JWT and the
/// user's `X-User-Id` with the secret that proves it (`X-User-Token`). Construct a new instance and RootView for each user.
struct UserClient: UserAPI {
    let baseURL: URL
    let userID: UUID
    var signer = JWTSigner()
    var http = HTTPClient()
    var secret: String?

    var headers: [String: String] {
        var fields = ["X-User-Id": userID.uuidString.lowercased()]
        fields["X-User-Token"] = secret
        return fields
    }

    private func send<T: Decodable>(_ path: String, data: Data? = nil, key: String? = nil) async throws -> T {
        guard baseURL.isWebLink, baseURL.query == nil, baseURL.fragment == nil else { throw Issue.configuration }
        let bearer = try signer.token()
        do {
            return try await http.request(baseURL.appending(path: "v1/" + path), bearer: bearer,
                                          method: data == nil ? "GET" : "POST", body: data, idempotencyKey: key,
                                          headers: headers)
        } catch let failure as ServiceFailure {
            switch failure.status {
            case 202: throw Settling(retryAfter: failure.retry ?? 5)
            case 402 where failure.code == "below_voice_minimum":
                throw Issue("Not enough time for a voice call", "You can still use your time for a video call, or add minutes.")
            case 403 where failure.code == "voice_unavailable":
                throw Issue("Voice calls unavailable", "Voice calls aren’t available right now. Try a video call instead.")
            case 401 where failure.code == "unknown_user":
                throw Issue("Account not found", "Restart Nuance to set up your account again.")
            case 401 where failure.code == "invalid_user_token": throw Issue.invalidSecret
            case 401: throw Issue("Couldn’t verify Nuance", "Check the date and time on your iPhone, then try again.")
            case 403: throw Issue("Access unavailable", "This action is unavailable for your account.")
            case 409: throw Issue("Account updated", "Refresh your balance before trying again.")
            case 402: throw Issue("Out of time", "Check your balance or add minutes before calling.")
            case 429: throw Issue("Please wait", "Too many requests. Try again shortly.")
            default: throw Issue.sync
            }
        }
    }

    func state() async throws -> UserState { try await send("state") }

    func reserve(_ request: CallRequest) async throws -> CallGrant {
        try await send("calls", data: JSONEncoder().encode(request),
                       key: "start-" + request.requestID.uuidString.lowercased())
    }

    func reserveVoice(_ request: CallRequest) async throws -> VoiceGrant {
        try await send("voice-calls", data: JSONEncoder().encode(request),
                       key: "start-" + request.requestID.uuidString.lowercased())
    }

    func finish(_ requestID: UUID) async throws -> UserState {
        let id = requestID.uuidString.lowercased()
        return try await send("calls/\(id)/finish", data: Data("{}".utf8), key: "finish-" + id)
    }
}
