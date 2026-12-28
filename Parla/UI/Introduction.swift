import AVFoundation
import SwiftUI

enum Clip: String, CaseIterable {
    case hello, why, talk, bye
}

private final class FilmLayer: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var display: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct Film: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> FilmLayer {
        let view = FilmLayer()
        view.display.videoGravity = .resizeAspect
        view.display.player = player
        return view
    }
    func updateUIView(_ uiView: FilmLayer, context: Context) {
        if uiView.display.player !== player { uiView.display.player = player }
    }
    static func dismantleUIView(_ uiView: FilmLayer, coordinator: ()) {
        uiView.display.player?.pause()
        uiView.display.player = nil
    }
}

/// Concentric fine lines echo the voice portrait on the call screen.
struct SoundLines: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tick in
            let time = reduceMotion ? 0 : tick.date.timeIntervalSinceReferenceDate * 0.62
            Canvas { context, size in
                let h = size.height
                let w = size.width
                for index in 0..<18 {
                    let i = Double(index) / 17
                    let a = sin(time + i * 1.6) * h * 0.08
                    var path = Path()
                    path.move(to: CGPoint(x: -5, y: (0.25 + i * 0.60) * h + a))
                    path.addCurve(to: CGPoint(x: w + 5, y: (0.65 - i * 0.59) * h + a),
                                  control1: CGPoint(x: w * 0.29, y: h * (1.45 - i * 1.1)),
                                  control2: CGPoint(x: w * 0.79, y: h * (i * 1.75 - 0.37)))
                    context.stroke(path, with: .color(.vermilion.opacity(0.82)), lineWidth: 0.94)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct MiraClip: View {
    let clip: Clip
    let width: CGFloat
    var portraitSize: CGFloat? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage("parla.silent") private var muted = false
    @State private var player = AVPlayer()
    @State private var ended = false
    @State private var playing = true

    private var playbackClip: Clip? { portraitSize == nil ? clip : nil }

    var body: some View {
        let side = portraitSize.map { max(0, $0 - 8) } ?? width
        let radius = portraitSize != nil ? side / 2 : (clip == .bye ? 16 : 27)
        ZStack {
            SoundLines().frame(height: portraitSize ?? width * 0.77)
            ZStack {
                Film(player: player)
                    .frame(width: width, height: width * 10 / 11)
                    .accessibilityHidden(true)
                    .overlay(alignment: .bottom) {
                        controls
                            .opacity(portraitSize == nil ? 1 : 0)
                            .allowsHitTesting(portraitSize == nil)
                            .accessibilityHidden(portraitSize != nil)
                    }
                    .scaleEffect(side / max(1, width))
                if clip != .bye {
                    Portrait()
                        .frame(width: side, height: side)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.13).delay(portraitSize == nil ? 0 : 0.19)) {
                            $0.opacity(portraitSize == nil ? 0 : 1)
                        }
                        .allowsHitTesting(false)
                }
            }
            .frame(width: side, height: portraitSize == nil ? width * 10 / 11 : side)
            .background(Color.wash)
            .clipShape(.rect(cornerRadius: radius, style: .circular))
            .padding(4)
            .background(Color.paper, in: .rect(cornerRadius: radius + 4, style: .circular))
            .shadow(color: Color.ink.opacity(portraitSize == nil ? 0.13 : 0), radius: 15, y: 7)
        }
        .onReceive(player.publisher(for: \.timeControlStatus)) { playing = $0 != .paused }
        .task(id: playbackClip) {
            // Keep the last frame for the crossfade, but never start the third clip behind the offer.
            guard !Task.isCancelled else { return }
            player.pause()
            guard let playbackClip,
                  let url = Bundle.main.url(forResource: playbackClip.rawValue, withExtension: "mp4") else { return }
            let item = AVPlayerItem(url: url)
            ended = false
            player.replaceCurrentItem(with: item)
            player.isMuted = muted
            player.actionAtItemEnd = .pause
            player.play()
            for await _ in NotificationCenter.default.notifications(named: .AVPlayerItemDidPlayToEndTime, object: item).map({ _ in true }) {
                guard !Task.isCancelled, player.currentItem === item else { return }
                ended = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { player.pause() }
        }
        .onDisappear {
            player.pause()
            player.replaceCurrentItem(with: nil)
        }
    }

    private var controls: some View {
        HStack {
            Button {
                if playing { player.pause() } else { replay() }
            } label: {
                controlIcon(ended ? "arrow.counterclockwise" : (playing ? "pause.fill" : "play.fill"))
            }
            .accessibilityLabel(ended ? "Replay" : (playing ? "Pause" : "Play"))
            Spacer(minLength: 0)
            Button {
                muted.toggle()
                player.isMuted = muted
                if !muted && ended { replay() }
            } label: {
                controlIcon(muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
            }
            .accessibilityLabel(muted ? "Sound on" : "Mute")
        }
        .buttonStyle(Press())
        .padding(clip == .bye ? 8 : 12)
    }

    private func controlIcon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Color.black.opacity(reduceTransparency ? 1 : 0.52), in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.24)))
            .contentShape(Rectangle())
    }

    private func replay() {
        if ended { player.seek(to: .zero) }
        ended = false
        player.play()
    }
}

