import SwiftUI

enum DemoScene {
    case cutout, background, eraser
}

struct PhotoDemo: View {
    let scene: DemoScene
    var interactive = false
    var compact = false
    @State private var fraction: CGFloat = 0.52

    var body: some View {
        if scene == .eraser {
            if interactive {
                EraserExample()
            } else {
                GuidePlayback(guide: .eraser, inline: true, compact: true)
            }
        } else {
            portrait
        }
    }

    private var portrait: some View {
        GeometryReader { geo in
            let divider = geo.size.width * fraction
            ZStack {
                if scene == .background {
                    photo("Backdrop16", geo.size)
                } else {
                    Checkerboard(tile: compact ? 10 : 15)
                    photo("Backdrop18", geo.size)
                        .mask(alignment: .leading) { Rectangle().frame(width: divider) }
                }
                Image("Portrait")
                    .resizable().scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height * 0.96, alignment: .bottom)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                if scene == .cutout {
                    Rectangle().fill(.white).frame(width: 2)
                        .shadow(color: .black.opacity(0.25), radius: 2)
                        .position(x: divider, y: geo.size.height / 2)
                    Image(systemName: "chevron.left.chevron.right")
                        .font(.system(size: compact ? 14 : 17, weight: .bold))
                        .foregroundStyle(Color.ink)
                        .frame(width: compact ? 30 : 40, height: compact ? 30 : 40)
                        .background(.white, in: Circle())
                        .shadow(color: .black.opacity(0.2), radius: 5, y: 2)
                        .position(x: divider, y: geo.size.height * 0.66)
                    HStack {
                        badge("Before")
                        Spacer()
                        badge("After")
                    }
                    .padding(compact ? 10 : 15)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0).onChanged { event in
                    fraction = min(0.95, max(0.05, event.location.x / max(1, geo.size.width)))
                }, including: interactive ? .all : .none)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Background removal preview")
        .accessibilityAdjustableAction { direction in
            fraction = min(0.95, max(0.05, fraction + (direction == .increment ? 0.1 : -0.1)))
        }
    }

    private func photo(_ name: String, _ size: CGSize) -> some View {
        Image(name).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped()
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: compact ? 11 : 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 10 : 12)
            .padding(.vertical, compact ? 6 : 7)
            .background(.black.opacity(0.46), in: Capsule())
    }
}
