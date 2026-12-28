import Foundation
import Observation

@MainActor @Observable
final class Minutes {
    private let defaults: UserDefaults
    private let storageKey: String
    let user: ManagedUser?
    private let billing: (any BillingProvider)?
    private(set) var loadingPrices = false
    var storeLabel: String? {
        !isDemo && billing == nil ? "Account balance" : nil
    }
    private(set) var ledger: Ledger {
        didSet {
            if user == nil { defaults.set(try? JSONEncoder().encode(ledger), forKey: storageKey) }
        }
    }
    private var prices: [String: String] = [:]
    private(set) var busy = false
    var chatQuotaReported = false
    var notice: String?

    init(defaults: UserDefaults = .standard, backend: (any UserAPI)? = nil, billing: (any BillingProvider)? = nil) {
        self.defaults = defaults
        user = backend.map { ManagedUser(api: $0, defaults: defaults) }
        self.billing = billing ?? Billing(api: backend)
        storageKey = "parla.demo.v3"
        if backend == nil {
            ledger = defaults.data(forKey: storageKey).flatMap {
                try? JSONDecoder().decode(Ledger.self, from: $0)
            } ?? Ledger()
        } else {
            ledger = Ledger(free: 0)
        }
        refreshDate()
    }

    var balance: Balance {
        if let user { return user.state?.balance ?? .empty }
        return Balance(local: ledger)
    }
    var policy: AppPolicy {
        if let user {
            var policy = user.state?.policy ?? .unavailable
            if chatQuotaReported { policy.chatUnlimited = false }
            return policy
        }
        #if DEBUG && targetEnvironment(simulator)
        if defaults.bool(forKey: "parla.experience") { return .experience }
        #endif
        return .demo
    }
    var isDemo: Bool { user == nil }
    #if DEBUG && targetEnvironment(simulator)
    func previewVoice(topic: Topic?, preferences: Preferences) throws -> VoiceSession {
        guard isDemo, policy.voice else { throw Issue.paused }
        let api = BackendPreview(voiceBalance: balance)
        let preview = ManagedUser(api: api, defaults: defaults)
        try preview.apply(api.snapshot(balance))
        let plan = ConversationPlan(preferences, topic: topic, seconds: remaining, limit: policy.maxCallSeconds)
        return VoiceSession(user: preview, media: SilentVoicePreview(), plan: plan, topic: topic,
                            policy: policy, permission: { true })
    }
    #endif
    var remaining: Int { balance.total }
    var available: String { clockString(remaining) }
    var current: Pass? { balance.plan?.item.pass }
    private func offers(for offer: Offer) -> [StoreItem] {
        let supported = policy.catalog.filter { $0.storefrontOffer == offer }
        let item = supported.first { $0.id == offer.id } ?? supported.first
        return item.map { [$0] } ?? []
    }
    var plans: [StoreItem] { offers(for: .subscription(.weekly)) }
    /// Keep a displayed offer stable during price lookup, a purchase and its server confirmation.
    var introPlan: StoreItem? {
        guard current == nil, policy.callsEnabled, policy.purchasesEnabled, isDemo || billing != nil else { return nil }
        return plans.first
    }
    var packs: [StoreItem] { offers(for: .pack(.thirty)) }
    var offersTime: Bool { policy.purchasesEnabled && (!packs.isEmpty || (current == nil && !plans.isEmpty)) }
    /// Show a purchase only if extra time would actually let the caller continue.
    func needsTopUp(voice: Bool) -> Bool {
        guard policy.callsEnabled, offersTime, isDemo || billing != nil,
              user?.pending == nil, user?.problem == nil else { return false }
        if !voice { return remaining == 0 }
        guard policy.voice, let minimum = policy.voiceCapsSeconds?.first,
              minimum <= policy.maxCallSeconds, remaining < minimum else { return false }
        let products = packs + (current == nil ? plans : [])
        return products.contains { remaining + $0.seconds >= minimum }
    }
    var balanceLabel: String { remaining > 0 ? available : (offersTime ? "Add time" : "Balance") }
    var balanceDetail: String { available + (offersTime ? " left  ·  Add minutes" : " left") }
    var emptyAction: String { offersTime ? "Get more time" : "View balance" }
    var unlocked: Bool { user.map { $0.ready && !$0.syncing } ?? true }

    func spend(_ seconds: Int, from budget: CallBudget? = nil, interrupted: Bool = false) {
        guard user == nil else { return }
        ledger.spend(seconds, from: budget, interrupted: interrupted)
    }

    func refreshDate() {
        guard user == nil, ledger.access != nil else { return }
        ledger.update(ledger.access, at: Date())
    }

