import SwiftUI

enum BeaconTab: String, CaseIterable {
    case cases = "Cases"
    case tools = "Tools"
    case calendar = "Calendar"
    case assistant = "Assistant"
    case settings = "Settings"

    var symbol: String {
        switch self {
        case .cases: "folder"
        case .tools: "square.grid.2x2"
        case .calendar: "calendar"
        case .assistant: "bubble.left"
        case .settings: "gearshape"
        }
    }
}

struct BeaconNavigation: View {
    @Binding var selection: BeaconTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(BeaconTab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .symbolVariant(selected ? .fill : .none)
                            .font(.system(size: 21, weight: selected ? .semibold : .regular))
                            .frame(height: 25)
                        Text(tab.rawValue)
                            .font(.caption2.weight(selected ? .bold : .medium))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Beacon.navy : Beacon.muted)
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .contentShape(Rectangle())
                    .overlay(alignment: .top) {
                        if selected {
                            Rectangle().fill(Beacon.navy).frame(width: 36, height: 3)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("tab.\(tab.rawValue)")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .frame(maxWidth: 740)
        .frame(maxWidth: .infinity)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider() }
    }
}

struct BeaconSection<Content: View>: View {
    let title: String
    @ViewBuilder let rows: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.title3.bold()).padding(.bottom, 10).accessibilityAddTraits(.isHeader)
            Divider()
            rows()
        }.buttonStyle(.plain)
    }
}

struct BeaconRow: View {
    let title: String
    let symbol: String
    var external = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .frame(width: 26)
                .foregroundStyle(Beacon.muted)
            Text(title).font(.body.weight(.medium)).foregroundStyle(Beacon.ink)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 6)
            Image(systemName: external ? "arrow.up.right" : "chevron.right")
                .font(.footnote.bold()).foregroundStyle(Beacon.muted)
        }
        .padding(.vertical, 10)
        .frame(minHeight: 56)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
