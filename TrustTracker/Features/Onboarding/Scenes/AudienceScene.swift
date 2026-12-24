import SwiftUI

struct AudienceScene: View {
    let page: WelcomePage
    private let sample = AudienceSnapshot(period: .week)
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false

    var body: some View {
        GeometryReader { geometry in
            let scale = min(1.62, geometry.size.width / 366, geometry.size.height / 416)
            ZStack {
                Circle().fill(Color.rose.opacity(0.055)).frame(width: 316)
                Circle().stroke(Color.rose.opacity(0.13), lineWidth: 1.3).frame(width: 352)
                illustration
                    .scaleEffect(appeared || reduced ? 1 : 0.92)
                    .offset(y: appeared || reduced ? 0 : 14)
            }
            .frame(width: 366, height: 416)
            .scaleEffect(scale)
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(reduced ? nil : .easeOut(duration: 0.38)) { appeared = true }
        }
    }

    @ViewBuilder private var illustration: some View {
        switch page {
        case .profile:
            profile
        case .oneWay:
            ConnectionCards(snapshot: sample)
        case .studio:
            studio
        case .privacy:
            privacy
        }
    }

    private var profile: some View {
        ZStack {
            Circle().stroke(Color.rose.opacity(0.22), style: StrokeStyle(lineWidth: 2, dash: [4, 7]))
                .frame(width: 230)
            WelcomeAvatar(name: "Avatar1", size: 61).offset(x: -124, y: 12)
            WelcomeAvatar(name: "Avatar2", size: 70).offset(x: 114, y: -115)
            WelcomeAvatar(name: sample.avatar, size: 154)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.rose, in: Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 4))
                }
                .offset(y: -46)
            Image(systemName: "sparkle").font(.system(size: 32)).foregroundStyle(Color.rose)
                .offset(x: -108, y: -130)
            Image(systemName: "sparkle").font(.system(size: 22)).foregroundStyle(Color.rose)
                .offset(x: 119, y: 23)
            VStack(spacing: 8) {
                Text(sample.username).font(.system(size: 24, weight: .bold))
                Text("Demo profile").font(.system(size: 15, weight: .medium)).foregroundStyle(Color.secondaryText)
                Divider().padding(.vertical, 5)
                HStack(spacing: 7) {
                    Image(systemName: "person.2.fill").foregroundStyle(Color.rose)
                    Text("\(sample.count(for: .mutual)) mutual followers")
                }
                .font(.system(size: 16, weight: .semibold))
            }
            .frame(width: 222)
            .welcomeCard()
            .offset(y: 123)
        }
    }

    private var studio: some View {
        ZStack {
            toolCard("BG Remover", symbol: "person.crop.rectangle") {
                PhotoDemo(scene: .cutout, compact: true)
            }
            .rotationEffect(.degrees(5))
            .offset(x: 72, y: -92)
            toolCard("Eraser", symbol: "eraser") {
                GuidePlayback(guide: .eraseSelection, inline: true, compact: true)
            }
            .rotationEffect(.degrees(-4))
            .offset(x: -72, y: 58)
            HStack(spacing: 7) {
                Image(systemName: "sparkles")
                Text("Upscale 2× / 4×")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Color.rose, in: Capsule())
            .shadow(color: .rose.opacity(0.3), radius: 10, y: 5)
            .offset(x: 104, y: 150)
        }
    }

    private func toolCard(_ title: String, symbol: String, content: () -> some View) -> some View {
        VStack(spacing: 10) {
            content()
                .frame(width: 140, height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            HStack(spacing: 7) {
                Image(systemName: symbol).foregroundStyle(Color.rose)
                Text(title)
            }
            .font(.system(size: 17, weight: .semibold))
        }
        .padding(10)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: .ink.opacity(0.12), radius: 15, y: 9)
    }

    private var privacy: some View {
        ZStack {
            Circle().fill(Color.rose.opacity(0.12)).frame(width: 150)
            Circle().stroke(Color.rose.opacity(0.25), lineWidth: 2).frame(width: 186)
            Image(systemName: "lock.fill")
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 124, height: 124)
                .background(Color.rose, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 6))
                .shadow(color: .rose.opacity(0.3), radius: 18, y: 10)
                .offset(y: -116)
            VStack(alignment: .leading, spacing: 16) {
                row("key", "Sign-in session", "saved in the iPhone Keychain")
                row("iphone", "Follower lists", "stored on this device")
                row("hand.raised", "Your account", "read only by you")
            }
            .padding(20)
            .frame(width: 290)
            .welcomeCard()
            .offset(y: 66)
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.rose)
                .frame(width: 38, height: 38)
                .background(Color.control, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .semibold))
                Text(detail).font(.system(size: 13)).foregroundStyle(Color.secondaryText)
            }
            Spacer(minLength: 0)
        }
    }
}

struct WelcomeAvatar: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Image(name).resizable().scaledToFill().frame(width: size, height: size)
            .clipShape(Circle())
            .padding(4).background(.white, in: Circle())
            .overlay(Circle().strokeBorder(Color.rose, lineWidth: 2.5))
            .shadow(color: .ink.opacity(0.11), radius: 10, y: 6)
    }
}

extension View {
    func welcomeCard() -> some View {
        self.padding(20)
            .background(.white, in: RoundedRectangle(cornerRadius: 26))
            .shadow(color: .ink.opacity(0.09), radius: 17, y: 10)
    }
}
