import SwiftUI

enum Beacon {
    static let navy = Color(red: 20 / 255, green: 51 / 255, blue: 107 / 255)
    static let blue = Color(red: 16 / 255, green: 109 / 255, blue: 169 / 255)
    static let ink = Color(red: 0, green: 40 / 255, blue: 65 / 255)
    static let muted = Color(red: 52 / 255, green: 85 / 255, blue: 142 / 255)
    static let gold = Color(red: 1, green: 168 / 255, blue: 67 / 255)
    static let red = Color(red: 246 / 255, green: 89 / 255, blue: 89 / 255)
    static let paper = Color(uiColor: .systemGray6)
}

struct BeaconPage<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22, content: content)
                .frame(maxWidth: 680, alignment: .leading)
                .padding(20)
                .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

struct BeaconPanel<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14, content: content)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.white)
            .tint(.white)
            .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct PrimaryAction: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(.white)
            .background(
                configuration.isPressed ? Beacon.muted : Beacon.navy, in: RoundedRectangle(cornerRadius: 16)
            )
            .opacity(enabled ? 1 : 0.55)
    }
}

struct PriorityLabel: View {
    let priority: Priority

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(String(describing: priority).capitalized)
        }
        .font(.subheadline.weight(.medium))
        .accessibilityElement(children: .combine)
        .accessibilityValue("priority")
    }

    private var color: Color {
        switch priority {
        case .high: Beacon.red
        case .medium: Beacon.gold
        case .low: Beacon.navy
        }
    }
}

struct BeaconEmpty: View {
    let title: String
    let symbol: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            BeaconArt(symbol: symbol)
                .frame(width: 168, height: 110)
            Text(title).font(.title3.bold())
            if let message {
                Text(message).foregroundStyle(Beacon.muted).font(.subheadline)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }
}