/// Both directions use one player and one animated frame, including a quick return from Pro.
struct IntroHero: View {
    let clip: Clip
    let size: CGSize
    let showingOffer: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let picking = clip == .why || showingOffer
        let width = min(size.width * (picking ? 0.80 : 0.85), size.height * (picking ? 0.47 : 0.56), 390)
        let portrait = min(size.height * (size.height < 665 ? 0.21 : 0.235), 195)
        let top = showingOffer ? (size.height < 665 ? 17.0 : 28.0) : size.height * (picking ? 0.064 : 0.10)
        MiraClip(clip: clip, width: width, portraitSize: showingOffer ? portrait : nil)
            .overlay(alignment: .bottom) {
                if showingOffer {
                    Text("Nuance AI Pro")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.paper)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 16)
                        .background(Color.ink, in: Capsule())
                        .overlay(Capsule().stroke(Color.paper, lineWidth: 3))
                        .offset(y: 8)
                        .modifier(IntroReveal(delay: 0.24))
                        .transition(.opacity)
                }
            }
            .padding(.bottom, showingOffer ? 8 : 0)
            .padding(.top, top)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.34), value: showingOffer)
    }
}

/// A visual entrance only. Checkout and navigation never wait for the other elements.
struct IntroReveal: ViewModifier {
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || shown ? 1 : 0)
            .offset(y: reduceMotion || shown ? 0 : 7)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22).delay(delay), value: shown)
            .onAppear { shown = true }
    }
}

struct Introduction: View {
    private enum Step: Int, CaseIterable {
        case meet, interest, finish

        var clip: Clip {
            switch self {
            case .meet: .hello
            case .interest: .why
            case .finish: .talk
            }
        }

        var title: String {
            switch self {
            case .meet: "Meet Mira"
            case .interest: "I’d like to…"
            case .finish: "Ready to talk?"
            }
        }
    }

