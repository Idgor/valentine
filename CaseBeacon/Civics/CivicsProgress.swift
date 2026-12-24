import Foundation
import Observation

struct CivicsStatistics {
    private(set) var history: [CivicsAttempt] = []
    private(set) var mistakes = Set<Int>()
    private(set) var missCounts: [Int: Int] = [:]
    private(set) var best = 0.0
    private var total = 0.0

    var average: Double { total / Double(max(history.count, 1)) }
    var frequent: [Int] {
        missCounts.keys.filter { missCounts[$0, default: 0] > 1 }.sorted { left, right in
            let a = missCounts[left, default: 0]
            let b = missCounts[right, default: 0]
            return a == b ? left < right : a > b
        }
    }

    var streak: Int {
        let calendar = Calendar.current
        let days = Set(history.map { calendar.startOfDay(for: $0.completed) })
        var cursor = calendar.startOfDay(for: .now)
        if !days.contains(cursor), let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) {
            cursor = yesterday
        }
        var count = 0
        while days.contains(cursor), let prior = calendar.date(byAdding: .day, value: -1, to: cursor) {
            count += 1
            cursor = prior
        }
        return count
    }

    mutating func add(_ attempt: CivicsAttempt) {
        for response in attempt.responses {
            if response.isCorrect {
                mistakes.remove(response.id)
            } else {
                mistakes.insert(response.id)
                missCounts[response.id, default: 0] += 1
            }
        }
        history.append(attempt)
        total += attempt.score
        best = max(best, attempt.score)
    }
}

@Observable
final class CivicsProgress {
    private let log = ServiceLog(category: "Civics")
    private var banks: [Int: CivicsBank] = [:]
    private var statistics: [Int: CivicsStatistics] = [:]

    func bank(_ version: CivicsVersion) -> CivicsBank? { banks[version.rawValue] }
    func stats(_ version: CivicsVersion) -> CivicsStatistics? { statistics[version.rawValue] }

    private func file(_ version: CivicsVersion) -> URL {
        URL.applicationSupportDirectory.appending(path: "CaseBeacon/civics-\(version.name)-v1.json")
    }

    func load(_ version: CivicsVersion) {
        if bank(version) == nil {
            do {
                banks[version.rawValue] = try CivicsBank.load(version)
                log.event("Question bank loaded")
            } catch {
                log.failure("Question bank unavailable")
            }
        }
        guard stats(version) == nil else { return }
        do {
            let data = try Data(contentsOf: file(version))
            let attempts = try JSONDecoder().decode([CivicsAttempt].self, from: data)
            var saved = CivicsStatistics()
            for attempt in attempts {
                guard attempt.version == version, !attempt.responses.isEmpty,
                    attempt.responses.allSatisfy({ (1...version.questionCount).contains($0.id) })
                else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                saved.add(attempt)
            }
            statistics[version.rawValue] = saved
            log.event("Practice history loaded")
        } catch CocoaError.fileReadNoSuchFile {
            statistics[version.rawValue] = CivicsStatistics()
        } catch {
            log.failure("Practice history unavailable")
        }
    }

    // The history is the only persisted record. Replaying it rebuilds the review list and all scores.
    func save(_ attempt: CivicsAttempt) -> Bool {
        let version = attempt.version
        if stats(version) == nil { load(version) }
        guard var next = stats(version) else { return false }
        if next.history.contains(where: { $0.id == attempt.id }) { return true }
        next.add(attempt)
        do {
            let target = file(version)
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(next.history)
            try data.write(to: target, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            statistics[version.rawValue] = next
            log.event("Practice history saved")
            return true
        } catch {
            log.failure("Practice history write failed")
            return false
        }
    }
}
