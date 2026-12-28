import XCTest
import LiveKit
@testable import Parla

/// Nuance's events route for a conversation the server created; the app asks Nuance for nothing else.
private actor API: ConversationAPI {
    var after: [Int64] = []
    let admit: Bool

    init(admit: Bool = true) {
        self.admit = admit
    }

    func events(for call: Conversation, after cursor: Int64) async throws -> [RouteEvent] {
        after.append(cursor)
        if after.count == 1, admit {
            return [RouteEvent(id: 1, type: "preparing"),
                    RouteEvent(id: 2, type: "admitted", livekit_url: "wss://example.test", token: "room"),
                    RouteEvent(id: 3, type: "started", seconds_remaining: 300),
                    RouteEvent(id: 1792529097555620, type: "future")]
        }
        try await Task.sleep(for: .seconds(10))
        return []
    }
}

@MainActor private final class Media: CallMedia {
    let signals: AsyncStream<MediaSignal>
    let pipe: AsyncStream<MediaSignal>.Continuation
    var closeCount = 0
    var disconnected = false
    var mic = false

    init() { (signals, pipe) = AsyncStream.makeStream(of: MediaSignal.self) }
    func connect(url: String, token: String) async throws {
        mic = true
        send(#"{"type":"session.started"}"#)
    }
    func send(_ text: String) { pipe.yield(.packet(Data(text.utf8))) }
    func microphone(_ enabled: Bool) async throws { mic = enabled }
    func camera(_ enabled: Bool) async throws -> LocalVideoTrack? { nil }
    var prompts = [String]()
    func speak(_ instructions: String) async throws { prompts.append(instructions) }
    func requestClose() async throws {
        closeCount += 1
        send(#"{"type":"session.closed","reason":"close_requested"}"#)
    }
    func disconnect() async { disconnected = true; pipe.finish() }
}

@MainActor final class CallTests: XCTestCase {
    private func until(_ condition: () async -> Bool, line: UInt = #line) async throws {
        for _ in 0..<150 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out", line: line)
    }

    /// A ready user on the fake server (TestUser: grants 17 s, first line "From the server").
    private func managed() async -> (TestUser, ManagedUser) {
        let suite = UUID().uuidString
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        let server = TestUser()
        let user = ManagedUser(api: server, defaults: UserDefaults(suiteName: suite)!)
        await user.refresh()
        return (server, user)
    }

    func testStarterSentOnlyOnceOnDuplicateStart() async throws {
        let (_, user) = await managed()
        let media = Media()
        let plan = ConversationPlan(topic: Topic.all[2], seconds: 60)
        let call = CallSession(user: user, api: API(), media: media, plan: plan,
                               preferences: Preferences(captions: false), topic: Topic.all[2],
                               policy: user.state!.policy, permission: { _ in true })
        call.start()
        try await until { media.prompts.count == 1 }
        media.send(#"{"type":"session.started"}"#)
        media.send(#"{"type":"session.output_transcript.delta","delta":"story"}"#)
        try await until { call.caption == "story" }
        XCTAssertEqual(media.prompts, ["From the server"])  // the server's first line wins over the topic's
        XCTAssertFalse(call.showCaptions)
        call.finish()
        try await until { call.phase == .finished }
        XCTAssertGreaterThan(call.endedDuration ?? 0, 0)
    }

    func testNoReservationBeforePermission() async throws {
        let (server, user) = await managed()
        let call = CallSession(user: user, api: API(), media: Media(), permission: { _ in false })
        call.start()
        try await until { call.phase == .finished }
        let started = await server.started
        XCTAssertTrue(started.isEmpty)
        XCTAssertTrue(call.issue?.settings == true)
    }

    func testPollWhileLiveAndCloseOnce() async throws {
        let (server, user) = await managed()
        let api = API()
        let media = Media()
        let call = CallSession(user: user, api: api, media: media, permission: { _ in true })
        call.start()
        call.start()
        try await until { call.phase == .live }
        try await until { await api.after.count == 2 }
        let cursors = await api.after
        XCTAssertEqual(cursors, [0, 1792529097555620])
        XCTAssertNotNil(call.expiresAt)
        media.send(#"{"type":"session.output_transcript.delta","delta":"Hi"}"#)
        media.send(#"{"type":"session.output_transcript.delta","delta":" again"}"#)
        try await until { call.caption == "Hi again" }
        call.toggleMic()
        try await until { call.muted }
        XCTAssertFalse(media.mic)
        call.toggleMic()
        try await until { !call.muted }
        XCTAssertTrue(media.mic)
        call.finish()
        call.finish()
        try await until { call.phase == .finished && user.ready }
        XCTAssertEqual(media.closeCount, 1)
        XCTAssertTrue(media.disconnected)
        XCTAssertEqual(call.caption, "")
        XCTAssertNil(call.issue)
        let finishes = await server.finished
        XCTAssertEqual(finishes.count, 1)
    }

    func testManagedCallUsesGrantAndServerSettlement() async throws {
        let media = Media()
        let (server, user) = await managed()
        let call = CallSession(user: user, api: API(), media: media,
                               policy: user.state!.policy, permission: { _ in true })
        call.start()
        try await until { call.phase == .live && !media.prompts.isEmpty }
        let started = await server.started
        XCTAssertEqual(started.count, 1)
        XCTAssertFalse(call.cameraAllowed)
        XCTAssertFalse(call.captionsAllowed)
        XCTAssertEqual(media.prompts, ["From the server"])
        XCTAssertLessThanOrEqual(try XCTUnwrap(call.expiresAt).timeIntervalSinceNow, 17)
        call.finish()
        call.finish()
        try await until { call.phase == .finished && user.ready }
        XCTAssertEqual(user.state?.balance.extra, 1031)
        let finishes = await server.finished
        XCTAssertEqual(finishes.count, 1)
    }

    func testManagedLateGrantIsReleasedWithoutJoining() async throws {
        let (server, user) = await managed()
        await server.configureStart(delay: true)
        let media = Media()
        let call = CallSession(user: user, api: API(), media: media, permission: { _ in true })
        call.start()
        try await until { user.pending != nil }
        call.finish()
        try await until { call.phase == .finished && user.ready }
        let finishes = await server.finished
        XCTAssertEqual(finishes.count, 1)
        XCTAssertFalse(media.mic)
        XCTAssertNil(call.endedDuration)
    }

    func testRemoteTimeLimitClosesFirstCall() async throws {
        let (_, user) = await managed()
        let media = Media()
        let call = CallSession(user: user, api: API(), media: media,
                               plan: ConversationPlan(seconds: 90), permission: { _ in true })
        call.start()
        try await until { call.phase == .live }
        media.send(#"{"type":"session.closed","reason":"time_limit"}"#)
        try await until { call.phase == .finished }
        XCTAssertTrue(call.reachedTimeLimit)
        XCTAssertNotNil(call.endedDuration)
        XCTAssertEqual(media.closeCount, 0)
    }

    func testRemotePolicyEndDoesNotRedial() async throws {
        let (server, user) = await managed()
        let media = Media()
        let call = CallSession(user: user, api: API(), media: media, permission: { _ in true })
        call.start()
        try await until { call.phase == .live }
        media.send(#"{"type":"session.closed","reason":"content","message":"Policy ended the call."}"#)
        try await until { call.phase == .finished }
        XCTAssertEqual(call.issue?.message, "Policy ended the call.")
        XCTAssertTrue(media.disconnected)
        XCTAssertEqual(media.closeCount, 0)
        try await until { user.ready }
        let started = await server.started
        XCTAssertEqual(started.count, 1)
    }

    func testCancelPendingAdmissionClosesOnTheServer() async throws {
        // Before admission the app just stops: the server's finish ends the conversation at Nuance.
        let (server, user) = await managed()
        let api = API(admit: false)
        let call = CallSession(user: user, api: api, media: Media(), permission: { _ in true })
        call.start()
        try await until { await api.after.count == 1 }
        call.finish()
        try await until { call.phase == .finished && user.ready }
        let finishes = await server.finished
        XCTAssertEqual(finishes.count, 1)
        XCTAssertNil(call.issue)
    }
}
