import SwiftUI

struct PhoneScene: View {
    let scene: DemoScene
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var appeared = false

    var body: some View {
        GeometryReader { geo in
            let scale = min(1.42, geo.size.height / 516, geo.size.width / 362)
            ZStack {
                RadialGradient(
                    colors: [.rose.opacity(0.15), .clear], center: .center,
                    startRadius: 10, endRadius: 225
                )
                .frame(width: 490, height: 518)
                phone
                    .shadow(color: .ink.opacity(0.18), radius: 20, y: 12)
                    .scaleEffect(appeared || reduced ? 1 : 0.93)
                if scene == .background {
                    backgrounds
                        .offset(x: 0, y: 128)
                        .rotationEffect(.degrees(-5))
                } else {
                    Image(systemName: scene == .eraser ? "eraser.fill" : "scissors")
                        .font(.system(size: 28, weight: .semibold))
                        .frame(width: 62, height: 62)
                        .foregroundStyle(Color.rose)
                        .background(LinearGradient.blush, in: RoundedRectangle(cornerRadius: 19))
                        .overlay(RoundedRectangle(cornerRadius: 19).stroke(.white.opacity(0.36)))
                        .rotationEffect(.degrees(-12))
                        .shadow(color: .rose.opacity(0.18), radius: 14, y: 6)
                        .offset(x: -127, y: appeared || reduced ? 52 : 64)
                    symbolStamp.offset(x: 126, y: -131)
                }
            }
            .frame(width: 362, height: 516)
            .scaleEffect(scale)
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                withAnimation(reduced ? nil : .easeOut(duration: 0.39)) { appeared = true }
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var symbolStamp: some View {
        Image(systemName: "sparkles")
            .font(.system(size: 33, weight: .medium))
            .foregroundStyle(Color.rose)
            .shadow(color: .rose.opacity(0.25), radius: 9)
    }

    private var phone: some View {
        VStack(spacing: 0) {
            HStack {
                Text("9:41").bold()
                Spacer()
                HStack(spacing: 3) {
                    Image(systemName: "cellularbars")
                    Image(systemName: "wifi")
                    Image(systemName: "battery.100percent")
                }
            }
            .font(.system(size: 10))
            .padding(.horizontal, 23)
            .frame(height: 31)
            .overlay { Capsule().fill(.black).frame(width: 72, height: 19) }
            HStack(spacing: 12) {
                Image(systemName: "chevron.left")
                Spacer(minLength: 0)
                Image(systemName: "arrow.uturn.backward")
                Image(systemName: "arrow.uturn.forward").opacity(0.5)
                Spacer(minLength: 0)
                Text("Save").font(.system(size: 12, weight: .bold))
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .foregroundStyle(.white)
                    .background(LinearGradient.action, in: Capsule())
            }
            .font(.system(size: 15, weight: .medium))
            .padding(.horizontal, 14)
            .frame(height: 43)
            PhotoDemo(scene: scene, compact: true)
                .frame(height: 267)
            VStack(spacing: 11) {
                if scene == .eraser {
                    HStack {
                        Image(systemName: "paintbrush.pointed.fill")
                        Capsule().fill(Color.control).frame(height: 5)
                            .overlay(alignment: .leading) {
                                Capsule().fill(Color.rose).frame(width: 72).overlay(alignment: .trailing) {
                                    Circle().fill(.white).frame(width: 15, height: 15)
                                }
                            }
                        Text("35")
                    }
                    .padding(.horizontal, 17)
                    Text("Erase").font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(.white)
                        .background(LinearGradient.action, in: Capsule()).padding(.horizontal, 17)
                } else {
                    Label("Compare", systemImage: "rectangle.split.2x1")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.control, in: Capsule())
                    HStack(spacing: 7) {
                        Checkerboard(tile: 4).frame(width: 22, height: 22).clipShape(Circle())
                        ForEach([0xFFFFFF, 0x14151F, 0xA9ABB6, 0xFE4E5C, 0x227CEF, 0x16D698], id: \.self) { rgb in
                            Circle().fill(Color(rgb: rgb)).frame(width: 22)
                        }
                        Image(systemName: "plus.circle.fill").font(.system(size: 21))
                    }
                    .frame(height: 24)
                    HStack(spacing: 15) {
                        miniTool("photo", "Background", true)
                        miniTool("paintbrush", "Refine")
                        miniTool("sparkles", "Upscale")
                        miniTool("square.and.arrow.up", "Share")
                    }
                }
            }
            .frame(maxHeight: .infinity)
            Capsule().fill(Color.ink).frame(width: 86, height: 3).padding(.bottom, 7)
        }
        .frame(width: 238, height: 488)
        .foregroundStyle(Color.ink)
        .background(Color.panel)
        .clipShape(RoundedRectangle(cornerRadius: 33, style: .continuous))
        .padding(6)
        .background(.black, in: RoundedRectangle(cornerRadius: 39, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 39, style: .continuous).stroke(
                LinearGradient(
                    colors: [.white.opacity(0.88), Color.secondaryText.opacity(0.56), .white.opacity(0.85)],
                    startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.6))
    }

    private func miniTool(_ symbol: String, _ title: String, _ active: Bool = false) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 15, weight: .medium))
            Text(title).font(.system(size: 9, weight: .medium))
        }
        .foregroundStyle(active ? Color.rose : .secondaryText)
    }

    private var backgrounds: some View {
        HStack(spacing: 7) {
            ForEach([0, 13, 16, 19, 24], id: \.self) { index in
                Image("Swatch\(index)").resizable().frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9).stroke(
                            index == 16 ? Color.rose : .clear, lineWidth: 3))
            }
        }
        .padding(10)
        .background(Color.control, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.14)))
        .shadow(color: .ink.opacity(0.18), radius: 14, y: 6)
    }
}
