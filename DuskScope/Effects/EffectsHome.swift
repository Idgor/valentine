import PhotosUI
import SwiftData
import SwiftUI

struct EffectsHome: View {
    private enum Destination: Hashable {
        case effects
    }

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("lastEffect") private var recent: Effect = .thermal
    @State private var camera: Effect?
    @State private var history = false
    @State private var settings = false
    @State private var path = NavigationPath()
    @State private var upload: PhotosPickerItem?
    @State private var flow = CaptureFlow()

    var body: some View {
        Group {
            if history {
                VStack(spacing: 0) {
                    header("History")
                    HistoryView { history = false }
                }
            } else if let upload {
                VStack(spacing: 0) {
                    header("Choose an effect")
                    EffectGallery { effect in
                        recent = effect
                        self.upload = nil
                        flow.process(.library(upload), effect: effect, context: context)
                    }
                    .padding(.horizontal, 16)
                }
            } else {
                NavigationStack(path: $path) {
                    home
                        .background(Color.black.ignoresSafeArea())
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Destination.self) { destination in
                            switch destination {
                            case .effects:
                                EffectGallery(additionalOnly: true, choose: openCamera)
                                    .padding(.horizontal, 16)
                                    .background(Color.black.ignoresSafeArea())
                                    .navigationTitle("Effects")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar(.visible, for: .navigationBar)
                            }
                        }
                }
            }
        }
        .frame(maxWidth: 1080)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background((history || upload != nil ? Color.canvas : .black).ignoresSafeArea())
        .sheet(isPresented: $settings) { SettingsView() }
        .fullScreenCover(item: $camera) { effect in
            CameraScreen(initial: effect)
        }
        .capturePresentation(flow)
    }

    private func header(_ title: String) -> some View {
        HStack(spacing: 10) {
            ScopeButton(symbol: .back, label: "Back to home") {
                history = false
                upload = nil
            }
            Text(title)
                .font(.scopeDisplay(20)).lineLimit(1).minimumScaleFactor(0.72)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if history {
                ScopeButton(symbol: .settings, label: "Settings") { settings = true }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 8)
    }

    private var home: some View {
        GeometryReader { proxy in
            let size = proxy.size
            if size.width > 0, size.height > 0, size.width.isFinite, size.height.isFinite {
                homeContent(in: size)
            }
        }
    }

    private func homeContent(in size: CGSize) -> some View {
        let scale = min(size.width / 390, max(0.86, size.height / 575), 1.55)
        let wide = size.width > size.height
        let top = max(48, 48 * scale)
        let strip = 85 * scale
        let dock = max(46, 54 * scale)
        let bottom = (wide ? 8 : 19) * scale
        let inset = 10 * scale
        let deck = max(wide ? 194 : 390, size.height - top - strip - dock - bottom)
        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    brand(scale: scale).frame(height: top)
                    posters(wide: wide, height: deck, gap: 8 * scale)
                    effects(scale: scale)
                        .frame(height: strip)
                }
                .padding(.horizontal, inset)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            let dockWidth = min(690, size.width - 26 * scale)
            quickActions(scale: scale, width: dockWidth)
                .frame(width: dockWidth, height: dock)
                .padding(.horizontal, 13 * scale)
                .padding(.bottom, bottom)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func brand(scale: CGFloat) -> some View {
        HStack {
            Text(verbatim: "Night Vision & Thermal Cam")
                .font(.scopeLabel(25 * scale).italic())
                .tracking(-0.8 * scale)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                settings = true
            } label: {
                ScopeGlyph.gear.image(20 * scale)
                    .foregroundStyle(.black)
                    .frame(width: 32 * scale, height: 32 * scale)
                    .background(.white, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        ScopeGlyph.star.image(12 * scale)
                            .foregroundStyle(Color.heatAccent)
                            .allowsHitTesting(false)
                            .offset(x: 4, y: -3)
                            .keyframeAnimator(initialValue: 1.0, repeating: !reduceMotion) { icon, size in
                                icon.scaleEffect(size)
                            } keyframes: { _ in
                                CubicKeyframe(0.7, duration: 1.2)
                                CubicKeyframe(1, duration: 1.2)
                            }
                    }
                    .frame(minWidth: 48, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Settings")
        }
        .padding(.leading, 12 * scale)
        .padding(.trailing, 5 * scale)
    }

    private func posters(wide: Bool, height: CGFloat, gap: CGFloat) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: gap), count: wide ? 2 : 1)
        let rows: CGFloat = wide ? 2 : 4
        let cardHeight = (height - gap * (rows + 1)) / rows
        return LazyVGrid(columns: columns, spacing: gap) {
            ForEach(Effect.featured) { effect in
                PosterCard(effect: effect) { openCamera(effect) }
                    .frame(height: cardHeight)
            }
        }
        .padding(.vertical, gap)
    }

    private func effects(scale: CGFloat) -> some View {
        HStack(spacing: 4 * scale) {
            NavigationLink(value: Destination.effects) {
                Text("Effects")
                    .font(.scopeLabel(22 * scale)).tracking(-0.7)
                    .padding(.horizontal, 6 * scale)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(Effect.additional) { effect in
                        Button {
                            openCamera(effect)
                        } label: {
                            CoverArt(name: effect.artwork)
                                .frame(height: max(44, 50 * scale))
                                .clipShape(RoundedRectangle(cornerRadius: 8 * scale))
                                .padding(.horizontal, 2.5 * scale)
                                .containerRelativeFrame(.horizontal) { width, _ in
                                    let visible = max(1, (width / max(44, 46 * scale)).rounded(.down))
                                    return width / visible
                                }
                                .frame(maxHeight: .infinity)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(effect.name)
                        .accessibilityHint("Open camera with this effect")
                    }
                }.scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            NavigationLink(value: Destination.effects) {
                ScopeGlyph.chevron.image(23 * scale)
                    .frame(width: max(44, 38 * scale))
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More effects")
        }
        .foregroundStyle(.white)
        .buttonStyle(PressStyle())
    }

    private func quickActions(scale: CGFloat, width: CGFloat) -> some View {
        HStack(spacing: 7 * scale) {
            Button {
                openCamera(recent)
            } label: {
                action("Camera", icon: .shutter, scale: scale, primary: true)
            }
            .frame(width: width * 0.38)
            .accessibilityHint("Open camera with \(recent.name)")
            PhotosPicker(selection: $upload, matching: .any(of: [.images, .videos])) {
                action("Upload", icon: .tray, scale: scale)
            }
            .accessibilityHint("Choose a photo or video from your library")
            Button {
                history = true
            } label: {
                action("History", icon: .history, scale: scale)
            }
        }
        .buttonStyle(PressStyle())
    }

    private func action(_ title: String, icon: ScopeGlyph, scale: CGFloat, primary: Bool = false) -> some View {
        HStack(spacing: 7 * scale) {
            icon.image((primary ? 29 : 25) * scale)
            Text(title).font(.scopeLabel((primary ? 17 : 15) * scale))
                .tracking(-0.55).lineLimit(1).minimumScaleFactor(0.72)
        }
        .foregroundStyle(primary ? .black : .white)
        .padding(.horizontal, 4 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(primary ? Color(white: 0.975) : .clear, in: Capsule())
        .overlay(Capsule().strokeBorder(.white, lineWidth: primary ? 0 : 1.55 * scale))
        .contentShape(Rectangle())
    }

    private func openCamera(_ effect: Effect) {
        recent = effect
        camera = effect
    }
}