    func unavailableMessage(for item: StoreItem) -> String {
        if loadingPrices { return "Loading store prices…" }
        #if DEBUG
        if billing == nil { return "Qonversion is not configured for this build." }
        let key = item.storefrontOffer?.qonversionID ?? item.id
        return "\(key): " + (billing?.diagnostic(for: key) ?? "Couldn’t load the Qonversion catalog.")
        #else
        return "This product is unavailable. Please try again."
        #endif
    }

    func price(_ item: StoreItem) -> String {
        guard let offer = item.storefrontOffer, let key = offer.qonversionID else { return "—" }
        if isDemo { return offer.samplePrice }
        return prices[key] ?? "—"
    }

    func canBuy(_ item: StoreItem) -> Bool {
        guard !busy, !loadingPrices, unlocked, policy.purchasesEnabled,
              packs.contains(item) || (plans.contains(item) && current == nil) else { return false }
        return isDemo || (billing != nil && price(item) != "—")
    }

    func refresh() async {
        guard let user else { refreshDate(); return }
        await user.refresh()
        if prices.isEmpty || (plans + packs).contains(where: { price($0) == "—" }) {
            await reloadPrices()
        }
    }

    func reloadPrices() async {
        guard let billing, !loadingPrices, !busy else { return }
        loadingPrices = true
        defer { loadingPrices = false }
        do { prices = try await billing.load() }
        catch { prices = [:] }
    }

    @discardableResult
    func purchase(_ offer: Offer) async -> Bool {
        await purchase(item: StoreItem(offer))
    }

    @discardableResult
    func purchase(item: StoreItem) async -> Bool {
        refreshDate()
        guard canBuy(item) else { return false }
        busy = true
        defer { busy = false }
        if isDemo {
            guard let offer = Offer.catalog.first(where: { $0.id == item.id }) else { return false }
            switch offer {
            case .subscription(let pass):
                let now = Date()
                let end = Calendar.current.date(byAdding: .weekOfYear, value: 1, to: now)!
                ledger.update(.init(pass: pass, start: now, end: end), at: now)
            case .pack(let pack):
                ledger.apply(pack, id: "demo-" + UUID().uuidString)
            }
            return true
        }
        if let billing, let user {
            let before = balance
            switch await billing.purchase(item) {
            case .purchased:
                return await confirm(item, before: before, user: user)
            case .alreadyActive:
                await user.refresh()
                notice = "Your subscription is already active. Your balance will update after server confirmation."
            case .awaitingPremium:
                await user.refresh()
                notice = "Purchase received. Subscription confirmation is pending. Please don’t purchase again."
            case .cancelled: break
            case .pending: notice = "Waiting for approval."
            case .failed: notice = "Couldn’t confirm the purchase. Check your balance before trying again."
            }
            return false
        }
        return false
    }

    static func credited(_ item: StoreItem, before: Balance, after: Balance) -> Bool {
        if item.pass != nil {
            guard before.plan == nil, let active = after.plan?.item else { return false }
            return active == item || (item.storefrontOffer != nil && active.storefrontOffer == item.storefrontOffer)
        }
        return after.extra - before.extra >= item.seconds
    }

    private func confirm(_ item: StoreItem, before: Balance, user: ManagedUser) async -> Bool {
        for delay in [1, 2, 4] {
            if Self.credited(item, before: before, after: balance) { return true }
            do { try await Task.sleep(for: .seconds(delay)) } catch { return false }
            await user.refresh()
        }
        if Self.credited(item, before: before, after: balance) { return true }
        notice = "Purchase received. Your balance will update after server confirmation."
        return false
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        refreshDate()
        if let user {
            if let billing {
                do {
                    let premium = try await billing.restore()
                    await user.refresh()
                    if user.problem != nil { notice = "Couldn’t update your balance. Please try again." }
                    else if premium && balance.plan == nil { notice = "Subscription restored. Waiting for the server to update your minutes." }
                    else if premium { notice = "Subscription restored. Account balance updated." }
                    else { notice = "No active subscription found in the App Store. Account balance updated." }
                    return
                } catch {
                    notice = "Couldn’t restore purchases. Please try again."
                    return
                }
            }
            await user.refresh()
            notice = user.problem == nil ? "Account balance updated." : "Couldn’t restore your balance. Please try again."
            return
        }
        let status = current == nil ? "No active test subscription found." : "Your test subscription is active."
        notice = status + " Extra minutes are saved only on this device in this build."
    }

    func resetDemo() {
        guard isDemo, !busy else { return }
        ledger = Ledger()
    }
}
