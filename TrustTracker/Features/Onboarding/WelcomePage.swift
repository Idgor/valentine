import SwiftUI

enum WelcomePage: Int, CaseIterable {
    case cutout, background, eraser, reviews

    var scene: DemoScene? {
        switch self {
        case .cutout: .cutout
        case .background: .background
        case .eraser: .eraser
        case .reviews: nil
        }
    }

    var title: String {
        switch self {
        case .cutout: "Remove backgrounds\ninstantly"
        case .background: "New look\nin a tap"
        case .eraser: "Erase and\nenhance"
        case .reviews: "Small edits,\nbig difference"
        }
    }

    var lines: (String, String) {
        switch self {
        case .cutout: ("Pick a photo and get a clean", "cut-out in a second")
        case .background: ("Keep it transparent, add a color", "or choose a new background")
        case .eraser: ("Remove unwanted people and", "objects and upscale your photos")
        case .reviews: ("From product listings to profile photos,", "see how people use TrustTracker")
        }
    }
}
