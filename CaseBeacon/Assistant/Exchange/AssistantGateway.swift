import Foundation

nonisolated protocol AssistantGateway: Sendable {
    func answer(_ question: AssistantQuestion) async throws -> AssistantAnswer
}

nonisolated enum AssistantFailure: String, Error, Sendable, Codable {
    case configuration, unauthorized, offline, timeout, busy, unavailable, invalid, interrupted
    case unsupported, unverified

    var message: String {
        switch self {
        case .configuration: "Couldn’t connect to the AI service. Your question wasn’t sent. Try again."
        case .unauthorized: "The AI service denied access. Try again. If it happens again, contact support."
        case .offline: "You’re offline. Reconnect and try again."
        case .timeout: "No reply arrived in time. The service may have received your question."
        case .busy: "The AI service is busy. Try again later."
        case .unavailable: "The AI service is unavailable. Try again later."
        case .invalid: "The AI service returned an incomplete reply. Try again."
        case .unverified: "This earlier reply wasn’t saved. You can review the question and send it again."
        case .unsupported:
            "No reliable statistics are available for similar cases. Ask about your own status instead."
        case .interrupted: "The request stopped. The service may have received your question."
        }
    }
}

nonisolated final class AssistantChatClient: NSObject, AssistantGateway, URLSessionTaskDelegate {
    private let log = ServiceLog(category: "Assistant")

    func answer(_ question: AssistantQuestion) async throws -> AssistantAnswer {
        let brief = CaseBrief(question: question)
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForResource = 90
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        let registration = AssistantRegistration()
        let data: Data
        let response: URLResponse
        do {
            let token = try await registration.token(using: session)
            try Task.checkCancellation()
            guard AssistantPermission.canSend else { throw CancellationError() }
            let request = try brief.signedRequest(token: token)
            log.event("Request started")
            (data, response) = try await session.data(for: request, delegate: self)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet: throw AssistantFailure.offline
            case .timedOut: throw AssistantFailure.timeout
            case .cancelled: throw CancellationError()
            default: throw AssistantFailure.unavailable
            }
        }
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw AssistantFailure.invalid }
        log.response(http.statusCode)
        switch http.statusCode {
        case 200..<300: break
        case 401, 403:
            registration.invalidate()
            throw AssistantFailure.unauthorized
        case 429: throw AssistantFailure.busy
        default: throw AssistantFailure.unavailable
        }
        return try brief.readReply(data)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
