import Foundation
import Security

enum ReviewMilestone {
    // Unlike onboarding, the first-photo review request should not repeat after a reinstall.
    static func claimFirstPhoto() -> Bool {
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: Bundle.main.bundleIdentifier ?? "DuskScope",
            kSecAttrAccount: "first-photo-review",
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData: Data([1]),
        ]
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
