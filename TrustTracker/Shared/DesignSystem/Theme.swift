import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(
            .sRGB, red: Double(rgb >> 16 & 255) / 255,
            green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static let canvasBase = Color(rgb: 0xFFFAFC)
    static let panel = Color.white
    static let control = Color(rgb: 0xFCEAF2)
    static let rose = Color(rgb: 0xCB236C)
    static let selectionTint = Color(rgb: 0x06D6BC).opacity(0.56)
    static let ink = Color(rgb: 0x302333)
    static let secondaryText = Color(rgb: 0x756472)
}

extension LinearGradient {
    static let blush = LinearGradient(
        colors: [Color(rgb: 0xFFE3AC), Color(rgb: 0xFFD2BE), Color(rgb: 0xFFC8E3), Color(rgb: 0xDEC9FF)],
        startPoint: .bottomLeading, endPoint: .topTrailing)
    static let action = LinearGradient(
        stops: [
            .init(color: Color(rgb: 0xFFAC39), location: 0),
            .init(color: Color(rgb: 0xF65A37), location: 0.20),
            .init(color: Color(rgb: 0xCC216D), location: 0.44),
            .init(color: Color(rgb: 0xB326A3), location: 0.70),
            .init(color: Color(rgb: 0x7541DC), location: 1),
        ], startPoint: .bottomLeading, endPoint: .topTrailing)
}

struct AppBackground: View {
    var body: some View {
        Color.canvasBase
            .overlay {
                LinearGradient.blush.opacity(0.65)
                    .mask(LinearGradient(colors: [.white, .clear, .clear], startPoint: .top, endPoint: .bottom))
            }
            .ignoresSafeArea()
    }
}
