import SwiftUI

struct SideMenu: View {
    @Binding var darkMode: Bool
    let close: () -> Void
    let show: (AppRoute) -> Void

    @Environment(\.openURL) private var openURL
    @State private var mailFailure: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BrandLockup()
                Spacer()
                IconAction(symbol: "xmark", label: "Close menu", action: close)
            }
            .padding(.vertical, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    OptionStrip(
                        options: [false, true], selection: $darkMode,
                        symbol: { $0 ? "moon.fill" : "sun.max.fill" }
                    ) { $0 ? "Dark" : "Light" }
                    section {
                        action("Password generator", symbol: "key") { show(.generator) }
                        separator
                        action("AI assistant", symbol: "sparkles") { show(.assistant) }
                    }
                    section {
                        action("Support", symbol: "envelope", external: true) {
                            openURL(AppInfo.mail) { opened in
                                if !opened {
                                    mailFailure =
                                        "Email us at \(AppInfo.email). You can copy the address from Contact us."
                                }
                            }
                        }
                        separator
                        Link(destination: AppInfo.review) {
                            row("Rate app", symbol: "star", external: true)
                        }
                        separator
                        ShareLink(item: AppInfo.store) {
                            row("Share app", symbol: "square.and.arrow.up", external: true)
                        }
                        separator
                        action("Contact us", symbol: "person.crop.circle") { show(.contact) }
                    }
                    section {
                        action("Privacy Policy", symbol: "hand.raised") { show(.legal(.privacy)) }
                        separator
                        action("Terms of Use", symbol: "doc.text") { show(.legal(.terms)) }
                        separator
                        HStack {
                            Text("Version")
                            Spacer()
                            Text("\(AppInfo.version) (\(AppInfo.build))").monospacedDigit()
                        }
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)
                        .padding(.horizontal, 15)
                        .frame(minHeight: 46)
                    }
                }
                .buttonStyle(.plain)
                .padding(.vertical, 14)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 18)
        .overlay(alignment: .trailing) {
            Capsule().fill(Palette.muted.opacity(0.32)).frame(width: 4, height: 42).padding(.trailing, 6)
                .accessibilityHidden(true)
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .notice($mailFailure, title: "Unable to open Mail")
    }

    private var separator: some View {
        Rectangle().fill(Palette.line).frame(height: 1).padding(.leading, 50)
    }

    private func section(@ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0, content: content).panel(radius: 15)
    }

    private func action(_ name: String, symbol: String, external: Bool = false, handler: @escaping () -> Void)
        -> some View
    {
        Button(action: handler) { row(name, symbol: symbol, external: external) }
    }

    private func row(_ name: String, symbol: String, external: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Palette.accent)
                .frame(width: 23)
            Text(name)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: external ? "arrow.up.right" : "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 51, alignment: .leading)
        .contentShape(Rectangle())
    }
}
