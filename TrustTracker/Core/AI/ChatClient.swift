import Foundation

struct ChatExchange: Identifiable, Sendable {
    let id = UUID()
    let question: String
    let answer: String
}

enum ChatClient {
    enum Failure: LocalizedError {
        case unavailable, timeout, busy, invalidReply

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Chat is unavailable right now. Please try again later."
            case .timeout:
                return "The reply took too long. Please try again."
            case .busy:
                return "Too many requests. Please wait a moment and try again."
            case .invalidReply:
                return "Couldn’t get a reply. Please try again."
            }
        }
    }

    private struct Message: Encodable {
        let role: String
        let content: String
    }

    private struct Request: Encodable {
        let model = "default"
        let messages: [Message]
    }

    private struct Response: Decodable {
        struct Choice: Decodable {
            struct Reply: Decodable {
                let content: String
            }

            let message: Reply
        }

        let choices: [Choice]
    }

    private static let instructions = """
        You are the Trust Tracker assistant. Only answer questions about using this app. Reply briefly in \
        plain text in the user's language. Keep the English control names. For unrelated requests, redirect to app \
        help. If unsure, say so and suggest Settings > Support. Never ask for passwords or personal data.
        You cannot access accounts, profiles, statistics or photos, or perform actions. Analytics shows \
        either sample profiles (demo mode) or the user's own follower and following lists saved on this \
        device after a secure sign-in. The session is kept in the iPhone Keychain and the lists never \
        leave the device.
        In Analytics, tap the profile to switch demo profiles or refresh a connected account, or tap \
        the date range to change the period.
        Not Follow Me Back lists people you follow who don't follow you. Mutual Followers follow you \
        and you follow them. I Don’t Follow Back lists people who follow you but you don't follow. Growth shows \
        New Followers and Lost Followers.
        Studio: open BG Remover or Eraser, then Choose Photo. History is in Studio. The editor offers \
        Refine, backgrounds and Upscale. Erase and Upscale share a daily limit of 50 successful online photo \
        operations. Eraser always saves as JPG.
        Chat is text-only app help. Settings has Save format (Ask every time, PNG, JPG), Sign in or Sign out, \
        Support, Rate App, Share App, privacy and terms.
        """

    static let historyLimit = 3
    static let host = ImageGateway.host

    private static var endpoint: URL? {
        guard ImageGateway.isConfigured, let base = ImageGateway.baseURL,
            var components = URLComponents(url: base, resolvingAgainstBaseURL: false),
            components.scheme == "https", components.host == host,
            components.user == nil, components.password == nil,
            components.query == nil, components.fragment == nil
        else { return nil }
        components.path = "/v1/chat/completions"
        return components.url
    }

    static var isConfigured: Bool { endpoint != nil }

    static func reply(to question: String, history: [ChatExchange], approvedHost: String) async throws -> String {
        guard approvedHost == host, let endpoint else { throw Failure.unavailable }
        var request = URLRequest(url: endpoint, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Request(messages: messages(for: question, history: history)))
        try Task.checkCancellation()
        request.setValue("Bearer \(ImageGateway.bearerToken())", forHTTPHeaderField: "Authorization")
        let (data, response) = try await ImageRequest.session.data(for: request)
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse else { throw Failure.invalidReply }
        switch http.statusCode {
        case 200..<300:
            guard data.count <= 256 * 1024,
                let result = try? JSONDecoder().decode(Response.self, from: data),
                let text = result.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines),
                !text.isEmpty
            else { throw Failure.invalidReply }
            return text
        case 408, 504:
            throw Failure.timeout
        case 429:
            throw Failure.busy
        default:
            throw Failure.unavailable
        }
    }

    private static func messages(for question: String, history: [ChatExchange]) -> [Message] {
        var recent: [Message] = []
        var remainingBytes = 8192
        for exchange in history.suffix(historyLimit).reversed() {
            let length = exchange.question.utf8.count + exchange.answer.utf8.count
            guard length <= remainingBytes else { break }
            remainingBytes -= length
            recent.insert(
                contentsOf: [
                    Message(role: "user", content: exchange.question),
                    Message(role: "assistant", content: exchange.answer),
                ], at: 0)
        }
        return [Message(role: "system", content: instructions)] + recent + [Message(role: "user", content: question)]
    }
}
