import SwiftUI

/// A single, dismissible subscription offer. The full catalog and balances live in Plus.
struct IntroPaywall: View {
    let minutes: Minutes
    let plan: StoreItem
    let height: CGFloat

    private var compact: Bool { height < 665 }
    private var price: String { minutes.price(plan) }
    private var period: String { plan.pass?.period ?? "week" }

    var body: some View {
        VStack(spacing: 0) {
            Text("Keep talking")
                .font(.custom("Georgia-Italic", size: compact ? 40 : 49, relativeTo: .largeTitle))
                .tracking(-1.9)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.top, compact ? 14 : 21)
                .modifier(IntroReveal(delay: 0.22))
            Spacer(minLength: compact ? 12 : 20)
            features
                .padding(.horizontal, 26)
            Spacer(minLength: compact ? 14 : 24)
            VStack(spacing: compact ? 6 : 10) {
                subscription
                StoreLinks(minutes: minutes, restoreID: "introRestore")
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 465)
            .padding(.bottom, compact ? 3 : 8)
        }
        .frame(maxWidth: .infinity)
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 15) {
            HStack(spacing: 15) {
                icon("video")
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.periodAllowance)
                        .font(.title3.bold())
                        .foregroundStyle(Color.rust)
                        .accessibilityIdentifier("introAllowance")
                    Text(minutes.policy.voice ? "For voice and video calls" : "For video calls")
                        .font(.subheadline)
                        .foregroundStyle(Color.mutedInk)
                }
            }
            .modifier(IntroReveal(delay: 0.26))
            if minutes.policy.chat {
                HStack(spacing: 15) {
                    icon("bubble.left.and.bubble.right")
                    Text(minutes.policy.unlimitedChat ? "Unlimited chat" : "Chat between calls")
                }
                .modifier(IntroReveal(delay: 0.31))
            }
            if minutes.policy.memory {
                HStack(spacing: 15) {
                    icon("bookmark")
                    Text("Memory you control")
                }
                .modifier(IntroReveal(delay: minutes.policy.chat ? 0.36 : 0.31))
            }
        }
        .font(.body.weight(.medium))
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(Color.rust)
            .frame(width: 38, height: 38)
            .background(Color.vermilion.opacity(0.09), in: Circle())
            .accessibilityHidden(true)
    }

    @ViewBuilder private var subscription: some View {
        if price == "—" {
            if minutes.loadingPrices {
                ProgressView("Loading prices…")
            } else {
                Text("Price unavailable").font(.subheadline)
            }
        } else {
            Text("\(price) per \(period)")
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("introPrice")
            VStack(spacing: 2) {
                Text("Renews automatically until canceled.")
                Text([minutes.policy.callLimits, minutes.policy.planNote].compactMap { $0 }.joined(separator: " "))
            }
            .multilineTextAlignment(.center)
            .font(.caption)
            .foregroundStyle(Color.mutedInk)
        }
    }

}

struct IntroSubscribeButton: View {
    let minutes: Minutes
    let plan: StoreItem
    @State private var confirmDemo = false

    var body: some View {
        Group {
            if minutes.price(plan) == "—" {
                ActionButton(title: "Reload prices", symbol: "arrow.clockwise") {
                    Task { await minutes.reloadPrices() }
                }
                .disabled(minutes.busy)
                .accessibilityIdentifier("introReload")
                .opacity(minutes.loadingPrices ? 0 : 1)
                .disabled(minutes.loadingPrices)
            } else {
                ActionButton(title: minutes.busy ? "Checking…" : "Subscribe") {
                    if minutes.isDemo { confirmDemo = true } else { buy() }
                }
                .disabled(!minutes.canBuy(plan))
                .opacity(minutes.canBuy(plan) ? 1 : 0.65)
                .accessibilityIdentifier("introBuy")
            }
        }
        .alert("Try Nuance AI Pro?", isPresented: $confirmDemo) {
            Button("Confirm demo") { buy() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(plan.allowance)\n\(minutes.price(plan)) per \(plan.pass?.period ?? "week"). No payment will be taken.")
        }
    }

    private func buy() {
        Task { await minutes.purchase(item: plan) }
    }
}

struct StoreLinks: View {
    let minutes: Minutes
    let restoreID: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 22) {
                restore
                legal
            }
            VStack(spacing: 0) {
                restore
                legal
            }
        }
        .font(.footnote.weight(.medium))
        .foregroundStyle(Color.ink)
    }

    private var restore: some View {
        Button {
            Task { await minutes.restore() }
        } label: {
            Text("Restore purchases").frame(minHeight: 44).contentShape(Rectangle())
        }
        .disabled(minutes.busy)
        .accessibilityIdentifier(restoreID)
    }

    private var legal: some View {
        HStack(spacing: 22) {
            Link(destination: minutes.policy.termsURL ?? AppConfig.termsURL) {
                Text("Terms").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityIdentifier("storeTerms")
            Link(destination: minutes.policy.privacyURL ?? AppConfig.privacyURL) {
                Text("Privacy").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityIdentifier("storePrivacy")
        }
        .tint(Color.ink)
    }
}

#if DEBUG
#Preview("Pro") {
    let minutes = Minutes(defaults: Introduction.previewDefaults)
    GeometryReader { geo in
        ScrollView {
            VStack(spacing: 0) {
                IntroHero(clip: .talk, size: geo.size, showingOffer: true)
                IntroPaywall(minutes: minutes, plan: StoreItem(.subscription(.weekly)), height: geo.size.height)
            }
            .frame(minHeight: geo.size.height)
        }
    }
    .foregroundStyle(Color.ink)
    .background(Color.paper)
}
#endif
