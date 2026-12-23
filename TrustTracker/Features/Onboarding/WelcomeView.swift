import SwiftUI

struct WelcomeView: View {
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = WelcomePage.cutout
    @State private var legal: LegalPage?

    var body: some View {
        GeometryReader { geo in
            let layout = WelcomeLayout(size: geo.size, accessible: typeSize.isAccessibilitySize)
            VStack(spacing: 0) {
                if layout.scroll {
                    ScrollView {
                        pages(layout)
                    }
                } else {
                    pages(layout)
                }
                controls(layout)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
        }
        .foregroundStyle(Color.ink)
        .background(AppBackground())
        .sheet(item: $legal) { LegalSheet(page: $0) }
    }

    private func pages(_ layout: WelcomeLayout) -> some View {
        let s = layout.scale
        return VStack(spacing: 0) {
            ZStack {
                illustration(layout)
                    .id(page)
                    .transition(reduced ? .opacity : .cutReveal)
            }
            .frame(maxWidth: .infinity)
            .frame(height: layout.scroll && typeSize.isAccessibilitySize ? nil : layout.hero)
            .padding(.bottom, layout.gap)
            VStack(spacing: 0) {
                HStack(spacing: 7) {
                    ForEach(WelcomePage.allCases, id: \.self) { value in
                        Capsule()
                            .fill(value == page ? Color.rose : Color.rose.opacity(0.18))
                            .frame(width: value == page && !reduced ? 21 : 7, height: 7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(page.rawValue + 1) of \(WelcomePage.allCases.count)")
                .frame(height: 10 * s)
                .padding(.bottom, 14 * s)
                Text(page.title)
                    .font(layout.scroll ? .largeTitle.bold() : .system(size: 31 * s, weight: .bold))
                    .tracking(-0.7)
                    .multilineTextAlignment(.center)
                    .lineLimit(layout.scroll ? nil : 2)
                    .minimumScaleFactor(layout.scroll ? 1 : 0.8)
                    .frame(maxWidth: .infinity)
                    .frame(height: layout.scroll ? nil : 78 * s)
                    .contentTransition(.opacity)
                    .padding(.bottom, 9 * s)
                subtitle(layout)
                    .frame(height: layout.scroll ? nil : 50 * s)
                    .padding(.bottom, 18 * s)
            }
            .frame(maxWidth: 520)
            .padding(.horizontal, 21)
        }
    }

    @ViewBuilder private func illustration(_ layout: WelcomeLayout) -> some View {
        if let scene = page.scene {
            PhoneScene(scene: scene).frame(height: layout.hero)
        } else {
            ReviewStack(scale: layout.scale, accessible: layout.scroll)
                .frame(maxWidth: 520)
                .padding(.horizontal, 18)
        }
    }

    private func subtitle(_ layout: WelcomeLayout) -> some View {
        VStack(spacing: 2 * layout.scale) {
            Text(page.lines.0).contentTransition(.opacity)
            Text(page.lines.1).contentTransition(.opacity)
        }
        .font(layout.scroll ? .body : .system(size: 17 * layout.scale))
        .multilineTextAlignment(.center)
        .lineLimit(layout.scroll ? nil : 1)
        .minimumScaleFactor(layout.scroll ? 1 : 0.8)
        .foregroundStyle(Color.secondaryText)
    }

    private func controls(_ layout: WelcomeLayout) -> some View {
        let s = layout.scale
        return VStack(spacing: 0) {
            MainAction(title: "Continue", height: 56 * s, action: advance)
                .padding(.top, 12 * s)
            HStack(spacing: 28) {
                Button("Terms of Use") { legal = .terms }
                Button("Privacy Policy") { legal = .privacy }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.secondaryText)
            .font(.system(size: max(12, 13 * s), weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.88)
            .frame(height: layout.footer)
        }
        .frame(maxWidth: 520)
        .padding(.horizontal, 21)
    }

    private func advance() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard let next = WelcomePage(rawValue: page.rawValue + 1) else {
            finish()
            return
        }
        withAnimation(.easeInOut(duration: reduced ? 0.12 : 0.36)) { page = next }
    }
}
