import SwiftUI

struct BeaconArt: View {
    var symbol: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var phase
    @State private var visible = false
    @State private var start = Date()

    var body: some View {
        let paused = reduced || phase != .active || !visible || symbol == nil
        TimelineView(.animation(minimumInterval: 1 / 60, paused: paused)) { clock in
            let t = paused ? 0 : clock.date.timeIntervalSince(start)
            Canvas { context, size in
                let scale = min(size.width / 168, size.height / 110)
                context.scaleBy(x: scale, y: scale)
                draw(in: &context, time: t)
            }
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onScrollVisibilityChange(threshold: 0.1) { visible = $0 }
        .accessibilityHidden(true)
    }

    private func draw(in canvas: inout GraphicsContext, time: Double) {
        let light: Color = symbol == nil ? .white : Beacon.navy
        func polygon(_ points: [CGPoint]) -> Path {
            Path { path in
                path.addLines(points)
                path.closeSubpath()
            }
        }
        canvas.fill(Path(ellipseIn: CGRect(x: 92, y: 18, width: 52, height: 52)), with: .color(Beacon.gold))
        canvas.drawLayer { beam in
            beam.translateBy(x: 95, y: 34)
            beam.rotate(by: .degrees(8 * sin(time * 1.15)))
            let ray = polygon([
                CGPoint(x: 0, y: -2), CGPoint(x: -88, y: -14), CGPoint(x: -88, y: 9), CGPoint(x: 0, y: 2),
            ])
            beam.fill(ray, with: .color(symbol == nil ? .white : Beacon.gold.opacity(0.32)))
        }
        canvas.fill(
            polygon([CGPoint(x: 87, y: 40), CGPoint(x: 103, y: 40), CGPoint(x: 116, y: 91), CGPoint(x: 74, y: 91)]
            ), with: .color(light))
        canvas.fill(
            polygon([CGPoint(x: 84, y: 53), CGPoint(x: 108, y: 62), CGPoint(x: 111, y: 76), CGPoint(x: 81, y: 66)]
            ), with: .color(Beacon.red))
        canvas.fill(Path(CGRect(x: 87, y: 27, width: 16, height: 13)), with: .color(.white))
        canvas.stroke(Path(CGRect(x: 87, y: 27, width: 16, height: 13)), with: .color(Beacon.muted), lineWidth: 2)
        canvas.fill(
            polygon([CGPoint(x: 80, y: 27), CGPoint(x: 95, y: 12), CGPoint(x: 110, y: 27)]), with: .color(light))
        if let symbol {
            let icon = Image(systemName: symbol).symbolRenderingMode(.monochrome)
            canvas.draw(icon, in: CGRect(x: 29, y: 49 + 2 * sin(time * 1.8 - 0.6), width: 31, height: 31))
        }
        for i in 0..<3 {
            var wave = Path()
            for x in stride(from: 13, through: 154, by: 2) {
                let y =
                    89 + Double(i) * 7 + 2.6
                    * sin(Double(x) / 10 + Double(i) * 0.65 - time * (1.7 - 0.2 * Double(i)))
                let point = CGPoint(x: Double(x), y: y)
                if x == 13 {
                    wave.move(to: point)
                } else {
                    wave.addLine(to: point)
                }
            }
            canvas.stroke(
                wave, with: .color(i == 1 ? light : Beacon.blue), style: StrokeStyle(lineWidth: 3, lineCap: .round)
            )
        }
    }
}
