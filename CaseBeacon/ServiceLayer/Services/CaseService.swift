import Foundation

protocol CaseStatusSource: Sendable {
    func lookup(_ receipt: ReceiptNumber, mode: CheckMode) async throws -> OfficialStatus
}

enum CheckResult: Sendable {
    case unchanged
    case changed(CaseEvent)
    case failed(CaseError)
}

actor CaseService {
    private let log = ServiceLog(category: "Cases")
    private let alerts: CaseAlerts
    private let reminders: ReminderService
    private let store: CaseStore
    private let source: (any CaseStatusSource)?
    private var pending = Set<ReceiptNumber>()

    init(store: CaseStore, source: (any CaseStatusSource)?, reminders: ReminderService, alerts: CaseAlerts) {
        self.alerts = alerts
        self.reminders = reminders
        self.store = store
        self.source = source
    }

    func all() throws -> [ImmigrationCase] {
        let records = try store.load()
        #if DEBUG
            if let test = try? debugStore.load().first { return records + [test] }
        #endif
        return records
    }

    #if DEBUG
        private var debugStore: CaseStore {
            CaseStore(directory: store.file.deletingLastPathComponent().appending(path: "Debug"))
        }

        func openTestCase() throws -> UUID {
            let local = debugStore
            if let existing = try local.load().first { return existing.id }
            let item = try DebugCase.make(source: local.file)
            try local.save([item])
            log.event("Local test case created")
            return item.id
        }
    #endif

    private func storage(for id: UUID) -> CaseStore {
        #if DEBUG
            if (try? debugStore.load().first?.id) == id { return debugStore }
        #endif
        return store
    }

    func add(receipt input: String, name: String = "", priority: Priority = .medium) async throws
        -> ImmigrationCase
    {
        log.event("Add started")
        let receipt: ReceiptNumber
        do {
            receipt = try ReceiptNumber(input)
        } catch {
            log.failure("Invalid receipt format")
            throw error
        }
        if let existing = try all().first(where: { $0.receipt == receipt }) {
            log.event("Already tracked")
            throw CaseError.duplicate(existing.id)
        }
        let status = try await lookup(receipt)
        var cases = try store.load()
        let now = Date()
        var item = ImmigrationCase(
            id: UUID(), receipt: receipt, addedAt: now, name: name, priority: priority,
            current: CaseEvent(id: UUID(), status: status, observedAt: now), checkedAt: now
        )
        Preparation.refresh(&item)
        cases.append(item)
        try store.save(cases)
        log.event("Add succeeded")
        return item
    }

    func edit(_ id: UUID, name: String, priority: Priority, manualForm: String?) throws {
        try update(id) { item in
            item.name = name
            item.priority = priority
            if item.current.status.form == nil {
                item.manualForm = manualForm
            }
            Preparation.refresh(&item)
        }
        log.event("Edit saved")
    }

    func delete(_ id: UUID) async throws {
        let store = storage(for: id)
        var cases = try store.load()
        guard let item = cases.first(where: { $0.id == id }) else { throw CaseError.missingCase }
        cases.removeAll { $0.id == id }
        try store.save(cases)
        for task in item.tasks where task.reminder != nil { reminders.cancel(task.reminderID ?? task.id) }
        await alerts.cancel(caseID: id)
        log.event("Delete completed")
    }

    func refresh(_ id: UUID, mode: CheckMode = .manual) async -> CheckResult {
        do {
            guard let item = try all().first(where: { $0.id == id }) else { return .failed(.missingCase) }
            #if DEBUG
                if item.current.status.source.isFileURL { return .unchanged }
            #endif
            let status = try await lookup(item.receipt, mode: mode)
            let result: CheckResult = try update(id) { record in
                record.checkedAt = Date()
                guard !record.current.status.matches(status) else { return .unchanged }
                record.previous.append(record.current)
                let event = CaseEvent(id: UUID(), status: status, observedAt: record.checkedAt)
                record.current = event
                Preparation.refresh(&record)
                return .changed(event)
            }
            if case .changed(let event) = result {
                await alerts.changed(caseID: id, eventID: event.id)
                log.event("Status changed; history saved")
            } else {
                log.event("Status unchanged; check time saved")
            }
            return result
        } catch let error as CaseError {
            return .failed(error)
        } catch {
            return .failed(.unavailable)
        }
    }

    func refreshAll(
        mode: CheckMode = .manual, progress: @Sendable (UUID, CheckResult) async -> Void
    ) async throws {
        let ids = try all().map(\.id)
        log.event("Batch check started")
        for id in ids {
            try Task.checkCancellation()
            await progress(id, refresh(id, mode: mode))
        }
        log.event("Batch check finished")
    }

    @discardableResult
    func addTask(to id: UUID, title: String, officialDeadline: DateComponents? = nil) throws -> UUID {
        let task = CaseTask(id: UUID(), title: title, officialDeadline: officialDeadline)
        try update(id) { item in
            item.tasks.append(task)
        }
        log.event("Task added")
        return task.id
    }

    func setCompleted(_ completed: Bool, caseID: UUID, taskID: UUID) throws {
        let requestID = try update(caseID) { item in
            guard let index = item.tasks.firstIndex(where: { $0.id == taskID }) else {
                throw CaseError.missingTask
            }
            item.tasks[index].completed = completed
            let requestID = item.tasks[index].reminderID ?? taskID
            if completed {
                item.tasks[index].reminder = nil
                item.tasks[index].reminderID = nil
            }
            return requestID
        }
        if completed { reminders.cancel(requestID) }
        log.event(completed ? "Task completed" : "Task reopened")
    }

    func setReminder(_ date: Date?, caseID: UUID, taskID: UUID) async throws {
        let newID: UUID?
        if let date {
            newID = try await reminders.schedule(caseID: caseID, taskID: taskID, at: date)
        } else {
            newID = nil
        }
        do {
            let previousID = try update(caseID) { item in
                guard let index = item.tasks.firstIndex(where: { $0.id == taskID && !$0.completed }) else {
                    throw CaseError.missingTask
                }
                let previousID = item.tasks[index].reminderID ?? taskID
                item.tasks[index].reminder = date
                item.tasks[index].reminderID = newID
                return previousID
            }
            reminders.cancel(previousID)
        } catch {
            if let newID { reminders.cancel(newID) }
            throw error
        }
    }

    private func update<T>(_ id: UUID, change: (inout ImmigrationCase) throws -> T) throws -> T {
        let store = storage(for: id)
        var cases = try store.load()
        guard let index = cases.firstIndex(where: { $0.id == id }) else { throw CaseError.missingCase }
        let result = try change(&cases[index])
        try store.save(cases)
        return result
    }

    private func lookup(_ receipt: ReceiptNumber, mode: CheckMode = .manual) async throws -> OfficialStatus {
        log.event("Status check started")
        guard let source else {
            log.failure("Status source not configured")
            throw CaseError.unavailable
        }
        guard pending.insert(receipt).inserted else { throw CaseError.inProgress }
        defer { pending.remove(receipt) }
        do {
            let status = try await source.lookup(receipt, mode: mode)
            try Task.checkCancellation()
            return status
        } catch {
            switch error {
            case CaseError.offline: log.failure("Offline")
            case CaseError.verificationRequired: log.failure("Verification required")
            case CaseError.notFoundAtUSCIS: log.failure("Case not found")
            case is CancellationError: log.event("Check cancelled")
            default: log.failure("Status lookup failed")
            }
            throw error
        }
    }
}
