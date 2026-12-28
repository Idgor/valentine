import SwiftUI

extension Font {
    static func scopeDisplay(_ size: CGFloat) -> Font {
        .custom("Unbounded-SemiBold", size: size, relativeTo: .title2)
    }

    static func scopeLabel(_ size: CGFloat) -> Font {
        .custom("SpaceGrotesk-Bold", size: size, relativeTo: .headline)
    }

    static func scopeText(_ size: CGFloat) -> Font {
        .custom("SpaceGrotesk-Medium", size: size, relativeTo: .body)
    }
}

enum ScopeGlyph: String {
    case heat = "Heat"
    case moon = "Nocturne"
    case lidar = "PointCloud"
    case uv = "Blacklight"
    case camera = "Capture"
    case shutter = "Shutter"
    case tray = "Tray"
    case gear = "Gear"
    case upload = "Upload"
    case history = "Timeline"
    case settings = "Tune"
    case chevron = "Chevron"
    case privacy = "Privacy"
    case terms = "Terms"
    case support = "Support"
    case next = "Next"
    case back = "Back"
    case close = "Close"
    case star = "Spark"
    case trash = "Trash"
    case compare = "Compare"
    case flip = "Flip"
    case flash = "Flash"
    case noFlash = "NoFlash"

    func image(_ size: CGFloat) -> some View {
        Image("Glyph" + rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

extension Effect {
    @ViewBuilder
    func icon(size: CGFloat) -> some View {
        switch self {
        case .night: ScopeGlyph.moon.image(size)
        case .thermal: ScopeGlyph.heat.image(size)
        case .lidar: ScopeGlyph.lidar.image(size)
        case .ultraviolet: ScopeGlyph.uv.image(size)
        default: Image(systemName: symbol).font(.system(size: size * 0.8, weight: .semibold))
        }
    }
}
