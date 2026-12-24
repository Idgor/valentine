import SwiftUI
import UniformTypeIdentifiers

enum AppInfo {
    static let email = "hello@monopolapps.com"
    static let mail = URL(string: "mailto:\(email)")!
    static let store = URL(string: "https://apps.apple.com/app/id6851075260")!
    static let review = store.appending(queryItems: [URLQueryItem(name: "action", value: "write-review")])
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
}

@MainActor
enum Haptics {
    static func tap() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

@MainActor
enum Clipboard {
    static func copy(_ value: String, expires: Date) {
        UIPasteboard.general.setItems(
            [[UTType.utf8PlainText.identifier: value]],
            options: [.localOnly: true, .expirationDate: expires]
        )
        Haptics.success()
    }
}

struct PrivacyShield: ViewModifier {
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content.overlay {
            if phase != .active {
                ZStack {
                    Palette.canvas.ignoresSafeArea()
                    Image("LaunchIcon").resizable().frame(width: 76, height: 76)
                }
            }
        }
    }
}
