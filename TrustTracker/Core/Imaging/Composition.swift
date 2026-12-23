import SwiftUI

enum Backplate: Codable, Equatable {
    case transparent
    case color(Int)
    case picture(Int)
    case original

    static let swatches = [0xFFFFFF, 0x000000, 0x999999, 0xEF4444, 0x3B82F6, 0x22C55E, 0xFFDB33, 0xFF80AD]
    static let names = ["White", "Black", "Gray", "Red", "Blue", "Green", "Yellow", "Pink"]
    static let categories = ["Studio", "Gradient", "Nature", "City", "Abstract"]
    static let perCategory = 6
}

struct BrushStroke {
    enum Mode { case erase, restore, select }
    let mode: Mode
    let relativeWidth: CGFloat
    var points: [CGPoint]

    func enclosesArea(in size: CGSize) -> Bool {
        guard mode == .select, points.count >= 6, let start = points.first, let end = points.last else {
            return false
        }
        let radius = relativeWidth * size.width * 0.5
        let distance = hypot((start.x - end.x) * size.width, (start.y - end.y) * size.height)
        return distance <= radius
    }

    func draw(in context: inout GraphicsContext, size: CGSize) {
        context.blendMode = mode == .erase ? .destinationOut : .normal
        let style = StrokeStyle(lineWidth: relativeWidth * size.width, lineCap: .round, lineJoin: .round)
        let path = path(in: size)
        if enclosesArea(in: size) {
            context.fill(path, with: .color(.white))
        }
        context.stroke(path, with: .color(.white), style: style)
    }

    func path(in size: CGSize) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        let start = CGPoint(x: first.x * size.width, y: first.y * size.height)
        path.move(to: start)
        if points.count == 1 {
            path.addLine(to: CGPoint(x: start.x + 0.01, y: start.y))
        } else {
            for point in points.dropFirst() {
                path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
            }
        }
        return path
    }
}

struct Composition {
    var image: UIImage
    var matte: UIImage?
    var background: Backplate = .transparent
    var strokes: [BrushStroke] = []
    var revision = UUID()

    var size: CGSize { image.size }
    var canUpscale: Bool { max(size.width, size.height) < CGFloat(PhotoEngine.maxSide) }
}

struct ProjectPhoto: Identifiable {
    let id = UUID()
    let original: UIImage
    let content: Composition
    var isEraser = false
    var fromHistory = false
}

enum ExportFormat: String, CaseIterable {
    case ask = "Ask every time"
    case png = "PNG"
    case jpg = "JPG"

    static let key = "saveFormat"
}
