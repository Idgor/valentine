import SwiftUI

enum SectionTab: String, CaseIterable {
    case remove = "Remove BG"
    case eraser = "Eraser"
    case history = "History"
    case settings = "Settings"

    var symbol: String {
        switch self {
        case .remove: "photo.on.rectangle.angled"
        case .eraser: "eraser.fill"
        case .history: "clock.arrow.circlepath"
        case .settings: "gearshape.fill"
        }
    }
}

struct FloatingTabBar: View {
    @Binding var selection: SectionTab
    @Environment(\.accessibilityReduceMotion) private var reduced
    @GestureState private var fingerX: CGFloat?
    private let tabs = SectionTab.allCases
    private var animation: Animation? { reduced ? nil : .snappy(duration: 0.28, extraBounce: 0.04) }

    var body: some View {
        GeometryReader { geo in
            let cell = max(1, geo.size.width / CGFloat(tabs.count))
            let selected = tabs.firstIndex(of: selection) ?? 0
            let progress = fingerX.map { position(at: $0, cell: cell) } ?? CGFloat(selected)
            HStack(spacing: 0) {
                ForEach(tabs.indices, id: \.self) { index in
                    button(tabs[index], highlighted: index == Int(progress.rounded()))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient.blush)
                    .frame(width: cell)
                    .offset(x: progress * cell)
                    .allowsHitTesting(false)
            }
            .animation(animation, value: selection)
            .animation(fingerX == nil ? animation : nil, value: fingerX == nil)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 7)
                    .updating($fingerX) { event, x, transaction in
                        transaction.animation = nil
                        x = event.location.x
                    }
                    .onEnded { event in
                        let index = Int(position(at: event.location.x, cell: cell).rounded())
                        select(tabs[index])
                    }
            )
        }
        .frame(height: 55)
        .padding(6)
        .frame(maxWidth: 500)
        .background(Color.panel, in: Capsule())
        .overlay(Capsule().stroke(Color.rose.opacity(0.09)).allowsHitTesting(false))
        .shadow(color: .ink.opacity(0.12), radius: 16, y: 6)
        .shadow(color: .rose.opacity(0.07), radius: 5, y: 1)
        .padding(.horizontal, 16)
        .padding(.top, 15)
        .padding(.bottom, 3)
    }

    private func button(_ tab: SectionTab, highlighted: Bool) -> some View {
        Button {
            select(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 23)
                Text(tab.rawValue)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(highlighted ? Color.ink : .secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }

    private func position(at x: CGFloat, cell: CGFloat) -> CGFloat {
        min(CGFloat(tabs.count - 1), max(0, x / cell - 0.5))
    }

    private func select(_ tab: SectionTab) {
        guard selection != tab else { return }
        selection = tab
    }
}
