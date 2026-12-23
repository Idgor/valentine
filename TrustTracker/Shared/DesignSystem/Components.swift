import SwiftUI

struct MainAction: View {
    let title: String
    var icon: String?
    var height: CGFloat = 56
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon {
                    Image(systemName: icon)
                }
                Text(title).contentTransition(.opacity)
            }
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(LinearGradient.action, in: Capsule())
            .shadow(color: .rose.opacity(0.18), radius: 10, y: 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.6)
    }
}

struct Checkerboard: View {
    var tile: CGFloat = 13

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.fill(Path(bounds), with: .color(Color(rgb: 0xF4F5F9)))
            var cells = Path()
            for row in 0..<Int(ceil(size.height / tile)) {
                for column in stride(from: row % 2, to: Int(ceil(size.width / tile)), by: 2) {
                    cells.addRect(
                        CGRect(
                            x: CGFloat(column) * tile, y: CGFloat(row) * tile,
                            width: tile, height: tile))
                }
            }
            context.fill(cells, with: .color(Color(rgb: 0xCBD0DA)))
        }
        .accessibilityHidden(true)
    }
}

struct Spinner: View {
    var label: String?

    var body: some View {
        ZStack {
            Color.ink.opacity(0.32).ignoresSafeArea()
            VStack(spacing: 14) {
                ProgressView().tint(.rose).controlSize(.large)
                if let label {
                    Text(label).font(.headline)
                }
            }
            .padding(26)
            .foregroundStyle(Color.ink)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 22))
        }
        .accessibilityAddTraits(.isModal)
    }
}

struct PageHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 31, weight: .bold))
            .tracking(-0.8)
            .lineLimit(1)
            .minimumScaleFactor(0.76)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 18)
            .padding(.bottom, 4)
    }
}
