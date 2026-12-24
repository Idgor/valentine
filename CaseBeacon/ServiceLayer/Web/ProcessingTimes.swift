import Foundation
import Observation
import WebKit

@Observable
final class ProcessingTimes {
    struct Choice: Identifiable {
        let id: String
        let title: String
    }

    struct Result {
        let value: String
        let published: String?
        let fetched: Date
        let source: URL
    }

    private let log = ServiceLog(category: "ProcessingTimes")
    private(set) var selections: [String] = []
    private(set) var lists: [[Choice]] = []
    private(set) var result: Result?
    private(set) var message: String?
    private(set) var loading = false
    private(set) var page: USCISPage?
    var verification = false
    private var request: Task<Void, Never>?

    func select(_ value: String, at index: Int) {
        guard index <= selections.count, lists.indices.contains(index),
            lists[index].contains(where: { $0.id == value })
        else { return }
        let changed = selections.indices.contains(index)
        selections = Array(selections.prefix(index)) + [value]
        lists = Array(lists.prefix(index + 1))
        fetch(restart: changed)
    }

    func stop() {
        request?.cancel()
        request = nil
        page?.view.stopLoading()
        page = nil
        verification = false
        loading = false
    }

    func fetch(restart: Bool) {
        request?.cancel()
        if restart || page == nil {
            page?.view.stopLoading()
            page = USCISPage(PublicPage.processingTimes.url)
            page?.load()
        }
        guard let page else { return }
        result = nil
        message = nil
        loading = true
        log.event("Requesting processing time options")
        request = Task {
            defer { if !Task.isCancelled { loading = false } }
            do {
                try await inspect(page)
            } catch {
                guard !Task.isCancelled else { return }
                log.failure("Could not read processing time")
                message = "Couldn’t load processing times. Try again or open USCIS."
            }
        }
    }

    private func inspect(_ page: USCISPage) async throws {
        let script = try AgencyScript.processingTimes.load()
        let choices = selections
        var requested = false
        var attempts = 0
        while attempts < 60 {
            try await Task.sleep(for: .milliseconds(500))
            attempts += 1
            guard
                let data = try await page.read(
                    script, arguments: ["requested": requested, "selection": choices])
            else { continue }
            try Task.checkCancellation()
            switch data["state"] as? String {
            case "blocked":
                log.failure("USCIS denied access to processing times")
                message = "USCIS blocked this request. Try again later or open USCIS."
                return
            case "unavailable": throw CaseError.unavailable
            case "challenge":
                verification = true
                while verification { try await Task.sleep(for: .milliseconds(400)) }
            case "requested": requested = true
            case "pick":
                guard let rows = data["rows"] as? [[[String: String]]],
                    rows.count == choices.count + 1, rows.count <= 3
                else { throw CaseError.unavailable }
                lists = rows.map { options in
                    options.compactMap { row in
                        guard let id = row["key"], let title = row["title"] else { return nil }
                        return Choice(id: id, title: title)
                    }
                }
                log.event("Available options received")
                return
            case "missing":
                message = "USCIS has no data for this selection."
                return
            case "result":
                guard requested, choices.count == 3, choices == selections,
                    data["selection"] as? [String] == choices,
                    let value = data["value"] as? String, !value.isEmpty
                else { throw CaseError.unavailable }
                let date = data["date"] as? String
                result = Result(
                    value: value, published: date?.isEmpty == false ? date : nil, fetched: .now,
                    source: PublicPage.processingTimes.url)
                log.event("Published processing time received")
                return
            default: continue
            }
        }
        throw CaseError.unavailable
    }
}
