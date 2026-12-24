import SwiftUI

struct IntroArtwork: View {
    let step: IntroStep

    private var object: String {
        switch step {
        case .account: "ScanTile"
        case .code: "TimeDial"
        case .password: "PassKey"
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = min(1.54, proxy.size.width / 380, proxy.size.height / 292)
            ZStack(alignment: .top) {
                Linework()
                    .frame(width: 332, height: 238)
                    .clipShape(.rect(cornerRadius: 26))
                Image(object)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 156, height: 156)
                    .id(step)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    .shadow(color: .black.opacity(0.17), radius: 12, y: 8)
                    .padding(.top, 22)
                sample
                    .frame(width: 240, height: 74)
                    .id(step)
                    .transition(.opacity)
                    .padding(.horizontal, 18)
                    .panel(radius: 16)
                    .shadow(color: Palette.blue.opacity(0.08), radius: 14, y: 8)
                    .padding(.top, 192)
            }
            .frame(width: 332, height: 266)
            .scaleEffect(scale)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var sample: some View {
        HStack(spacing: 12) {
            switch step {
            case .account:
                ServiceMark(service: "Work")
                VStack(alignment: .leading, spacing: 3) {
                    Text("Work account").font(.system(size: 16, weight: .semibold))
                    Text("alex@example.com").font(.system(size: 13)).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.success)
            case .code:
                Text("164 029").font(.system(size: 32, weight: .semibold, design: .monospaced))
                Spacer(minLength: 0)
                CountdownRing(seconds: 23, period: 30)
            case .password:
                Text("W7!pRk2#vN8s").font(.system(size: 22, weight: .medium, design: .monospaced))
                Spacer(minLength: 0)
                Image(systemName: "doc.on.doc").foregroundStyle(Palette.accent)
            }
        }
        .font(.system(size: 21, weight: .medium))
        .foregroundStyle(Palette.ink)
    }
}
