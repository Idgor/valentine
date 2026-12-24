import Foundation
import OSLog

nonisolated struct ServiceLog: Sendable {
    private let logger: Logger

    init(category: String) {
        logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CaseBeacon", category: category)
    }

    func event(_ message: StaticString) {
        logger.notice("\(String(describing: message), privacy: .public)")
    }

    func failure(_ message: StaticString) {
        logger.error("\(String(describing: message), privacy: .public)")
    }

    func response(_ status: Int) {
        logger.notice("HTTP \(status, privacy: .public)")
    }
}
