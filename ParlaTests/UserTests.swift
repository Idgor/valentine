import Foundation
import XCTest
@testable import Parla

actor TestUser: UserAPI {
    nonisolated let userID = UUID()
    private var value: UserState
    var started: [UUID] = []
    var finished: [UUID] = []
    var reads = 0
    var failFinish = false
    var failRead = false
    var delay = false
    var timeout = false
    var badGrant = false
    var settling = 0  // finishes still to be answered with 202
    var voiceSeconds = 120

    init() {
        var policy = AppPolicy.demo
        policy.maxCallSeconds = 600
        policy.trialSeconds = 45
        policy.camera = false
        policy.captions = false
        value = UserState(schema: 1, userID: userID, revision: 1,
                             balance: .init(trial: 45, included: 0, extra: 1200), policy: policy)
    }

    func enableVoice(_ caps: [Int] = [60, 90, 120], grant: Int = 120, settling: Int = 0) {
        value.revision += 1
        value.policy.voiceEnabled = true
        value.policy.voiceCapsSeconds = caps
        voiceSeconds = grant
        self.settling = settling
    }

    func enableChat() {
        value.revision += 1
        value.policy.chatEnabled = true
        value.policy.memoryEnabled = true
        value.policy.checkInsEnabled = true
    }

    func setFailures(read: Bool = false, finish: Bool = false) {
        failRead = read
        failFinish = finish
    }

    /// What Qonversion's webhook does on the server after a purchase.
    func credit(extra seconds: Int) {
        value.revision += 1
        value.balance.extra += seconds
    }

    func configureStart(delay: Bool = false, timeout: Bool = false, badGrant: Bool = false) {
        self.delay = delay
        self.timeout = timeout
        self.badGrant = badGrant
    }

    func state() async throws -> UserState {
        reads += 1
        if failRead { throw URLError(.notConnectedToInternet) }
        return value
    }

    func reserve(_ request: CallRequest) async throws -> CallGrant {
        started.append(request.requestID)
        if delay { try await Task.sleep(for: .milliseconds(150)) }
        if timeout { throw URLError(.timedOut) }
        return CallGrant(requestID: request.requestID, userID: userID,
                         conversationID: UUID(), token: "st_test", grantedSeconds: badGrant ? 700 : 17,
                         firstLine: "From the server")
    }

    func reserveVoice(_ request: CallRequest) async throws -> VoiceGrant {
        started.append(request.requestID)
        if delay { try await Task.sleep(for: .milliseconds(150)) }
        if timeout { throw URLError(.timedOut) }
        return VoiceGrant(requestID: request.requestID, userID: userID, conversationID: "conv_test",
                          token: "webrtc", grantedSeconds: badGrant ? 700 : voiceSeconds,
                          variables: ["first_message": "Hi!"])
    }

    func finish(_ requestID: UUID) async throws -> UserState {
        finished.append(requestID)
        if settling > 0 {
            settling -= 1
            throw Settling(retryAfter: 3)
        }
        if failFinish { throw URLError(.timedOut) }
        value.revision += 1
        value.balance = .init(trial: 0, included: 0, extra: 1031)
        return value
    }
}

@MainActor final class UserTests: XCTestCase {
    private func isolated() -> UserDefaults {
        let suite = UUID().uuidString
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return UserDefaults(suiteName: suite)!
    }

    func testPurchaseRequiresMatchingServerCredit() {
        let pack = StoreItem(id: "pack", minutes: 10)
        let plan = StoreItem(id: "com.nuance.week", pass: .weekly, minutes: 10)
        let before = Balance(trial: 15, included: 0, extra: 100)
        var after = Balance(trial: 900, included: 0, extra: 699)
        XCTAssertFalse(Minutes.credited(pack, before: before, after: after))
        after.extra = 700
        XCTAssertTrue(Minutes.credited(pack, before: before, after: after))
        XCTAssertFalse(Minutes.credited(plan, before: before, after: after))
        after.plan = PlanStatus(item: plan, nextChangeAt: 1, endsAt: 2)
        XCTAssertTrue(Minutes.credited(plan, before: before, after: after))
        XCTAssertFalse(Minutes.credited(plan, before: after, after: after))
    }

