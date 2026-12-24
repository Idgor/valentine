import CryptoKit
import Foundation
import Security

nonisolated final class AssistantRegistration: NSObject, URLSessionTaskDelegate {
    private let log = ServiceLog(category: "AssistantRegistration")

    private struct KeyList: Decodable {
        let keys: [String]

        init(from decoder: Decoder) throws {
            enum Field: CodingKey { case keys }
            let values = try decoder.container(keyedBy: Field.self)
            if let single = try? values.decode(String.self, forKey: .keys) {
                keys = [single]
            } else {
                keys = try values.decode([String].self, forKey: .keys)
            }
        }
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Bundle.main.bundleIdentifier ?? "CaseBeacon",
            kSecAttrAccount as String: "llmapps.text2text.totp",
        ]
    }

    func token(using session: URLSession) async throws -> String {
        try Task.checkCancellation()
        guard AssistantPermission.canSend else { throw CancellationError() }
        if let key = cachedKey(), let token = try? sign(key, at: Date()) {
            return token
        }
        log.event("Loading access configuration")
        let url = try AssistantEndpoint.access.open()
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        let (stream, response) = try await session.bytes(for: request, delegate: self)
        defer { stream.task.cancel() }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
            response.expectedContentLength <= 65_536
        else { throw AssistantFailure.configuration }
        var data = Data()
        for try await byte in stream {
            guard data.count < 65_536 else { throw AssistantFailure.configuration }
            data.append(byte)
        }
        try Task.checkCancellation()
        guard AssistantPermission.canSend else { throw CancellationError() }
        guard let list = try? JSONDecoder().decode(KeyList.self, from: data) else {
            throw AssistantFailure.configuration
        }
        for key in list.keys {
            if let token = try? sign(key, at: Date()) {
                save(key)
                log.event("Access configuration loaded")
                return token
            }
        }
        throw AssistantFailure.configuration
    }

    private func sign(_ key: String, at date: Date) throws -> String {
        let bytes = Array(key.utf8)
        guard key.hasPrefix("llm_totp_"), bytes.count > 21, bytes[20] == 95,
            bytes.allSatisfy({ $0 < 128 }), date.timeIntervalSince1970 >= 0
        else { throw AssistantFailure.configuration }
        var secret = String(decoding: bytes.dropFirst(21), as: UTF8.self)
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        secret += String(repeating: "=", count: (4 - secret.utf8.count % 4) % 4)
        guard let decoded = Data(base64Encoded: secret), !decoded.isEmpty else {
            throw AssistantFailure.configuration
        }
        var minute = UInt64(date.timeIntervalSince1970 / 60).bigEndian
        let counter = withUnsafeBytes(of: &minute) { Data($0) }
        let signature = HMAC<SHA256>.authenticationCode(for: counter, using: SymmetricKey(data: decoded))
        let code = Data(signature).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return String(key.prefix(20)) + "_" + code
    }

    func invalidate() {
        let result = SecItemDelete(query as CFDictionary)
        if result != errSecSuccess && result != errSecItemNotFound {
            log.failure("Could not remove expired access configuration")
        }
    }

    private func cachedKey() -> String? {
        var search = query
        search[kSecReturnAttributes as String] = true
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &item) == errSecSuccess,
            let attributes = item as? [String: Any],
            let updated = attributes[kSecAttrModificationDate as String] as? Date,
            let data = attributes[kSecValueData as String] as? Data
        else { return nil }
        guard (0..<86_400).contains(Date().timeIntervalSince(updated)) else {
            invalidate()
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func save(_ key: String) {
        let changes: [String: Any] = [
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let item = query.merging(changes) { _, new in new }
        var result = SecItemAdd(item as CFDictionary, nil)
        if result == errSecDuplicateItem {
            result = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
        }
        if result != errSecSuccess { log.failure("Could not cache access configuration") }
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        guard let url = request.url, url.scheme == "https", let host = url.host?.lowercased(),
            host.hasSuffix(".dropboxusercontent.com") || host.hasSuffix(".dropbox.com"),
            url.user == nil, url.password == nil, (url.port ?? 443) == 443
        else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }
}
