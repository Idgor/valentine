import XCTest
import AVFoundation
@testable import Parla

@MainActor final class PlanTests: XCTestCase {
    func testInterestPreservesTheServerCatalogAndOrderWithinEachGroup() {
        let custom = Topic("custom", .english, "coffee", "Tea", "", "Choose a tea")
        let catalog = [Topic.all[0], custom, Topic.all[2], Topic.all[1]]
        XCTAssertEqual(Topic.sorted(for: .english, in: catalog), [custom, Topic.all[1], Topic.all[0], Topic.all[2]])
        XCTAssertTrue(Topic.sorted(for: .chat, in: []).isEmpty)
    }

    func testEveryTopicHasADistinctCueAndStableID() throws {
        XCTAssertEqual(Set(Topic.all.map(\.id)).count, 10)
        XCTAssertEqual(Set(Topic.all.map(\.opening)).count, 10)
        for interest in Interest.allCases {
            let list = Topic.sorted(for: interest)
            XCTAssertEqual(list.first?.interest, interest)
            XCTAssertEqual(Set(list), Set(Topic.all))
        }
        for item in Topic.all {
            let plan = ConversationPlan(Preferences(nickname: "   Alex   1 ?", movement: 7), topic: item, seconds: 4000)
            XCTAssertEqual(plan.expressiveness, 2)
            XCTAssertEqual(plan.seconds, 300)
            XCTAssertEqual(plan.nickname, "Alex")
            XCTAssertTrue(plan.firstLine.contains(item.opening))
            XCTAssertLessThan(plan.firstLine.count, 2000)
            let json = try JSONEncoder().encode(plan)
            let body = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])
            XCTAssertEqual(body["topic"] as? String, item.id)
            XCTAssertNil(body["prompt"])
            XCTAssertEqual(try JSONDecoder().decode(ConversationPlan.self, from: json).starter, item)
        }
    }

    func testSingleTrialAndEarlyFailure() {
        var ledger = Ledger()
        XCTAssertEqual(ledger.budget.total, 90)
        ledger.spend(0)
        ledger.spend(-100)
        XCTAssertEqual(ledger.free, 90)
        ledger.spend(5, interrupted: true)
        XCTAssertEqual(ledger.free, 85)
        ledger.spend(20)
        XCTAssertEqual(ledger.remaining, 0)
    }

    func testWeeklyBillingPeriod() {
        XCTAssertTrue(Billing.isWeekly(unit: .week, count: 1))
        XCTAssertTrue(Billing.isWeekly(unit: .day, count: 7))
        XCTAssertFalse(Billing.isWeekly(unit: .week, count: 2))
        XCTAssertFalse(Billing.isWeekly(unit: .day, count: 1))
        XCTAssertFalse(Billing.isWeekly(unit: .month, count: 1))
    }

    func testWeeklyPlanRenewsWithoutRefillingOnRestoreOrLosingPacks() {
        let start = Date()
        let next = start.addingTimeInterval(7 * 86400)
        var ledger = Ledger(free: 0)
        ledger.apply(.ten, id: "pack")
        let week = Access(pass: .weekly, start: start, end: next)
        ledger.update(week, at: start)
        XCTAssertEqual(ledger.included, 600)
        ledger.spend(120)
        ledger.update(week, at: start)
        XCTAssertEqual(ledger.included, 480)
        ledger.update(Access(pass: .weekly, start: next, end: next.addingTimeInterval(7 * 86400)), at: next)
        XCTAssertEqual(ledger.included, 600)
        XCTAssertEqual(ledger.purchased, 600)
    }

    func testMonthlyResetPreservesExtraTimeAndDoesNotRefillOnRestore() {
        let start = Date(timeIntervalSince1970: 1_767_268_800)
        let plan = Access(pass: .yearly, start: start, end: start.addingTimeInterval(365 * 86400))
        var ledger = Ledger()
        ledger.spend(90)
        ledger.apply(.ten, id: "pack")
        ledger.update(plan, at: start)
        ledger.spend(250)
        ledger.spend(-2000)
        ledger.update(nil, at: start)
        XCTAssertEqual(ledger.remaining, 600)
        ledger.update(plan, at: start.addingTimeInterval(5000))
        XCTAssertEqual(ledger.included, 1550)
        let next = plan.nextChange(at: start)
        ledger.update(plan, at: next)
        XCTAssertEqual(ledger.included, 1800)
        ledger.spend(1900)
        XCTAssertEqual(ledger.included, 0)
        XCTAssertEqual(ledger.purchased, 500)
        ledger.update(plan, at: plan.end)
        XCTAssertNil(ledger.access)
        XCTAssertEqual(ledger.remaining, 500)
    }

    func testTimeUsesTrialThenPlanThenOldestPack() {
        let start = Date()
        var ledger = Ledger()
        ledger.apply(.ten, id: "a")
        ledger.apply(.thirty, id: "b")
        ledger.update(Access(pass: .monthly, start: start, end: start.addingTimeInterval(6000)), at: start)
        XCTAssertEqual(ledger.remaining, 4290)
        ledger.spend(110)
        XCTAssertEqual(ledger.free, 0)
        XCTAssertEqual(ledger.included, 1780)
        XCTAssertEqual(ledger.purchased, 2400)
        ledger.spend(1780+32)
        XCTAssertEqual(ledger.purchased, 2368)
        ledger.apply(.ten, id: "a", revoked: true)
        XCTAssertEqual(ledger.purchased, 1800)
        ledger.apply(.ten, id: "a")
        ledger.apply(.thirty, id: "b")
        ledger.apply(.sixty, id: "c", revoked: true)
        ledger.apply(.sixty, id: "c")
        XCTAssertEqual(ledger.purchased, 1800)
        ledger.spend(10000)
        ledger.apply(.thirty, id: "b")
        XCTAssertEqual(ledger.remaining, 0)
    }

    func testOldCallCannotChargeNewMonthOrLaterTopUp() {
        let now = Date()
        let plan = Access(pass: .yearly, start: now, end: now.addingTimeInterval(365 * 86400))
        var ledger = Ledger()
        ledger.update(plan, at: now)
        ledger.apply(.ten, id: "a")
        ledger.spend(90 + 1750)
        let budget = ledger.budget
        ledger.update(plan, at: plan.nextChange(at: now))
        ledger.apply(.ten, id: "a", revoked: true)
        ledger.apply(.thirty, id: "b")
        ledger.spend(120, from: budget)
        XCTAssertEqual(ledger.included, 1800)
        XCTAssertEqual(ledger.purchased, 1800)
    }

    func testBackToBackPackPurchasesAndDuplicateRefunds() throws {
        var ledger = Ledger()
        ledger.spend(90)
        ledger.apply(.sixty, id: "a", quantity: 2)
        ledger.apply(.sixty, id: "b")
        ledger.spend(20)
        ledger = try JSONDecoder().decode(Ledger.self, from: JSONEncoder().encode(ledger))
        ledger.apply(.sixty, id: "a", quantity: 2)
        XCTAssertEqual(ledger.purchased, 10780)
        ledger.apply(.sixty, id: "b", revoked: true)
        ledger.apply(.sixty, id: "b", revoked: true)
        XCTAssertEqual(ledger.purchased, 7180)
    }

    func testPreferencesPersistWithoutCallContent() {
        let suite = UUID().uuidString
        let storage = UserDefaults(suiteName: suite)!
        defer { storage.removePersistentDomain(forName: suite) }
        let profile = Profile(defaults: storage)
        profile.preferences.nickname = Preferences.cleanName("  Mo-1  名 ")
        profile.preferences.interest = .english
        profile.preferences.length = .short
        profile.preferences.captions = false
        let restored = Profile(defaults: storage)
        XCTAssertEqual(restored.preferences, profile.preferences)
        XCTAssertEqual(restored.preferences.nickname, "Mo")
        XCTAssertTrue(ConversationPlan(restored.preferences).firstLine.contains("hello"))
    }

    func testDemoPersistenceAndRestore() async {
        let suite = UUID().uuidString
        let storage = UserDefaults(suiteName: suite)!
        defer { storage.removePersistentDomain(forName: suite) }
        let minutes = Minutes(defaults: storage)
        XCTAssertEqual(minutes.available, "01:30")
        minutes.spend(300)
        XCTAssertEqual(minutes.remaining, 0)
        await minutes.purchase(.subscription(.weekly))
        XCTAssertEqual(minutes.current, .weekly)
        await minutes.purchase(.pack(.thirty))
        await minutes.purchase(.pack(.thirty))
        minutes.spend(2)
        let again = Minutes(defaults: storage)
        await again.restore()
        XCTAssertEqual(again.remaining, 4198)
        again.resetDemo()
        XCTAssertEqual(again.remaining, 90)
        XCTAssertNil(again.current)
    }

    func testFourOfflineMoviesHaveAudioAndVideo() async throws {
        for clip in Clip.allCases {
            let url = try XCTUnwrap(Bundle.main.url(forResource: clip.rawValue, withExtension: "mp4"))
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            XCTAssertGreaterThan(duration.seconds, 2.5)
            let video = try await asset.loadTracks(withMediaType: .video)
            let audio = try await asset.loadTracks(withMediaType: .audio)
            XCTAssertEqual(video.count, 1)
            XCTAssertEqual(audio.count, 1)
        }
    }
}