    func testPublishedAPIExamplesDecodeAndMatchClient() async throws {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "ParlaAPI", withExtension: "json"))
        // Decode one typed example from each wire format supplied to the server team.
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let components = try XCTUnwrap(root["components"] as? [String: Any])
        let schemas = try XCTUnwrap(components["schemas"] as? [String: [String: Any]])
        func example<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
            let item = try XCTUnwrap((schemas[name]?["examples"] as? [Any])?.first)
            return try JSONDecoder().decode(type, from: JSONSerialization.data(withJSONObject: item))
        }
        let state = try example("UserState", as: UserState.self)
        XCTAssertEqual(try example("User", as: InstallationClient.User.self).uuid, state.userID)
        try state.validate(owner: state.userID)
        XCTAssertEqual(state.balance.total, 1200)
        XCTAssertEqual(state.policy.catalog, Offer.catalog.map(StoreItem.init))
        let request = try example("CallRequest", as: CallRequest.self)
        let grant = try example("CallGrant", as: CallGrant.self)
        try grant.validate(owner: state.userID, request: request)
        XCTAssertEqual(request.revision, state.revision)
        XCTAssertEqual(request.plan.topic, state.policy.topics.first?.id)
        let voice = try example("VoiceGrant", as: VoiceGrant.self)
        try voice.validate(owner: state.userID, request: request)
        XCTAssertNotNil(voice.agentVariables["first_message"])
    }

    func testBlocksOldVersionAndInsecureURLs() async throws {
        let server = TestUser()
        let user = ManagedUser(api: server, defaults: isolated())
        var data = try await server.state()
        data.policy.maxCallSeconds = 3601
        XCTAssertThrowsError(try user.apply(data))
        data.policy.maxCallSeconds = 3600
        XCTAssertNoThrow(try data.validate(owner: server.userID))
        data.policy.minimumBuild = Int.max
        XCTAssertThrowsError(try user.apply(data))
        XCTAssertFalse(user.ready)
        for url in ["http://app.example", "https://user@app.example", "https://app.example?access=bad"] {
            let client = UserClient(baseURL: URL(string: url)!, userID: server.userID,
                                       signer: JWTSigner(secret: "test-secret"))
            do { _ = try await client.state(); XCTFail("Invalid URL accepted") }
            catch { XCTAssertEqual((error as? Issue)?.title, Issue.configuration.title) }
        }
    }

    func testManagedUserNeverUsesLocalFunds() async throws {
        let defaults = isolated()
        let local = Minutes(defaults: defaults)
        await local.purchase(.pack(.thirty))
        let server = TestUser()
        let model = Minutes(defaults: defaults, backend: server)
        XCTAssertEqual(model.remaining, 0)
        XCTAssertFalse(model.unlocked)
        await model.refresh()
        XCTAssertEqual(model.remaining, 1245)
        model.resetDemo()
        model.spend(120)
        let credited = await model.purchase(.pack(.thirty))
        XCTAssertFalse(credited)
        XCTAssertEqual(model.remaining, 1245)
        XCTAssertEqual(local.remaining, 1890)
        XCTAssertEqual(Minutes(defaults: defaults).remaining, 1890)
        let policy = model.policy
        let plan = ConversationPlan(seconds: model.remaining, limit: policy.maxCallSeconds)
        XCTAssertEqual(plan.seconds, 600)
        XCTAssertFalse(policy.preferences(Preferences(camera: true)).camera)
        XCTAssertFalse(policy.preferences(Preferences(captions: true)).captions)
        await server.setFailures(read: true)
        await model.refresh()
        XCTAssertFalse(model.unlocked)
        XCTAssertNotNil(model.user?.problem)
        await server.setFailures()
        await model.refresh()
        XCTAssertTrue(model.unlocked)
        let reads = await server.reads
        await model.restore()  // the balance is on the server: restoring reads it again
        let again = await server.reads
        XCTAssertEqual(again, reads + 1)
    }

    func testRemoteCatalogAndPurchasePauseOverrideDemoWhenEmpty() async throws {
        let server = TestUser()
        let model = Minutes(defaults: isolated(), backend: server)
        let user = try XCTUnwrap(model.user)
        var state = try await server.state()
        state.balance = .empty
        state.policy.catalog = []
        try user.apply(state)
        XCTAssertFalse(model.offersTime)
        XCTAssertEqual(model.balanceLabel, "Balance")
        XCTAssertTrue(model.plans.isEmpty && model.packs.isEmpty)
        state.revision += 1
        let pack = StoreItem(id: "com.nuance.30min", minutes: 30)
        let old = StoreItem(id: "old", minutes: 10)
        state.policy.catalog = [old, StoreItem(id: "other", minutes: 30), pack,
                                StoreItem(id: "30min", minutes: 30), StoreItem(id: "legacy", pass: .monthly, minutes: 30),
                                StoreItem(id: "wrong", pass: .weekly, minutes: 10)]
        try user.apply(state)
        XCTAssertTrue(model.offersTime)
        XCTAssertEqual(model.packs, [pack])
        XCTAssertTrue(model.plans.isEmpty)
        XCTAssertFalse(model.canBuy(old))
        XCTAssertEqual(model.balanceLabel, "Add time")
        state.revision += 1
        state.policy.purchasesEnabled = false
        try user.apply(state)
        XCTAssertFalse(model.canBuy(pack))
        XCTAssertEqual(model.emptyAction, "View balance")
    }

    func testRejectsWrongOwnerStaleAndInconsistentResponses() async throws {
        let server = TestUser()
        let user = ManagedUser(api: server, defaults: isolated())
        var data = try await server.state()
        try user.apply(data)
        data.balance.extra = 900
        XCTAssertThrowsError(try user.apply(data))
        data.revision += 1
        try user.apply(data)
        let old = try await server.state()
        XCTAssertThrowsError(try user.apply(old))
        data.revision += 1
        data.userID = UUID()
        XCTAssertThrowsError(try user.apply(data))
        data.userID = server.userID
        data.balance.included = 1
        XCTAssertThrowsError(try user.apply(data))
        data.balance.included = 0
        data.policy.catalog.append(data.policy.catalog[0])
        XCTAssertThrowsError(try user.apply(data))
        data.policy.catalog.removeLast()
        data.policy.supportURL = URL(string: "http://example.test")
        XCTAssertThrowsError(try user.apply(data))
        data.policy.supportURL = nil
        data.balance.extra = -1
        XCTAssertThrowsError(try user.apply(data))
        XCTAssertEqual(user.state?.balance.extra, 900)
    }

    func testPendingCallSurvivesRelaunchAndIsScopedToOwner() async throws {
        let server = TestUser()
        let defaults = isolated()
        let user = ManagedUser(api: server, defaults: defaults)
        await user.refresh()
        let id = UUID()
        let result = try await user.open(id: id, plan: ConversationPlan())
        XCTAssertEqual(result.grantedSeconds, 17)
        do {
            _ = try await user.open(id: UUID(), plan: ConversationPlan())
            XCTFail("Second call allowed")
        } catch {}
        await server.setFailures(finish: true)
        await user.close(id: id)
        XCTAssertFalse(user.ready)
        let other = ManagedUser(api: TestUser(), defaults: defaults)
        XCTAssertNil(other.pending)
        let next = ManagedUser(api: server, defaults: defaults)
        XCTAssertEqual(next.pending, id)
        await server.setFailures()
        await next.refresh()
        XCTAssertTrue(next.ready)
        XCTAssertEqual(next.state?.balance.extra, 1031)
        let starts = await server.started
        let finishes = await server.finished
        XCTAssertEqual(starts, [id])
        XCTAssertEqual(finishes, [id, id])
        XCTAssertNil(ManagedUser(api: server, defaults: defaults).pending)
    }

    func testTimeoutAndInvalidGrantOnlyRetryClosing() async throws {
        for timeout in [true, false] {
            let server = TestUser()
            let user = ManagedUser(api: server, defaults: isolated())
            await user.refresh()
            await server.configureStart(timeout: timeout, badGrant: !timeout)
            let id = UUID()
            do {
                _ = try await user.open(id: id, plan: ConversationPlan())
                XCTFail("Unsafe start")
            } catch {}
            let starts = await server.started
            let finishes = await server.finished
            XCTAssertEqual(starts, [id])
            XCTAssertEqual(finishes, [id])
            XCTAssertTrue(user.ready)
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    func testLaunchModesFailClosed() {
        guard case .unconfigured = ClientMode.launch(args: ["--experience-preview", "--backend-preview"]) else {
            return XCTFail("The full preview must not share a server account")
        }
        guard case .unconfigured = ClientMode.launch(args: ["--unit-test", "--backend-preview"]) else {
            return XCTFail("The unit tests' host app must stay off the network")
        }
        guard case .unconfigured = ClientMode.launch(args: ["--backend-preview", "--preview-test"]) else {
            return XCTFail("Conflicting launch arguments must not switch to demo funds")
        }
        guard case .preview = ClientMode.launch(args: ["--backend-preview"]) else {
            return XCTFail("The offline account is unavailable")
        }
        switch ClientMode.launch(args: []) {
        case .server: XCTAssertTrue(AppConfig.isConfigured)
        case .unconfigured: XCTAssertFalse(AppConfig.isConfigured)
        default: XCTFail("A plain launch must use the app server")
        }
    }

    #endif

    func testProCopyFollowsChatAvailabilityAndServerQuota() async throws {
        let server = TestUser()
        let model = Minutes(defaults: isolated(), backend: server)
        await model.refresh()
        XCTAssertFalse(model.policy.unlimitedChat)
        await server.enableChat()
        await model.refresh()
        XCTAssertTrue(model.policy.unlimitedChat)
        model.chatQuotaReported = true
        XCTAssertTrue(model.policy.chat)
        XCTAssertFalse(model.policy.unlimitedChat)
        var policy = try await server.state().policy
        policy.chatUnlimited = false
        XCTAssertFalse(policy.unlimitedChat)
    }

    func testIntroHonorsEligibilityAndDoesNotInventPrices() async throws {
        let server = TestUser()
        let noStore = Minutes(defaults: isolated(), backend: server)
        await noStore.refresh()
        XCTAssertNil(noStore.introPlan)
        let billing = TestBilling()
        billing.prices = [:]
        let model = Minutes(defaults: isolated(), backend: server, billing: billing)
        await model.refresh()
        let user = try XCTUnwrap(model.user)
        let plan = try XCTUnwrap(model.introPlan)
        XCTAssertEqual(model.price(plan), "—")
        XCTAssertFalse(model.canBuy(plan))
        billing.prices = ["week": "€5,99"]
        await model.reloadPrices()
        XCTAssertEqual(model.price(plan), "€5,99")
        XCTAssertTrue(model.canBuy(plan))
        XCTAssertEqual(model.balance.trial, 45)
        var state = try await server.state()
        state.revision += 1
        state.policy.purchasesEnabled = false
        try user.apply(state)
        XCTAssertNil(model.introPlan)
        state.revision += 1
        state.policy.purchasesEnabled = true
        state.policy.callsEnabled = false
        try user.apply(state)
        XCTAssertNil(model.introPlan)
        state.revision += 1
        state.policy.callsEnabled = true
        state.policy.catalog = [StoreItem(id: plan.id, pass: .weekly, minutes: 9)]
        try user.apply(state)
        XCTAssertNil(model.introPlan)
        state.revision += 1
        state.policy.catalog = [plan]
        let end = Int64(Date().timeIntervalSince1970) + 3600
        state.balance.plan = .init(item: plan, nextChangeAt: end, endsAt: end)
        try user.apply(state)
        XCTAssertNil(model.introPlan)
        XCTAssertFalse(model.canBuy(plan))
    }

    func testQonversionPricesAndPurchaseOutcomes() async throws {
        let server = TestUser()
        let provider = TestBilling()
        let model = Minutes(defaults: isolated(), backend: server, billing: provider)
        await model.refresh()
        let plan = try XCTUnwrap(model.plans.first)
        let pack = try XCTUnwrap(model.packs.first)
        XCTAssertEqual(model.price(plan), "24,99 zł")
        XCTAssertEqual(model.price(pack), "—")
        XCTAssertFalse(model.canBuy(pack))
        XCTAssertTrue(model.canBuy(plan))
        let cancelled = await model.purchase(item: plan)
        XCTAssertFalse(cancelled)
        XCTAssertNil(model.notice)
        provider.prices["30min"] = "59,99 zł"
        await model.reloadPrices()
        XCTAssertEqual(model.price(pack), "59,99 zł")
        provider.outcome = .pending
        let pending = await model.purchase(item: pack)
        XCTAssertFalse(pending)
        XCTAssertEqual(provider.requested, ["week", "30min"])
        XCTAssertEqual(model.remaining, 1245)
        await server.credit(extra: 1800)
        await model.restore()
        XCTAssertEqual(provider.restores, 1)
        XCTAssertEqual(model.remaining, 3045)
    }
}

@MainActor private final class TestBilling: BillingProvider {
    var prices = ["week": "24,99 zł"]
    var outcome = Billing.Outcome.cancelled
    var requested: [String] = []
    var restores = 0

    func load() async throws -> [String: String] { prices }

    func purchase(_ item: StoreItem) async -> Billing.Outcome {
        guard let id = item.storefrontOffer?.qonversionID else { return .failed }
        requested.append(id)
        return outcome
    }

    func restore() async throws -> Bool {
        restores += 1
        return false
    }
}
