import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var document: Document?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 10) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(destination: url) { accessCard }
                    }
                    actions
                    VStack(spacing: 0) {
                        if let review = AppLinks.review {
                            Link(destination: review) {
                                settingsRow("Rate App", icon: .star)
                            }
                            .accessibilityHint("Opens the App Store to write a review")
                            rowDivider
                        }
                        documentButton(.privacy, icon: .privacy)
                        rowDivider
                        documentButton(.terms, icon: .terms)
                    }
                    .background(Color(white: 0.095), in: RoundedRectangle(cornerRadius: 21))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .buttonStyle(PressStyle())
        .background(Color.black.ignoresSafeArea())
        .presentationBackground(.black)
        .sheet(item: $document) { DocumentView(document: $0) }
    }

    private var header: some View {
        HStack {
            Text("Settings")
                .font(.custom("Anton-Regular", size: 40, relativeTo: .largeTitle))
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                dismiss()
            } label: {
                ScopeGlyph.close.image(20)
                    .foregroundStyle(.black)
                    .frame(width: 36, height: 36)
                    .background(.white, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close settings")
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Camera &\nPhotos Access")
                .font(.custom("Anton-Regular", size: 30, relativeTo: .title))
                .multilineTextAlignment(.leading)
                .lineSpacing(-5)
            ScopeGlyph.next.image(21)
                .rotationEffect(.degrees(-45))
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(.black, lineWidth: 1.6))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background {
            if !typeSize.isAccessibilitySize {
                GeometryReader { proxy in
                    let diameter = proxy.size.width * 0.29
                    ZStack {
                        ForEach(0..<7) { ring in
                            Circle().strokeBorder(.black.opacity(0.32), lineWidth: 1)
                                .frame(width: diameter * (1.15 + 0.15 * CGFloat(ring)))
                        }
                        ScopeGlyph.camera.image(diameter * 0.57)
                            .foregroundStyle(Color.heatAccent)
                            .frame(width: diameter, height: diameter)
                            .background(.black, in: Circle())
                    }
                    .position(x: proxy.size.width * 0.8, y: proxy.size.height * 0.5)
                }
            }
        }
        .foregroundStyle(.black)
        .background(Color.heatAccent)
        .clipShape(RoundedRectangle(cornerRadius: 21))
        .contentShape(Rectangle())
        .accessibilityLabel("Camera & Photos Access")
        .accessibilityHint("Open device settings")
    }

    private var actions: some View {
        let layout =
            typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if let store = AppLinks.store {
                ShareLink(item: store) {
                    tile("Share App", icon: .tray, color: Effect.night.color)
                }
            }
            Button(action: support) {
                tile("Support", icon: .support, color: Effect.lidar.color)
            }
        }
    }

    private func tile(_ title: String, icon: ScopeGlyph, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                icon.image(28)
                Spacer()
                ScopeGlyph.next.image(19).rotationEffect(.degrees(-45))
            }
            Text(title).font(.scopeLabel(20)).tracking(-0.6)
        }
        .foregroundStyle(.black)
        .padding(18)
        .background(color, in: RoundedRectangle(cornerRadius: 21))
        .contentShape(Rectangle())
    }

    private var rowDivider: some View {
        Divider().overlay(.white.opacity(0.12)).padding(.leading, 60)
    }

    private func settingsRow(_ title: String, icon: ScopeGlyph) -> some View {
        HStack(spacing: 15) {
            icon.image(25).foregroundStyle(icon == .star ? Color.heatAccent : Effect.ultraviolet.color)
            Text(title).font(.scopeLabel(17)).multilineTextAlignment(.leading)
            Spacer()
            ScopeGlyph.chevron.image(17)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
    }

    private func documentButton(_ page: Document, icon: ScopeGlyph) -> some View {
        Button {
            document = page
        } label: {
            settingsRow(page.rawValue, icon: icon)
        }
    }

    private func support() {
        guard let mail = AppLinks.mail else {
            document = .support
            return
        }
        openURL(mail) { opened in
            if !opened { document = .support }
        }
    }
}
