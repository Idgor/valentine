import SwiftUI

extension Color {
    static let paper = Color(red: 0.985, green: 0.969, blue: 0.93)
    static let ink = Color(red: 0.125, green: 0.119, blue: 0.104)
    static let vermilion = Color(red: 0.94, green: 0.26, blue: 0.095)
}

struct ParlaMark: View {
    var body: some View {
        HStack(spacing: -5) {
            ForEach(0..<3) { _ in
                Ellipse()
                    .stroke(Color.vermilion, lineWidth: 2.45)
                    .frame(width: 13, height: 27)
                    .rotationEffect(.degrees(21))
            }
        }
        .frame(width: 38, height: 34)
        .accessibilityHidden(true)
    }
}

/// Show the smiling frame from Nuance's four-frame persona still.
struct Portrait: View {
    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width
            Image("Mira")
                .resizable()
                .frame(width: side * 4.4, height: side)
                .offset(x: -1.15 * side)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

struct VoicePortrait: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let calling: Bool
    var mira: Namespace.ID?

    var body: some View {
        GeometryReader { geo in
            let d = min(geo.size.width, geo.size.height)
            ZStack {
                TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { tick in
                    let time = reduceMotion ? 0 : tick.date.timeIntervalSinceReferenceDate
                    let phase = time * (calling ? 1.75 : 0.4)
                    Canvas { context, size in
                        context.translateBy(x: size.width / 2, y: size.height / 2)
                        let count = calling ? 15 : 11
                        for i in 0..<count {
                            let t = Double(i) / Double(count - 1)
                            let angle = -0.5 + t * 1.55 + 0.17 * sin(phase + 2.0 * t)
                            let w = d * (0.49 - 0.061 * t + 0.009 * cos(phase + 4.0 * t))
                            let h = d * (0.36 + 0.015 * sin(phase + t * 3.2))
                            var ring = context
                            ring.rotate(by: .radians(angle))
                            let oval = CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h)
                            ring.stroke(Path(ellipseIn: oval), with: .color(.vermilion.opacity(calling ? 0.84 : 0.72)), lineWidth: 1)
                        }
                    }
                }
                Portrait().miraTransition(in: mira).frame(width: d * 0.645)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

extension View {
    @ViewBuilder func miraTransition(in namespace: Namespace.ID?) -> some View {
        if let namespace {
            matchedGeometryEffect(id: "mira.face", in: namespace)
        } else { self }
    }
}

#Preview("Portrait") {
    VoicePortrait(calling: false).background(Color.paper)
}
