import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(
            .sRGB, red: Double(rgb >> 16 & 255) / 255,
            green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static let canvasBase = Color(rgb: 0xFFFAFC)
    static let workspace = Color(rgb: 0xFCF5F8)
    static let panel = Color.white
    static let control = Color(rgb: 0xFCE4EE)
    static let rose = Color("AccentColor")
    static let selectionTint = rose.opacity(0.56)
    static let ink = Color(rgb: 0x241C21)
    static let secondaryText = Color(rgb: 0x6E6369)
    static let tabLabel = Color(rgb: 0x736A70)
}
