import SwiftUI

struct WelcomeArtwork: View {
    let step: WelcomeStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var float = false

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / 354, proxy.size.height / 392, 1.65)
            ZStack {
                switch step {
                case .night: night
                case .thermal: thermal
                case .adjust: adjustment
                case .access: access
                }
            }
            .frame(width: 354, height: 392)
            .scaleEffect(scale)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.32).delay(0.07)) { appeared = true }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { float = true }
        }
    }

    private var night: some View {
        ZStack {
            printCard("Explorer", size: CGSize(width: 222, height: 292))
                .rotationEffect(.degrees(-11)).offset(x: -37, y: -12)
            printCard("Owl", size: CGSize(width: 242, height: 296))
                .overlay { Color.clear.padding(18).focusFrame().padding(16) }
                .rotationEffect(.degrees(6)).offset(x: 33, y: 5)
            tag("Night Vision", icon: "moon.stars.fill", color: Effect.night.color)
                .offset(x: -75, y: 129)
        }
    }

    private var thermal: some View {
        ZStack {
            printCard("ExplorerHeat", size: CGSize(width: 216, height: 279))
                .rotationEffect(.degrees(10)).offset(x: 39, y: -32)
            printCard("Thermal", size: CGSize(width: 289, height: 222), alignment: .trailing)
                .overlay(alignment: .bottomLeading) {
                    Label("00:12", systemImage: "play.fill")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .padding(9).background(.black.opacity(0.64), in: Capsule()).padding(12)
                }
                .rotationEffect(.degrees(-7)).offset(x: -10, y: 52)
            tag("Thermal", icon: "flame.fill", color: .orange).offset(x: -93, y: -91)
        }
    }

    private var adjustment: some View {
        VStack(spacing: -25) {
            ZStack {
                CoverArt(name: "Explorer")
                CoverArt(name: "ExplorerNight").mask(alignment: .trailing) {
                    Rectangle().frame(width: 139)
                }
                Rectangle().fill(.white).frame(width: 2)
                Image(systemName: "arrow.left.and.right")
                    .font(.system(size: 14, weight: .bold)).foregroundStyle(.black)
                    .frame(width: 36, height: 36).background(.white, in: Circle())
            }
            .frame(width: 278, height: 318)
            .clipShape(RoundedRectangle(cornerRadius: 25))
            .overlay(RoundedRectangle(cornerRadius: 25).strokeBorder(.white.opacity(0.22)))
            HStack(spacing: 14) {
                Image(systemName: "slider.horizontal.3")
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.2)).frame(width: 146, height: 5)
                    Capsule().fill(LinearGradient.thermalSpectrum).frame(width: 106, height: 5)
                    Circle().fill(.white).frame(width: 18).offset(x: 97)
                }
                Text("72%").foregroundStyle(Color.heatAccent)
            }
            .font(.headline).padding(19)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .modifier(FloatingBadge(started: appeared, float: float))
        }
    }

    private var access: some View {
        ZStack {
            printCard("XRay", size: CGSize(width: 202, height: 239))
                .rotationEffect(.degrees(-12)).offset(x: -48, y: -44)
            printCard("Explorer", size: CGSize(width: 213, height: 265))
                .rotationEffect(.degrees(9)).offset(x: 40, y: -5)
            tag("Camera", icon: "camera.fill", color: .heatAccent).offset(x: -79, y: 65)
            tag("Photos", icon: "photo.on.rectangle", color: .cyan).offset(x: 75, y: 121)
            tag("Mic", icon: "mic.fill", color: .orange).offset(x: 114, y: -106)
        }
    }

    private func printCard(_ name: String, size: CGSize, alignment: Alignment = .center) -> some View {
        CoverArt(name: name, alignment: alignment)
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.28)))
            .shadow(color: .black.opacity(0.56), radius: 14, y: 10)
    }

    private func tag(_ title: String, icon: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(color)
            Text(title).foregroundStyle(.white)
        }
        .font(.system(size: 17, weight: .semibold))
        .padding(.horizontal, 18).padding(.vertical, 14)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.23)))
        .modifier(FloatingBadge(started: appeared, float: float))
    }
}

private struct FloatingBadge: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let started: Bool
    let float: Bool

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || started ? 1 : 0)
            .scaleEffect(reduceMotion || started ? 1 : 0.86)
            .offset(y: reduceMotion ? 0 : float ? -3 : 3)
    }
}
