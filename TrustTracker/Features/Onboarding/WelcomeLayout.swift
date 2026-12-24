import SwiftUI

struct WelcomeLayout {
    let scale: CGFloat
    let hero: CGFloat
    let gap: CGFloat
    let footer: CGFloat
    let scroll: Bool

    init(size: CGSize, accessible: Bool) {
        let factor = min(1.16, max(0.82, min(size.height / 765, size.width / 375)))
        scale = factor
        gap = 24 * factor
        footer = max(44, 49 * factor)
        let text = (10 + 14 + 78 + 9 + 50 + 18) * factor
        let actions = (12 + 56) * factor + footer
        let available = size.height - text - actions - gap
        scroll = accessible || available < 242
        hero = scroll ? 245 : available
    }
}
