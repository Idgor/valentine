import CryptoKit
import Foundation
import XCTest
@testable import Parla

/// Exercise the HTTP boundary without creating tokens or incurring usage.
private final class FakeService: URLProtocol, @unchecked Sendable {
    static let secret = "test-secret"
    static let owner = UUID()
    static let lost = UUID()  // a user the server no longer knows
    static let call = UUID()
    static let voice = UUID()  // a voice call whose time is not confirmed
    nonisolated(unsafe) static var lastBody: [String: String] = [:]  // of the last PUT /v1/users
    nonisolated(unsafe) static var bound: String?  // the user's secret, as the server has it
    nonisolated(unsafe) static var path = ""  // of the last personal route, with its method and query
    static let snapshot = UserState(schema: 1, userID: owner, revision: 1, balance: .empty, policy: .demo)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    /// The app token: HS512 with the app key, `sub` "parla", a short `exp`.
    static func verify(_ authorization: String?) -> Bool {
        guard let token = authorization?.split(separator: " ").last.map(String.init),
              authorization?.hasPrefix("Bearer ") == true else { return false }
        let parts = token.split(separator: ".").map(String.init)
        guard parts.count == 3 else { return false }
        let signature = HMAC<SHA512>.authenticationCode(for: Data((parts[0] + "." + parts[1]).utf8),
                                                        using: SymmetricKey(data: Data(secret.utf8)))
        guard JWTSigner.encode(Data(signature)) == parts[2] else { return false }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              claims["sub"] as? String == "parla", let exp = claims["exp"] as? Int else { return false }
        let now = Int(Date().timeIntervalSince1970)
        return exp > now && exp <= now + 48 * 3600
    }

    override func startLoading() {
        let url = request.url!
        XCTAssertEqual(url.host, "app.example")
        XCTAssertTrue(Self.verify(request.value(forHTTPHeaderField: "Authorization")), "bad app token")
        let user = request.value(forHTTPHeaderField: "X-User-Id")
        let owner = Self.owner.uuidString.lowercased()
        let created = #"{"uuid":"\#(owner)","app_version":"1","qonversion_id":null,"created_at":"2026-12-19T12:00:00Z"}"#
        var status = 200
        let json: String
        switch (request.httpMethod, url.path) {
        case ("POST", "/v1/users"):
            XCTAssertNil(user)
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-User-Token")?.count, 43)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            status = 201
            json = created
        case ("PUT", "/v1/users/" + owner):
            Self.lastBody = Self.body(of: request)
            Self.bound = request.value(forHTTPHeaderField: "X-User-Token")
            json = created
        case ("PUT", "/v1/users/" + Self.lost.uuidString.lowercased()):
            status = 404
            json = #"{"code":"user_not_found"}"#
        case ("POST", "/v1/voice-calls"):
            XCTAssertEqual(user, owner)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Idempotency-Key"), "start-" + Self.voice.uuidString.lowercased())
            json = #"{"requestID":"\#(Self.voice)","userID":"\#(owner)","conversationID":"conv_1","token":"jwt","grantedSeconds":60,"variables":{"first_message":"Hi!"}}"#
        case ("POST", "/v1/calls/" + Self.voice.uuidString.lowercased() + "/finish"):
            status = 202
            json = #"{"code":"settling","retry_after_seconds":7}"#
        case ("GET", "/v1/state"), ("POST", "/v1/calls"),
             ("POST", "/v1/calls/" + Self.call.uuidString.lowercased() + "/finish"):
            XCTAssertEqual(user, owner)
            let key = request.value(forHTTPHeaderField: "Idempotency-Key")
            if url.path.hasSuffix("/finish") {
                XCTAssertEqual(key, "finish-" + Self.call.uuidString.lowercased())
            }
            if url.path == "/v1/calls" {
                XCTAssertEqual(key, "start-" + Self.call.uuidString.lowercased())
                let grant = CallGrant(requestID: Self.call, userID: Self.owner, conversationID: UUID(),
                                      token: "st_fixture", grantedSeconds: 30)
                json = String(decoding: try! JSONEncoder().encode(grant), as: UTF8.self)
            } else {
                json = String(decoding: try! JSONEncoder().encode(Self.snapshot), as: UTF8.self)
            }
        case (_, let path) where path.hasPrefix("/v1/chat") || path.hasPrefix("/v1/memories") || path.hasPrefix("/v1/devices"):
            XCTAssertEqual(user, owner)
            Self.path = (request.httpMethod ?? "") + " " + path + (url.query.map { "?" + $0 } ?? "")
            if request.httpMethod == "POST" { XCTAssertGreaterThan(request.timeoutInterval, 32) }
            if Self.bound == nil || request.value(forHTTPHeaderField: "X-User-Token") != Self.bound {
                status = Self.bound == nil ? 403 : 401
                json = #"{"code":"\#(Self.bound == nil ? "user_token_required" : "invalid_user_token")"}"#
            } else if request.httpMethod == "GET" {
                json = #"{"messages":[],"hasMore":false}"#
            } else {
                status = 204
                json = ""
            }
        default:
            XCTFail("Unexpected request \(request.httpMethod ?? "") \(url.path)")
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func body(of request: URLRequest) -> [String: String] {
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let n = stream.read(&buffer, maxLength: buffer.count)
                if n <= 0 { break }
                data.append(buffer, count: n)
            }
        }
        return (try? JSONSerialization.jsonObject(with: data) as? [String: String]) ?? [:]
    }
}

