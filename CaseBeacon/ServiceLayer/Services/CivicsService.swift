import Foundation

enum CivicsVersion: Int, Codable, Sendable {
    case original = 2008
    case revised = 2025

    var questionCount: Int { self == .original ? 100 : 128 }
    var examLimit: Int { self == .original ? 10 : 20 }
    var passMark: Int { self == .original ? 6 : 12 }
    var materials: URL { self == .original ? Endpoint.civics2008 : Endpoint.civics2025 }
}

struct CivicsService: Sendable {
    enum Outcome: Sendable {
        case continueExam, passed, failed
    }

    func version(filedOn date: Date) -> CivicsVersion {
        ServiceLog(category: "Civics").event("Selecting exam version")
        let calendar = Calendar(identifier: .gregorian)
        let switchDate = calendar.date(from: DateComponents(year: 2025, month: 10, day: 20))!
        return date < switchDate ? .original : .revised
    }

    func outcome(version: CivicsVersion, correct: Int, incorrect: Int) -> Outcome {
        ServiceLog(category: "Civics").event("Evaluating exam progress")
        if correct >= version.passMark { return .passed }
        if incorrect > version.examLimit - version.passMark { return .failed }
        return .continueExam
    }
}
