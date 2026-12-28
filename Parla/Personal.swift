import Foundation
import Observation

/// The messages the server has not confirmed yet, in a protected file of this user. Only they are kept on the device,
/// and only until the server has them, so closing the app doesn't lose what was written.
struct Outbox: Sendable {
    struct Message: Codable, Equatable { let id: UUID; let text: String }
    struct Content: Codable, Equatable {
        var messages: [Message] = []
        var draft = ""  // a message the server gave back, e.g. over the daily quota
    }

    let url: URL

    /// Throws while the file can't be read, e.g. on a locked device. Nothing there, or nothing usable: empty.
    func read() throws -> Content {
        let data: Data
        do { data = try Data(contentsOf: url) }
        catch CocoaError.fileReadNoSuchFile { return Content() }
        return (try? JSONDecoder().decode(Content.self, from: data)) ?? Content()
    }

    func write(_ content: Content) throws {
        if content == Content() { return try erase() }
        var folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        // Unless open: a reply may arrive just after the device is locked.
        try JSONEncoder().encode(content).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    func erase() throws {
        do { try FileManager.default.removeItem(at: url) } catch CocoaError.fileNoSuchFile {}
    }
}

extension Outbox {
    init(user: UUID) {
        url = URL.applicationSupportDirectory.appending(path: "Unsent/\(user.uuidString.lowercased()).json")
    }
}

/// The user's chat, notes and choices, as the server has them. Only unsent messages are stored on the device (Outbox).
/// The server decides about access, quotas and consents; this only shows and asks.
@MainActor @Observable
final class Personal {
    /// A message on the screen: the server's, or one the server has not confirmed yet.
    struct Entry: Identifiable, Equatable {
        enum State: Equatable { case sent, sending, failed, refused }
        let id: UUID  // stays the same when the server confirms the message
        var message: ChatMessage
        var state: State
        /// The server has not shown this message to us yet.
        var local: Bool { message.createdAt == 0 }
    }

    private(set) var entries: [Entry] = [] { didSet { keep() } }
    private(set) var hasMore = false
    private(set) var loaded = false
    private(set) var loadingOlder = false
    private(set) var sending = false
    private(set) var remaining: Int?
    private(set) var quotaUntil: Date?
    // The API has no read receipts. Only a position, never a message body, survives a relaunch.
    private struct ReadPosition: Codable {
        var time: Int64
        var ids: Set<UUID> // The server timestamps multiple messages in the same second.
    }
    @ObservationIgnored private var position: ReadPosition?
    @ObservationIgnored private var inboxRead = 0
    private var incoming: ChatMessage?
    var unread: ChatMessage? { agreed(.chat) ? incoming : nil }
    private(set) var preferences: PersonalPreferences?
    private(set) var memories: [MemoryNote]?
    private(set) var working = false  // a change of the notes or the choices
    var draft = "" { didSet { if draft.isEmpty, !oldValue.isEmpty { keep() } } }
    var problem: Issue?

    @ObservationIgnored private let api: any PersonalAPI
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let outbox: Outbox?
    @ObservationIgnored private var kept: Outbox.Content?  // what the file holds; nil until it was read
    @ObservationIgnored private let pause: @Sendable (Int) async throws -> Void
    @ObservationIgnored private var generation = 0  // grows with a deletion: an answer from before it is dropped
    @ObservationIgnored private var latestPage = 0
    @ObservationIgnored private var preferenceRead = 0
    @ObservationIgnored private var noteRead = 0

    init(api: any PersonalAPI, defaults: UserDefaults, outbox: Outbox? = nil,
         pause: @escaping @Sendable (Int) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.api = api
        self.defaults = defaults
        self.outbox = outbox
        self.pause = pause
        position = defaults.data(forKey: "parla.chat.read").flatMap { try? JSONDecoder().decode(ReadPosition.self, from: $0) }
    }

    var isLive: Bool { api is UserClient }
    func agreed(_ consent: Consent) -> Bool { preferences?.agreed(consent) == true }
    var memoryOn: Bool { preferences?.memoryEnabled == true && agreed(.memory) }
    var checkInsOn: Bool { memoryOn && preferences?.checkInsEnabled == true && agreed(.checkIns) }
    /// Someone else is writing a reply (another device), or ours was lost on the way: look again soon.
    var waiting: Bool { entries.contains { $0.state == .sending } }

    // MARK: Choices

    @discardableResult
    func loadPreferences() async -> Bool {
        guard !working else { return false }
        preferenceRead += 1
        let read = preferenceRead
        do {
            let result = try await api.preferences()
            guard read == preferenceRead else { return false }
            preferences = result
            let zone = TimeZone.current.identifier
            if let preferences, preferences.timezone != zone, !preferences.consents.isEmpty {
                let updated = try await api.update(PersonalChange(timezone: zone))
                if read == preferenceRead { self.preferences = updated }
            }
            return read == preferenceRead
        } catch {
            if preferences == nil { report(error, quietly: true) }
            return false
        }
    }