    let profile: Profile
    let minutes: Minutes
    let complete: () -> Void
    @State private var step = Step.meet
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var offer: StoreItem? { step == .finish ? minutes.introPlan : nil }

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { geo in
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            IntroHero(clip: step.clip, size: geo.size, showingOffer: offer != nil)
                                .zIndex(1)
                                .id("introHero")
                            if let offer {
                                IntroPaywall(minutes: minutes, plan: offer, height: geo.size.height)
                            } else {
                                introduction(compact: geo.size.height < 625)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: geo.size.height)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .onChange(of: step) {
                        reader.scrollTo("introHero", anchor: .top)
                    }
                }
            }
            if step != .interest {
                Group {
                    if let offer {
                        IntroSubscribeButton(minutes: minutes, plan: offer)
                    } else {
                        ActionButton(title: step == .meet ? "Continue" : "Get started") {
                            if step == .meet { step = .interest } else { complete() }
                        }
                        .accessibilityIdentifier("next")
                    }
                }
                .padding(.horizontal, 24)
                .frame(maxWidth: 465)
                .padding(.vertical, 12)
            }
        }
        // Only a confirmed plan change exits the offer. Pending purchases stay visible.
        .onChange(of: minutes.current) { previous, current in
            if step == .finish, previous == nil, current != nil {
                minutes.notice = nil
                complete()
            }
        }
        .storeNotice(minutes)
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                if step == .meet {
                    Wordmark()
                } else {
                    RoundButton(icon: "chevron.left", label: "Back") {
                        step = step == .finish ? .interest : .meet
                    }
                    .accessibilityIdentifier("introBack")
                }
                Spacer()
                if offer != nil {
                    RoundButton(icon: "xmark", label: "Not now", action: complete)
                        .accessibilityIdentifier("introClose")
                }
            }
            HStack(spacing: 5) {
                ForEach(Step.allCases, id: \.self) { page in
                    Capsule()
                        .fill(page.rawValue <= step.rawValue ? Color.vermilion : Color.ink.opacity(0.11))
                        .frame(height: 3)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: step)
            .accessibilityElement().accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
        }
        .padding(.horizontal, 22)
        .padding(.top, 5)
        .disabled(minutes.busy)
    }

    private func introduction(compact: Bool) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: compact ? 14 : 22)
            VStack(spacing: 10) {
                Text(step.title)
                    .font(.custom("Georgia-Italic", size: compact ? 43 : (step == .interest ? 48 : 55), relativeTo: .largeTitle))
                    .tracking(-1.9)
                    .accessibilityAddTraits(.isHeader)
                if step == .meet {
                    Text("Your AI conversation partner.")
                        .font(.body)
                        .foregroundStyle(Color.mutedInk)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .modifier(IntroReveal())
            .id(step)
            Spacer(minLength: compact ? 12 : 20)
            if step == .interest {
                interests(compact: compact)
                    .padding(.horizontal, 24)
                    .frame(maxWidth: 465)
                    .padding(.bottom, compact ? 12 : 22)
            }
        }
    }

    private func interests(compact: Bool) -> some View {
        VStack(spacing: compact ? 8 : 10) {
            ForEach(Interest.allCases) { choice in
                Button {
                    if minutes.policy.personalization { profile.preferences.interest = choice }
                    step = .finish
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: choice.icon)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Color.rust)
                            .frame(width: 36, height: 36)
                            .background(Color.vermilion.opacity(0.09), in: Circle())
                        Text(choice.title).font(.body.weight(.medium))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.mutedInk)
                    }
                    .padding(.leading, 10)
                    .padding(.trailing, 20)
                    .padding(.vertical, compact ? 6 : 10)
                    .background(Color.white.opacity(0.42), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.ink.opacity(0.13)))
                    .contentShape(Capsule())
                }
                .accessibilityIdentifier("interest." + choice.id).buttonStyle(Press())
            }
        }
    }
}

#if DEBUG
extension Introduction {
    static var previewDefaults: UserDefaults {
        let defaults = UserDefaults(suiteName: "intro.preview")!
        defaults.set(true, forKey: "parla.silent")
        defaults.set(true, forKey: "parla.experience")
        return defaults
    }
}

#Preview("Introduction") {
    let defaults = Introduction.previewDefaults
    Introduction(profile: Profile(defaults: defaults), minutes: Minutes(defaults: defaults)) {}
        .defaultAppStorage(defaults)
        .foregroundStyle(Color.ink)
        .background(Color.paper)
}
#endif
