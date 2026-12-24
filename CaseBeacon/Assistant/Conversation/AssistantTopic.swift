import Foundation

enum AssistantTopic: String, CaseIterable {
    case change = "Latest change"
    case documents = "Documents"
    case next = "Next step"
    case timing = "Timing"
    case interview = "Interview prep"
    case delay = "Possible delays"

    var prompt: String {
        switch self {
        case .change: SavedStatusChange.prompt
        case .documents: "Which documents does my notice ask for?"
        case .next: "What should I do next?"
        case .timing: "Does my notice give a deadline? Show me where."
        case .interview: "How can I prepare for an interview?"
        case .delay: "What could explain a delay, and what can I check?"
        }
    }

    static func asksAboutCase(_ question: String) -> Bool {
        let excluded =
            #"(?i)\b(?:don['’]t|do not|without|ignore|unrelated to|not about|не надо|не используй|не про|не отправляй|без)\b"#
        guard question.range(of: excluded, options: .regularExpression) == nil else { return false }
        let personal =
            #"(?i)\b(?:my|our)\s+(?:uscis\s+)?(?:case|application|petition|receipt|status|filing|interview|deadline|reminders?|tasks?)\b"#
        let russian =
            #"(?i)\b(?:мо[ейяиюё][а-яё]*|наш[а-яё]*)\s+(?:дел[а-яё]*|кейс[а-яё]*|статус[а-яё]*|заявлени[а-яё]*|петиц[а-яё]*|задач[а-яё]*)\b"#
        return question.range(of: personal, options: .regularExpression) != nil
            || question.range(of: russian, options: .regularExpression) != nil
    }

    static func matching(_ question: String) -> Self? {
        func normalize(_ value: String) -> String {
            value.lowercased().split { $0.isWhitespace || $0.isPunctuation }.joined(separator: " ")
        }
        let words = normalize(question)
        return allCases.first { topic in
            words == normalize(topic.prompt) || words == topic.rawValue.lowercased()
        }
    }

    func details(for item: ImmigrationCase) -> String {
        let status = item.current.status
        let meaning = CaseMeaning.classify(status.title)
        let open = item.tasks.filter { !$0.completed }
        let guide = { (key: String) in item.tasks.first { $0.guideKey == key }?.instruction }
        switch self {
        case .change:
            return SavedStatusChange.summary(for: item)
        case .documents:
            var lines = [status.title, AssistantQuestion.redact(status.text)]
            if let instructions = guide("records") { lines.append("Preparation: \(instructions)") }
            lines.append("For the exact list in your notice, attach its PDF or text file.")
            return lines.filter { !$0.isEmpty }.joined(separator: "\n\n")
        case .next:
            guard let task = open.first else {
                return "No open tasks.\n\n" + (meaning?.explanation ?? status.title)
            }
            let deadline = task.officialDeadline?.noticeDate.map { "Deadline: \($0)" }
            let reminder = task.reminder.map { "Your reminder: \($0.formatted())" }
            return [task.title, task.instruction, deadline, reminder].compactMap { $0 }.joined(
                separator: "\n\n")
        case .timing:
            let deadlines = open.compactMap { task in
                task.officialDeadline?.noticeDate.map { "\(task.title): \($0)" }
            }
            let reminders = open.compactMap { task in task.reminder.map { "\(task.title): \($0.formatted())" } }
            var lines =
                deadlines.isEmpty
                ? ["No deadline is saved for your open tasks. Check the notice or attach it here."]
                : ["Official deadlines\n" + deadlines.joined(separator: "\n")]
            if !reminders.isEmpty { lines.append("Your reminders\n" + reminders.joined(separator: "\n")) }
            return lines.joined(separator: "\n\n")
        case .interview:
            var lines = ["Current status: \(status.title)"]
            if meaning == .interview, let meaning { lines.append(meaning.explanation) }
            if let visit = guide("visit") { lines.append(visit) }
            if let form = item.form, let instructions = guide(form) { lines.append("\(form): \(instructions)") }
            return lines.joined(separator: "\n\n")
        case .delay:
            var lines = ["Current status: \(status.title)"]
            if let event = status.eventDate?.noticeDate { lines.append("Event date: \(event)") }
            lines.append("Last checked: \(item.checkedAt.formatted())")
            if let meaning { lines.append(meaning.explanation) }
            lines.append("The check date alone can’t tell you whether your case is delayed.")
            return lines.joined(separator: "\n\n")
        }
    }
}
