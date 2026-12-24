import Foundation

enum AudiencePeriod: Int, CaseIterable {
    case week = 7
    case fortnight = 14
    case month = 30

    var title: String { "Last \(rawValue) days" }
}

enum AudienceMetric: String, Hashable {
    case notFollowing = "Not Follow Me Back"
    case mutual = "Mutual Followers"
    case notFollowed = "I Don’t Follow Back"
    case growth = "Growth"
}

struct AudienceSnapshot {
    struct Change {
        let date: Date
        let gained: Int
        let lost: Int
        let net: Int
    }

    let username = "mia.parker"
    let avatar = "Avatar0"
    let period: AudiencePeriod
    let changes: [Change]
    let newFollowers: Int
    let lostFollowers: Int
    var growth: Int { newFollowers - lostFollowers }

    init(period: AudiencePeriod) {
        self.period = period
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dailyGains = [36, 35, 12, 34, 9, 36, 21, 12, 32, 14, 16, 22, 17, 23, 28, 9, 15]
        let dailyLosses = [9, 1, 16, 4, 16, 3, 6, 17, 8, 5, 12, 7, 19, 6, 10, 17, 12]
        var gained = 0
        var lost = 0
        var days: [Change] = []
        for offset in (0..<period.rawValue).reversed() {
            let index = offset % dailyGains.count
            let additions = dailyGains[index]
            let removals = dailyLosses[index]
            gained += additions
            lost += removals
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            days.append(Change(date: date, gained: additions, lost: removals, net: gained - lost))
        }
        changes = days
        newFollowers = gained
        lostFollowers = lost
    }

    func count(for metric: AudienceMetric) -> Int {
        switch metric {
        case .notFollowing: 34
        case .mutual: 128
        case .notFollowed: 46
        case .growth: growth
        }
    }
}
