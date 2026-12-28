import Foundation

/// Keep decoding older plans for existing users. Only weekly plans are offered.
struct StoreItem: Codable, Equatable, Identifiable, Sendable {
    let id: String
    enum Kind: String, Codable { case weekly, monthly, yearly, pack }
    let kind: Kind
    var pass: Pass? { Pass(rawValue: kind.rawValue) }
    let minutes: Int
    var seconds: Int { minutes * 60 }
    var storefrontOffer: Offer? {
        Offer.catalog.first { offer in
            let expected = StoreItem(offer)
            return (id == offer.id || id == offer.qonversionID)
                && kind == expected.kind && minutes == expected.minutes
        }
    }
    var periodAllowance: String { "\(minutes) minutes per " + (pass == .weekly ? "week" : "month") }
    var allowance: String {
        periodAllowance + (pass == .yearly ? " · \(minutes * 12) per year" : "")
    }
    var valid: Bool { validID(id) && (1...1_000_000).contains(minutes) }

    init(id: String, pass: Pass? = nil, minutes: Int) {
        self.id = id
        self.kind = pass.flatMap { Kind(rawValue: $0.rawValue) } ?? .pack
        self.minutes = minutes
    }

    init(_ offer: Offer) {
        switch offer {
        case .pack(let pack): self.init(id: pack.id, minutes: pack.rawValue)
        case .subscription(let pass): self.init(id: pass.id, pass: pass, minutes: pass == .weekly ? Pass.minutesPerWeek : Pass.minutesPerMonth)
        }
    }
}

