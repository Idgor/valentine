import SwiftUI

struct ReviewStack: View {
    let scale: CGFloat
    let accessible: Bool
    private var compact: Bool { scale < 0.85 && !accessible }

    var body: some View {
        VStack(spacing: compact ? 6 : 11 * scale) {
            card(
                0, name: "Mia", title: "Ready to list",
                body: "I put my bags on white and saved the photos for my shop")
            card(
                1, name: "Leo", title: "Clean edges",
                body: "I used Restore to bring back a few curls in my profile photo")
            card(
                2, name: "June", title: "A clear view",
                body: "I brushed out a passerby without cropping the beach")
        }
    }

    private func card(_ index: Int, name: String, title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 6 * scale) {
            HStack(spacing: 8 * scale) {
                Image("Avatar\(index)")
                    .resizable().scaledToFill()
                    .frame(width: 34 * scale, height: 34 * scale)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(accessible ? .headline : .system(size: 16 * scale, weight: .bold))
                    Text(name).font(accessible ? .subheadline : .system(size: 13 * scale))
                        .foregroundStyle(Color.secondaryText)
                }
                Spacer(minLength: 2)
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { _ in
                        Image(systemName: "star.fill")
                    }
                }
                .foregroundStyle(Color(rgb: 0xE99528))
                .font(.system(size: 12 * scale))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("5 stars")
            }
            Text(body)
                .font(accessible ? .body : .system(size: max(13, 15 * scale)))
                .foregroundStyle(Color.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, compact ? 5 : 11 * scale)
        .padding(.horizontal, 16 * scale)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.rose.opacity(0.10)))
        .shadow(color: .ink.opacity(0.06), radius: 10, y: 4)
    }
}
