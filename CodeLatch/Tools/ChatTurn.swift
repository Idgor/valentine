import SwiftData

@Model
final class ChatTurn {
    var position: Int
    var question: String
    var answer: String?

    init(position: Int, question: String) {
        self.position = position
        self.question = question
    }
}
