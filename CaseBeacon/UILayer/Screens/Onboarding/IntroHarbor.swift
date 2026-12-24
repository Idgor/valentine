import SwiftUI

struct IntroHarbor: View {
  let sweep: CGFloat

  var body: some View {
    Canvas { context, _ in
      func polygon(_ points: [CGPoint]) -> Path {
        Path { path in
          path.addLines(points)
          path.closeSubpath()
        }
      }

      context.fill(
        Path(ellipseIn: CGRect(x: 234, y: 68, width: 89, height: 89)), with: .color(Beacon.gold))
      context.drawLayer { light in
        light.translateBy(x: 252, y: 104)
        light.rotate(by: .degrees(23 - 55 * Double(sweep)))
        light.fill(
          polygon([
            CGPoint(x: 0, y: -2), CGPoint(x: -64, y: -13),
            CGPoint(x: -64, y: 13), CGPoint(x: 0, y: 2),
          ]), with: .color(.white))
      }
      context.fill(
        polygon([
          CGPoint(x: 243, y: 111), CGPoint(x: 268, y: 111),
          CGPoint(x: 286, y: 237), CGPoint(x: 225, y: 237),
        ]), with: .color(.white))
      context.fill(
        polygon([
          CGPoint(x: 239, y: 138), CGPoint(x: 274, y: 151),
          CGPoint(x: 278, y: 180), CGPoint(x: 235, y: 164),
        ]), with: .color(Beacon.red))
      context.fill(Path(CGRect(x: 235, y: 113, width: 41, height: 8)), with: .color(Beacon.blue))
      let lens = Path(CGRect(x: 243, y: 94, width: 25, height: 19))
      context.fill(lens, with: .color(.white))
      context.stroke(lens, with: .color(Beacon.blue), lineWidth: 3)
      context.fill(
        polygon([
          CGPoint(x: 234, y: 94), CGPoint(x: 255, y: 73), CGPoint(x: 277, y: 94),
        ]), with: .color(Beacon.blue))
      context.fill(
        Path(roundedRect: CGRect(x: 249, y: 202, width: 13, height: 31), cornerRadius: 6),
        with: .color(Beacon.navy))
      for index in 0..<3 {
        var wave = Path()
        for x in stride(from: 0, through: 340, by: 2) {
          let angle = Double(x) / 17 + Double(index) * 0.8 - Double(sweep) * 1.6
          let y = 231 + 10 * Double(index) + 4 * sin(angle)
          let point = CGPoint(x: Double(x), y: y)
          if x == 0 { wave.move(to: point) } else { wave.addLine(to: point) }
        }
        wave.addLine(to: CGPoint(x: 340, y: 264))
        wave.addLine(to: CGPoint(x: 0, y: 264))
        wave.closeSubpath()
        context.fill(wave, with: .color([Beacon.blue, Beacon.muted, Beacon.navy][index]))
      }
    }
  }
}
