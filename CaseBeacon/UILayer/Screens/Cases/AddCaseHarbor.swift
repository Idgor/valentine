import SwiftUI

/// The beam turns toward the field when it has focus or contains a complete number.
struct AddCaseHarbor: View {
    let highlight: Bool
    let enterNumber: () -> Void
    let cancel: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let showTower = typeSize <= .xLarge
        VStack(alignment: .leading, spacing: 0) {
            Button(action: cancel) {
                Text("Cancel").font(.body.weight(.medium))
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 22)
            .padding(.top, 10)

            HStack(alignment: .bottom, spacing: 8) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Add a case").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("Use the number at the top of your USCIS notice.")
                        .lineSpacing(2)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 22)
                .padding(.trailing, showTower ? 0 : 22)
                .padding(.bottom, 54)
                if showTower {
                    Button(action: enterNumber) {
                        Color.clear.frame(width: 146, height: 152).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Enter receipt number")
                }
            }
        }
        .frame(maxWidth: 534)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .background {
            HarborScene(phase: highlight ? 1 : 0, tower: showTower)
                .animation(reduced ? nil : .easeInOut(duration: 0.28), value: highlight)
                .accessibilityHidden(true)
        }
        .background(Beacon.navy.ignoresSafeArea(edges: .top))
    }
}

private struct HarborScene: View, Animatable {
    var phase: CGFloat
    let tower: Bool

    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }

    var body: some View {
        Canvas { canvas, size in
            if tower {
                var light = canvas
                let right = min(size.width, size.width / 2 + 267)
                light.translateBy(x: right - 393, y: size.height - 206)
                drawTower(in: &light)
            }
            for (index, color) in [Beacon.blue, Beacon.muted, Color.white].enumerated() {
                var wave = Path()
                wave.move(to: CGPoint(x: 0, y: size.height))
                for x in stride(from: CGFloat.zero, through: size.width + 2, by: 2) {
                    let offset = sin(x / 20 + CGFloat(index) * 0.85 - phase * 1.25)
                    let y = size.height - 28 + CGFloat(index) * 9 + 4 * offset
                    wave.addLine(to: CGPoint(x: x, y: y))
                }
                wave.addLine(to: CGPoint(x: size.width, y: size.height))
                wave.closeSubpath()
                canvas.fill(wave, with: .color(color))
            }
        }
    }

    private func drawTower(in context: inout GraphicsContext) {
        func polygon(_ points: [CGPoint]) -> Path {
            Path { path in
                path.addLines(points)
                path.closeSubpath()
            }
        }
        context.fill(Path(ellipseIn: CGRect(x: 293, y: 65, width: 83, height: 83)), with: .color(Beacon.gold))
        let beam = 87 + 28 * phase
        let ray = polygon([
            CGPoint(x: 312, y: 94), CGPoint(x: 247, y: beam - 12),
            CGPoint(x: 247, y: beam + 12), CGPoint(x: 312, y: 98),
        ])
        context.fill(ray, with: .color(.white))
        let body = polygon([
            CGPoint(x: 306, y: 103), CGPoint(x: 328, y: 103),
            CGPoint(x: 341, y: 188), CGPoint(x: 293, y: 188),
        ])
        context.fill(body, with: .color(.white))
        let stripe = polygon([
            CGPoint(x: 303, y: 122), CGPoint(x: 333, y: 134),
            CGPoint(x: 336, y: 152), CGPoint(x: 300, y: 139),
        ])
        context.fill(stripe, with: .color(Beacon.red))
        context.fill(Path(CGRect(x: 299, y: 102, width: 36, height: 7)), with: .color(Beacon.blue))
        context.fill(Path(CGRect(x: 305, y: 86, width: 24, height: 17)), with: .color(Beacon.blue))
        context.fill(Path(CGRect(x: 308, y: 89, width: 18, height: 13)), with: .color(.white))
        let roof = polygon([CGPoint(x: 298, y: 87), CGPoint(x: 317, y: 69), CGPoint(x: 336, y: 87)])
        context.fill(roof, with: .color(Beacon.blue))
        let door = Path(roundedRect: CGRect(x: 311, y: 162, width: 12, height: 29), cornerRadius: 6)
        context.fill(door, with: .color(Beacon.navy))
    }
}
