import Foundation
import UserNotifications

struct ReminderService: Sendable {
    enum Failure: Error {
        case denied, pastDate
    }

    private let log = ServiceLog(category: "Reminders")

    func schedule(caseID: UUID, taskID: UUID, at date: Date) async throws -> UUID {
        let center = UNUserNotificationCenter.current()
        log.event("Scheduling reminder")
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else { throw Failure.denied }
            guard date > Date() else { throw Failure.pastDate }
            let content = UNMutableNotificationContent()
            content.title = "Case reminder"
            content.body = "Tap to open your task."
            content.sound = .default
            content.userInfo = ["caseID": caseID.uuidString, "taskID": taskID.uuidString]
            let parts = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let requestID = UUID()
            let request = UNNotificationRequest(identifier: requestID.uuidString, content: content, trigger: trigger)
            try await center.add(request)
            log.event("Reminder scheduled")
            return requestID
        } catch {
            log.failure("Reminder not scheduled")
            throw error
        }
    }

    nonisolated func cancel(_ requestID: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [requestID.uuidString])
        center.removeDeliveredNotifications(withIdentifiers: [requestID.uuidString])
        log.event("Reminder removed")
    }
}
