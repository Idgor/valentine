import SwiftUI
import WebKit

struct LoginScreen: View {
    @ObservedObject var session: InstagramSession
    @EnvironmentObject private var account: AccountStore
    @Environment(\.dismiss) private var dismiss
    @State private var started = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") {
                    session.cancel()
                    dismiss()
                }
                .font(.system(size: 16, weight: .semibold))
                Spacer()
                Text("Sign in")
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                Color.clear.frame(width: 60, height: 1)
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .frame(height: 48)
            ZStack {
                if started, let webView = session.webView {
                    LoginWebView(webView: webView)
                        .allowsHitTesting(session.phase == .form)
                        .accessibilityHidden(session.phase != .form)
                }
                if session.phase != .form {
                    Color.canvasBase.ignoresSafeArea()
                    statusView
                }
            }
        }
        .background(Color.canvasBase.ignoresSafeArea())
        .onAppear {
            guard !started else { return }
            session.startLogin { signedIn in
                dismiss()
                account.completeSignIn(signedIn)
            }
            started = true
        }
        .onDisappear { session.cancel() }
    }

    private var statusView: some View {
        VStack(spacing: 16) {
            switch session.phase {
            case .opening:
                ProgressView("Loading sign-in…")
            case .confirming:
                ProgressView()
                    .controlSize(.large)
                Text("Checking your account…")
                    .font(.headline)
                Text("Your lists stay on this iPhone.")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondaryText)
            case .failed:
                Text("Could not verify your account.")
                    .font(.headline)
                Button("Try again") { session.retryLogin() }
                    .font(.body.weight(.semibold))
            case .form:
                EmptyView()
            }
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .tint(.rose)
    }
}

private struct LoginWebView: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
