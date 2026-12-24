import SwiftUI

struct ChatWelcome: View {
    let choose: (String) -> Void

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            ScrollView(showsIndicators: false) {
                VStack(spacing: height < 440 ? 18 : 30) {
                    VStack(spacing: 8) {
                        if height > 350 {
                            let scale = min(1, (height - 260) / 200)
                            artwork
                                .scaleEffect(scale)
                                .frame(height: 148 * scale)
                                .padding(.bottom, 8)
                        }
                        Text("How can I help?")
                            .font(.system(size: 27, weight: .bold))
                            .tracking(-0.6)
                        Text("I’m your AI guide to the app.")
                            .font(.subheadline)
                            .foregroundStyle(Color.secondaryText)
                    }
                    .multilineTextAlignment(.center)
                    VStack(spacing: 11) {
                        suggestion("What are mutual followers?", icon: "person.2.fill")
                        suggestion("How can I erase an object?", icon: "eraser.fill")
                        suggestion("Where are my edits saved?", icon: "clock.arrow.circlepath")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var artwork: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.rose.opacity(0.09), lineWidth: 1.5)
            Circle()
                .fill(Color.rose.opacity(0.075))
                .padding(10)
            ZStack {
                Image(systemName: "bubble.left.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 92)
                    .foregroundStyle(Color.rose)
                    .shadow(color: .rose.opacity(0.22), radius: 9, y: 8)
                Image(systemName: "sparkles")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(.white)
                    .offset(y: -6)
            }
            .rotationEffect(.degrees(-7))
            Image(systemName: "sparkle")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.rose)
                .offset(x: 62, y: -43)
            Image(systemName: "sparkle")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.rose)
                .offset(x: -68, y: 24)
            Circle().fill(Color.rose.opacity(0.45)).frame(width: 7, height: 7).offset(x: -64, y: -42)
            Circle().fill(Color.rose.opacity(0.45)).frame(width: 6, height: 6).offset(x: 54, y: 54)
        }
        .frame(width: 148, height: 148)
        .accessibilityHidden(true)
    }

    private func suggestion(_ question: String, icon: String) -> some View {
        Button {
            choose(question)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.rose)
                    .frame(width: 36, height: 36)
                    .background(Color.control, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                Text(question)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.down.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.secondaryText)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 11)
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 19))
            .shadow(color: Color.ink.opacity(0.045), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Puts this question in the message field")
    }
}
