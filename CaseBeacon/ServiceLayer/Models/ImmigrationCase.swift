import Foundation

nonisolated struct ReceiptNumber: Hashable, Codable, Sendable {
    let value: String

    init(_ input: String) throws {
        let compact = input.filter { !$0.isWhitespace && $0 != "-" }
        guard compact.utf8.count == 13,
              compact.prefix(3).allSatisfy({ $0.isASCII && $0.isLetter }),
              compact.dropFirst(3).allSatisfy({ $0 == "*" || ($0.isASCII && $0.isNumber) }) else {
            throw CaseError.invalidReceipt
        }
        value = compact.uppercased()
    }
}

enum CaseError: Error, Equatable, Sendable {
    case invalidReceipt
    case duplicate(UUID)
    case notFoundAtUSCIS
    case verificationRequired
    case accessDenied
    case offline
    case inProgress
    case unavailable
    case missingCase
    case missingTask
    case storage
}

enum Priority: Int, Codable, Sendable {
    case low, medium, high
}

enum CaseStage: String, Codable, Sendable {
    case received, reviewing, decision, unknown
}

nonisolated struct OfficialStatus: Codable, Sendable {
    let title: String
    let text: String
    let eventDate: DateComponents?
    let form: String?
    let source: URL
    let stage: CaseStage

    func matches(_ other: Self) -> Bool {
        title == other.title && text == other.text && eventDate == other.eventDate
    }
}

struct CaseEvent: Identifiable, Codable, Sendable {
    let id: UUID
    let status: OfficialStatus
    let observedAt: Date
}

struct CaseTask: Identifiable, Codable, Sendable {
    let id: UUID
    var title: String
    let officialDeadline: DateComponents?
    var reminder: Date?
    var reminderID: UUID?
    var completed = false
    var guideKey: String?
    var instruction: String?
}

struct ImmigrationCase: Identifiable, Codable, Sendable {
    let id: UUID
    let receipt: ReceiptNumber
    let addedAt: Date
    var name: String
    var priority: Priority
    var manualForm: String?
    var current: CaseEvent
    var previous: [CaseEvent] = []
    var checkedAt: Date
    var tasks: [CaseTask] = []

    nonisolated var form: String? {
        current.status.form ?? previous.reversed().compactMap(\.status.form).first ?? manualForm
    }
}