    @discardableResult
    func change(_ change: PersonalChange) async -> Bool {
        await work {
            self.preferenceRead += 1
            var change = change
            change.timezone = TimeZone.current.identifier
            self.preferences = try await self.api.update(change)
        }
    }

    func agree(to consents: [Consent]) async -> Bool {
        await change(PersonalChange(consents: PersonalChange.consents(consents)))
    }

    /// Memory needs its own consent. The notes go to a call's provider only with that provider's (toggles below it).
    func turnMemory(_ on: Bool) async {
        // A later opt-in must not undo the user's previous choice to stop sharing with a provider.
        let permissions: [Consent] = preferences?.consents[Consent.memory.rawValue] == nil
            ? [.memory, .voice, .video] : [.memory]
        let saved = await change(PersonalChange(consents: on ? PersonalChange.consents(permissions) : nil,
                                                 memoryEnabled: on, checkInsEnabled: on ? nil : false))
        if saved && !on { await unregisterPush() }
    }

    func turnCheckIns(_ on: Bool) async -> Bool {
        await change(PersonalChange(consents: on ? PersonalChange.consents([.checkIns]) : nil, checkInsEnabled: on))
    }

    // MARK: Unsent messages

    /// What an earlier launch could not send, once. It waits for the user's tap, with the ID it had.
    private func restore() {
        guard kept == nil, let content = try? outbox?.read() else { return }
        kept = content
        if draft.isEmpty { draft = content.draft }
        let unsent = content.messages.filter { message in !entries.contains { $0.id == message.id } }
        if !unsent.isEmpty { entries += unsent.map { Self.unsent($0.id, $0.text, .failed) } }
    }

    private func keep() {
        guard let outbox, let kept else { return }
        let content = Outbox.Content(
            messages: entries.filter { $0.local && ($0.state == .sending || $0.state == .failed) }
                .map { Outbox.Message(id: $0.id, text: $0.message.text) },
            draft: draft)
        guard content != kept, (try? outbox.write(content)) != nil else { return }
        self.kept = content
    }

    private static func unsent(_ id: UUID, _ text: String, _ state: Entry.State) -> Entry {
        Entry(id: id, message: ChatMessage(id: id, role: .user, source: .chat, text: text, status: .generating, createdAt: 0,
                                           clientMessageID: id), state: state)
    }

    // MARK: Chat

    private func savePosition(_ value: ReadPosition) {
        position = value
        defaults.set(try? JSONEncoder().encode(value), forKey: "parla.chat.read")
    }

    private func unseen(_ message: ChatMessage) -> Bool {
        guard let position else { return true }
        return message.createdAt > position.time ||
            (message.createdAt == position.time && !position.ids.contains(message.id))
    }

    /// Called only for a visible reply in the foreground. An older page cannot rewind the cursor.
    func markRead(through message: ChatMessage) {
        guard agreed(.chat), message.role == .assistant, message.status == .done, unseen(message),
              let index = entries.firstIndex(where: { $0.message.id == message.id }) else { return }
        var ids = Set<UUID>()
        if let position, position.time == message.createdAt { ids = position.ids }
        for entry in entries[...index].reversed() {
            if entry.message.createdAt < message.createdAt { break }
            if entry.message.role == .assistant && entry.message.status == .done { ids.insert(entry.message.id) }
        }
        savePosition(ReadPosition(time: message.createdAt, ids: ids))
        if let incoming, !unseen(incoming) { self.incoming = nil }
    }

    /// Read only the latest page with current chat consent. This never restores the outbox or changes chat pagination.
    func refreshInbox() async {
        inboxRead += 1
        let read = inboxRead
        guard agreed(.chat) else { incoming = nil; return }
        do {
            let page = try await api.messages(before: nil)
            guard !Task.isCancelled, read == inboxRead, agreed(.chat) else { return }
            let replies = page.messages.filter { $0.role == .assistant && $0.status == .done }
            if position == nil {
                // First login after an upgrade: don't badge a whole pre-existing conversation.
                let time = replies.last?.createdAt ?? 0
                savePosition(ReadPosition(time: time, ids: Set(replies.filter { $0.createdAt == time }.map(\.id))))
            }
            incoming = replies.last.flatMap { unseen($0) ? $0 : nil }
        } catch {
            // An unavailable or revoked chat must never surface stale text on the home screen.
            if read == inboxRead && !Task.isCancelled { incoming = nil }
        }
    }

