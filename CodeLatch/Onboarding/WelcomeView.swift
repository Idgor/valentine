import SwiftUI

enum IntroStep: Int, CaseIterable {
    case account
    case code
    case password

    var title: String {
        switch self {
        case .account: "Add an account\nin seconds"
        case .code: "Copy your code\nwith one tap"
        case .password: "Create a strong,\nunique password"
        }
    }

    var explanation: String {
        switch self {
        case .account: "Scan a QR code or enter a setup key\nfrom your account’s security settings"
        case .code: "Your sign-in codes refresh on time,\neven when you’re offline"
        case .password: "Choose the length and characters,\nthen copy your new password"
        }
    }
}

struct WelcomeView: View {
    let openLegal: (LegalPage) -> Void
    let finish: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = IntroStep.account
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 35
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17

    var body: some View {
        GeometryReader { proxy in
            let scale = min(1.22, max(0.8, min(proxy.size.width / 390, proxy.size.height / 752)))
            let compact = proxy.size.height < 490
            let overflow =
                typeSize.isAccessibilitySize || (compact && typeSize > .large)
                || proxy.size.height < 315 || (typeSize >= .xxLarge && proxy.size.width < 410)
            VStack(spacing: 0) {
                if !compact { header }
                if overflow {
                    ScrollView {
                        content(scale: scale, compact: compact, multiline: true)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                } else {
                    content(scale: scale, compact: compact, multiline: false)
                }
                actions(scale: scale)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.canvas.ignoresSafeArea())
        }
    }

    private var header: some View {
        HStack {
            IconAction(symbol: "chevron.left", label: "Previous page") { move(-1) }
                .opacity(step == .account ? 0 : 1)
                .disabled(step == .account)
            Spacer(minLength: 4)
            BrandLockup()
            Spacer(minLength: 4)
            Color.clear.frame(width: 44, height: 1)
        }
        .frame(maxWidth: 520, minHeight: 54)
        .padding(.horizontal, 18)
    }

    private func content(scale: CGFloat, compact: Bool, multiline: Bool) -> some View {
        VStack(spacing: 0) {
            IntroArtwork(step: step)
                .frame(height: multiline ? 225 : nil)
                .frame(maxHeight: .infinity)
                .padding(.top, compact ? 2 : 14 * scale)
                .padding(.bottom, max(16, 24 * scale))
                .layoutPriority(-1)
            HStack(spacing: 6) {
                ForEach(IntroStep.allCases, id: \.self) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Palette.accent : Palette.line)
                        .frame(width: 24, height: 4)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(step.rawValue + 1) of \(IntroStep.allCases.count)")
            .padding(.bottom, compact ? 6 : 20 * scale)
            ZStack {
                ForEach(IntroStep.allCases, id: \.self) { page in
                    VStack(spacing: compact ? 6 : 12 * scale) {
                        Text(page.title)
                            .font(.system(size: titleSize * scale, weight: .bold))
                            .tracking(-0.8)
                            .foregroundStyle(Palette.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(page.explanation)
                            .font(.system(size: bodySize * max(scale, 0.91)))
                            .foregroundStyle(Palette.muted)
                            .lineSpacing(3)
                    }
                    .opacity(page == step ? 1 : 0)
                    .accessibilityHidden(page != step)
                }
            }
            .multilineTextAlignment(.center)
            .lineLimit(multiline ? nil : 2)
            .minimumScaleFactor(multiline ? 1 : 0.74)
            .frame(maxWidth: 520)
            .padding(.horizontal, 16)
            .padding(.bottom, compact ? 9 : 28 * scale)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 35).onEnded { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) * 1.5 else { return }
                move(drag.translation.width < 0 ? 1 : -1)
            })
    }

    private func actions(scale: CGFloat) -> some View {
        VStack(spacing: 0) {
            Button {
                if step == .password {
                    Haptics.success()
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { finish() }
                } else {
                    move(1)
                }
            } label: {
                Text(step == .password ? "Get started" : "Continue")
                    .contentTransition(.opacity)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        Image(systemName: "arrow.right").font(.subheadline.bold())
                    }
            }
            .buttonStyle(BlueButtonStyle(height: max(46, 56 * scale)))
            HStack(spacing: 16) {
                Button("Terms of Use") { openLegal(.terms) }
                    .frame(minHeight: 44)
                Circle().fill(Palette.muted.opacity(0.5)).frame(width: 3, height: 3)
                Button("Privacy Policy") { openLegal(.privacy) }
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .font(.footnote.weight(.medium))
            .foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 24)
    }

    private func move(_ offset: Int) {
        guard let next = IntroStep(rawValue: step.rawValue + offset) else { return }
        Haptics.tap()
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { step = next }
    }
}

#Preview("SE", traits: .fixedLayout(width: 375, height: 667)) { WelcomeView(openLegal: { _ in }, finish: {}) }
#Preview("iPhone", traits: .fixedLayout(width: 440, height: 956)) { WelcomeView(openLegal: { _ in }, finish: {}) }
#Preview("Duo", traits: .fixedLayout(width: 760, height: 570)) { WelcomeView(openLegal: { _ in }, finish: {}) }
#Preview("iPad", traits: .fixedLayout(width: 834, height: 1194)) { WelcomeView(openLegal: { _ in }, finish: {}) }
#Preview("iPad landscape", traits: .fixedLayout(width: 1194, height: 834)) {
    WelcomeView(openLegal: { _ in }, finish: {})
}
