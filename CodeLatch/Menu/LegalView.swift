import SwiftUI

enum LegalPage: String, Hashable, Identifiable {
    case privacy = "Privacy Policy"
    case terms = "Terms of Use"

    var id: Self { self }

    var sections: [(String, String)] {
        switch self {
        case .privacy:
            [
                (
                    "Your accounts",
                    "CodeLatch stores the service, account name, creation date and code settings in a local SwiftData database. Secret setup keys are stored separately in Keychain and are accessible only while this device is unlocked. CodeLatch does not sync keys through iCloud. Your device’s normal backup settings can include account labels and preferences, but the keys cannot be migrated with them."
                ),
                (
                    "Camera and photos",
                    "If you grant camera access, CodeLatch reads the QR code in the camera view. If you use Photos, only the image you choose is loaded. Scanning happens on this device. CodeLatch does not save or upload these images."
                ),
                (
                    "Codes and passwords",
                    "Sign-in codes and generated passwords are calculated locally. The app does not save generated passwords. When you copy a code, its clipboard entry expires with that code. A copied password expires after one minute. Other apps may be able to read content you place on the clipboard before it expires."
                ),
                (
                    "Assistant",
                    "Online AI is optional. With your permission, CodeLatch sends each new question and up to one previous online exchange from the current chat session over HTTPS to api.monopolapps.com for processing by our AI provider. The server can see your IP address. Saved accounts, setup keys and codes are not attached. Do not type passwords, keys or codes in the chat. Use the cloud menu to switch to On device only. Offline help uses Apple’s on-device model where available or a local guide."
                ),
                (
                    "Chat history",
                    "Questions and replies are stored locally and may be included in device backups. To delete the conversation from this device, tap the trash icon in AI assistant and confirm Clear chat. Clearing local history does not delete data already processed by online services."
                ),
                (
                    "Sharing and support",
                    "CodeLatch has no advertising, analytics or tracking SDKs. Sharing sends the App Store link to the destination you choose. If you email support, the recipient receives your email address and anything you include. Never send us a setup key, verification code or password."
                ),
                (
                    "Removing data",
                    "Remove an account from its menu to delete its local record and Keychain entry. Keychain data may survive app removal, so remove accounts first. Keep your recovery codes before removing any account."
                ),
                ("Contact", "Questions about privacy or your data? Email \(AppInfo.email)."),
            ]
        case .terms:
            [
                (
                    "Using CodeLatch",
                    "CodeLatch generates time-based verification codes and passwords on your device. Only add accounts you own or are authorized to access. Your use of each service is also subject to that service’s terms."
                ),
                (
                    "Account recovery",
                    "Keep your device secure and keep recovery codes in a separate, safe place. Secrets are tied to this device. Deleting an account or losing the device may prevent you from signing in. CodeLatch cannot restore a lost setup key or turn off verification at another service."
                ),
                (
                    "Verification codes",
                    "Check that your device clock is accurate and that the account settings match the service. A service can reject expired codes or change its sign-in requirements. Confirm your first code before leaving the service’s setup screen."
                ),
                (
                    "Passwords and guidance",
                    "Store generated passwords securely before leaving the generator. Assistant answers may be inaccurate. Confirm important steps with the service’s official instructions. Never give anyone your passwords, setup keys or sign-in codes."
                ),
                (
                    "Availability",
                    "CodeLatch is provided as available. To the extent permitted by law, we do not guarantee uninterrupted service or access to third-party accounts. Nothing in these terms limits rights that cannot be excluded under applicable law."
                ),
                ("Contact", "Questions about these terms or CodeLatch? Email \(AppInfo.email)."),
            ]
        }
    }
}

struct LegalView: View {
    let page: LegalPage

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 10) {
                    Image("LaunchIcon").resizable().frame(width: 26, height: 26).accessibilityHidden(true)
                    Overline("CodeLatch")
                    Spacer()
                    Image(systemName: page == .privacy ? "hand.raised" : "doc.text")
                        .foregroundStyle(Palette.accent)
                }
                ForEach(page.sections, id: \.0) { heading, text in
                    VStack(alignment: .leading, spacing: 9) {
                        Rectangle().fill(Palette.line).frame(height: 1).padding(.bottom, 8)
                        Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
                        Text(text)
                            .lineSpacing(4)
                            .foregroundStyle(Palette.muted)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding(20)
            .panel()
            .frame(maxWidth: 640, alignment: .leading)
            .padding(18)
            .frame(maxWidth: .infinity)
        }
        .detailPage(page.rawValue)
    }
}
