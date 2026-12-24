import Foundation

struct CivicsQuestion: Decodable, Identifiable {
    let id: Int
    let prompt: String
    let answers: [String]
    let correct: String
    let distractors: [String]
    let check: CivicsReference?

    var choices: [String] { [correct] + distractors }
}

struct CivicsBank: Decodable {
    let version: CivicsVersion
    let checkedOn: String
    let source: URL
    let questions: [CivicsQuestion]

    var checkedDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: checkedOn) else { return checkedOn }
        formatter.dateFormat = "MMMM d, yyyy"
        return formatter.string(from: date)
    }

    static func load(_ version: CivicsVersion) throws -> Self {
        let resource = "Civics\(version.rawValue)"
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else {
            throw CocoaError(.fileReadNoSuchFile)
        }
        let bank = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        guard bank.version == version,
            bank.questions.count == version.questionCount,
            bank.questions.enumerated().allSatisfy({ index, question in
                question.id == index + 1 && !question.prompt.isEmpty && !question.answers.isEmpty
                    && question.choices.count == 4 && Set(question.choices).count == 4
                    && question.choices.allSatisfy { !$0.isEmpty }
            })
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return bank
    }

    func question(_ id: Int) -> CivicsQuestion? {
        guard id > 0, id <= questions.count else { return nil }
        return questions[id - 1]
    }
}

extension CivicsVersion {
    var name: String { "\(rawValue)" }
    var missLimit: Int { examLimit - passMark + 1 }
    var filingRule: String {
        self == .original ? "Filed before October 20, 2025" : "Filed on or after October 20, 2025"
    }
}
