import Foundation
import XCTest
@testable import Parla

/// The server's side of PersonalAPI, in memory. `answers` are what the next sends do.
actor FakePersonal: PersonalAPI {
    enum Answer { case reply, fail(Int, String, Int?), lost }
    var answers: [Answer] = []
    var sent: [ChatSend] = []
    var log: [ChatMessage] = []
    var pageSize = 50
    var notes: [MemoryNote] = []
    var changes: [PersonalChange] = []
    var calls: [String] = []
    var hold: CheckedContinuation<Void, Never>?
    var holding = false
    var holdingPage = false
    var current = PersonalPreferences(consents: ["chat": 1], requiredConsents: ["chat": 1, "memory": 1], memoryEnabled: false,
                                      checkInsEnabled: false, checkInsPerWeek: 2, quietStart: 1260, quietEnd: 540,
                                      timezone: TimeZone.current.identifier)

    func plan(_ answers: [Answer]) { self.answers = answers }
    func seed(_ messages: [ChatMessage], pageSize: Int = 50) { log = messages; self.pageSize = pageSize }
    func seed(notes: [MemoryNote]) { self.notes = notes }
    func holdNext() { holding = true }
    func holdNextPage() { holdingPage = true }
    func release() { hold?.resume(); hold = nil }
    func setTimezone(_ name: String) { current.timezone = name }

    static func failure(_ status: Int, _ code: String, _ retry: Int? = nil) -> ServiceFailure {
        let wait = retry.map { #","retry_after_seconds":\#($0)"# } ?? ""
        return ServiceFailure(status, data: Data(#"{"code":"\#(code)"\#(wait)}"#.utf8))
    }

    func messages(before: UUID?) async throws -> ChatPage {
        calls.append("page")
        let end = before == nil ? log.count : log.firstIndex { $0.id == before } ?? -1
        guard end >= 0 else { throw Self.failure(404, "message_not_found") }
        let start = max(0, end - pageSize)
        let response = ChatPage(messages: Array(log[start..<end]), hasMore: start > 0)
        if holdingPage { holdingPage = false; await withCheckedContinuation { hold = $0 } }
        return response
    }

    func send(_ message: ChatSend) async throws -> ChatAnswer {
        sent.append(message)
        if holding { holding = false; await withCheckedContinuation { hold = $0 } }
        switch answers.isEmpty ? .reply : answers.removeFirst() {
        case .fail(let status, let code, let retry): throw Self.failure(status, code, retry)
        case .lost:  // it was answered, but the answer didn't arrive
            _ = answer(message)
            throw URLError(.timedOut)
        case .reply: return answer(message)
        }
    }

    private func answer(_ message: ChatSend) -> ChatAnswer {
        if let index = log.firstIndex(where: { $0.clientMessageID == message.clientMessageID }) {
            return ChatAnswer(message: log[index], reply: log[index + 1], remaining: 49)
        }
        let mine = ChatMessage(id: UUID(), role: .user, source: .chat, text: message.text, status: .done, createdAt: 10,
                               clientMessageID: message.clientMessageID)
        let reply = ChatMessage(id: UUID(), role: .assistant, source: .chat, text: "Reply", status: .done, createdAt: 11)
        log += [mine, reply]
        return ChatAnswer(message: mine, reply: reply, remaining: 49)
    }

    func deleteMessages() async throws { calls.append("deleteMessages"); log = [] }
    func memories() async throws -> [MemoryNote] { notes }
    func update(_ id: UUID, _ change: MemoryChange) async throws -> MemoryNote {
        guard let index = notes.firstIndex(where: { $0.id == id }), notes[index].version == change.version else {
            throw Self.failure(409, "version_mismatch")
        }
        notes[index] = MemoryNote(id: id, fact: change.fact, source: "user", eventDate: change.eventDate, updatedAt: 2,
                                  expiresAt: 3, version: change.version + 1)
        return notes[index]
    }
    func deleteMemory(_ id: UUID) async throws { notes.removeAll { $0.id == id } }
    func deleteMemories() async throws { calls.append("deleteMemories"); notes = [] }
    func preferences() async throws -> PersonalPreferences { current }
    func update(_ change: PersonalChange) async throws -> PersonalPreferences {
        changes.append(change)
        for (name, version) in change.consents ?? [:] { current.consents[name] = version }
        current.memoryEnabled = change.memoryEnabled ?? current.memoryEnabled
        current.checkInsEnabled = change.checkInsEnabled ?? current.checkInsEnabled
        current.timezone = change.timezone ?? current.timezone
        return current
    }
    private var failNextPush = false
    func rejectOneRegistration() { failNextPush = true }
    func setPush(device: UUID, token: String) async throws {
        calls.append("push \(device) \(token)")
        if failNextPush {
            failNextPush = false
            throw URLError(.timedOut)
        }
    }
    func deletePush(device: UUID) async throws { calls.append("unpush \(device)") }
}

@MainActor final class PersonalTests: XCTestCase {
    private func make(_ api: FakePersonal, _ outbox: Outbox? = nil) -> Personal {
        let suite = UUID().uuidString
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: suite) }
        return Personal(api: api, defaults: UserDefaults(suiteName: suite)!, outbox: outbox, pause: { _ in })
    }

    private func makeOutbox() -> Outbox {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return Outbox(url: folder.appending(path: "unsent.json"))
    }

    private func line(_ n: Int, _ role: ChatMessage.Role = .assistant) -> ChatMessage {
        ChatMessage(id: UUID(), role: role, source: .chat, text: "\(n)", status: .done, createdAt: Int64(n + 1))
    }

    private func texts(_ personal: Personal) -> [String] { personal.entries.map(\.message.text) }

    func testOnlyGeneratedMemoryHeadingsAreShortened() {
        func note(_ text: String, _ source: String = "chat") -> MemoryNote {
            MemoryNote(id: UUID(), fact: text, source: source, updatedAt: 1, expiresAt: 2, version: 1)
        }
        let text = "The user has a second date on Friday."
        XCTAssertEqual(note(text).title, "Second date on Friday")
        XCTAssertEqual(note(text).fact, text)
        XCTAssertEqual(note(text, "user").title, text)
        XCTAssertEqual(note("The user has an interview tomorrow.").title, "Interview tomorrow")
        XCTAssertEqual(note("The user has no appointment.").title, "The user has no appointment.")
    }

    func testHomeUsesAnAccountLocalReadPositionAndNeverPersistsTheText() async {
        let suite = UUID().uuidString
        defer { UserDefaults().removePersistentDomain(forName: suite) }
        let defaults = UserDefaults(suiteName: suite)!
        let api = FakePersonal(), personal = Personal(api: api, defaults: defaults)
        let old = line(12)
        await api.seed([old])
        await personal.refreshInbox()
        let calls = await api.calls
        XCTAssertTrue(calls.isEmpty)
        await personal.loadPreferences()
        await personal.refreshInbox()
        XCTAssertNil(personal.unread)

        let reply = ChatMessage(id: UUID(), role: .assistant, source: .checkIn, text: "Private follow-up",
                                status: .done, createdAt: old.createdAt)
        await api.seed([old, reply, line(13, .call)])
        await personal.refreshInbox()
        XCTAssertEqual(personal.unread, reply)
        XCTAssertTrue(personal.entries.isEmpty)
        await personal.loadChat()
        personal.markRead(through: old)
        XCTAssertEqual(personal.unread, reply)
        personal.markRead(through: reply)
        XCTAssertNil(personal.unread)
        XCTAssertFalse(String(decoding: defaults.data(forKey: "parla.chat.read") ?? Data(), as: UTF8.self).contains(reply.text))

        let reopened = Personal(api: api, defaults: defaults)
        await reopened.loadPreferences()
        await reopened.refreshInbox()
        XCTAssertNil(reopened.unread)
        let newer = line(40)
        await api.seed([old, reply, newer])
        await reopened.refreshInbox()
        XCTAssertEqual(reopened.unread, newer)
        let other = make(api)
        await other.loadPreferences()
        await other.refreshInbox()
        XCTAssertNil(other.unread)
        await reopened.deleteChat()
        XCTAssertNil(reopened.unread)
    }

    func testHomeDropsAnOutstandingRequestOnDeletionAndHonorsWithdrawnConsent() async {
        let api = FakePersonal(), personal = make(api)
        await personal.loadPreferences()
        await personal.refreshInbox()
        await api.seed([line(1)])
        await api.holdNextPage()
        let fetch = Task { await personal.refreshInbox() }
        while await api.hold == nil { await Task.yield() }
        await personal.deleteChat()
        await api.release()
        await fetch.value
        XCTAssertNil(personal.unread)
        await api.seed([line(3)])
        await personal.refreshInbox()
        XCTAssertNotNil(personal.unread)
        _ = await personal.change(PersonalChange(consents: PersonalChange.consents([.chat], given: false)))
        XCTAssertNil(personal.unread)
    }

    func testAMessageAndItsReply() async {
        let api = FakePersonal(), personal = make(api)
        await personal.loadChat()
        personal.draft = "  Hi  "
        await personal.send(tone: .calm, length: .short)
        XCTAssertEqual(texts(personal), ["Hi", "Reply"])
        XCTAssertEqual(personal.draft, "")
        XCTAssertEqual(personal.remaining, 49)
        let sent = await api.sent
        XCTAssertEqual(sent.first?.tone, .calm)
        await personal.loadChat()  // the server's copy is the same message
        XCTAssertEqual(texts(personal), ["Hi", "Reply"])
        personal.draft = "   "
        await personal.send()
        let count = await api.sent.count
        XCTAssertEqual(count, 1)
    }

    func testARetryKeepsTheMessageAndItsID() async {
        let api = FakePersonal(), personal = make(api)
        await api.plan([.lost, .fail(503, "service_unavailable", 5), .reply])
        personal.draft = "Hi"
        await personal.send()
        XCTAssertEqual(personal.entries.map(\.state), [.failed])
        await personal.retry(personal.entries[0])
        XCTAssertEqual(personal.entries.map(\.state), [.failed])
        await personal.retry(personal.entries[0])
        XCTAssertEqual(texts(personal), ["Hi", "Reply"])
        let sent = await api.sent
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(Set(sent.map(\.clientMessageID)).count, 1)
        let stored = await api.log.count
        XCTAssertEqual(stored, 2)
    }

    func testAnUnsentMessageSurvivesARestart() async throws {
        let api = FakePersonal(), outbox = makeOutbox()
        await api.seed([line(0), line(1)])
        await api.plan([.fail(503, "service_unavailable", nil)])
        let first = make(api, outbox)
        await first.loadChat()
        first.draft = "Hi"
        await first.send()
        XCTAssertEqual(try outbox.read().messages.map(\.text), ["Hi"])

        let second = make(api, outbox)
        await second.loadChat()
        XCTAssertEqual(texts(second), ["0", "1", "Hi"])
        XCTAssertEqual(second.entries.last?.state, .failed)
        await second.retry(second.entries[2])
        XCTAssertEqual(texts(second), ["0", "1", "Hi", "Reply"])
        let sent = await api.sent
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(Set(sent.map(\.clientMessageID)).count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: outbox.url.path))  // the server has it now
    }

    func testAMessageIsKeptWhileItIsBeingSent() async throws {
        let api = FakePersonal(), outbox = makeOutbox(), personal = make(api, outbox)
        await api.holdNext()
        personal.draft = "Hi"
        let sending = Task { await personal.send() }
        while await api.hold == nil { await Task.yield() }
        XCTAssertEqual(try outbox.read(), Outbox.Content(messages: [.init(id: personal.entries[0].id, text: "Hi")]))
        await api.release()
        await sending.value
        XCTAssertEqual(try outbox.read(), Outbox.Content())
    }

    func testAMessageThatArrivedBeforeTheRestartIsNotDoubled() async throws {
        let api = FakePersonal(), outbox = makeOutbox()
        await api.seed([line(0), line(1)])
        await api.plan([.lost])
        let first = make(api, outbox)
        first.draft = "Hi"
        await first.send()
        let second = make(api, outbox)
        await second.loadChat()
        XCTAssertEqual(texts(second), ["0", "1", "Hi", "Reply"])
        XCTAssertEqual(second.entries.map(\.state), [.sent, .sent, .sent, .sent])
        XCTAssertEqual(try outbox.read(), Outbox.Content())
    }

    func testTheTextGivenBackSurvivesARestart() async throws {
        let api = FakePersonal(), outbox = makeOutbox()
        await api.plan([.fail(429, "chat_quota", 3600)])
        let first = make(api, outbox)
        first.draft = "One more"
        await first.send()
        let second = make(api, outbox)
        await second.loadChat()
        XCTAssertEqual(second.draft, "One more")
        XCTAssertTrue(second.entries.isEmpty)
        await second.send()
        XCTAssertEqual(try outbox.read(), Outbox.Content())
    }

    func testDeletingTheChatDeletesTheUnsentToo() async throws {
        let api = FakePersonal(), outbox = makeOutbox()
        await api.plan([.fail(503, "service_unavailable", nil)])
        let first = make(api, outbox)
        first.draft = "Hi"
        await first.send()
        let second = make(api, outbox)  // the chat was not opened in this launch
        await second.deleteAll()
        XCTAssertFalse(FileManager.default.fileExists(atPath: outbox.url.path))
        await second.loadChat()
        XCTAssertTrue(second.entries.isEmpty)
    }

    func testAReplyBeingWrittenIsWaitedFor() async {
        let api = FakePersonal(), personal = make(api)
        await api.plan([.fail(409, "message_in_progress", 3), .fail(409, "message_in_progress", 3), .reply])
        personal.draft = "Hi"
        await personal.send()
        XCTAssertEqual(personal.entries.map(\.state), [.sent, .sent])
    }

    func testTheDailyQuotaGivesTheTextBack() async {
        let api = FakePersonal(), personal = make(api)
        await api.plan([.fail(429, "chat_quota", 3600)])
        personal.draft = "One more"
        await personal.send()
        XCTAssertEqual(personal.draft, "One more")
        XCTAssertTrue(personal.entries.isEmpty)
        XCTAssertGreaterThan(personal.quotaUntil ?? .distantPast, Date().addingTimeInterval(3500))
        await personal.send()  // nothing goes out until then
        let count = await api.sent.count
        XCTAssertEqual(count, 1)
    }

    func testARefusedMessageIsNotRepeated() async {
        let api = FakePersonal(), personal = make(api)
        await api.plan([.fail(403, "message_refused", nil)])
        personal.draft = "Hm"
        await personal.send()
        XCTAssertEqual(personal.entries.map(\.state), [.refused])
        await personal.retry(personal.entries[0])
        let count = await api.sent.count
        XCTAssertEqual(count, 1)
    }

    func testPagesAndTheTappedMessage() async {
        let api = FakePersonal(), personal = make(api)
        let all = (0..<7).map { line($0) }
        await api.seed(all, pageSize: 3)
        await personal.loadChat()
        XCTAssertEqual(texts(personal), ["4", "5", "6"])
        await personal.loadOlder()
        XCTAssertEqual(texts(personal), ["1", "2", "3", "4", "5", "6"])
        XCTAssertTrue(personal.hasMore)
        let found = await personal.reveal(all[0].id)
        XCTAssertTrue(found)
        XCTAssertEqual(texts(personal), ["0", "1", "2", "3", "4", "5", "6"])
        let stranger = await personal.reveal(UUID())  // e.g. another user's notification
        XCTAssertFalse(stranger)
        await api.seed(all + (7..<20).map { line($0) }, pageSize: 3)  // much happened meanwhile: no hole in the chat
        await personal.loadChat()
        XCTAssertEqual(texts(personal), ["17", "18", "19"])
        XCTAssertTrue(personal.hasMore)
        await api.seed([])
        await personal.loadChat()
        XCTAssertTrue(personal.entries.isEmpty)
    }

    func testOldPageCannotEraseANewReplyAndRepeatsDoNotDuplicateBubbles() async {
        let api = FakePersonal(), personal = make(api)
        await personal.loadChat()
        await api.holdNextPage()
        let loading = Task { await personal.loadChat() }
        while await api.hold == nil { await Task.yield() }
        personal.draft = "Hello"
        await personal.send()
        await api.release()
        await loading.value
        XCTAssertEqual(texts(personal), ["Hello", "Reply"])
        let last = line(12)
        await api.seed([last, last])
        await personal.loadChat()
        await personal.loadChat()
        XCTAssertEqual(texts(personal), ["12"])
    }

    func testDeletingDropsALateReply() async {
        let api = FakePersonal(), personal = make(api)
        await api.holdNext()
        personal.draft = "Hi"
        let sending = Task { await personal.send() }
        while await api.hold == nil { await Task.yield() }
        let done = await personal.deleteAll()
        XCTAssertTrue(done)
        await api.release()
        await sending.value
        XCTAssertTrue(personal.entries.isEmpty)
        let calls = await api.calls
        XCTAssertEqual(calls, ["deleteMemories", "deleteMessages"])
    }

    func testMemoryNeedsItsConsentAndKeepsTheLatestVersion() async {
        let api = FakePersonal(), personal = make(api)
        await personal.loadPreferences()
        XCTAssertFalse(personal.memoryOn)
        await personal.turnMemory(true)
        XCTAssertTrue(personal.memoryOn && personal.agreed(.voice) && personal.agreed(.video))
        XCTAssertFalse(personal.agreed(.checkIns))
        let note = MemoryNote(id: UUID(), fact: "A date on Friday.", source: "chat", eventDate: "2026-12-25", updatedAt: 1,
                              expiresAt: 2, version: 1)
        await api.seed(notes: [note])
        await personal.loadMemories()
        let saved = await personal.edit(note, fact: "A date on Saturday.", date: MemoryNote.day.date(from: "2026-12-26"))
        XCTAssertTrue(saved)
        XCTAssertEqual(personal.memories?.first?.eventDate, "2026-12-26")
        let stale = await personal.edit(note, fact: "Old", date: nil)
        XCTAssertFalse(stale)
        XCTAssertNotNil(personal.problem)
        XCTAssertEqual(personal.memories?.first?.fact, "A date on Saturday.")
        await personal.forget(personal.memories![0])
        XCTAssertEqual(personal.memories, [])
    }

    func testReenablingMemoryRespectsWithdrawalAndLeavesCheckInsOff() async {
        let api = FakePersonal(), personal = make(api)
        await personal.loadPreferences()
        await personal.turnMemory(true)
        _ = await personal.turnCheckIns(true)
        XCTAssertTrue(personal.checkInsOn)
        await personal.change(PersonalChange(consents: PersonalChange.consents([.video], given: false)))
        await personal.turnMemory(false)
        XCTAssertFalse(personal.memoryOn || personal.checkInsOn)
        let calls = await api.calls
        XCTAssertTrue(calls.last?.hasPrefix("unpush ") == true)
        await personal.turnMemory(true)
        XCTAssertTrue(personal.memoryOn && personal.agreed(.voice))
        XCTAssertFalse(personal.agreed(.video) || personal.checkInsOn)
    }

    func testTheTimeZoneFollowsTheDevice() async {
        let api = FakePersonal(), personal = make(api)
        await api.setTimezone("Pacific/Apia")
        await personal.loadPreferences()
        XCTAssertEqual(personal.preferences?.timezone, TimeZone.current.identifier)
    }

    func testTheDeviceKeepsItsID() async {
        let api = FakePersonal(), personal = make(api)
        await personal.turnMemory(true)
        _ = await personal.turnCheckIns(true)
        await personal.register(push: "ab")
        await personal.unregisterPush()
        let calls = await api.calls
        guard calls.count == 2 else { return XCTFail("Expected registration and removal") }
        XCTAssertEqual(calls[0].split(separator: " ")[1], calls[1].split(separator: " ")[1])
    }

    func testPushWaitsForConsentAndRetriesTheSameTokenAfterTimeout() async {
        let api = FakePersonal(), personal = make(api)
        await personal.register(push: "ab")
        await personal.turnMemory(true)
        await personal.register(push: "ab")
        _ = await personal.turnCheckIns(true)
        await api.rejectOneRegistration()
        await personal.register(push: "ab")
        await personal.register(push: "ab")
        await personal.register(push: "ab")
        await personal.register(push: "cd")
        _ = await personal.turnCheckIns(false)
        await personal.unregisterPush()
        await personal.register(push: "ef")
        _ = await personal.turnCheckIns(true)
        await personal.register(push: "cd")
        let calls = await api.calls
        XCTAssertEqual(calls.map { $0.hasPrefix("push ") ? String($0.suffix(2)) : "delete" },
                       ["ab", "ab", "cd", "delete", "cd"])
    }

    func testNullWithdrawsAndClears() throws {
        func json(_ value: any Encodable) throws -> String {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return String(decoding: try encoder.encode(value), as: UTF8.self)
        }
        XCTAssertEqual(try json(PersonalChange(consents: PersonalChange.consents([.voice], given: false))),
                       #"{"consents":{"voice":null}}"#)
        XCTAssertEqual(try json(PersonalChange(quietStart: 0)), #"{"quietStart":0}"#)
        XCTAssertEqual(try json(MemoryChange(version: 2, fact: "A", eventDate: nil)), #"{"eventDate":null,"fact":"A","version":2}"#)
    }

    func testTheContractsExamplesDecode() throws {
        let url = try XCTUnwrap(Bundle(for: PersonalTests.self).url(forResource: "ParlaAPI", withExtension: "json"))
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        let schemas = (root["components"] as! [String: Any])["schemas"] as! [String: Any]
        func example<T: Decodable>(_ name: String, _ type: T.Type) throws -> T {
            let first = ((schemas[name] as! [String: Any])["examples"] as! [Any])[0]
            return try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: first))
        }
        let page = try example("ChatPage", ChatPage.self)
        XCTAssertEqual(page.messages.map(\.source), [.video, .checkIn, .chat, .chat])
        XCTAssertEqual(page.messages[0].call?.seconds, 95)
        let answer = try example("ChatAnswer", ChatAnswer.self)
        XCTAssertEqual(answer.remaining, 49)
        let data = try JSONEncoder().encode(ChatAnswer(message: answer.message, reply: answer.reply, remaining: nil))
        XCTAssertNil(try JSONDecoder().decode(ChatAnswer.self, from: data).remaining)
        XCTAssertNotNil(try example("Memory", MemoryNote.self).date)
        XCTAssertTrue(try example("Preferences", PersonalPreferences.self).agreed(.memory))
    }

    func testTheNotificationCarriesOnlyAnID() {
        let id = UUID()
        XCTAssertEqual(Push.messageID(["messageID": id.uuidString.lowercased(), "aps": [:]]), id)
        XCTAssertNil(Push.messageID(["messageID": "x"]))
        XCTAssertNil(Push.messageID([:]))
    }

    func testTheSwitchesAreOffUnlessTheServerSaysSo() throws {
        var policy = AppPolicy.demo
        XCTAssertFalse(policy.chat || policy.memory || policy.checkIns)
        policy.checkInsEnabled = true
        XCTAssertFalse(policy.checkIns)
        policy.chatEnabled = true
        policy.memoryEnabled = true
        XCTAssertTrue(policy.checkIns)
    }
}
