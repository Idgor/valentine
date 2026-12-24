import SwiftUI

struct AudienceFeed {
    enum Avatar {
        case asset(String)
        case remote(URL?)
    }

    struct Person: Identifiable, Hashable {
        let id: String
        let username: String
        let name: String?
        let avatar: URL?

        var displayName: String {
            let fullName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return fullName.isEmpty ? username : fullName
        }

        var handle: String {
            "@" + username.lowercased().replacingOccurrences(of: " ", with: ".")
        }

        func matches(_ query: String) -> Bool {
            if query.isEmpty { return true }
            return displayName.localizedCaseInsensitiveContains(query) || handle.localizedCaseInsensitiveContains(query)
        }
    }

    struct Day: Identifiable {
        let date: Date
        let gained: Int
        let lost: Int

        var net: Int { gained - lost }
        var id: Date { date }
    }

    let username: String
    let avatar: Avatar
    let isDemo: Bool
    let period: AudiencePeriod
    let lastSync: Date?
    let counts: [AudienceMetric: Int]
    let members: [AudienceMetric: [Person]]
    let days: [Day]

    var newFollowers: Int { days.reduce(0) { $0 + $1.gained } }
    var lostFollowers: Int { days.reduce(0) { $0 + $1.lost } }
    var growth: Int { newFollowers - lostFollowers }

    func count(for metric: AudienceMetric) -> Int {
        metric == .growth ? growth : (counts[metric] ?? 0)
    }

    func people(for metric: AudienceMetric) -> [Person] {
        members[metric] ?? []
    }

    static func demo(period: AudiencePeriod) -> AudienceFeed {
        let snapshot = AudienceSnapshot(period: period)
        func people(_ metric: AudienceMetric) -> [Person] {
            DemoMember.names(for: metric, count: snapshot.count(for: metric))
                .map { Person(id: $0, username: $0, name: nil, avatar: nil) }
        }
        let lists: [AudienceMetric: [Person]] = [
            .notFollowing: people(.notFollowing), .mutual: people(.mutual), .notFollowed: people(.notFollowed),
        ]
        return AudienceFeed(
            username: snapshot.username, avatar: .asset(snapshot.avatar), isDemo: true, period: period, lastSync: nil,
            counts: lists.mapValues(\.count), members: lists,
            days: snapshot.changes.map { Day(date: $0.date, gained: $0.gained, lost: $0.lost) })
    }
}

struct FeedAvatar: View {
    let avatar: AudienceFeed.Avatar
    var size: CGFloat = 48

    var body: some View {
        Group {
            switch avatar {
            case .asset(let name):
                Image(name).resizable().scaledToFill()
            case .remote(let url):
                if let url {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.control
                        }
                    }
                } else {
                    Color.control
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

struct PersonAvatar: View {
    let person: AudienceFeed.Person
    var size: CGFloat = 42

    private var monogram: some View {
        let parts = person.displayName.split(whereSeparator: \.isWhitespace)
        let initials = parts.prefix(size >= 42 ? 2 : 1).compactMap(\.first)
        return Text(String(initials).uppercased())
            .font(.system(size: size * (initials.count == 2 ? 0.34 : 0.42), weight: .semibold))
            .foregroundStyle(Color.rose)
            .frame(width: size, height: size)
            .background(Color.control, in: Circle())
    }

    var body: some View {
        Group {
            if let url = person.avatar {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        monogram
                    }
                }
            } else {
                monogram
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
