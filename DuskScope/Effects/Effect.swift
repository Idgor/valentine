import SwiftUI

enum Effect: String, CaseIterable, Identifiable, Sendable {
    case night = "Night"
    case thermal = "Thermal"
    case lidar = "LiDAR"
    case ultraviolet = "UVLight"
    case xray = "XRay"
    case blur = "Blur"
    case pixel = "Pixel"
    case halftone = "Halftone"
    case dotScreen = "DotScreen"
    case neon = "Neon"
    case whiteHot = "WhiteHot"
    case iron = "Iron"
    case comic = "Comic"
    case crystal = "Crystal"
    case sketch = "Sketch"
    case poster = "Poster"
    case bloom = "Bloom"
    case twirl = "Twirl"
    case kaleidoscope = "Kaleidoscope"
    case infrared = "Infrared"
    case negative = "Negative"
    case prism = "Prism"

    static let featured: [Self] = [.night, .thermal, .lidar, .ultraviolet]
    static let additional = allCases.filter { !featured.contains($0) }

    var id: Self { self }

    var name: String {
        switch self {
        case .night: "Night Vision"
        case .ultraviolet: "UV Light"
        case .whiteHot: "White-hot"
        case .xray: "X-Ray"
        case .dotScreen: "Dot Screen"
        default: rawValue
        }
    }

    var artwork: String {
        switch self {
        case .night: "Owl"
        case .thermal: "Tiger"
        default: rawValue
        }
    }

    var symbol: String {
        switch self {
        case .night: "moon.stars.fill"
        case .thermal: "flame.fill"
        case .lidar: "viewfinder.circle"
        case .ultraviolet: "sun.max.fill"
        case .whiteHot: "circle.lefthalf.filled"
        case .neon: "bolt.fill"
        case .iron: "mountain.2.fill"
        case .xray: "waveform.path.ecg"
        case .blur: "drop.fill"
        case .pixel: "square.grid.3x3.fill"
        case .halftone: "circle.grid.cross.fill"
        case .dotScreen: "circle.grid.3x3.fill"
        case .comic: "bubble.left.fill"
        case .crystal: "diamond.fill"
        case .sketch: "pencil.tip"
        case .poster: "square.stack.3d.up.fill"
        case .bloom: "sparkles"
        case .twirl: "hurricane"
        case .kaleidoscope: "camera.macro"
        case .infrared: "sun.haze.fill"
        case .negative: "circle.righthalf.filled"
        case .prism: "triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .night: Color(red: 0.655, green: 1, blue: 0.32)
        case .thermal, .iron, .poster, .blur: .heatAccent
        case .ultraviolet, .kaleidoscope, .crystal: Color(red: 0.82, green: 0.54, blue: 1)
        case .lidar, .xray, .pixel: .cyan
        case .neon, .prism, .bloom, .infrared: Color(red: 1, green: 0.43, blue: 0.73)
        default: .white
        }
    }
}
