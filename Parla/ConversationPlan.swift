import Foundation
import Observation

enum Interest: String, Codable, CaseIterable, Identifiable {
    case chat, english, imagination
    var id: String { rawValue }
    var title: String {
        switch self {
        case .chat: "Just chat"
        case .english: "Practice English"
        case .imagination: "Play with ideas"
        }
    }
    var icon: String {
        switch self {
        case .chat: "bubble.left.and.bubble.right"
        case .english: "character.book.closed"
        case .imagination: "lightbulb"
        }
    }
}

struct Topic: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let interest: Interest
    let icon: String
    let title: String
    let detail: String
    let opening: String

    init(_ id: String, _ interest: Interest, _ icon: String, _ title: String, _ detail: String, _ opening: String) {
        self.id = id
        self.interest = interest
        self.icon = icon
        self.title = title
        self.detail = detail
        self.opening = opening
    }

    static let all = [
        Topic("rewind", .chat, "sun.horizon", "Today, on rewind", "A tiny moment worth keeping",
              "Ask which ten seconds of today they would replay, even if it was something really small."),
        Topic("cafe", .english, "cup.and.saucer", "The corner café", "Order coffee in English",
              "Play a friendly barista at a tiny cafe in London. Welcome them to the cafe and ask what coffee they would like."),
        Topic("door", .imagination, "door.left.hand.open", "Behind the blue door", "Build a story, one line each",
              "Start our one-line-each story with a mysterious blue door in an unexpected place. Ask what is behind the door."),
        Topic("trip", .chat, "airplane", "One free ticket", "A spontaneous weekend away",
              "Offer them an imaginary plane ticket anywhere for this weekend and ask where they are flying."),
        Topic("pitch", .english, "briefcase", "The first interview", "Rehearse a job interview",
              "Play an interviewer. Warmly start a practice job interview by asking what role they are applying for."),
        Topic("choice", .imagination, "arrow.triangle.branch", "Would you rather?", "Two wonderfully odd choices",
              "Play would you rather. Ask if they would rather understand birds or be able to talk to the ocean."),
        Topic("song", .chat, "music.note", "On repeat", "A song with a memory attached",
              "Ask what song instantly transports them back to a specific place or time."),
        Topic("party", .english, "party.popper", "Meet someone new", "Make small talk at a party",
              "Pretend we just met at a friend's rooftop party. Break the ice by asking how I know the host."),
        Topic("invention", .imagination, "pencil.and.scribble", "The invention lab", "Fix a silly everyday problem",
              "Propose building a ridiculous machine for a tiny annoyance, like losing socks. Ask them what problem we should solve."),
        Topic("sunday", .chat, "cloud.sun", "A perfect Sunday", "No plans, no obligations",
              "Ask them to picture a completely free Sunday and tell you the first thing they would do.")
    ]

    static func sorted(for interest: Interest, in catalog: [Topic] = all) -> [Topic] {
        catalog.filter { $0.interest == interest } + catalog.filter { $0.interest != interest }
    }
}

struct Preferences: Codable, Equatable, Sendable {
    enum Tone: String, Codable, CaseIterable { case warm, playful, calm }
    enum Length: String, Codable, CaseIterable { case short, natural, detailed }
    var nickname = ""
    var interest = Interest.chat
    var tone = Tone.warm
    var length = Length.natural
    var movement = 1
    var captions = true
    var camera = false

    static func cleanName(_ value: String) -> String {
        String(value.filter { $0.isASCII && ($0.isLetter || " -'".contains($0)) }.prefix(24))
            .trimmingCharacters(in: CharacterSet(charactersIn: " -'"))
    }
}

/// Only bounded settings and a catalog ID go to the app server, which writes the persona's prompt from them.
struct ConversationPlan: Codable, Sendable {
    var nickname: String
    var interest: Interest
    var tone: Preferences.Tone
    var length: Preferences.Length
    var expressiveness: Int
    var topic: String?
    var seconds: Int

    init(_ preferences: Preferences = Preferences(), topic: Topic? = nil, seconds: Int = 300, limit: Int = 300) {
        nickname = Preferences.cleanName(preferences.nickname)
        interest = preferences.interest
        tone = preferences.tone
        length = preferences.length
        expressiveness = min(2, max(0, preferences.movement))
        self.topic = topic?.id
        self.seconds = max(1, min(limit, seconds))
    }

    var starter: Topic? { Topic.all.first { $0.id == topic } }
    var firstLine: String {
        let task = starter?.opening ?? "Say a brief hello and ask one easy, original question to start a conversation."
        return "\(task) Keep it to one or two short sentences, in English. Wait for their answer."
    }
}

@MainActor @Observable
final class Profile {
    private let defaults: UserDefaults
    var preferences: Preferences {
        didSet { defaults.set(try? JSONEncoder().encode(preferences), forKey: "parla.preferences") }
    }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        preferences = defaults.data(forKey: "parla.preferences").flatMap {
            try? JSONDecoder().decode(Preferences.self, from: $0)
        } ?? Preferences()
    }
}
