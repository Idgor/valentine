import SwiftUI

struct AudienceSyncCard: View {
    let firstSync: Bool
    @EnvironmentObject private var account: AccountStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var verifying = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if firstSync {
                HStack(spacing: 12) {
                    if let avatar = account.pendingProfile?.avatarURL {
                        FeedAvatar(avatar: .remote(avatar))
                    } else {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .font(.system(size: 26, weight: .medium))
                            .foregroundStyle(Color.rose)
                            .frame(width: 50, height: 50)
                            .background(Color.control, in: Circle())
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(account.pendingProfile?.username ?? "Signed in")
                            .font(.title3.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(
                            account.pendingProfile == nil ? "Your session is saved on this iPhone." : "Signed in"
                        )
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryText)
                    }
                }
                Divider()
            }
            switch account.sync {
            case .idle:
                MainAction(title: "Load my lists") { account.refresh() }
            case .verification:
                message("Verification required", "Complete the verification to update your lists.")
                MainAction(title: "Continue") {
                    if account.session.webView == nil {
                        account.refresh()
                    } else {
                        verifying = true
                    }
                }
            case .failed(let title, let detail):
                message(title, detail)
                MainAction(title: "Try again", icon: "arrow.clockwise") { account.refresh() }
            case .preparing:
                progress("Checking your account…")
            case .profile:
                progress("Loading your profile…", step: 1)
            case .followers(let count):
                progress("Loading followers…", step: 2, count: count)
            case .following(let count):
                progress("Loading who you follow…", step: 3, count: count)
            case .saving:
                progress("Saving your lists…", step: 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 24))
        .fullScreenCover(isPresented: $verifying) {
            LoginScreen(session: account.session)
        }
    }

    private func message(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline)
            Text(detail).font(.subheadline).foregroundStyle(Color.secondaryText)
        }
    }

    private func progress(_ label: String, step: Int? = nil, count: Int? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(label).font(.headline)
                if let count, count > 0 {
                    Spacer(minLength: 0)
                    Text(count, format: .number).monospacedDigit().foregroundStyle(Color.rose)
                }
            }
            if let step {
                HStack(spacing: 5) {
                    ForEach(1...4, id: \.self) { index in
                        if index == step {
                            activeSegment
                        } else {
                            Capsule().fill(index < step ? Color.rose : Color.control)
                        }
                    }
                }
                .frame(height: 7)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(step) of 4")
            } else {
                activeSegment.frame(height: 7).accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder private var activeSegment: some View {
        let segment = Capsule().fill(Color.rose)
        if reduceMotion {
            segment.opacity(0.65)
        } else {
            segment.phaseAnimator([0.4, 0.9]) { bar, opacity in
                bar.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.85)
            }
        }
    }
}
