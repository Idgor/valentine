import BackgroundTasks
import Foundation

@MainActor
final class CaseRefresh {
    private let identifier = "com.casebeaconapp.refresh"
    private let log = ServiceLog(category: "CaseRefresh")
    private let scheduler = BGTaskScheduler.shared
    private var registered = false
    private var active: (id: UUID, task: BGTask, failed: Bool)?
    private var worker: Task<Void, Never>?
    private var scheduleRevision = UUID()
    private var needsNextRequest = false

    func register(cases: CaseService, permission: @escaping @MainActor () async -> Bool) {
        registered = scheduler.register(forTaskWithIdentifier: identifier, using: .main) { [weak self, weak cases] task in
            guard let self, let cases, active == nil else {
                task.setTaskCompleted(success: false)
                return
            }
            begin(task, cases: cases, permission: permission)
        }
        if !registered { log.failure("Background refresh registration failed") }
    }

    private func begin(_ task: BGTask, cases: CaseService, permission: @escaping @MainActor () async -> Bool) {
        let runID = UUID()
        active = (runID, task, false)
        needsNextRequest = true
        task.expirationHandler = { @Sendable [weak self] in
            Task { @MainActor [weak self] in
                self?.finish(runID, success: false)
            }
        }
        worker = Task {
            guard await permission(), !Task.isCancelled else {
                finish(runID, success: false)
                return
            }
            do {
                // CaseService sends the alert after saving. Progress only reports errors.
                try await cases.refreshAll(mode: .background) { _, result in
                    if case .failed = result { await self.recordFailure(runID) }
                }
                finish(runID, success: !Task.isCancelled)
            } catch {
                log.failure("Background batch interrupted")
                finish(runID, success: false)
            }
        }
    }

    private func recordFailure(_ runID: UUID) {
        guard active?.id == runID else { return }
        active?.failed = true
        log.failure("Background case check failed")
    }

    func scheduleIfNeeded() async {
        guard registered else { return }
        // Always replace a consumed request, but never delay a pending one on app launch.
        if !needsNextRequest {
            let revision = scheduleRevision
            let pending = await scheduler.pendingTaskRequests()
            guard revision == scheduleRevision, !pending.contains(where: { $0.identifier == identifier }) else { return }
        }
        needsNextRequest = false
        scheduleRevision = UUID()
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date().addingTimeInterval(12 * 60 * 60)
        do {
            try scheduler.submit(request)
            log.event("Background refresh requested")
        } catch {
            log.failure("Background refresh scheduling failed")
        }
    }

    func cancel() {
        scheduleRevision = UUID()
        needsNextRequest = false
        scheduler.cancel(taskRequestWithIdentifier: identifier)
        if let active { finish(active.id, success: false) }
    }

    private func finish(_ runID: UUID, success: Bool) {
        // Expiration must complete the system task even if a lookup is still unwinding.
        guard let run = active, run.id == runID else { return }
        active = nil
        if !success { worker?.cancel() }
        worker = nil
        run.task.setTaskCompleted(success: success && !run.failed)
    }
}
