import SwiftUI

enum SectionTab: String, CaseIterable {
    case analytics = "Analytics"
    case studio = "Studio"
    case chat = "Chat"
    case settings = "Settings"

    var symbol: String {
        switch self {
        case .analytics: "chart.bar.fill"
        case .studio: "sparkles"
        case .chat: "ellipsis.bubble.fill"
        case .settings: "gearshape.fill"
        }
    }
}

struct FloatingTabBar: View {
    @Binding var selection: SectionTab
    @Environment(\.accessibilityReduceMotion) private var reduced
    @GestureState private var fingerX: CGFloat?
    private let tabs = SectionTab.allCases
    static let height: CGFloat = 62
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
            .overlay(alignment: .topLeading) {
                Capsule()
                    .fill(Color.rose)
                    .frame(width: cell - 4, height: 3)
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
        .frame(height: Self.height)
        .background(Color.panel.ignoresSafeArea(edges: .bottom))
        .shadow(color: .ink.opacity(0.045), radius: 10, y: -4)
    }

    private func button(_ tab: SectionTab, highlighted: Bool) -> some View {
        Button {
            select(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 21, weight: .medium))
                    .frame(height: 23)
                Text(tab.rawValue)
                    .font(.system(size: 12, weight: highlighted ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(highlighted ? Color.rose : Color.tabLabel)
            .padding(.top, 5)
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
