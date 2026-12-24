import Foundation
import Observation

@Observable
final class CaseAssistantService {
    private let gateway: any AssistantGateway
    private let log = ServiceLog(category: "Assistant")
    private let file = URL.applicationSupportDirectory.appending(path: "CaseBeacon/Assistant/chat-v1.json")
    private var archive: [AssistantTurn] = []
    private(set) var activeID: UUID?
    private(set) var loaded = false
    var storageError: String?
    @ObservationIgnored private var work: Task<Void, Never>?

    init(gateway: any AssistantGateway = AssistantChatClient()) {
        self.gateway = gateway
    }

    func turns(for caseID: UUID?) -> [AssistantTurn] {
        archive.filter { $0.caseID == caseID }
    }

    func show(_ topic: AssistantTopic, for item: ImmigrationCase) {
        guard loaded else { return }
        archive.append(
            AssistantTurn(
                id: UUID(), caseID: item.id, eventID: item.current.id, sentAt: Date(),
                question: topic.prompt, usedDocument: false, localChange: topic.details(for: item)
            ))
        log.event("Opened saved case details on device")
        save()
    }

    func sync(with board: CaseBoard) {
        do {
            if !loaded {
                do {
                    archive = try JSONDecoder().decode([AssistantTurn].self, from: Data(contentsOf: file))
                } catch CocoaError.fileReadNoSuchFile {
                    archive = []
                }
                loaded = true
                storageError = nil
            }
            guard board.loaded else { return }
            let existing = Set(board.items.map(\.id))
            let removed = Set(
                archive.compactMap { turn -> UUID? in
                    guard let id = turn.caseID, !existing.contains(id) else { return nil }
                    return turn.id
                })
            guard !removed.isEmpty else { return }
            if let activeID, removed.contains(activeID) { stop() }
            archive.removeAll { removed.contains($0.id) }
            save()
        } catch {
            log.failure("Could not load conversations")
            storageError = "Can’t open chat history. Try again after you unlock your device."
        }
    }

    func send(_ submission: AssistantSubmission, board: CaseBoard) {
        guard loaded, activeID == nil, AssistantPermission.canSend,
            submission.isCurrent(on: board)
        else { return }
        let id = submission.retryID ?? submission.id
        if let retry = submission.retryID {
            guard
                let index = archive.firstIndex(where: {
                    $0.id == retry && $0.caseID == submission.caseID && $0.eventID == submission.eventID
                        && $0.pendingRequest != nil
                })
            else { return }
            archive[index].failure = nil
        } else {
            archive.append(
                AssistantTurn(
                    id: id, caseID: submission.caseID, eventID: submission.eventID, sentAt: Date(),
                    question: submission.request.question, usedDocument: submission.request.document != nil,
                    pendingRequest: submission.request
                ))
        }
        activeID = id
        save()
        work = Task {
            do {
                guard submission.isCurrent(on: board), AssistantPermission.canSend
                else { throw CancellationError() }
                try Task.checkCancellation()
                let reply = try await gateway.answer(submission.request)
                try Task.checkCancellation()
                guard AssistantPermission.canSend else { throw CancellationError() }
                finish(id, answer: reply)
            } catch {
                // A canceled attempt must not finish a later manual retry of the same turn.
                guard !Task.isCancelled else { return }
                let failure =
                    error is CancellationError
                    ? AssistantFailure.interrupted : error as? AssistantFailure ?? .unavailable
                finish(id, failure: failure)
            }
        }
    }

    func stop() {
        guard let id = activeID else { return }
        work?.cancel()
        finish(id, failure: .interrupted)
    }

    private func finish(_ id: UUID, answer: AssistantAnswer? = nil, failure: AssistantFailure? = nil) {
        guard activeID == id,
            let index = archive.firstIndex(where: { $0.id == id })
        else { return }
        activeID = nil
        work = nil
        archive[index].answer = answer
        archive[index].failure = failure
        if answer != nil {
            // The full attachment is only retained for a failed request that can be retried.
            archive[index].pendingRequest = nil
            log.event("Reply received")
        } else if failure == .unsupported {
            log.failure("Reply contained unsupported statistics")
        } else if failure == .invalid {
            log.failure("Reply was incomplete or unreadable")
        } else {
            log.failure("Request did not complete")
        }
        save()
    }

    func markSaved(taskID: UUID, proposedTitle: String, turnID: UUID) {
        guard let index = archive.firstIndex(where: { $0.id == turnID }) else { return }
        archive[index].savedTasks[proposedTitle] = taskID
        save()
    }

    func clear(caseID: UUID?, all: Bool = false) {
        if archive.contains(where: { $0.id == activeID && (all || $0.caseID == caseID) }) { stop() }
        archive.removeAll { all || $0.caseID == caseID }
        save()
    }

    private func save() {
        guard loaded else { return }
        do {
            let manager = FileManager.default
            if archive.isEmpty {
                if manager.fileExists(atPath: file.path) { try manager.removeItem(at: file) }
            } else {
                var directory = file.deletingLastPathComponent()
                try manager.createDirectory(at: directory, withIntermediateDirectories: true)
                var properties = URLResourceValues()
                properties.isExcludedFromBackup = true
                try directory.setResourceValues(properties)
                let data = try JSONEncoder().encode(archive)
                try data.write(to: file, options: [.atomic, .completeFileProtection])
            }
            storageError = nil
        } catch {
            log.failure("Could not update conversation storage")
            storageError = "Can’t update chat history on this device. Your changes may not persist."
        }
    }
}
