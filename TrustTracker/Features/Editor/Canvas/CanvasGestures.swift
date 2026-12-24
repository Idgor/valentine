import SwiftUI

struct CanvasTransform {
    var scale: CGFloat = 1
    var offset: CGSize = .zero

    func normalized(_ location: CGPoint, in view: CGSize, photo: CGSize) -> CGPoint {
        CGPoint(
            x: (location.x - view.width / 2 - offset.width) / (photo.width * scale) + 0.5,
            y: (location.y - view.height / 2 - offset.height) / (photo.height * scale) + 0.5)
    }

    mutating func move(from start: CGPoint, to end: CGPoint, zoom: CGFloat, view: CGSize, photo: CGSize) {
        let next = min(5, max(1, scale * zoom))
        let ratio = next / scale
        let maxX = max(0, (photo.width * next - view.width) / 2)
        let maxY = max(0, (photo.height * next - view.height) / 2)
        let x = end.x - view.width / 2 + (offset.width - start.x + view.width / 2) * ratio
        let y = end.y - view.height / 2 + (offset.height - start.y + view.height / 2) * ratio
        offset = CGSize(width: min(maxX, max(-maxX, x)), height: min(maxY, max(-maxY, y)))
        scale = next
    }
}

struct CanvasGestures: UIViewRepresentable {
    let paint: (CGPoint) -> Void
    let end: (Bool) -> Void
    let move: (CGPoint, CGPoint, CGFloat) -> Void

    func makeUIView(context: Context) -> InputSurface {
        let surface = InputSurface()
        surface.isMultipleTouchEnabled = true
        return surface
    }

    func updateUIView(_ view: InputSurface, context: Context) {
        view.gestures = self
    }

    final class InputSurface: UIView {
        var gestures: CanvasGestures?
        private var pinching = false
        private var previous: (center: CGPoint, span: CGFloat)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let pair = pair(in: event) {
                pinching = true
                previous = pair
                gestures?.end(false)
            } else if !pinching, let touch = touches.first {
                gestures?.paint(touch.location(in: self))
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let pair = pair(in: event) {
                if let previous {
                    gestures?.move(previous.center, pair.center, pair.span / previous.span)
                }
                previous = pair
            } else if !pinching, let touch = touches.first {
                gestures?.paint(touch.location(in: self))
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            if !pinching { gestures?.end(true) }
            previous = nil
            if active(in: event).isEmpty { pinching = false }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            pinching = false
            previous = nil
            gestures?.end(false)
        }

        private func active(in event: UIEvent?) -> [UITouch] {
            (event?.touches(for: self) ?? []).filter { $0.phase != .ended && $0.phase != .cancelled }
        }

        private func pair(in event: UIEvent?) -> (center: CGPoint, span: CGFloat)? {
            let touches = active(in: event)
            guard touches.count == 2 else { return nil }
            let a = touches[0].location(in: self)
            let b = touches[1].location(in: self)
            return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), max(1, hypot(a.x - b.x, a.y - b.y)))
        }
    }
}
