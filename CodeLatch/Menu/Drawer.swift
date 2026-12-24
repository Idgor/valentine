import SwiftUI

struct Drawer<Content: View>: View {
    @Binding var isOpen: Bool
    @Binding var darkMode: Bool
    let show: (AppRoute) -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.2))) private var drag = DragState.idle

    private enum DragState {
        case idle
        case ignored
        case tracking(CGFloat)
    }

    private var progress: CGFloat {
        if case .tracking(let fraction) = drag { return fraction }
        return isOpen ? 1 : 0
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(368, proxy.size.width * 0.88)
            let distance = width + proxy.safeAreaInsets.leading
            ZStack(alignment: .leading) {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(!isOpen)
                    .accessibilityHidden(isOpen)
                Color.black.opacity(0.32 * progress)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { settle(false) }
                    .allowsHitTesting(isOpen)
                    .accessibilityHidden(true)
                SideMenu(darkMode: $darkMode, close: { settle(false) }) { route in
                    isOpen = false
                    show(route)
                }
                .frame(width: width)
                .background(Palette.canvas.ignoresSafeArea())
                .shadow(color: .black.opacity(0.12 * progress), radius: 20, x: 6)
                .offset(x: (progress - 1) * distance)
                .allowsHitTesting(isOpen)
                .accessibilityHidden(!isOpen)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
            .contentShape(Rectangle())
            .simultaneousGesture(pan(distance: distance))
        }
    }

    private func accepts(_ value: DragGesture.Value) -> Bool {
        let dx = value.translation.width
        let horizontal = abs(dx) > abs(value.translation.height) * 1.15
        return horizontal && (isOpen || (value.startLocation.x <= 38 && dx > 0))
    }

    private func fraction(_ value: DragGesture.Value, distance: CGFloat) -> CGFloat {
        let start: CGFloat = isOpen ? 1 : 0
        return min(1, max(0, start + value.translation.width / max(1, distance)))
    }

    private func pan(distance: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .updating($drag) { value, state, transaction in
                if case .ignored = state { return }
                if case .idle = state, !accepts(value) {
                    state = .ignored
                    return
                }
                transaction.animation = nil
                state = .tracking(fraction(value, distance: distance))
            }
            .onEnded { value in
                if case .ignored = drag { return }
                if case .idle = drag, !accepts(value) { return }
                let momentum = value.predictedEndTranslation.width - value.translation.width
                let projected = fraction(value, distance: distance) + min(0.45, max(-0.45, momentum / max(1, distance)))
                settle(projected >= 0.5)
            }
    }

    private func settle(_ open: Bool) {
        guard isOpen != open else { return }
        Haptics.tap()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            isOpen = open
        }
    }
}