    /// The latest messages. What is already on the screen from earlier pages stays.
    func loadChat() async {
        restore()
        latestPage += 1
        let read = latestPage
        let started = generation
        do {
            let page = try await api.messages(before: nil)
            guard started == generation, read == latestPage else { return }
            merge(page.messages, older: false)
            if position == nil && !page.messages.contains(where: { $0.role == .assistant }) {
                savePosition(ReadPosition(time: 0, ids: []))
            }
            if !loaded { hasMore = page.hasMore }
            loaded = true
        } catch { if !loaded { report(error, quietly: false) } }
    }

    func loadOlder() async {
        guard hasMore, !loadingOlder, let first = entries.first(where: { $0.state != .sending }) else { return }
        loadingOlder = true
        defer { loadingOlder = false }
        let started = generation
        do {
            let page = try await api.messages(before: first.message.id)
            guard started == generation else { return }
            merge(page.messages, older: true)
            hasMore = page.hasMore
        } catch let failure as ServiceFailure where failure.code == "message_not_found" {
            // Deleted on another device. What was never sent stays.
            let unsent = entries.filter(\.local).map { Self.unsent($0.id, $0.message.text, $0.state == .refused ? .refused : .failed) }
            reset()
            entries = unsent
            await loadChat()
        } catch { report(error, quietly: false) }
    }

    /// Load until this message is here, for a tapped notification. False: it isn't in this user's chat.
    func reveal(_ id: UUID) async -> Bool {
        await loadChat()
        for _ in 0..<10 {
            if entries.contains(where: { $0.message.id == id }) { return true }
            guard hasMore else { return false }
            await loadOlder()
        }
        return false
    }

    private func merge(_ messages: [ChatMessage], older: Bool) {
        var known = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        var added: [Entry] = []
        var seen = Set<UUID>()
        for message in messages {
            let id = message.clientMessageID ?? message.id
            guard seen.insert(id).inserted else { continue }
            let entry = Entry(id: id, message: message, state: Self.state(message))
            if let old = known[id] {
                // our own request knows better than a page read while it runs
                if old.state == .sending && sending && entry.state != .sent { continue }
                if old.local && !entry.local {  // it did arrive: it takes its place among the server's messages
                    known[id] = nil
                    added.append(entry)
                } else { known[id] = entry }
            } else { added.append(entry) }
        }
        let kept = entries.compactMap { known[$0.id] }
        let ids = Set(messages.map(\.id))
        if older { entries = added + kept; return }
        if messages.isEmpty {  // deleted on another device
            entries = kept.filter(\.local)
            return
        }
        // Unconfirmed messages stay last; a page newer than everything here means a gap, so start from it.
        let local = kept.filter { $0.state != .sent && !ids.contains($0.message.id) && $0.local }
        let confirmed = kept.filter { entry in !local.contains { $0.id == entry.id } }
        if loaded, !messages.isEmpty, !confirmed.isEmpty, !confirmed.contains(where: { ids.contains($0.message.id) }) {
            hasMore = true
            entries = added + local
        } else { entries = confirmed + added + local }
    }

    private static func state(_ message: ChatMessage) -> Entry.State {
        switch message.status {
        case .done: .sent
        case .generating: .sending
        case .failed: .failed
        case .refused: .refused
        }
    }

    /// Send the draft. The message keeps one ID through every retry, so it is answered and counted once.
    func send(tone: Preferences.Tone = .warm, length: Preferences.Length = .natural) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 2000, !sending else { return }
        if let quotaUntil, quotaUntil > Date() { return }
        restore()
        let id = UUID()
        entries.append(Self.unsent(id, text, .sending))
        draft = ""
        await deliver(ChatSend(clientMessageID: id, text: text, tone: tone, length: length))
    }

    func retry(_ entry: Entry, tone: Preferences.Tone = .warm, length: Preferences.Length = .natural) async {
        guard !sending, entry.state == .failed, let id = entry.message.clientMessageID else { return }
        set(id, .sending)
        await deliver(ChatSend(clientMessageID: id, text: entry.message.text, tone: tone, length: length))
    }

    private func set(_ id: UUID, _ state: Entry.State) {
        if let index = entries.firstIndex(where: { $0.id == id }) { entries[index].state = state }
    }

