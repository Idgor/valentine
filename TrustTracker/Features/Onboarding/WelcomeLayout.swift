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

private struct CutReveal: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let shadowOutset: CGFloat = 96
        content
            .padding(.vertical, shadowOutset)
            .mask {
                GeometryReader { geo in
                    Rectangle().frame(width: geo.size.width * progress)
                }
            }
            .padding(.vertical, -shadowOutset)
            .overlay {
                GeometryReader { geo in
                    if progress > 0 && progress < 1 {
                        Capsule().fill(Color.rose).frame(width: 2)
                            .shadow(color: .rose, radius: 6)
                            .offset(x: geo.size.width * progress)
                    }
                }
            }
    }
}

extension AnyTransition {
    static var cutReveal: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: CutReveal(progress: 0), identity: CutReveal(progress: 1)),
            removal: .opacity)
    }
}
