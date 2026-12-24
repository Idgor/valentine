import SwiftUI

enum FeatureGuide: String {
    case remove, eraser, eraseSelection, background, refine, upscale, history, export

    var key: String { "featureGuide.\(rawValue)" }

    var instruction: String {
        switch self {
        case .remove: "Choose a photo to remove its background"
        case .eraser: "Brush over the person and lift your finger"
        case .eraseSelection: "Brush over the object, then tap Erase"
        case .background: "Tap a color or photo to change the background"
        case .refine: "Brush to erase or restore an edge"
        case .upscale: "Choose 2x or 4x to enhance detail"
        case .history: "Tap a saved photo to edit it again"
        case .export: "Choose PNG or JPG. Only PNG keeps transparency."
        }
    }
}

extension View {
    func firstLook(_ guide: FeatureGuide?, inline: Bool = false) -> some View {
        modifier(FirstLook(guide: guide, inline: inline))
    }
}

private struct FirstLook: ViewModifier {
    let guide: FeatureGuide?
    let inline: Bool
    @State private var playing: FeatureGuide?
    @Environment(\.accessibilityReduceMotion) private var reduced

    func body(content: Content) -> some View {
        content
            .overlay {
                if let playing, playing == guide {
                    GuidePlayback(guide: playing, inline: inline)
                        .id(playing)
                        .contentShape(Rectangle())
                        .onTapGesture { dismiss() }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(playing.instruction)
                        .accessibilityHint("Tap to dismiss")
                        .accessibilityAddTraits(.isButton)
                        .transition(.opacity)
                }
            }
            .task(id: guide) {
                playing = nil
                guard let guide, !UserDefaults.standard.bool(forKey: guide.key) else { return }
                do {
                    try await Task.sleep(for: .milliseconds(280))
                    guard !UserDefaults.standard.bool(forKey: guide.key) else { return }
                    UserDefaults.standard.set(true, forKey: guide.key)
                    withAnimation(.easeOut(duration: 0.15)) { playing = guide }
                    try await Task.sleep(for: .milliseconds(reduced ? 2100 : 3200))
                    dismiss()
                } catch {
                    return
                }
            }
    }

    private func dismiss() {
        withAnimation(.easeOut(duration: 0.2)) { playing = nil }
    }
}

struct GuidePlayback: View {
    let guide: FeatureGuide
    let inline: Bool
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var finished = false

    var body: some View {
        GeometryReader { geo in
            let side = min(306, geo.size.width - 24, geo.size.height - 14)
            ZStack {
                if !inline { Color.ink.opacity(0.24) }
                ZStack(alignment: .top) {
                    GuideArtwork(guide: guide, progress: reduced || finished ? 1 : 0)
                        .onAppear {
                            if !reduced { withAnimation(.linear(duration: 2.9)) { finished = true } }
                        }
                    if !compact {
                        Text(guide.instruction)
                            .font(.system(size: 14, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .background(.white.opacity(0.96), in: RoundedRectangle(cornerRadius: 17))
                            .shadow(color: .ink.opacity(0.12), radius: 8, y: 3)
                            .padding(12)
                    }
                }
                .frame(width: inline ? geo.size.width : max(1, side), height: inline ? geo.size.height : max(1, side))
                .clipShape(RoundedRectangle(cornerRadius: inline ? 0 : 23))
                .shadow(color: .ink.opacity(inline ? 0 : 0.17), radius: 16, y: 6)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

struct TouchSpot: View {
    var body: some View {
        Circle().fill(Color.rose.opacity(0.38))
            .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
            .overlay(Circle().fill(.white).padding(9))
            .frame(width: 32, height: 32)
            .shadow(color: .ink.opacity(0.32), radius: 5, y: 2)
            .allowsHitTesting(false)
    }
}
