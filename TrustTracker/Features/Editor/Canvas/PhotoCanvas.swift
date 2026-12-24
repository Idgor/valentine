import SwiftUI

struct PhotoCanvas: View {
    let original: UIImage
    let photo: Composition
    let comparing: Bool
    let brush: BrushStroke.Mode?
    let diameter: CGFloat
    let commit: (BrushStroke) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var transform = CanvasTransform()
    @State private var stroke: BrushStroke?
    @State private var point: CGPoint?

    var body: some View {
        GeometryReader { geo in
            let bounds = geo.size
            let fit = min(bounds.width / photo.size.width, bounds.height / photo.size.height)
            let size = CGSize(width: max(1, photo.size.width * fit), height: max(1, photo.size.height * fit))
            ZStack {
                if comparing {
                    Image(uiImage: original)
                        .resizable().scaledToFit()
                        .frame(width: size.width, height: size.height)
                        .scaleEffect(transform.scale).offset(transform.offset)
                } else {
                    surface(size)
                        .scaleEffect(transform.scale).offset(transform.offset)
                }
                if let point, let brush, !comparing {
                    Circle().stroke(.white, lineWidth: 1.5)
                        .shadow(color: .black.opacity(0.6), radius: 2)
                        .frame(width: diameter, height: diameter)
                        .position(point)
                    if brush != .select {
                        loupe(at: point, area: bounds, imageSize: size)
                    }
                }
                CanvasGestures { location in
                    guard let brush, !comparing else { return }
                    let unit = transform.normalized(location, in: bounds, photo: size)
                    if stroke == nil {
                        guard (0...1).contains(unit.x), (0...1).contains(unit.y) else { return }
                        stroke = BrushStroke(
                            mode: brush, relativeWidth: diameter / (size.width * transform.scale),
                            points: [unit])
                    } else {
                        stroke?.points.append(unit)
                    }
                    point = location
                } end: { accepted in
                    if accepted, let stroke { commit(stroke) }
                    stroke = nil
                    point = nil
                } move: { from, to, ratio in
                    transform.move(from: from, to: to, zoom: ratio, view: bounds, photo: size)
                }
            }
            .frame(width: bounds.width, height: bounds.height)
            .clipped()
            .onChange(of: bounds) { _, _ in transform = CanvasTransform() }
        }
    }

    private func surface(_ size: CGSize) -> some View {
        ZStack {
            Checkerboard(tile: 12)
            switch photo.background {
            case .transparent:
                EmptyView()
            case .color(let value):
                Color(rgb: value)
            case .picture(let index):
                Image("Backdrop\(index)").resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).clipped()
            case .original:
                if stroke == nil { Image(uiImage: photo.image).resizable() }
            }
            if brush == .select {
                Image(uiImage: photo.image).resizable()
                    .contentTransition(.opacity)
                    .animation(reduced ? nil : .easeInOut(duration: 0.32), value: ObjectIdentifier(photo.image))
                Color.selectionTint.mask(strokeMask(selecting: true))
            } else {
                Image(uiImage: photo.image).resizable().mask(strokeMask(selecting: false))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private func strokeMask(selecting: Bool) -> some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            if !selecting {
                if let matte = photo.matte {
                    context.draw(Image(uiImage: matte), in: rect)
                } else {
                    context.fill(Path(rect), with: .color(.white))
                }
            }
            for line in photo.strokes { line.draw(in: &context, size: size) }
            stroke?.draw(in: &context, size: size)
        }
    }

    private func loupe(at finger: CGPoint, area: CGSize, imageSize: CGSize) -> some View {
        let radius = min(53, min(area.width, area.height) * 0.21)
        let zoom: CGFloat = 1.9
        let dx = (area.width / 2 + transform.offset.width - finger.x) * zoom
        let dy = (area.height / 2 + transform.offset.height - finger.y) * zoom
        let y = finger.y > 2 * radius + 36 ? finger.y - radius - 36 : finger.y + radius + 36
        return surface(imageSize)
            .scaleEffect(transform.scale * zoom)
            .offset(x: dx, y: dy)
            .frame(width: 2 * radius, height: 2 * radius)
            .background(Color.panel)
            .clipShape(Circle())
            .overlay(Circle().stroke(.white, lineWidth: 3))
            .overlay(Circle().stroke(.white, lineWidth: 1).frame(width: 6, height: 6))
            .shadow(color: .black.opacity(0.32), radius: 8, y: 4)
            .position(
                x: min(area.width - radius - 6, max(radius + 6, finger.x)),
                y: min(area.height - radius - 6, max(radius + 6, y)))
    }
}