    private func deliver(_ message: ChatSend) async {
        sending = true
        defer { sending = false }
        let id = message.clientMessageID, started = generation
        do {
            for attempt in 0... {
                do {
                    let answer = try await api.send(message)
                    guard started == generation else { return }
                    // A page requested before this reply may still be empty.
                    latestPage += 1
                    quotaUntil = nil
                    remaining = answer.remaining
                    if let index = entries.firstIndex(where: { $0.id == id }) {
                        entries[index] = Entry(id: id, message: answer.message, state: .sent)
                    }
                    if !entries.contains(where: { $0.id == answer.reply.id }) {
                        entries.append(Entry(id: answer.reply.id, message: answer.reply, state: .sent))
                    }
                    inboxRead += 1
                    if answer.reply.role == .assistant, answer.reply.status == .done, unseen(answer.reply) {
                        incoming = answer.reply
                    }
                    return
                } catch let failure as ServiceFailure where failure.code == "message_in_progress" && attempt < 15 {
                    try await pause(failure.retry ?? 3)
                }
            }
        } catch {
            guard started == generation else { return }
            switch (error as? ServiceFailure)?.code {
            case "chat_quota":
                quotaUntil = Date().addingTimeInterval(Double((error as? ServiceFailure)?.retry ?? 3600))
                remaining = 0
                withdraw(id, text: message.text)
            case "consent_required":  // withdrawn on another device, or the text changed: the chat asks again
                withdraw(id, text: message.text)
                await loadPreferences()
            case "message_refused": set(id, .refused)
            case "message_deleted": entries.removeAll { $0.id == id }
            default: set(id, .failed)
            }
        }
    }

    /// It was not accepted: back to the text field, unless something new is there.
    private func withdraw(_ id: UUID, text: String) {
        if draft.isEmpty {
            draft = text
            entries.removeAll { $0.id == id }
        } else { set(id, .failed) }
    }

    // MARK: Notes

    func loadMemories() async {
        noteRead += 1
        let read = noteRead
        do {
            let notes = try await api.memories()
            if read == noteRead { memories = notes }
        }
        catch { report(error, quietly: memories != nil) }
    }

    func edit(_ note: MemoryNote, fact: String, date: Date?) async -> Bool {
        let change = MemoryChange(version: note.version, fact: fact, eventDate: date.map(MemoryNote.day.string(from:)))
        let done = await work {
            let updated = try await self.api.update(note.id, change)
            self.noteRead += 1
            self.memories = self.memories?.map { $0.id == updated.id ? updated : $0 }
        }
        if !done { await loadMemories() }  // it may have changed or gone meanwhile
        return done
    }

    func forget(_ note: MemoryNote) async {
        await work {
            try await self.api.deleteMemory(note.id)
            self.noteRead += 1
            self.memories?.removeAll { $0.id == note.id }
        }
    }

    func forgetEverything() async {
        await work {
            try await self.api.deleteMemories()
            self.noteRead += 1
            self.memories = []
        }
    }

    func deleteChat() async {
        await work {
            try await self.api.deleteMessages()
            self.erase()
        }
    }

    /// Chat and memory together. Both calls are safe to repeat, so a failure in between is just tried again.
    @discardableResult
    func deleteAll() async -> Bool {
        await work {
            try await self.api.deleteMemories()
            self.noteRead += 1
            self.memories = []
            try await self.api.deleteMessages()
            self.erase()
        }
    }

    /// The unsent messages too, even if this launch never read them.
    private func erase() {
        reset()
        draft = ""
        if let outbox, (try? outbox.erase()) != nil { kept = Outbox.Content() }
    }

    private func reset() {
        generation += 1
        inboxRead += 1
        incoming = nil
        savePosition(ReadPosition(time: 0, ids: []))
        entries = []
        hasMore = false
        loaded = false
    }

    // MARK: Notifications

    private var device: UUID {
        let key = "parla.device"
        if let id = defaults.string(forKey: key).flatMap(UUID.init(uuidString:)) { return id }
        let id = UUID()
        defaults.set(id.uuidString, forKey: key)
        return id
    }

    @ObservationIgnored private var registeredPush: String?

    func register(push token: String) async {
        guard checkInsOn, agreed(.chat), registeredPush != token, !Task.isCancelled else { return }
        do {
            try await api.setPush(device: device, token: token)
            if !Task.isCancelled && checkInsOn && agreed(.chat) { registeredPush = token }
        } catch {
            // Leave this token eligible for the next foreground registration.
            registeredPush = nil
        }
    }

    func unregisterPush() async {
        registeredPush = nil
        try? await api.deletePush(device: device)
    }

    // MARK: Errors

    @discardableResult
    private func work(_ action: () async throws -> Void) async -> Bool {
        guard !working else { return false }
        working = true
        defer { working = false }
        do { try await action(); return true }
        catch { report(error, quietly: false); return false }
    }

    private func report(_ error: any Error, quietly: Bool) {
        guard !quietly, !(error is CancellationError), (error as? URLError)?.code != .cancelled else { return }
        problem = switch (error as? ServiceFailure)?.code {
        case "version_mismatch", "memory_not_found": Issue("This note has changed", "Here is the latest version. Check it and try again.")
        case "invalid_user_token": .invalidSecret
        case "consent_required": Issue("Your consent is needed", "Review the details and agree before turning this on.")
        default: Issue("Something went wrong", "Check your connection and try again.")
        }
    }
}
