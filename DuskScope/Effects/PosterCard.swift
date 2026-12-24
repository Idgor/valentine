import SwiftUI

struct PosterCard: View {
    let effect: Effect
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let height = proxy.size.height
                let shape = RoundedRectangle(cornerRadius: min(width * 0.043, height * 0.14))
                let arrow = min(width * 0.084, height * 0.23)
                ZStack(alignment: .leading) {
                    posterColor
                        .overlay(alignment: .trailing) {
                            CoverArt(name: "Poster" + effect.rawValue)
                                .frame(width: width * 0.5)
                                .mask {
                                    LinearGradient(
                                        colors: [.clear, .white], startPoint: .leading,
                                        endPoint: UnitPoint(x: 0.24, y: 0.5))
                                }
                        }
                    title(width: width, height: height)
                        .padding(.leading, width * 0.047)
                    ScopeGlyph.next.image(arrow * 0.78)
                        .rotationEffect(.degrees(-45))
                        .frame(width: arrow, height: arrow)
                        .overlay(Circle().strokeBorder(.black, lineWidth: arrow * 0.045))
                        .padding(.leading, width * 0.043)
                        .padding(.bottom, height * 0.066)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .foregroundStyle(.black)
                .clipShape(shape)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(effect.name)
        .accessibilityHint("Open camera with this effect")
    }

    private var posterColor: Color {
        switch effect {
        case .night: Color(red: 0.71, green: 0.98, blue: 0.03)
        case .thermal: Color(red: 0.99, green: 0.46, blue: 0.035)
        case .lidar: Color(red: 0.21, green: 0.80, blue: 0.98)
        case .ultraviolet: Color(red: 0.76, green: 0.42, blue: 0.97)
        default: effect.color
        }
    }

    @ViewBuilder
    private func title(width: CGFloat, height: CGFloat) -> some View {
        if effect == .night {
            VStack(alignment: .leading, spacing: 0) {
                Text("Night").frame(height: height * 0.34)
                Text("Vision").frame(height: height * 0.34)
            }
            .font(.custom("Anton-Regular", fixedSize: min(width * 0.129, height * 0.304)))
            .scaleEffect(x: 1.3, y: 1, anchor: .leading)
            .offset(y: -height * 0.100)
        } else {
            Text(effect.name)
                .font(.custom("Anton-Regular", fixedSize: min(width * 0.144, height * 0.405)))
                .scaleEffect(x: effect == .lidar ? 1.2 : 1.03, y: 1, anchor: .leading)
                .offset(y: -height * 0.067)
        }
    }
}
