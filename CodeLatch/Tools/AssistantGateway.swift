import CryptoKit
import Foundation

struct AssistantGateway: Sendable {
    static let shared = AssistantGateway()
    private static let sealedToken: [UInt8] = [
        32, 206, 217, 243, 131, 12, 215, 227, 222, 207, 150, 39, 190, 247, 102, 234, 82, 221, 49, 62, 192, 30, 141, 81,
        193, 170, 19, 49, 111, 82, 175, 136, 171, 237, 213, 36, 191, 3, 73, 148, 147, 54, 220, 102, 108, 49, 70, 97,
        186, 121, 235, 242, 85, 165, 226, 164, 108, 43, 137, 226, 37, 197, 30, 36, 137, 44, 69, 223, 108, 208, 204, 210,
        62, 66, 42, 105, 31, 14, 186, 60, 191, 22, 121, 163, 165, 16, 72, 144, 36, 92, 15, 113,
    ]

    private struct Configuration: Decodable {
        let cipherKey: [UInt8]
        let sealedBase: [UInt8]

        func open(_ sealed: [UInt8]) throws -> String {
            let box = try AES.GCM.SealedBox(combined: Data(sealed))
            let bytes = try AES.GCM.open(box, using: SymmetricKey(data: Data(cipherKey)))
            return String(
                decoding: bytes.map { byte in
                    if (65...90).contains(byte) { return (byte - 65 + 23) % 26 + 65 }
                    if (97...122).contains(byte) { return (byte - 97 + 23) % 26 + 97 }
                    return byte
                }, as: UTF8.self)
        }
    }

    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct Request: Encodable {
        let model = "default"
        let messages: [Message]
    }

    private struct Response: Decodable {
        struct Choice: Decodable {
            let message: Message
        }

        let choices: [Choice]
    }

    private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 25
        configuration.timeoutIntervalForResource = 45
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration, delegate: RedirectBlocker(), delegateQueue: nil)
    }()

    let host: String
    private let endpoint: URL
    private let identifier: String
    private let secret: SymmetricKey

    private init?() {
        guard let file = Bundle.main.url(forResource: "AssistantGateway.local", withExtension: "plist"),
            let data = try? Data(contentsOf: file),
            let config = try? PropertyListDecoder().decode(Configuration.self, from: data),
            config.cipherKey.count == 32,
            let base = try? config.open(config.sealedBase),
            let url = URL(string: base), url.scheme == "https", let host = url.host, !host.isEmpty,
            url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
            let token = try? config.open(Self.sealedToken), token.hasPrefix("llm_totp_")
        else { return nil }

        let payload = token.dropFirst("llm_totp_".count)
        guard payload.dropFirst(11).first == "_" else { return nil }
        var encoded = payload.dropFirst(12).replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        encoded += String(repeating: "=", count: (4 - encoded.count % 4) % 4)
        guard let bytes = Data(base64Encoded: encoded), bytes.count == 32 else { return nil }

        self.host = host
        endpoint = url.appending(path: "v1/chat/completions")
        identifier = String(payload.prefix(11))
        secret = SymmetricKey(data: bytes)
    }

    private func bearerToken() -> String {
        let minute = UInt64(Date.now.timeIntervalSince1970 / 60)
        let counter = withUnsafeBytes(of: minute.bigEndian) { Data($0) }
        let mac = HMAC<SHA256>.authenticationCode(for: counter, using: secret)
        let signature = Data(mac).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "llm_totp_\(identifier)_\(signature)"
    }

    func reply(to question: String, instructions: String, previous: (question: String, answer: String)?) async throws
        -> String
    {
        var messages = [Message(role: "system", content: instructions)]
        if let previous {
            messages.append(Message(role: "user", content: previous.question))
            messages.append(Message(role: "assistant", content: previous.answer))
        }
        messages.append(Message(role: "user", content: question))
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(bearerToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Request(messages: messages))
        try Task.checkCancellation()
        let (data, response) = try await Self.session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
            data.count <= 256 * 1024,
            let answer = try JSONDecoder().decode(Response.self, from: data).choices.first?.message,
            answer.role == "assistant", !answer.content.trimmed.isEmpty
        else { throw URLError(.badServerResponse) }
        return answer.content.trimmed
    }
}
