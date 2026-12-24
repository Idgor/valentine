import SwiftUI
import UIKit

extension Color {
    static let canvas = Color(red: 12 / 255, green: 8 / 255, blue: 25 / 255)
    static let surface = Color(red: 0.135, green: 0.103, blue: 0.213)
    static let muted = Color(red: 0.76, green: 0.73, blue: 0.83)
    static let heatAccent = Color(red: 1, green: 0.63, blue: 0.20)
    static let heatViolet = Color(red: 0.36, green: 0.12, blue: 0.82)
    static let heatPink = Color(red: 0.95, green: 0.07, blue: 0.49)
}

extension LinearGradient {
    static let thermalSpectrum = LinearGradient(
        colors: [.indigo, .heatViolet, .heatPink, .red, .heatAccent, .yellow], startPoint: .leading, endPoint: .trailing
    )
    static let thermalButton = LinearGradient(
        colors: [.heatViolet, Color(red: 0.76, green: 0.04, blue: 0.44), Color(red: 0.87, green: 0.24, blue: 0.055)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct ScopeButton: View {
    let symbol: ScopeGlyph
    let label: String
    var tint: Color = .white
    var feedback: TapFeedback = .light
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            symbol.image(23)
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.1)))
                .padding(4)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(feedback: feedback))
        .accessibilityLabel(label)
    }
}

enum TapFeedback {
    case light, selection, shutter, none

    @MainActor
    func play() {
        switch self {
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.65)
        case .selection:
            UISelectionFeedbackGenerator().selectionChanged()
        case .shutter:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .none:
            break
        }
    }
}

struct PressStyle: PrimitiveButtonStyle {
    var feedback: TapFeedback = .light

    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role) {
            feedback.play()
            configuration.trigger()
        } label: {
            configuration.label
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressAppearance())
    }
}

private struct PressAppearance: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.scopeLabel(17))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(LinearGradient.thermalButton, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct CoverArt: View {
    let name: String
    var alignment: Alignment = .center

    var body: some View {
        Color.clear.overlay(alignment: alignment) {
            Image(name).resizable().scaledToFill().allowsHitTesting(false)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct FocusCorners: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let leg = min(26, min(rect.height, rect.width) / 5)
        for x in [rect.minX, rect.maxX] {
            for y in [rect.minY, rect.maxY] {
                let dx = x == rect.minX ? leg : -leg
                let dy = y == rect.minY ? leg : -leg
                path.move(to: CGPoint(x: x + dx, y: y))
                path.addLine(to: CGPoint(x: x + dx * 0.45, y: y))
                path.addQuadCurve(to: CGPoint(x: x, y: y + dy * 0.45), control: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y + dy))
            }
        }
        return path
    }
}

extension View {
    func focusFrame(_ color: Color = .heatAccent) -> some View {
        overlay {
            FocusCorners().stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
    }
}
