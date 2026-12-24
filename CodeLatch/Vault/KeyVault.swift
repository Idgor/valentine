import Foundation
import Security

enum VaultError: LocalizedError {
    case missing
    case locked
    case unavailable

    var errorDescription: String? {
        switch self {
        case .missing:
            "The setup key is missing on this device. Use a recovery code to sign in and set up this account again."
        case .locked:
            "Unlock your device and try again."
        case .unavailable:
            "Keychain is unavailable. Try again before making any changes to this account."
        }
    }
}

actor KeyVault {
    static let shared = KeyVault()

    private func item(_ id: UUID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.monopolapps.CodeLatch.totp",
            kSecAttrAccount as String: id.uuidString,
            kSecAttrSynchronizable as String: false,
        ]
    }

    func insert(_ secret: Data, for id: UUID) throws {
        var attributes = item(id)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        attributes[kSecValueData as String] = secret
        try check(SecItemAdd(attributes as CFDictionary, nil))
    }

    func remove(_ id: UUID) throws {
        let status = SecItemDelete(item(id) as CFDictionary)
        if status != errSecItemNotFound {
            try check(status)
        }
    }

    func code(for id: UUID, settings: CodeSettings, counter: UInt64) throws -> String {
        let data = try secret(for: id)
        return settings.code(secret: data, counter: counter)
    }

    private func secret(for id: UUID) throws -> Data {
        var query = item(id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var value: CFTypeRef?
        try check(SecItemCopyMatching(query as CFDictionary, &value))
        guard let data = value as? Data, !data.isEmpty else { throw VaultError.missing }
        return data
    }

    private func check(_ status: OSStatus) throws {
        switch status {
        case errSecSuccess: return
        case errSecItemNotFound: throw VaultError.missing
        case errSecInteractionNotAllowed: throw VaultError.locked
        default: throw VaultError.unavailable
        }
    }
}
