import SwiftUI

enum Palette {
    static let blue = Color(red: 0.08, green: 0.33, blue: 0.93)
    static let action = LinearGradient(
        colors: [Color(red: 0.10, green: 0.39, blue: 0.96), blue],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let corner: CGFloat = 8
    static let ink = adaptive(0x111D36, 0xF4F7FF)
    static let muted = adaptive(0x586883, 0xABBCD7)
    static let canvas = adaptive(0xF4F7FC, 0x171F2E)
    static let card = adaptive(0xFFFFFF, 0x232E42)
    static let tint = adaptive(0xE6EFFF, 0x28416A)
    static let line = adaptive(0xDCE4F1, 0x3B4A63)
    static let accent = adaptive(0x1557E8, 0x87B6FF)
    static let success = adaptive(0x00805D, 0x60DAB2)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(
                    red: CGFloat((hex >> 16) & 255) / 255,
                    green: CGFloat((hex >> 8) & 255) / 255,
                    blue: CGFloat(hex & 255) / 255,
                    alpha: 1
                )
            })
    }
}

struct BrandLockup: View {
    var size: CGFloat = 32

    var body: some View {
        HStack(spacing: 9) {
            Image("LaunchIcon")
                .resizable()
                .frame(width: size, height: size)
                .accessibilityHidden(true)
            Text("CodeLatch")
                .font(.system(.title3, weight: .bold))
                .tracking(-0.6)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .accessibilityAddTraits(.isHeader)
    }
}

struct Overline: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(.caption, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(Palette.muted)
            .accessibilityAddTraits(.isHeader)
    }
}

struct Linework: View {
    var body: some View {
        Canvas { context, size in
            let d = max(size.width, size.height)
            let center = CGPoint(x: size.width * 0.95, y: size.height * 0.02)
            for i in 0..<14 {
                let radius = d * (0.14 + CGFloat(i) * 0.048)
                let frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: frame), with: .color(.white.opacity(0.13)), lineWidth: 1)
            }
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.24, blue: 0.72), Palette.blue, Color(red: 0.1, green: 0.53, blue: 1),
                ],
                startPoint: .bottomLeading, endPoint: .topTrailing
            )
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct PrivacyNote: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill").accessibilityHidden(true)
            Text(text).lineSpacing(2)
        }
        .font(.footnote)
        .foregroundStyle(Palette.muted)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    func panel(radius: CGFloat = 18) -> some View {
        background(Palette.card, in: .rect(cornerRadius: radius))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(Palette.line, lineWidth: 1) }
            .shadow(color: Color(red: 0.07, green: 0.18, blue: 0.38).opacity(0.035), radius: 7, y: 3)
    }

    func detailPage(_ title: String, backDisabled: Bool = false) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(Palette.ink)
            .background(Palette.canvas.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.visible, for: .navigationBar)
            .toolbarBackground(Palette.canvas, for: .navigationBar)
            .navigationBarBackButtonHidden(backDisabled)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }

    func notice(_ text: Binding<String?>, title: String = "CodeLatch") -> some View {
        alert(
            title,
            isPresented: Binding(
                get: { text.wrappedValue != nil },
                set: { showing in
                    if !showing { text.wrappedValue = nil }
                })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(text.wrappedValue ?? "")
        }
    }
}
