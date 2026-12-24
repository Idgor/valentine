import Foundation

enum AgencyScript: String {
    case caseStatus = "CaseStatus"
    case processingTimes = "ProcessingTimes"

    func load() throws -> String {
        try Self.source("AgencyAccess") + "\n" + Self.source(rawValue)
    }

    private static func source(_ name: String) throws -> String {
        let url =
            Bundle.main.url(forResource: name, withExtension: "js", subdirectory: "Scripts")
            ?? Bundle.main.url(forResource: name, withExtension: "js")
        guard let url else {
            ServiceLog(category: "WebKit").failure("Missing bundled script")
            throw CaseError.unavailable
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
