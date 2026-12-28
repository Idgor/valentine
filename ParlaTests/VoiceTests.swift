import XCTest
@testable import Parla

@MainActor private final class Agent: VoiceMedia {
    let signals: AsyncStream<VoiceSignal>
    let pipe: AsyncStream<VoiceSignal>.Continuation
    var connected: (token: String, variables: [String: String])?
    var fails = false
    var leaves = false  // ends before connect returns
    var mic = true
    var closed = 0

    init() { (signals, pipe) = AsyncStream.makeStream(of: VoiceSignal.self) }
    func connect(token: String, variables: [String: String]) async throws {
        connected = (token, variables)
        if leaves {
            pipe.yield(.ended(failed: true))
            try await Task.sleep(for: .milliseconds(50))
        }
        if fails { throw URLError(.networkConnectionLost) }
    }
    func microphone(_ enabled: Bool) async throws { mic = enabled }
    func disconnect() async { closed += 1; pipe.finish() }
}

/// ElevenLabs and the app server are both faked here: no microphone, no network, no paid call.
@MainActor final class VoiceTests: XCTestCase {
    private func until(_ condition: () async -> Bool, line: UInt = #line) async throws {
        for _ in 0..<300 {
            if await condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Timed out", line: line)
    }

    private func isolated() -> UserDefaults {
        let suite = UUID().uuidString
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return UserDefaults(suiteName: suite)!
    }

    private func managed(settling: Int = 0) async -> (TestUser, ManagedUser) {
        let server = TestUser()
        await server.enableVoice(settling: settling)
        let user = ManagedUser(api: server, defaults: isolated())
        await user.refresh()
        return (server, user)
    }

    private func session(_ user: ManagedUser, _ agent: Agent, limit: Duration = .seconds(15),
                         allowed: Bool = true) -> VoiceSession {
        VoiceSession(user: user, media: agent, plan: ConversationPlan(seconds: 300), policy: user.state!.policy,
                     interruptionLimit: limit, permission: { allowed })
    }

    func testLimitIsTheLongestThatFitsAndOldServersHaveNone() {
        var policy = AppPolicy.demo
        policy.maxCallSeconds = 300
        XCTAssertFalse(policy.voice)
        XCTAssertNil(policy.voiceLimit(balance: 1000))
        policy.voiceEnabled = true
        XCTAssertFalse(policy.voice)
        policy.voiceCapsSeconds = [60, 90, 120, 300]
        XCTAssertEqual(policy.voiceLimit(balance: 145), 120)
        XCTAssertEqual(policy.voiceLimit(balance: 60), 60)
        XCTAssertNil(policy.voiceLimit(balance: 59))
        policy.maxCallSeconds = 100
        XCTAssertEqual(policy.voiceLimit(balance: 1000), 90)
        policy.callsEnabled = false
        XCTAssertFalse(policy.voice)
    }

    func testUnsortedOrTooShortLimitsAreRejected() async throws {
        let server = TestUser()
        for caps in [[90, 60], [60, 60], [30], [7200]] {
            await server.enableVoice(caps)
            let state = try await server.state()
            XCTAssertThrowsError(try state.validate(owner: server.userID))
        }
    }

    func testCallConnectsMutesAndSettlesOnce() async throws {
        let (server, user) = await managed()
        let agent = Agent()
        let call = session(user, agent)
        call.start()
        try await until { call.phase == .live }
        XCTAssertEqual(agent.connected?.token, "webrtc")
        XCTAssertEqual(agent.connected?.variables["conversation_context"], "None.")
        agent.pipe.yield(.speaking(true))
        try await until { call.speaking }
        call.toggleMic()
        try await until { call.muted }
        XCTAssertFalse(agent.mic)
        call.finish()
        call.finish()
        try await until { user.pending == nil && call.phase == .finished }
        XCTAssertEqual(agent.closed, 1)
        XCTAssertEqual(call.endedDuration, 1)
        let finished = await server.finished
        XCTAssertEqual(finished.count, 1)
        XCTAssertEqual(user.state?.balance.extra, 1031)
    }

    func testNothingIsReservedWithoutMicrophone() async throws {
        let (server, user) = await managed()
        let agent = Agent()
        let call = session(user, agent, allowed: false)
        call.start()
        try await until { call.phase == .finished }
        XCTAssertEqual(call.issue?.settings, true)
        let started = await server.started
        XCTAssertTrue(started.isEmpty)
        XCTAssertNil(user.pending)
    }

    func testCancelBeforeTheGrantReleasesIt() async throws {
        let (server, user) = await managed()
        await server.configureStart(delay: true)
        let agent = Agent()
        let call = session(user, agent)
        call.start()
        try await until { await server.started.count == 1 }
        call.finish()
        try await until { call.phase == .finished }
        XCTAssertNotNil(user.pending)
        try await until { user.pending == nil }
        XCTAssertNil(agent.connected)
        XCTAssertNil(call.endedDuration)
        let finished = await server.finished
        XCTAssertEqual(finished.count, 1)
    }

    func testFailedConnectionReleasesTheReservation() async throws {
        let (server, user) = await managed()
        let agent = Agent()
        agent.fails = true
        let call = session(user, agent)
        call.start()
        try await until { call.phase == .finished && user.pending == nil }
        XCTAssertEqual(call.issue?.title, Issue.voiceConnection.title)
        XCTAssertEqual(agent.closed, 1)
        let finished = await server.finished
        XCTAssertEqual(finished.count, 1)
    }

    func testAgentGoneBeforeTheCallIsLive() async throws {
        let (_, user) = await managed()
        let agent = Agent()
        agent.leaves = true
        let call = session(user, agent)
        call.start()
        try await until { call.phase == .finished && user.pending == nil }
        XCTAssertNotNil(call.issue)
    }

    func testGrantOverTheRequestIsRefused() async throws {
        let (server, user) = await managed()
        await server.configureStart(badGrant: true)
        let agent = Agent()
        let call = session(user, agent)
        call.start()
        try await until { call.phase == .finished && user.pending == nil }
        XCTAssertNil(agent.connected)
    }

    func testAgentEndsTheCall() async throws {
        let (_, user) = await managed()
        let agent = Agent()
        let call = session(user, agent)
        call.start()
        try await until { call.phase == .live }
        agent.pipe.yield(.ended(failed: false))
        try await until { call.phase == .finished }
        XCTAssertNil(call.issue)
    }

    func testBackground() async throws {
        for allowed in [true, false] {
            let (_, user) = await managed()
            let call = session(user, Agent())
            call.start()
            try await until { call.phase == .live }
            call.enteredBackground(allowed: allowed)
            XCTAssertEqual(call.phase, allowed ? .live : .closing)
            call.finish()
            try await until { call.phase == .finished && user.pending == nil }
        }
    }

    func testOnlyALongInterruptionEndsTheCall() async throws {
        let (_, user) = await managed()
        let call = session(user, Agent(), limit: .milliseconds(80))
        call.start()
        try await until { call.phase == .live }
        call.interruption(began: true)
        XCTAssertTrue(call.interrupted)
        call.interruption(began: false)
        try await Task.sleep(for: .milliseconds(160))
        XCTAssertEqual(call.phase, .live)
        call.interruption(began: true)
        try await until { call.phase == .finished }
        XCTAssertEqual(call.issue?.title, "Call ended")
    }

    /// 202: the balance is shown, no call starts, and the next refresh asks again, also after a relaunch.
    func testUnconfirmedDurationBlocksOnlyCalls() async throws {
        let server = TestUser()
        await server.enableVoice(settling: 2)
        let defaults = isolated()
        let user = ManagedUser(api: server, defaults: defaults)
        await user.refresh()
        let id = UUID()
        _ = try await user.openVoice(id: id, plan: ConversationPlan())
        await user.close(id: id)
        XCTAssertEqual(user.settling, 3)
        XCTAssertEqual(user.nextRefresh, 3)
        XCTAssertNil(user.problem)
        XCTAssertFalse(user.ready)
        do {
            _ = try await user.openVoice(id: UUID(), plan: ConversationPlan())
            XCTFail("Started over an unconfirmed call")
        } catch {}
        let next = ManagedUser(api: server, defaults: defaults)
        await next.refresh()
        XCTAssertEqual(next.settling, 3)
        await next.refresh()
        XCTAssertNil(next.settling)
        XCTAssertNil(next.pending)
        XCTAssertTrue(next.ready)
        let started = await server.started
        XCTAssertEqual(started, [id])
    }
}
