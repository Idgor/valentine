import SwiftUI

struct ConnectionCards: View {
    let snapshot: AudienceSnapshot

    var body: some View {
        VStack(spacing: 16) {
            direction(.notFollowing, avatar: "Avatar2", arrow: "arrow.right")
                .rotationEffect(.degrees(-5))
                .offset(x: -12)
            direction(.notFollowed, avatar: "Avatar1", arrow: "arrow.left")
                .rotationEffect(.degrees(4))
                .offset(x: 12)
        }
    }

    private func direction(_ metric: AudienceMetric, avatar: String, arrow: String) -> some View {
        VStack(spacing: 18) {
            HStack(spacing: 18) {
                WelcomeAvatar(name: snapshot.avatar, size: 58)
                Image(systemName: arrow)
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(Color.rose)
                    .frame(width: 54, height: 34)
                    .background(Color.control, in: Capsule())
                WelcomeAvatar(name: avatar, size: 58)
            }
            HStack(spacing: 4) {
                Text(metric.rawValue).font(.system(size: 17, weight: .semibold))
                Spacer()
                Text(snapshot.count(for: metric), format: .number)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color.rose)
            }
        }
        .frame(width: 238)
        .welcomeCard()
    }
}
