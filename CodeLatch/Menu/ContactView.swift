import SwiftUI

struct ContactView: View {
    @Environment(\.openURL) private var openURL
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 18) {
                    Image("LaunchIcon")
                        .resizable().frame(width: 58, height: 58)
                        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    Text("Contact CodeLatch").font(.title2.bold())
                    Text("Have a question or feedback? Send a message to our team.")
                        .lineSpacing(3)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(22)
                .background { Linework() }
                .clipShape(.rect(cornerRadius: 20))
                VStack(alignment: .leading, spacing: 10) {
                    Overline("Email address")
                    HStack {
                        Text(AppInfo.email).font(.body.weight(.medium)).textSelection(.enabled)
                        Spacer(minLength: 0)
                        IconAction(symbol: "doc.on.doc", label: "Copy email address") {
                            UIPasteboard.general.string = AppInfo.email
                            Haptics.success()
                            message = "Email address copied."
                        }
                    }
                }
                .padding(16)
                .panel()
                Button {
                    openURL(AppInfo.mail) { opened in
                        if !opened { message = "Copy \(AppInfo.email) and use your preferred email app." }
                    }
                } label: {
                    Label("Write email", systemImage: "envelope")
                }
                .buttonStyle(BlueButtonStyle())
                PrivacyNote(text: "Never include QR codes, setup keys, passwords or sign-in codes in your message.")
            }
            .padding(20)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .detailPage("Contact us")
        .notice($message)
    }
}
