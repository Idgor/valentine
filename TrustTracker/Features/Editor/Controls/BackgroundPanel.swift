import SwiftUI

struct BackgroundPanel: View {
    let selected: Backplate
    let choose: (Backplate) -> Void
    @State private var custom = Color.rose

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                choose(.transparent)
            } label: {
                HStack(spacing: 9) {
                    Checkerboard(tile: 6)
                        .frame(width: 26, height: 26)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    Text("Transparent").font(.subheadline.weight(.medium))
                    Spacer()
                    if selected == .transparent {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.rose)
                    }
                }
                .frame(height: 34)
                .padding(.horizontal, 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected == .transparent ? .isSelected : [])
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(Backplate.swatches.indices, id: \.self) { index in
                        let rgb = Backplate.swatches[index]
                        Button {
                            choose(.color(rgb))
                        } label: {
                            Circle().fill(Color(rgb: rgb))
                                .frame(width: 31, height: 31)
                                .overlay(Circle().stroke(Color.ink.opacity(0.15)))
                                .padding(3)
                                .overlay(
                                    Circle().stroke(selected == .color(rgb) ? Color.rose : .clear, lineWidth: 2)
                                )
                                .frame(width: 40, height: 40)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel(Backplate.names[index])
                        .accessibilityAddTraits(selected == .color(rgb) ? .isSelected : [])
                    }
                    ColorPicker("Custom color", selection: $custom, supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 39, height: 39)
                        .overlay {
                            Image(systemName: "plus").font(.system(size: 13, weight: .heavy))
                                .foregroundStyle(.white).shadow(radius: 2).allowsHitTesting(false)
                        }
                        .onChange(of: custom) { _, color in
                            let components = color.resolve(in: EnvironmentValues())
                            func value(_ channel: Float) -> Int {
                                Int((min(1, max(0, channel)) * 255).rounded())
                            }
                            choose(
                                .color(
                                    value(components.red) << 16 | value(components.green) << 8
                                        | value(components.blue)))
                        }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 14) {
                    ForEach(Backplate.categories.indices, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 7) {
                            Text(Backplate.categories[group])
                                .font(.caption.weight(.semibold)).foregroundStyle(Color.secondaryText)
                            HStack(spacing: 8) {
                                ForEach(0..<Backplate.perCategory, id: \.self) { offset in
                                    swatch(group * Backplate.perCategory + offset)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .frame(height: 86)
        }
    }

    private func swatch(_ index: Int) -> some View {
        let value = Backplate.picture(index)
        let category = Backplate.categories[index / Backplate.perCategory]
        return Button {
            choose(value)
        } label: {
            Image("Swatch\(index)").resizable().frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12).strokeBorder(
                        selected == value ? Color.rose : .clear, lineWidth: 3))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == value ? .isSelected : [])
        .accessibilityLabel("\(category) \(index % Backplate.perCategory + 1)")
    }
}
