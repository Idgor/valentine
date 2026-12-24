import SwiftUI

struct ConnectView: View {
    @EnvironmentObject private var account: AccountStore
    @State private var legal: LegalPage?
    @State private var login = false

    var body: some View {
        ZStack {
            Color.canvasBase.ignoresSafeArea()
            content
        }
        .foregroundStyle(Color.ink)
        .fullScreenCover(isPresented: $login) {
            LoginScreen(session: account.session)
        }
        .sheet(item: $legal) {
            LegalSheet(page: $0)
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 4) {
                    AudienceScene(page: .privacy)
                        .frame(height: 310)
                    Text("Sign in securely")
                        .font(.system(size: 31, weight: .bold))
                        .tracking(-0.7)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 9)
                    Text("Load your own follower lists, or explore")
                    Text("the app with sample data first.")
                }
                .font(.system(size: 17))
                .foregroundStyle(Color.secondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)
                .padding(.horizontal, 21)
            }
            VStack(spacing: 14) {
                if account.status == .expired {
                    Text("Your session expired. Sign in again to refresh your lists.")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.rose)
                        .multilineTextAlignment(.center)
                }
                MainAction(title: "Sign in", icon: "lock.fill", action: { login = true })
                Button("Explore with sample data") {
                    account.useSample()
                }
                .buttonStyle(.plain)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.rose)
                Button("Privacy Policy") {
                    legal = .privacy
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.secondaryText)
                .frame(height: 44)
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 21)
        }
    }
}
