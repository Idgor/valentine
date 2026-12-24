import Foundation

enum SetupError: LocalizedError {
    case invalidKey
    case unreadableImage
    case invalidQR
    case unsupportedType
    case invalidSettings
    case missingLabels
    case conflictingIssuer

    var errorDescription: String? {
        switch self {
        case .invalidKey:
            "Use the Base32 setup key from your service. It should contain letters A–Z and digits 2–7, not a sign-in code."
        case .unreadableImage:
            "Unable to load or read the image. Try again or choose another photo."
        case .invalidQR:
            "No authenticator QR code found. Open two-step verification in your account settings and choose an authenticator app."
        case .unsupportedType:
            "Only time-based (TOTP) codes are supported. Use a single account setup QR code, not a transfer code or a counter-based key."
        case .invalidSettings:
            "Use SHA1, SHA256 or SHA512 with 6 or 8 digits and a period from 1 to 3,600 seconds."
        case .missingLabels:
            "Enter a service and an account name so you can tell your codes apart."
        case .conflictingIssuer:
            "This QR code lists two different services. Verify the account and request a new code."
        }
    }
}

struct AuthenticatorSetup {
    var service = ""
    var name = ""
    var setupKey = ""
    var settings = CodeSettings()

    var isComplete: Bool {
        !service.trimmed.isEmpty && !name.trimmed.isEmpty && !setupKey.trimmed.isEmpty
    }

    static func scan(_ text: String) throws -> AuthenticatorSetup {
        guard text.utf8.count < 8192, let uri = URLComponents(string: text.trimmed) else {
            throw SetupError.invalidQR
        }
        if uri.scheme?.lowercased() == "otpauth-migration" { throw SetupError.unsupportedType }
        guard uri.scheme?.lowercased() == "otpauth", uri.user == nil, uri.password == nil,
            uri.port == nil, uri.fragment == nil
        else { throw SetupError.invalidQR }
        guard uri.host?.lowercased() == "totp" else { throw SetupError.unsupportedType }

        var fields: [String: String] = [:]
        for item in uri.queryItems ?? [] {
            let key = item.name.lowercased()
            guard fields[key] == nil else { throw SetupError.invalidQR }
            fields[key] = item.value ?? ""
        }
        guard let secret = fields["secret"] else { throw SetupError.invalidKey }
        _ = try SetupKey.decode(secret)
        let hashName = (fields["algorithm"] ?? "SHA1").uppercased().replacingOccurrences(of: "-", with: "")
        guard let algorithm = HashAlgorithm(rawValue: hashName),
            let digits = Int(fields["digits"] ?? "6"), [6, 8].contains(digits),
            let period = Int(fields["period"] ?? "30"), (1...3600).contains(period)
        else { throw SetupError.invalidSettings }

        let label = uri.path.dropFirst().split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let prefix = label.count > 1 ? String(label[0]).trimmed : ""
        let issuer = fields["issuer"]?.trimmed ?? ""
        guard prefix.isEmpty || issuer.isEmpty || prefix.caseInsensitiveCompare(issuer) == .orderedSame else {
            throw SetupError.conflictingIssuer
        }
        return AuthenticatorSetup(
            service: issuer.isEmpty ? prefix : issuer,
            name: String(label.last ?? "").trimmed,
            setupKey: secret,
            settings: CodeSettings(algorithm: algorithm, digits: digits, period: period)
        )
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
