import Foundation
import Observation

enum CivicsMode: String, Codable {
    case practice, exam, review

    var title: String {
        switch self {
        case .practice: "Untimed practice"
        case .exam: "Practice test"
        case .review: "Mistake review"
        }
    }
}

struct CivicsResponse: Codable, Identifiable {
    let id: Int
    let selected: String?
    let correct: String
    let timedOut: Bool

    var isCorrect: Bool { selected == correct }
    var skipped: Bool { selected == nil && !timedOut }
}

struct CivicsAttempt: Identifiable, Codable {
    let id: UUID
    let version: CivicsVersion
    let mode: CivicsMode
    let completed: Date
    let responses: [CivicsResponse]

    var correct: Int { responses.count(where: { $0.isCorrect }) }
    var mistakes: Int { responses.count - correct }
    var score: Double { Double(correct) / Double(max(responses.count, 1)) }
    var result: String {
        guard mode == .exam else { return mode.title }
        return correct >= version.passMark ? "Practice test passed" : "Practice test not passed"
    }
}

@Observable
final class CivicsSession: Identifiable {
    struct Card: Identifiable {
        let question: CivicsQuestion
        let choices: [String]
        var id: Int { question.id }
    }

    static let seconds = 30
    let id = UUID()
    let bank: CivicsBank
    let mode: CivicsMode
    let cards: [Card]
    private(set) var responses: [CivicsResponse] = []
    private(set) var result: CivicsAttempt?
    private(set) var deadline: Date?

    init?(bank: CivicsBank, mode: CivicsMode, length: Int, mistakes: Set<Int>) {
        let questions: [CivicsQuestion]
        switch mode {
        case .practice:
            questions = Array(bank.questions.shuffled().prefix(length))
        case .exam:
            questions = Array(bank.questions.shuffled().prefix(bank.version.examLimit))
        case .review:
            questions = bank.questions.filter { mistakes.contains($0.id) }.shuffled()
        }
        guard !questions.isEmpty else { return nil }
        self.bank = bank
        self.mode = mode
        cards = questions.map { Card(question: $0, choices: $0.choices.shuffled()) }
    }

    var current: Card? {
        guard result == nil, responses.count < cards.count else { return nil }
        return cards[responses.count]
    }

    func beginTimer() {
        if mode == .exam && deadline == nil {
            deadline = Date.now.addingTimeInterval(Double(Self.seconds))
        }
    }

    func respond(to id: Int, with choice: String?, using service: CivicsService) {
        guard let card = current, card.id == id else { return }
        let expired = deadline.map { $0 <= .now } ?? false
        responses.append(
            CivicsResponse(
                id: id, selected: expired ? nil : choice, correct: card.question.correct, timedOut: expired
            ))
        deadline = nil
        if mode == .exam {
            let correct = responses.count(where: { $0.isCorrect })
            let outcome = service.outcome(version: bank.version, correct: correct, incorrect: responses.count - correct)
            if case .continueExam = outcome, responses.count < cards.count { return }
        } else if responses.count < cards.count {
            return
        }
        result = CivicsAttempt(id: self.id, version: bank.version, mode: mode, completed: .now, responses: responses)
    }
}
