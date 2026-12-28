import Foundation

struct LiveEvent: Decodable, Sendable {
    let type: String
    var delta: String?
    var reason: String?
    var message: String?
    var id: String?
    var text: String?
    var index: Int?
    var count: Int?
}

/// The room sends large events as adjacent, ordered fragments.
struct EventReader {
    private var id = ""
    private var next = 0
    private var total = 0
    private var payload = ""

    mutating func read(_ bytes: Data) -> LiveEvent? {
        let decoder = JSONDecoder()
        guard let event = try? decoder.decode(LiveEvent.self, from: bytes) else {
            self = EventReader()
            return nil
        }
        guard event.type == "message.part" else {
            self = EventReader()
            return event
        }
        guard let id = event.id, let index = event.index, let count = event.count,
              let text = event.text, count > 0, index >= 0, index < count else {
            self = EventReader()
            return nil
        }
        if index == 0 { self = EventReader(id: id, total: count) }
        guard self.id == id, total == count, index == next, payload.utf8.count + text.utf8.count <= 4_194_304 else {
            self = EventReader()
            return nil
        }
        payload.append(text)
        next += 1
        guard next == total else { return nil }
        defer { self = EventReader() }
        return try? decoder.decode(LiveEvent.self, from: Data(payload.utf8))
    }
}

enum ClockSync {
    static func pong(for data: Data, received: TimeInterval) -> Data? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["type"] as? String == "clock_sync_ping",
              let seq = object["seq"], let start = object["t0"] else { return nil }
        return try? JSONSerialization.data(withJSONObject: [
            "type": "clock_sync_pong", "seq": seq, "t0": start, "t1": received, "t2": Date().timeIntervalSince1970
        ])
    }
}