/// Only Nuance's events route, with the session token of the server's grant.
private final class FakeNuance: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let url = request.url!
        XCTAssertEqual(url.host, "api.nuancelabs.ai")
        XCTAssertEqual(url.path, "/conversation/d4f91392-7567-4e8d-91d1-92d0b38b22fe/events")
        XCTAssertEqual(url.query, "after=1792529097555620")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer st_fixture")
        XCTAssertGreaterThan(request.timeoutInterval, 20)
        let json = #"{"events":[{"id":1792529097555621,"type":"admitted","livekit_url":"wss://room.example","token":"rtc"}]}"#
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@MainActor final class NetworkTests: XCTestCase {
    private func http(_ fake: AnyClass) -> HTTPClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [fake]
        return HTTPClient(session: URLSession(configuration: config))
    }

    private let base = URL(string: "https://app.example")!
    private let signer = JWTSigner(secret: FakeService.secret)

    func testUserRoutesCarryTheAppTokenAndTheUser() async throws {
        let backend = UserClient(baseURL: base, userID: FakeService.owner, signer: signer,
                                    http: http(FakeService.self))
        let state = try await backend.state()
        try state.validate(owner: FakeService.owner)
        let request = CallRequest(requestID: FakeService.call, revision: state.revision,
                                  plan: ConversationPlan(), timezone: "UTC")
        let grant = try await backend.reserve(request)
        try grant.validate(owner: FakeService.owner, request: request)
        _ = try await backend.finish(request.requestID)
    }

    func testVoiceRoutesAndUnconfirmedFinish() async throws {
        let backend = UserClient(baseURL: base, userID: FakeService.owner, signer: signer,
                                    http: http(FakeService.self))
        let request = CallRequest(requestID: FakeService.voice, revision: 1, plan: ConversationPlan(), timezone: "UTC")
        let grant = try await backend.reserveVoice(request)
        try grant.validate(owner: FakeService.owner, request: request)
        XCTAssertEqual(grant.agentVariables, ["first_message": "Hi!", "conversation_context": "None."])
        do {
            _ = try await backend.finish(request.requestID)
            XCTFail("202 taken for a settled call")
        } catch let wait as Settling {
            XCTAssertEqual(wait.retryAfter, 7)
        }
    }

    func testPersonalRoutesCarryTheSecretAndBindItOnce() async throws {
        FakeService.bound = nil
        let mine = UserClient(baseURL: base, userID: FakeService.owner, signer: signer, http: http(FakeService.self), secret: "mine")
        let before = UUID()
        _ = try await mine.messages(before: before)  // 403 at first: the secret is sent again, then the page
        XCTAssertEqual(FakeService.bound, "mine")
        XCTAssertEqual(FakeService.path, "GET /v1/chat/messages?before=" + before.uuidString.lowercased())
        try await mine.deleteMemories()  // 204, no body
        XCTAssertEqual(FakeService.path, "DELETE /v1/memories")
        try await mine.setPush(device: before, token: "ab")
        XCTAssertEqual(FakeService.path, "PUT /v1/devices/\(before.uuidString.lowercased())/push")
        let other = UserClient(baseURL: base, userID: FakeService.owner, signer: signer, http: http(FakeService.self), secret: "other")
        do {
            _ = try await other.messages(before: nil)
            XCTFail("Someone else's chat")
        } catch let failure as ServiceFailure { XCTAssertEqual(failure.code, "invalid_user_token") }
        XCTAssertEqual(FakeService.bound, "mine")
    }

    func testInstallationCreatesKeepsAndReplacesItsUser() async throws {
        let store = InstallationStore(service: "dev.parla.nuancelive.tests." + UUID().uuidString)
        defer { store.delete() }
        let users = InstallationClient(baseURL: base, signer: signer, http: http(FakeService.self))
        XCTAssertNil(try store.read())
        let first = try await Installation.user(store: store, users: users)  // POST: a new user
        XCTAssertEqual(first, FakeService.owner)
        XCTAssertEqual(try store.read(), FakeService.owner)
        let again = try await Installation.user(store: store, users: users)  // PUT: the same user
        XCTAssertEqual(again, FakeService.owner)
        try store.write(FakeService.lost)
        let replaced = try await Installation.user(store: store, users: users)  // 404: a new user again
        XCTAssertEqual(replaced, FakeService.owner)
        XCTAssertEqual(try store.read(), FakeService.owner)
        let secret = try store.secret()
        XCTAssertEqual(secret, try store.secret())  // made once
        XCTAssertEqual(FakeService.bound, secret)
    }

    func testMalformedInstallationIDIsNeverReplacedByANewAccount() async throws {
        let original = InstallationStore(service: "dev.parla.nuancelive.tests." + UUID().uuidString)
        // Put a well-formed string that isn't a UUID in the test account's ID slot.
        let store = InstallationStore(service: original.service, key: original.key + ".secret")
        defer { store.delete(); original.delete() }
        let previous = try original.secret()
        let users = InstallationClient(baseURL: base, signer: signer, http: http(FakeService.self))
        do {
            _ = try await Installation.user(store: store, users: users)
            XCTFail("Replaced an unreadable account")
        } catch let issue as Issue {
            XCTAssertEqual(issue.title, Issue.storage.title)
        }
        XCTAssertTrue(try original.secret() == previous)
    }

    func testTheQonversionIDGoesToTheServer() async throws {
        let store = InstallationStore(service: "dev.parla.nuancelive.tests." + UUID().uuidString)
        defer { store.delete() }
        let client = InstallationClient(baseURL: base, signer: signer, http: http(FakeService.self))
        try await Installation.report(qonversionID: "q-1", store: store, client: client)  // no user yet: nothing
        try store.write(FakeService.owner)
        try await Installation.report(qonversionID: "q-1", store: store, client: client)
        XCTAssertEqual(FakeService.lastBody["qonversion_id"], "q-1")
        XCTAssertEqual(FakeService.lastBody["app_version"], AppConfig.appVersion)
    }

    func testTheAppFollowsOnlyTheServersConversation() async throws {
        let api = NuanceAPI(http: http(FakeNuance.self))
        let conversation = Conversation(id: UUID(uuidString: "d4f91392-7567-4e8d-91d1-92d0b38b22fe")!, token: "st_fixture")
        let page = try await api.events(for: conversation, after: 1792529097555620)
        XCTAssertEqual(page.first?.livekit_url, "wss://room.example")
        XCTAssertEqual(page.first?.id, 1792529097555621)
    }

    func testSignerMakesAShortLivedAppToken() throws {
        XCTAssertTrue(FakeService.verify("Bearer " + (try signer.token())))
        XCTAssertFalse(FakeService.verify("Bearer " + (try JWTSigner(secret: "other").token())))
        XCTAssertFalse(FakeService.verify("Bearer " + (try signer.token(at: Date().addingTimeInterval(-50_000)))))
    }
}
