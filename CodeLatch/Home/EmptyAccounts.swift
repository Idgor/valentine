import SwiftUI

struct EmptyAccounts: View {
    let add: (AddMethod) -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 14)
                    illustration
                        .frame(height: min(284, max(140, proxy.size.height * 0.35)))
                    Text("Add your first account")
                        .font(.system(.title, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(Palette.ink)
                        .padding(.top, 18)
                    Text("Choose how to connect your account to start generating sign-in codes.")
                        .foregroundStyle(Palette.muted)
                        .lineSpacing(3)
                        .frame(maxWidth: 326)
                        .padding(.top, 9)
                    VStack(spacing: 12) {
                        method(
                            .scan, title: "Scan QR code", caption: "Use your camera or a photo",
                            symbol: "qrcode.viewfinder")
                        method(.manual, title: "Enter setup key", caption: "Type or paste your key", symbol: "keyboard")
                    }
                    .padding(.top, 28)
                    Spacer(minLength: 24)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
                .frame(maxWidth: 490, minHeight: proxy.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var illustration: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / 310, proxy.size.height / 228)
            ZStack {
                Circle().fill(Palette.tint).frame(width: 210)
                ForEach([222, 248], id: \.self) { diameter in
                    Circle().strokeBorder(Palette.accent.opacity(0.1)).frame(width: CGFloat(diameter))
                }
                Image("VaultLock")
                    .resizable().scaledToFit()
                    .frame(width: 152, height: 150)
                    .shadow(color: Palette.blue.opacity(0.18), radius: 12, y: 8)
                    .offset(y: -23)
                HStack(spacing: 10) {
                    ForEach(0..<6, id: \.self) { index in
                        Circle().fill(Palette.accent).frame(width: 10, height: 10)
                            .padding(.leading, index == 3 ? 9 : 0)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 17)
                .panel(radius: 13)
                .offset(y: 67)
            }
            .frame(width: 310, height: 248)
            .scaleEffect(scale)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .accessibilityHidden(true)
    }

    private func method(_ method: AddMethod, title: String, caption: String, symbol: String) -> some View {
        Button {
            add(method)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(method == .scan ? .white : Palette.accent)
                    .frame(width: 46, height: 46)
                    .background(method == .scan ? Palette.blue : Palette.tint, in: .rect(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(Palette.ink)
                    Text(caption).font(.footnote).foregroundStyle(Palette.muted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Palette.muted)
            }
            .padding(14)
            .panel(radius: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
