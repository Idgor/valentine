import UIKit

final class RenderedFrame {
    let location: URL

    init(_ image: UIImage) throws {
        location = URL.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        guard let data = image.pngData() else { throw PhotoEngine.Failure.writeFailed }
        do {
            try data.write(to: location, options: .atomic)
        } catch {
            throw PhotoEngine.Failure.writeFailed
        }
    }

    deinit { try? FileManager.default.removeItem(at: location) }
}

struct EditSession {
    private struct Step {
        let frame: RenderedFrame?
        let background: Backplate
        let strokes: [BrushStroke]
        let revision: UUID
    }

    let project: ProjectPhoto
    private(set) var content: Composition
    private var currentFrame: RenderedFrame?
    private var past: [Step] = []
    private var future: [Step] = []
    private var saved: UUID?

    init(project: ProjectPhoto) {
        self.project = project
        content = project.content
        if project.fromHistory || project.isEraser { saved = project.content.revision }
    }

    var changed: Bool { saved != content.revision }
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }
    var canUpscale: Bool { project.content.canUpscale && content.canUpscale }
    private var step: Step {
        Step(
            frame: currentFrame, background: content.background, strokes: content.strokes,
            revision: content.revision)
    }

    mutating func undo() {
        guard let previous = past.popLast() else { return }
        future.append(step)
        apply(previous)
    }

    mutating func redo() {
        guard let next = future.popLast() else { return }
        past.append(step)
        apply(next)
    }

    private mutating func apply(_ record: Step) {
        let image: UIImage
        if record.frame === currentFrame {
            image = content.image
        } else if let frame = record.frame, let rendered = UIImage(contentsOfFile: frame.location.path) {
            image = rendered
        } else {
            image = project.content.image
        }
        currentFrame = record.frame
        content = Composition(
            image: image, matte: project.content.matte, background: record.background,
            strokes: record.strokes, revision: record.revision)
    }

    private mutating func change(_ edit: (inout Composition) -> Void) {
        past.append(step)
        if past.count > 20 { past.removeFirst() }
        future.removeAll()
        var copy = content
        edit(&copy)
        copy.revision = UUID()
        content = copy
    }

    mutating func paint(_ stroke: BrushStroke) {
        change {
            if $0.background == .original { $0.background = .transparent }
            $0.strokes.append(stroke)
        }
    }

    mutating func set(_ background: Backplate) {
        guard content.background != background else { return }
        change { $0.background = background }
    }

    mutating func replace(_ image: UIImage, frame: RenderedFrame) {
        let eraseSelection = project.isEraser
        change {
            $0.image = image
            if eraseSelection { $0.strokes.removeAll() }
        }
        currentFrame = frame
    }

    mutating func markSaved(_ revision: UUID) {
        saved = revision
    }
}
