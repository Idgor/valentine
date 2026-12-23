import SwiftUI

struct GuideArtwork: View, Animatable {
    let guide: FeatureGuide
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                switch guide {
                case .eraser, .eraseSelection:
                    EraserExample(progress: progress)
                case .remove:
                    removeBackground(size)
                case .background:
                    changeBackground(size)
                case .refine:
                    refine(size)
                case .upscale:
                    enhance(size)
                case .history:
                    history(size)
                case .export:
                    Checkerboard(tile: 13)
                    Color.white.opacity(phase(0.43, 0.64))
                    portrait(size)
                    badge(progress < 0.52 ? "PNG" : "JPG")
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
    }

    private func phase(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let t = max(0, min(1, (progress - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }

    private func portrait(_ size: CGSize) -> some View {
        Image("Portrait").resizable().scaledToFit()
            .frame(width: size.width, height: size.height * 0.9, alignment: .bottom)
            .frame(height: size.height, alignment: .bottom)
    }

    private func photo(_ name: String, _ size: CGSize) -> some View {
        Image(name).resizable().scaledToFill().frame(width: size.width, height: size.height).clipped()
    }

    private func badge(_ title: String) -> some View {
        Text(title).font(.subheadline.bold()).foregroundStyle(.white)
            .padding(.horizontal, 17).padding(.vertical, 8)
            .background(LinearGradient.action, in: Capsule())
            .padding(.bottom, 15)
            .frame(maxHeight: .infinity, alignment: .bottom)
    }

    @ViewBuilder private func removeBackground(_ size: CGSize) -> some View {
        let x = size.width * (1 - phase(0.10, 0.82))
        Checkerboard(tile: 15)
        photo("Backdrop18", size).mask(alignment: .leading) { Rectangle().frame(width: x) }
        portrait(size)
        if progress < 0.82 {
            Rectangle().fill(LinearGradient.action).frame(width: 3)
                .shadow(color: .rose, radius: 5).position(x: x, y: size.height / 2)
            TouchSpot().position(x: x, y: size.height * 0.68)
        }
    }

    @ViewBuilder private func changeBackground(_ size: CGSize) -> some View {
        Checkerboard(tile: 12)
        LinearGradient.blush.opacity(phase(0.24, 0.32))
        photo("Backdrop16", size).opacity(phase(0.62, 0.72))
        portrait(size)
        HStack(spacing: 12) {
            Checkerboard(tile: 6).frame(width: 36, height: 36).clipShape(Circle())
            Circle().fill(LinearGradient.blush).frame(width: 36, height: 36)
            photo("Backdrop16", CGSize(width: 36, height: 36)).clipShape(Circle())
        }
        .padding(7).background(.white, in: Capsule())
        .overlay {
            TouchSpot().offset(x: 48 * (phase(0.06, 0.24) + phase(0.46, 0.62) - 1))
        }
        .padding(.bottom, 13).frame(maxHeight: .infinity, alignment: .bottom)
    }

    @ViewBuilder private func refine(_ size: CGSize) -> some View {
        let amount = phase(0.09, 0.42) - phase(0.55, 0.88)
        let side = min(size.width, size.height * 0.9 / 1.1)
        let start = CGPoint(x: size.width / 2 + side * 0.42, y: size.height - side * 0.72)
        let end = CGPoint(x: start.x - side * 0.11 * amount, y: start.y + side * 0.33 * amount)
        Checkerboard(tile: 12)
        portrait(size).mask {
            Canvas { context, bounds in
                context.fill(Path(CGRect(origin: .zero, size: bounds)), with: .color(.white))
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)
                context.blendMode = .destinationOut
                context.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: 36, lineCap: .round))
            }
        }
        if amount > 0 { TouchSpot().position(end) }
        badge(progress < 0.5 ? "Erase" : "Restore")
    }

    @ViewBuilder private func enhance(_ size: CGSize) -> some View {
        let zoom = phase(0.1, 0.42) + phase(0.5, 0.81)
        LinearGradient.blush
        portrait(size)
            .scaleEffect(1 + zoom * 0.38, anchor: UnitPoint(x: 0.4, y: 0.49))
            .blur(radius: 2.7 * (1 - phase(0.22, 0.68)))
        badge(progress < 0.5 ? "2x" : "4x")
    }

    @ViewBuilder private func history(_ size: CGSize) -> some View {
        let open = phase(0.4, 0.78)
        let cell = size.width / 3.6
        let frame = CGSize(width: cell, height: cell)
        LinearGradient.blush
        HStack(spacing: 7) {
            photo("BeachAfter", frame).clipShape(RoundedRectangle(cornerRadius: 9))
            Color.clear.frame(width: cell, height: cell)
            photo("Backdrop16", frame).clipShape(RoundedRectangle(cornerRadius: 9))
        }
        ZStack {
            Checkerboard(tile: 11)
            portrait(size)
        }
        .clipShape(RoundedRectangle(cornerRadius: 25))
        .scaleEffect(cell / size.width + (1 - cell / size.width) * open)
        if progress < 0.48 { TouchSpot().offset(y: 29 * (1 - phase(0.12, 0.36))) }
    }
}
