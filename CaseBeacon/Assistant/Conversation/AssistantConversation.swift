import Foundation

nonisolated enum AssistantPermission {
    static var canSend: Bool {
        let defaults = UserDefaults.standard
        return (defaults.object(forKey: "assistantEnabled") as? Bool ?? true)
            && defaults.bool(forKey: "assistantConsent")
    }
}

// This allowlist is the complete user content of a chat request. Keep local IDs outside it.
nonisolated struct AssistantQuestion: Codable, Sendable {
    let question: String
    let currentStatus: String?
    let history: [String]?
    let tasks: [String]?
    let comparison: String?
    let previousExchange: String?
    let document: String?

    @MainActor
    init(
        question: String, item: ImmigrationCase?, includeHistory: Bool, includeTasks: Bool,
        comparison: String?, previous: AssistantTurn?, document: String?
    ) {
        self.question = Self.redact(question)
        currentStatus = item.map { record in
            Self.redact([record.form, Self.describe(record.current)].compactMap { $0 }.joined(separator: "\n"))
        }
        history = includeHistory ? item?.previous.map { Self.redact(Self.describe($0)) } : nil
        tasks =
            includeTasks
            ? item?.tasks.map { task in
                let deadline = task.officialDeadline?.noticeDate.map { "Official deadline: \($0)" }
                let reminder = task.reminder.map { "Personal reminder: \($0.formatted())" }
                return Self.redact(
                    [task.title, task.completed ? "Done" : "Open", deadline, reminder]
                        .compactMap { $0 }.joined(separator: "\n"))
            } : nil
        self.comparison = comparison.map(Self.redact)
        if let previous, previous.caseID == item?.id, previous.eventID == item?.current.id,
            let answer = previous.answer
        {
            previousExchange = Self.redact("Question: \(previous.question)\nReply: \(answer.summary)")
        } else {
            previousExchange = nil
        }
        self.document = document.map(Self.redact)
    }

    @MainActor
    private static func describe(_ event: CaseEvent) -> String {
        let date = event.status.eventDate?.noticeDate.map { "Event date: \($0)" }
        return [event.status.title, event.status.text, date].compactMap { $0 }.joined(separator: "\n")
    }

    static func redact(_ text: String) -> String {
        let patterns = [
            #"(?i)(?<![A-Z])[A-Z](?:[\s-]*[A-Z]){2}(?:[\s-]*[\d*]){10}(?![\d*])"#,
            #"(?i)\bA(?:[\s-]*\d){7,9}\b"#,
            #"\b\d{3}-\d{2}-\d{4}\b"#,
            #"[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}"#,
        ]
        return patterns.reduce(text) { value, pattern in
            value.replacingOccurrences(of: pattern, with: "[removed]", options: .regularExpression)
        }
    }
}

enum SavedStatusChange {
    static let prompt = "What changed since the previous status?"

    static func summary(for item: ImmigrationCase) -> String {
        let current = item.current.status
        guard let previous = item.previous.last?.status else {
            return "Current status: \(current.title)\n\nThis is the only status saved for this case so far."
        }
        if previous.title != current.title {
            return "Previous status: \(previous.title)\nCurrent status: \(current.title)"
        }
        var lines = ["Status unchanged: \(current.title)"]
        if previous.eventDate != current.eventDate {
            lines.append("Previous event date: \(previous.eventDate?.noticeDate ?? "Not listed")")
            lines.append("Current event date: \(current.eventDate?.noticeDate ?? "Not listed")")
        }
        if previous.text != current.text {
            lines.append("Previous message: \(AssistantQuestion.redact(previous.text))")
            lines.append("Current message: \(AssistantQuestion.redact(current.text))")
        }
        return lines.joined(separator: "\n\n")
    }
}

nonisolated struct AssistantAnswer: Sendable, Codable {
    struct Finding: Sendable, Codable {
        let requirement: String
        let quote: String
        let deadline: String?
    }

    let summary: String
    let findings: [Finding]
    let tasks: [String]
}

struct AssistantTurn: Identifiable, Codable {
    let id: UUID
    let caseID: UUID?
    let eventID: UUID?
    let sentAt: Date
    let question: String
    let usedDocument: Bool
    var pendingRequest: AssistantQuestion?
    var answer: AssistantAnswer?
    var localChange: String?
    var failure: AssistantFailure?
    var savedTasks: [String: UUID] = [:]
}

struct AssistantSubmission: Identifiable {
    let id = UUID()
    let caseID: UUID?
    let eventID: UUID?
    let request: AssistantQuestion
    var retryID: UUID?

    func isCurrent(on board: CaseBoard) -> Bool {
        guard let caseID else { return eventID == nil && request.currentStatus == nil }
        return board.items.contains { $0.id == caseID && (eventID == nil || $0.current.id == eventID) }
    }
}
