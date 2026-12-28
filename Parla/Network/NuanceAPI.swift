import Foundation

struct Conversation: Sendable {
    let id: UUID
    let token: String
}

struct RouteEvent: Decodable, Sendable {
    let id: Int64
    let type: String
    var livekit_url: String?
    var token: String?
    var seconds_remaining: Int?
    var reason: String?
}

/// What the app itself asks Nuance about a conversation the app server created (POST /v1/calls): its events,
/// with the conversation's session token. The app never creates or ends a conversation at Nuance itself.
protocol ConversationAPI: Sendable {
    func events(for call: Conversation, after: Int64) async throws -> [RouteEvent]
}

struct NuanceAPI: ConversationAPI {
    static let base = URL(string: "https://api.nuancelabs.ai")!
    var http = HTTPClient()

    func events(for call: Conversation, after: Int64) async throws -> [RouteEvent] {
        struct Page: Decodable { let events: [RouteEvent] }
        let url = path(call, "events").appending(queryItems: [.init(name: "after", value: String(after))])
        let page: Page = try await http.request(url, bearer: call.token, method: "GET")
        return page.events
    }

    private func path(_ call: Conversation, _ suffix: String) -> URL {
        Self.base.appending(path: "conversation/\(call.id.uuidString.lowercased())/\(suffix)")
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct HTTPClient: Sendable {
    private static let transport: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        return URLSession(configuration: config, delegate: NoRedirect(), delegateQueue: nil)
    }()
    var session: URLSession = HTTPClient.transport

    func request<T: Decodable>(_ url: URL, bearer: String, method: String = "POST", body: Data? = nil,
                                 idempotencyKey: String? = nil, headers: [String: String] = [:],
                                 timeout: TimeInterval = 32) async throws -> T {
        guard url.scheme == "https", !bearer.isEmpty else { throw Issue.configuration }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        if let idempotencyKey { request.setValue(idempotencyKey, forHTTPHeaderField: "Idempotency-Key") }
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if let body {
            request.httpBody = body
            if body.isEmpty {
                request.setValue("0", forHTTPHeaderField: "Content-Length")
            } else {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        let (data, response) = try await session.data(for: request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw Issue.connection }
        // 202 is accepted, not done: its body is a code to wait on, never the result.
        guard 200..<300 ~= status, status != 202 else { throw ServiceFailure(status, data: data) }
        if status == 204, let empty = NoContent() as? T { return empty }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

/// The result of a request the server answers with 204.
struct NoContent: Decodable, Sendable {}

struct ServiceFailure: Error {
    let status: Int
    let code: String?
    let retry: Int?

    init(_ status: Int, data: Data) {
        struct Body: Decodable {
            struct Detail: Decodable { let code: String? }
            let code: String?
            let error: Detail?
            let retry_after_seconds: Int?
        }
        let body = try? JSONDecoder().decode(Body.self, from: data)
        self.status = status
        code = body?.code ?? body?.error?.code
        retry = body?.retry_after_seconds
    }

    var issue: Issue {
        let delay = retry.map { " Try again in \($0) seconds." } ?? " Please try again later."
        let message = switch code {
        case "concurrency_limit": "Another call is already open. End it first, then try again."
        case "credits_spent": "There aren’t enough Nuance credits for this call."
        case "capacity_unavailable", "busy": "Mira is busy." + delay
        case "start_limit": "Too many calls this hour." + delay
        case "policy_curfew": "Calls are paused after a policy violation." + delay
        case "legal_blocked": "Nuance calls aren’t available in this region."
        case "legal_required": "Review the developer agreements in the Nuance dashboard."
        case "app_review_held", "app_review_refused", "instructions_refused": "Check the persona instructions in Nuance."
        case "organization_paused", "organization_suspended", "api_not_open": "Nuance has paused new calls."
        default: status == 401 ? "Call authorization failed. Check your credentials." : "Nuance couldn’t connect the call (HTTP \(status))."
        }
        return Issue("Call unavailable", message)
    }
}

struct Issue: Error, Identifiable {
    let id = UUID()
    let title: String
    let message: String
    var settings = false

    init(_ title: String, _ message: String, settings: Bool = false) {
        self.title = title
        self.message = message
        self.settings = settings
    }

    static let configuration = Issue("Setup needed", "This build of Nuance can’t reach its server. Install an updated build.")
    static let connection = Issue("Connection lost", "Check your internet connection and try a new call.")
    static let microphone = Issue("Microphone required", "Allow microphone access in Settings so Mira can hear you.", settings: true)
    static let camera = Issue("Camera off", "Allow camera access in Settings to let Mira see you.", settings: true)

    static func describe(_ error: Error) -> Self {
        (error as? Self) ?? (error as? ServiceFailure)?.issue ?? .connection
    }

    static func ending(_ reason: String?, message: String? = nil) -> Self? {
        switch reason {
        case "close_requested", "end_call": nil
        case "time_limit", "expired": Issue("Time’s up", "This call reached its time limit.")
        case "age_check": Issue("Call ended", message ?? "This conversation ended because it looks like someone under 18 is using it without an adult.")
        case "policy_violation", "content": Issue("Call ended", message ?? "This conversation ended because something in it broke our Acceptable Use Policy.")
        default: .connection
        }
    }
}
