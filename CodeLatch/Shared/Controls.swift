import SwiftUI

struct BlueButtonStyle: ButtonStyle {
    var height: CGFloat = 54
    var secondary = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(secondary ? Palette.accent : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: height)
            .background {
                if secondary {
                    Palette.tint
                } else {
                    Palette.action
                }
            }
            .clipShape(.rect(cornerRadius: Palette.corner))
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.48)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

struct IconAction: View {
    let symbol: String
    let label: String
    var filled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(filled ? .white : Palette.ink)
                .frame(width: 42, height: 42)
                .background(filled ? Palette.blue : Palette.card, in: .rect(cornerRadius: 13))
                .overlay {
                    RoundedRectangle(cornerRadius: 13).strokeBorder(filled ? .clear : Palette.line)
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct OptionStrip<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    var symbol: ((Value) -> String)?
    let title: (Value) -> String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator

    var body: some View {
        let layout =
            typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
        layout {
            ForEach(options, id: \.self) { value in
                let selected = selection == value
                Button {
                    selection = value
                } label: {
                    HStack(spacing: 6) {
                        if let symbol {
                            Image(systemName: symbol(value)).accessibilityHidden(true)
                        }
                        Text(title(value))
                            .lineLimit(1)
                            .minimumScaleFactor(0.76)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(selected ? Palette.accent : Palette.muted)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Palette.card)
                                .shadow(color: .black.opacity(0.045), radius: 2, y: 1)
                                .matchedGeometryEffect(id: "selection", in: indicator)
                                .transition(.identity)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Palette.line.opacity(0.68), in: .rect(cornerRadius: 14))
        .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
