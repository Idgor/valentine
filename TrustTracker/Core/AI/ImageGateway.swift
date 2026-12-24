import CryptoKit
import Foundation

enum ImageGateway {
    private struct Configuration: Decodable {
        let cipherKey: [UInt8]
        let sealedBase: [UInt8]
        let sealedToken: [UInt8]
    }

    private static let configuration: Configuration? = {
        guard let url = Bundle.main.url(forResource: "ImageGateway.local", withExtension: "plist"),
            let data = try? Data(contentsOf: url)
        else { return nil }
        return try? PropertyListDecoder().decode(Configuration.self, from: data)
    }()

    static let baseURL = configuration.flatMap {
        URL(string: ObfuscatedSecret.string($0.sealedBase, key: $0.cipherKey, shift: 3))
    }
    static let host: String = baseURL?.host ?? ""
    private static let tokenKey =
        configuration.map {
            ObfuscatedSecret.string($0.sealedToken, key: $0.cipherKey, shift: 3)
        } ?? ""

    static var isConfigured: Bool {
        baseURL?.scheme == "https" && !host.isEmpty && tokenKey.hasPrefix("llm_totp_")
    }

    static func bearerToken(at date: Date = Date()) -> String {
        guard tokenKey.hasPrefix("llm_totp_") else { return "" }
        let remainder = tokenKey.dropFirst("llm_totp_".count)
        let prefix = remainder.prefix(11)
        guard remainder.dropFirst(11).first == "_",
            let secret = Data(base64url: Data(remainder.dropFirst(12).utf8))
        else { return "" }
        let minutes = UInt64(date.timeIntervalSince1970 / 60)
        let counter = withUnsafeBytes(of: minutes.bigEndian) { Data($0) }
        let code = HMAC<SHA256>.authenticationCode(for: counter, using: SymmetricKey(data: secret))
        return "llm_totp_\(prefix)_\(Data(code).base64url)"
    }
}

private extension Data {
    init?(base64url bytes: Data) {
        var text = String(decoding: bytes, as: UTF8.self)
        text = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        text += String(repeating: "=", count: (4 - text.count % 4) % 4)
        self.init(base64Encoded: text)
    }

    var base64url: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
