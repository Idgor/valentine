import SwiftUI

struct EraserExample: View {
    var progress: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var marks = BrushStroke(mode: .select, relativeWidth: 0.112, points: [])
    @State private var removed = false

    private static let trace: [CGPoint] = [
        CGPoint(x: 0.275, y: 0.42), CGPoint(x: 0.237, y: 0.49),
        CGPoint(x: 0.205, y: 0.59), CGPoint(x: 0.263, y: 0.48),
        CGPoint(x: 0.34, y: 0.58), CGPoint(x: 0.275, y: 0.55),
        CGPoint(x: 0.263, y: 0.65), CGPoint(x: 0.21, y: 0.765),
        CGPoint(x: 0.267, y: 0.665), CGPoint(x: 0.32, y: 0.764),
        CGPoint(x: 0.46, y: 0.79),
    ]

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width, geo.size.height / 1.1)
            let height = width * 1.1
            let frame = CGRect(
                x: (geo.size.width - width) / 2,
                y: max(geo.size.height - height, min(0, geo.size.height / 2 - height * 0.59)),
                width: width, height: height)
            let stroke = progress.map(tracedStroke) ?? marks
            let fade = progress.map { min(1, max(0, ($0 - 0.69) / 0.17)) } ?? (removed ? 1 : 0)
            ZStack {
                Image("BeachBefore").resizable()
                Image("BeachAfter").resizable().opacity(fade)
                Color.selectionTint.opacity(1 - fade)
                    .mask { Canvas { context, size in stroke.draw(in: &context, size: size) } }
                if let tip = stroke.points.last, let progress, progress < 0.67 {
                    TouchSpot().position(x: tip.x * width, y: tip.y * height)
                }
            }
            .frame(width: width, height: height)
            .position(x: frame.midX, y: frame.midY)
            .overlay(alignment: .top) { if progress == nil { hint } }
            .clipped()
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    let x = (value.location.x - frame.minX) / width
                    let y = (value.location.y - frame.minY) / height
                    marks.points.append(CGPoint(x: x, y: y))
                }.onEnded { _ in
                    let subject = CGRect(x: 0.18, y: 0.39, width: 0.18, height: 0.41)
                    let center = CGPoint(x: subject.midX * width, y: subject.midY * height)
                    let circled = marks.enclosesArea(in: frame.size) && marks.path(in: frame.size).contains(center)
                    if circled || marks.points.contains(where: subject.contains) {
                        withAnimation(reduced ? nil : .easeInOut(duration: 0.4)) { removed = true }
                    } else {
                        marks.points.removeAll()
                    }
                }, including: removed || progress != nil ? .subviews : .all)
        }
    }

    private var hint: some View {
        Group {
            if removed {
                Button {
                    marks.points.removeAll()
                    withAnimation(reduced ? nil : .easeOut(duration: 0.25)) { removed = false }
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .padding(.horizontal, 16).frame(height: 44)
                        .background(.white.opacity(0.94), in: Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Text("Brush over the person")
                    .padding(.horizontal, 16).frame(height: 38)
                    .background(.white.opacity(0.94), in: Capsule())
                    .allowsHitTesting(false)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.ink)
        .padding(12)
    }

    private func tracedStroke(_ t: CGFloat) -> BrushStroke {
        let trace = Self.trace
        let index = min(1, max(0, (t - 0.12) / 0.53)) * CGFloat(trace.count - 1)
        var stroke = marks
        guard index > 0 else { return stroke }
        let count = Int(index)
        stroke.points = Array(trace.prefix(count + 1))
        if count + 1 < trace.count {
            let a = trace[count]
            let b = trace[count + 1]
            let step = index - CGFloat(count)
            stroke.points.append(CGPoint(x: a.x + step * (b.x - a.x), y: a.y + step * (b.y - a.y)))
        }
        return stroke
    }
}
