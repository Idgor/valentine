import Foundation

enum AIConsent {
    private static let key = "consentedAIHost"

    static var isGranted: Bool {
        UserDefaults.standard.string(forKey: key) == ImageGateway.host
    }

    static func grant() {
        UserDefaults.standard.set(ImageGateway.host, forKey: key)
    }
}
