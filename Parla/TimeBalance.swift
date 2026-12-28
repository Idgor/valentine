import Foundation

enum Pass: String, CaseIterable, Identifiable, Codable {
    case weekly, monthly, yearly
    var id: String { self == .weekly ? "com.nuance.week" : "dev.parla.demo." + rawValue }
    var samplePrice: String { self == .weekly ? "$5.99" : (self == .yearly ? "$129.99" : "$12.99") }
    var period: String { self == .weekly ? "week" : (self == .yearly ? "year" : "month") }
    static let minutesPerWeek = 10
    static let minutesPerMonth = 30
    static let secondsPerMonth = minutesPerMonth * 60
}

enum Pack: Int, CaseIterable, Identifiable, Codable {
    case ten = 10, thirty = 30, sixty = 60
    var id: String { self == .thirty ? "com.nuance.30min" : "dev.parla.demo.minutes.\(rawValue)" }
    var seconds: Int { rawValue * 60 }
    var samplePrice: String {
        switch self {
        case .ten: "$5.99"
        case .thirty: "$14.99"
        case .sixty: "$28.99"
        }
    }
}

enum Offer: Equatable, Identifiable {
    case subscription(Pass), pack(Pack)

    var id: String {
        switch self {
        case .subscription(let pass): pass.id
        case .pack(let pack): pack.id
        }
    }
    var samplePrice: String {
        switch self {
        case .subscription(let pass): pass.samplePrice
        case .pack(let pack): pack.samplePrice
        }
    }
    var qonversionID: String? {
        switch self {
        case .subscription(.weekly): "week"
        case .pack(.thirty): "30min"
        default: nil
        }
    }

    static let catalog = [Offer.subscription(.weekly), .pack(.thirty)]
}

/// Anchor every annual installment to the original purchase day, including 29–31.
struct Access: Codable, Hashable {
    let pass: Pass
    let start: Date
    let end: Date

    private func anniversary(_ month: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(byAdding: .month, value: month, to: start) ?? end
    }

    private func month(at date: Date) -> Int {
        guard pass == .yearly else { return 0 }
        return (0...11).last { anniversary($0) <= date } ?? 0
    }

    func period(at date: Date) -> String {
        "\(pass.rawValue)-\(start.timeIntervalSince1970)-\(month(at: date))"
    }

    func nextChange(at date: Date) -> Date {
        pass == .yearly ? min(end, anniversary(month(at: date) + 1)) : end
    }
}

/// A call can outlive a subscription period. Bind its charge to the sources
/// available at dial time, even if an entitlement changes while connected.
struct CallBudget {
    let trial: Int
    let period: String?
    let included: Int
    let packs: [(id: String, seconds: Int)]
    var total: Int { trial + included + packs.reduce(0) { $0 + $1.seconds } }
}

/// Local test state. Consumable receipts and their unused time are saved together.
/// Keep exhausted and revoked receipt IDs so a replay cannot refill a pack.
struct Ledger: Codable {
    static let trialSeconds = 90

    init(free: Int = Ledger.trialSeconds) { self.free = free }

    private struct Credit: Codable {
        let id: String
        var left: Int
    }

    private(set) var free = trialSeconds
    private(set) var access: Access?
    private var period: String?
    private var usedByPeriod: [String: Int] = [:]
    private var credits: [Credit] = []

    var included: Int {
        guard let period else { return 0 }
        let limit = access?.pass == .weekly ? Pass.minutesPerWeek * 60 : Pass.secondsPerMonth
        return max(0, limit - usedByPeriod[period, default: 0])
    }
    var purchased: Int { credits.reduce(0) { $0 + $1.left } }
    var remaining: Int { free + included + purchased }
    var budget: CallBudget {
        CallBudget(trial: free, period: period, included: included,
                   packs: credits.filter { $0.left > 0 }.map { ($0.id, $0.left) })
    }

    mutating func update(_ value: Access?, at date: Date) {
        guard let value, value.start <= date, date < value.end else {
            access = nil
            period = nil
            return
        }
        access = value
        period = value.period(at: date)
    }

    mutating func apply(_ pack: Pack, id: String, revoked: Bool = false, quantity: Int = 1) {
        guard !id.isEmpty, quantity > 0 else { return }
        if let index = credits.firstIndex(where: { $0.id == id }) {
            if revoked { credits[index].left = 0 }
            return
        }
        credits.append(Credit(id: id, left: revoked ? 0 : pack.seconds * quantity))
    }

    /// One free introduction, then this period’s allowance, then oldest packs.
    /// No charge on failed starts. Retain unused trial seconds on a media error.
    mutating func spend(_ seconds: Int, from snapshot: CallBudget? = nil, interrupted: Bool = false) {
        let sources = snapshot ?? budget
        var debt = min(seconds, sources.total)
        guard debt > 0 else { return }
        let intro = min(sources.trial, debt)
        if intro > 0 {
            free = interrupted ? max(0, free - intro) : 0
            debt -= intro
        }
        if let period = sources.period, debt > 0 {
            let spent = min(sources.included, debt)
            usedByPeriod[period, default: 0] += spent
            debt -= spent
        }
        for item in sources.packs where debt > 0 {
            let charge = min(item.seconds, debt)
            if let index = credits.firstIndex(where: { $0.id == item.id }) {
                credits[index].left = max(0, credits[index].left - charge)
            }
            debt -= charge
        }
    }
}
