import Combine
import Foundation
import UserNotifications

@MainActor
final class CaseAlerts: NSObject, ObservableObject {
    struct Route: Equatable, Sendable {
        let caseID: UUID
        let taskID: UUID?
    }

    @Published private(set) var enabled = false
    @Published private(set) var denied = false
    @Published var route: Route?

    private let log = ServiceLog(category: "CaseAlerts")
    private let center = UNUserNotificationCenter.current()
    private let refresh = CaseRefresh()
    private let preference = "CaseAlerts.statusChanges"
    private var started = false
    private var choice = UUID()
    private var sending: [UUID: UUID] = [:]

    func start(cases: CaseService) {
        guard !started else { return }
        started = true
        center.delegate = self
        refresh.register(cases: cases) { [weak self] in
            guard let self else { return false }
            await syncPermission()
            return enabled
        }
        Task { await syncPermission() }
    }

    func enable() async -> Bool {
        let request = UUID()
        choice = request
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            guard request == choice else { return enabled }
            choice = UUID()
            if granted { UserDefaults.standard.set(true, forKey: preference) }
        } catch {
            log.failure("Could not request notification permission")
        }
        await syncPermission()
        return enabled
    }

    func disable() {
        choice = UUID()
        UserDefaults.standard.set(false, forKey: preference)
        enabled = false
        refresh.cancel()
        log.event("Status alerts disabled")
    }

    func syncPermission() async {
        let current = choice
        let status = await center.notificationSettings().authorizationStatus
        guard current == choice else { return }
        denied = status == .denied
        let authorized = status == .authorized || status == .provisional || status == .ephemeral
        enabled = authorized && UserDefaults.standard.bool(forKey: preference)
        if enabled {
            await refresh.scheduleIfNeeded()
        } else {
            refresh.cancel()
        }
    }

    // CaseService calls this only after it has committed a new history event.
    func changed(caseID: UUID, eventID: UUID) async {
        let key = eventKey(caseID)
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: preference), sending[eventID] == nil,
              defaults.string(forKey: key) != eventID.uuidString else { return }
        sending[eventID] = caseID
        defer { sending[eventID] = nil }
        let current = choice
        if !enabled { await syncPermission() }
        guard enabled, choice == current, sending[eventID] == caseID else { return }

        let content = UNMutableNotificationContent()
        content.title = "Case status changed"
        content.body = "Tap to see your new status."
        content.sound = .default
        content.userInfo = ["caseID": caseID.uuidString]
        let id = "status.\(eventID.uuidString)"
        let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        defaults.set(eventID.uuidString, forKey: key)
        do {
            try await center.add(request)
            if sending[eventID] == nil || !enabled || choice != current {
                center.removePendingNotificationRequests(withIdentifiers: [id])
                center.removeDeliveredNotifications(withIdentifiers: [id])
            } else {
                log.event("Status alert submitted")
            }
        } catch {
            if defaults.string(forKey: key) == eventID.uuidString {
                defaults.removeObject(forKey: key)
            }
            log.failure("Could not submit status alert")
        }
    }

    func cancel(caseID: UUID) {
        sending = sending.filter { $0.value != caseID }
        UserDefaults.standard.removeObject(forKey: eventKey(caseID))
        if route?.caseID == caseID { route = nil }
        Task {
            let pending = await center.pendingNotificationRequests()
            let ids = pending.filter { Self.destination($0)?.caseID == caseID }.map(\.identifier)
            if !ids.isEmpty { center.removePendingNotificationRequests(withIdentifiers: ids) }
            let delivered = await center.deliveredNotifications().map(\.request)
            let shown = delivered.filter { Self.destination($0)?.caseID == caseID }.map(\.identifier)
            if !shown.isEmpty { center.removeDeliveredNotifications(withIdentifiers: shown) }
        }
    }

    private func eventKey(_ id: UUID) -> String {
        "CaseAlerts.lastEvent.\(id.uuidString)"
    }
}

extension CaseAlerts: UNUserNotificationCenterDelegate {
    private nonisolated static func destination(_ request: UNNotificationRequest) -> Route? {
        let info = request.content.userInfo
        guard let value = info["caseID"] as? String, let caseID = UUID(uuidString: value) else { return nil }
        if info["taskID"] == nil { return Route(caseID: caseID, taskID: nil) }
        guard let task = info["taskID"] as? String, let taskID = UUID(uuidString: task) else { return nil }
        return Route(caseID: caseID, taskID: taskID)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
              let target = Self.destination(response.notification.request) else { return }
        await MainActor.run { route = target }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        guard Self.destination(notification.request) != nil else { return [] }
        return [.banner, .list, .sound]
    }
}