private func validID(_ value: String) -> Bool {
    (1...160).contains(value.utf8.count) &&
    value.utf8.allSatisfy { (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || [45,46,95].contains($0) }
}

struct PlanStatus: Codable, Equatable, Sendable {
    var item: StoreItem
    var nextChangeAt: Int64
    var endsAt: Int64
}

struct Balance: Codable, Equatable, Sendable {
    var trial: Int
    var included: Int
    var extra: Int
    var plan: PlanStatus?
    var total: Int { trial + included + extra }
    static let empty = Balance(trial: 0, included: 0, extra: 0)

    init(trial: Int, included: Int, extra: Int, plan: PlanStatus? = nil) {
        self.trial = trial
        self.included = included
        self.extra = extra
        self.plan = plan
    }

    init(local ledger: Ledger) {
        self.init(trial: ledger.free, included: ledger.included, extra: ledger.purchased)
        if let access = ledger.access {
            plan = PlanStatus(item: StoreItem(.subscription(access.pass)),
                              nextChangeAt: Int64(access.nextChange(at: Date()).timeIntervalSince1970),
                              endsAt: Int64(access.end.timeIntervalSince1970))
        }
    }
}

struct AppPolicy: Codable, Equatable, Sendable {
    var trialSeconds: Int
    var maxCallSeconds: Int
    var refreshSeconds: Int
    var callsEnabled: Bool
    var purchasesEnabled: Bool
    var camera: Bool
    var captions: Bool
    var personalization: Bool
    var introduction: Bool
    var ratings: Bool
    var topics: [Topic]
    var catalog: [StoreItem]
    var message: String?
    var supportURL: URL?
    var privacyURL: URL?
    var termsURL: URL?
    var minutesInfo: String?
    var planNote: String?
    var packNote: String?
    var appStoreURL: URL?
    var warningSeconds: Int?
    var minimumBuild: Int?
    var voiceEnabled: Bool?
    var voiceCapsSeconds: [Int]?
    var chatEnabled: Bool?
    // Optional copy override. This does not grant chat access or bypass a server quota.
    var chatUnlimited: Bool?
    var memoryEnabled: Bool?
    var checkInsEnabled: Bool?

    static let demo = AppPolicy(trialSeconds: Ledger.trialSeconds, maxCallSeconds: 300, refreshSeconds: 60,
                                 callsEnabled: true, purchasesEnabled: true, camera: true, captions: true,
                                 personalization: true, introduction: true, ratings: true, topics: Topic.all,
                                 catalog: Offer.catalog.map(StoreItem.init),
                                 minutesInfo: "Your first call includes up to \(Ledger.trialSeconds) free seconds. The free offer ends when you hang up. Nuance AI Pro adds \(Pass.minutesPerWeek) minutes weekly. Calls use free time first, then Nuance AI Pro, then extra minutes. Each call lasts up to five minutes. Connecting doesn’t count. Leaving the app ends the call. Live calls use Nuance credits.",
                                 planNote: "Unused Pro minutes don’t roll over.",
                                 packNote: "One-time packs never expire.\nNo subscription needed.")
    static let unavailable = AppPolicy(trialSeconds: 0, maxCallSeconds: 1, refreshSeconds: 30,
                                        callsEnabled: false, purchasesEnabled: false, camera: false, captions: false,
                                        personalization: false, introduction: false, ratings: false, topics: [], catalog: [])

    var callLimit: String {
        maxCallSeconds.isMultiple(of: 60) ? "\(maxCallSeconds / 60) min" : clockString(maxCallSeconds)
    }

    /// Voice calls are offered. A server that doesn't know them leaves the fields out.
    var voice: Bool { callsEnabled && voiceEnabled == true && voiceCapsSeconds?.isEmpty == false }

    /// A server that doesn't know them, or has them off, leaves the fields out.
    var chat: Bool { chatEnabled == true }
    /// Product assumption for existing deployments. An explicit false switches the Pro copy to neutral wording.
    var unlimitedChat: Bool { chat && (chatUnlimited ?? true) }
    var memory: Bool { memoryEnabled == true }
    var checkIns: Bool { chat && memory && checkInsEnabled == true }

    /// How long a voice call would be: the longest server limit that fits, never rounded up. Nil: too little time.
    func voiceLimit(balance: Int) -> Int? {
        guard voice else { return nil }
        return voiceCapsSeconds?.last { $0 <= min(balance, maxCallSeconds) }
    }

    /// Why no voice call fits this balance. The balance itself is not empty.
    var voiceTooShort: Issue {
        Issue("Not enough time for a voice call",
              "Voice calls need at least \(clockString(voiceCapsSeconds?.first ?? 60)). You can use your time for a video call, or add minutes.")
    }

    func preferences(_ stored: Preferences) -> Preferences {
        var value = personalization ? stored : Preferences()
        value.camera = camera && stored.camera
        value.captions = captions && stored.captions
        return value
    }
}

struct UserState: Codable, Equatable, Sendable {
    var schema: Int
    var userID: UUID
    var revision: Int64
    var balance: Balance
    var policy: AppPolicy

    func validate(owner: UUID) throws {
        let p = policy
        let b = balance
        guard schema == 1, revision >= 0, userID == owner,
              (0...86_400).contains(p.trialSeconds), (1...3600).contains(p.maxCallSeconds),
              (5...3600).contains(p.refreshSeconds), (0...p.trialSeconds).contains(b.trial),
              (0...1_000_000_000).contains(b.extra), b.included >= 0,
              p.catalog.count <= 100, p.catalog.allSatisfy(\.valid),
              Set(p.catalog.map(\.id)).count == p.catalog.count,
              p.topics.count <= 100, Set(p.topics.map(\.id)).count == p.topics.count,
              p.topics.allSatisfy({ validID($0.id) && (1...80).contains($0.title.count)
                && $0.detail.count <= 200 && (1...2000).contains($0.opening.count) && validID($0.icon) }),
              (p.message?.count ?? 0) <= 300, (p.minutesInfo?.count ?? 0) <= 1200, (p.planNote?.count ?? 0) <= 300, (p.packNote?.count ?? 0) <= 300,
              p.voiceCapsSeconds.map({ $0.count <= 100 && $0.allSatisfy((60...3600).contains) && $0 == Set($0).sorted() }) ?? true,
              (0...3600).contains(p.warningSeconds ?? 30), (p.minimumBuild ?? 0) >= 0,
              p.appStoreURL == nil || p.appStoreURL?.host == "apps.apple.com",
              [p.privacyURL, p.termsURL, p.supportURL, p.appStoreURL].compactMap({ $0 }).allSatisfy(\.isWebLink)
        else { throw Issue.invalidState }
        if let plan = b.plan {
            guard plan.item.valid, plan.item.pass != nil, b.included <= plan.item.seconds,
                  plan.nextChangeAt > 0, plan.nextChangeAt <= plan.endsAt,
                  plan.endsAt < 253402300800 else { throw Issue.invalidState }
        } else if b.included != 0 { throw Issue.invalidState }
    }
}

extension URL {
    var isWebLink: Bool {
        scheme == "https" && !(host ?? "").isEmpty && user == nil && password == nil
    }
}

extension Issue {
    static let invalidState = Issue("Balance unavailable", "We couldn’t verify your account. Refresh to try again.")
    static let sync = Issue("Couldn’t update your balance", "Check your connection and try again. Your minutes are saved on your account.")
    static let settling = Issue("Finishing your last call", "We’re confirming how long it lasted. Your minutes are safe. Try again in a moment.")
    static let paused = Issue("Calls paused", "A call isn’t available right now. Please try again later.")
}

extension AppPolicy {
    var timeDescription: String {
        if let minutesInfo { return minutesInfo }
        let trial = trialSeconds == 0 ? "" : "Your first call includes up to \(trialSeconds) free seconds. "
        let leaving = voice ? "Leaving the app ends a video call. A voice call goes on until you end it." : "Leaving the app ends your call."
        return trial + "Check your balance for available minutes. Calls last up to \(callLimit). " + leaving
    }
}
