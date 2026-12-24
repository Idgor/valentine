import Foundation

nonisolated struct CaseStore: Sendable {
    private let log = ServiceLog(category: "Storage")
    let file: URL

    init(directory: URL = .applicationSupportDirectory) {
        file = directory.appending(path: "CaseBeacon/cases-v1.json")
    }

    func load() throws -> [ImmigrationCase] {
        do {
            let records = try JSONDecoder().decode([ImmigrationCase].self, from: Data(contentsOf: file))
            log.event("Local cases loaded")
            return records
        } catch CocoaError.fileReadNoSuchFile {
            log.event("No saved cases yet")
            return []
        } catch {
            log.failure("Local read failed")
            throw CaseError.storage
        }
    }

    func save(_ cases: [ImmigrationCase]) throws {
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(cases)
            try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            log.event("Local changes saved")
        } catch {
            log.failure("Local write failed")
            throw CaseError.storage
        }
    }
}
