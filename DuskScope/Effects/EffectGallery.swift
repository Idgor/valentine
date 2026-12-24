import SwiftUI

struct EffectGallery: View {
    var additionalOnly = false
    let choose: (Effect) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let gap: CGFloat = width < 550 ? 11 : 16
            let columns = width < 600 ? 2 : 4
            let smallColumns = width < 550 ? 3 : width < 760 ? 4 : 6
            let heroWidth = (width - CGFloat(columns - 1) * gap) / CGFloat(columns)
            let heroHeight = min(heroWidth * 0.98, max(122, geometry.size.height * (columns == 2 ? 0.25 : 0.53)))
            ScrollView {
                VStack(spacing: 0) {
                    if !additionalOnly {
                        LazyVGrid(columns: grid(columns, gap), spacing: gap) {
                            ForEach(Effect.featured) { effect in
                                card(effect, featured: true)
                                    .frame(height: heroHeight)
                            }
                        }
                        HStack(spacing: 10) {
                            Text("More effects")
                                .font(.scopeDisplay(18))
                                .tracking(-0.45)
                                .accessibilityAddTraits(.isHeader)
                            Text(Effect.additional.count, format: .number)
                                .font(.caption.bold())
                                .foregroundStyle(Color.muted)
                                .padding(.vertical, 3).padding(.horizontal, 7)
                                .background(Color.surface, in: Capsule())
                            Spacer()
                        }
                        .padding(.top, 23)
                        .padding(.bottom, 13)
                    }
                    LazyVGrid(columns: grid(smallColumns, gap), spacing: gap) {
                        ForEach(Effect.additional) { effect in
                            card(effect, featured: false)
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                }
                .padding(.top, 5)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func grid(_ count: Int, _ spacing: CGFloat) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: spacing), count: count)
    }

    private func card(_ effect: Effect, featured: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: featured ? 22 : 16, style: .continuous)
        return Button {
            choose(effect)
        } label: {
            ZStack(alignment: .bottomLeading) {
                CoverArt(name: effect.artwork)
                LinearGradient(
                    colors: [.clear, .black.opacity(0.20), .black.opacity(0.92)],
                    startPoint: UnitPoint(x: 0.5, y: 0.42), endPoint: .bottom)
                HStack(spacing: 6) {
                    if featured {
                        effect.icon(size: 20)
                            .foregroundStyle(effect.color)
                    }
                    Text(effect.name)
                        .font(.scopeLabel(featured ? 20 : 15))
                        .tracking(featured ? -0.45 : -0.2)
                        .foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                .shadow(color: .black.opacity(0.75), radius: 4, y: 1)
                .padding(featured ? 14 : 10)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.15)))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(feedback: .selection))
        .accessibilityLabel(effect.name)
    }
}

struct EffectPicker: View {
    let choose: (Effect) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            EffectGallery(choose: choose)
                .padding(.horizontal, 16)
                .background(Color.canvas.ignoresSafeArea())
                .navigationTitle("Choose an effect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            TapFeedback.light.play()
                            dismiss()
                        }
                    }
                }
        }
    }
}
