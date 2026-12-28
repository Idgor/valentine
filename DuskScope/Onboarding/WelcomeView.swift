import SwiftUI

struct WelcomeView: View {
    let complete: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var heading: CGFloat = 35
    @ScaledMetric private var detail: CGFloat = 17
    @State private var step: WelcomeStep = .night
    @State private var document: Document?
    @State private var requesting = false

    var body: some View {
        GeometryReader { proxy in
            let scale = min(1.2, max(0.8, min(proxy.size.width / 385, proxy.size.height / 760)))
            let tight = proxy.size.height < 500
            VStack(spacing: 0) {
                if typeSize.isAccessibilitySize {
                    ScrollView {
                        artwork.frame(height: 310)
                        copy(scale: 1, tight: false).padding(.bottom)
                    }
                } else {
                    artwork
                        .padding(.bottom, tight ? 16 : 24 * scale)
                    copy(scale: scale, tight: tight)
                        .padding(.bottom, tight ? 8 : 22 * scale)
                }
                controls(scale: scale)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 20)
        }
        .background {
            Color.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [step.tint.opacity(0.17), .clear], center: UnitPoint(x: 0.5, y: 0.31),
                startRadius: 10, endRadius: 360
            )
            .ignoresSafeArea()
        }
        .sheet(item: $document) { DocumentView(document: $0) }
    }

    private var artwork: some View {
        ZStack {
            WelcomeArtwork(step: step)
                .id(step)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .asymmetric(
                            insertion: .modifier(
                                active: LensFocus(blur: 14, scale: 1.12), identity: LensFocus(blur: 0, scale: 1)),
                            removal: .modifier(
                                active: LensFocus(blur: 10, scale: 0.84), identity: LensFocus(blur: 0, scale: 1))
                        ))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func copy(scale: CGFloat, tight: Bool) -> some View {
        let accessible = typeSize.isAccessibilitySize
        return VStack(spacing: tight ? 4 : 11 * scale) {
            HStack(spacing: 6) {
                ForEach(WelcomeStep.allCases, id: \.self) { page in
                    Capsule().fill(page == step ? Color.heatAccent : .white.opacity(0.22))
                        .frame(width: page == step ? 23 : 6, height: 6)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step.rawValue + 1) of \(WelcomeStep.allCases.count)")
            .padding(.bottom, tight ? 2 : 8 * scale)
            Text(step.title)
                .font(.custom("Unbounded-SemiBold", fixedSize: heading * scale * 0.83))
                .tracking(-0.9)
                .foregroundStyle(.white)
                .lineLimit(accessible ? nil : 2)
                .accessibilityAddTraits(.isHeader)
                .id("title-\(step.rawValue)")
            Text(step.subtitle)
                .foregroundStyle(Color.muted)
                .font(.custom("SpaceGrotesk-Regular", fixedSize: detail * scale))
                .lineSpacing(2)
                .lineLimit(accessible ? nil : 2)
                .id("subtitle-\(step.rawValue)")
        }
        .minimumScaleFactor(accessible ? 1 : 0.78)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 520)
    }

    private func controls(scale: CGFloat) -> some View {
        VStack(spacing: 0) {
            Button(action: advance) {
                ZStack {
                    if requesting {
                        ProgressView().tint(.white)
                    } else {
                        Text(step == .access ? "Set up access" : "Continue")
                            .font(.scopeLabel(17))
                            .padding(.vertical, 8)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: max(44, 56 * scale))
                .foregroundStyle(.white)
                .background(LinearGradient.thermalButton, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.heatAccent.opacity(0.34)))
                .contentShape(Rectangle())
            }
            HStack(spacing: 0) {
                documentLink(.terms)
                Circle().frame(width: 3, height: 3).allowsHitTesting(false)
                documentLink(.privacy)
            }
            .foregroundStyle(Color.muted)
            .font(.footnote)
        }
        .buttonStyle(PressStyle())
        .frame(maxWidth: 520)
        .disabled(requesting)
    }

    private func documentLink(_ page: Document) -> some View {
        Button {
            document = page
        } label: {
            Text(page.rawValue)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
    }

    private func advance() {
        if let next = WelcomeStep(rawValue: step.rawValue + 1) {
            let motion: Animation =
                reduceMotion ? .easeOut(duration: 0.13) : .timingCurve(0.25, 0.72, 0.2, 1, duration: 0.39)
            withAnimation(motion) { step = next }
        } else {
            requesting = true
            Task {
                await MediaAccess.requestCaptureAccess()
                complete()
            }
        }
    }
}

private struct LensFocus: ViewModifier {
    let blur: CGFloat
    let scale: CGFloat

    func body(content: Content) -> some View {
        content.scaleEffect(scale).blur(radius: blur).opacity(blur > 0 ? 0 : 1)
    }
}

enum WelcomeStep: Int, CaseIterable {
    case night, thermal, adjust, access

    var title: String {
        switch self {
        case .night: "See the world in\nNight Vision"
        case .thermal: "Give your videos\na thermal look"
        case .adjust: "Find the right\nintensity"
        case .access: "Get ready for\nyour first shot"
        }
    }

    var subtitle: String {
        switch self {
        case .night: "Preview a green glow in the viewfinder\nor try it on a photo from your library"
        case .thermal: "Turn light and shadow into vivid color\nwith a simulated heat map"
        case .adjust: "Blend the effect with your original photo\nand revisit the edit in History"
        case .access: "Use the camera and mic to record,\nor pick photos and videos to edit"
        }
    }

    var tint: Color {
        switch self {
        case .thermal: .heatPink
        default: .heatViolet
        }
    }
}

#Preview("SE", traits: .fixedLayout(width: 375, height: 667)) { WelcomeView {} }
#Preview("Large phone", traits: .fixedLayout(width: 440, height: 956)) { WelcomeView {} }
#Preview("Duo", traits: .fixedLayout(width: 780, height: 610)) { WelcomeView {} }
#Preview("Tablet", traits: .fixedLayout(width: 834, height: 1194)) { WelcomeView {} }
#Preview("Wide tablet", traits: .fixedLayout(width: 1194, height: 834)) { WelcomeView {} }
