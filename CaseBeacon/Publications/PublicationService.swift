import CryptoKit
import Foundation
import Observation

@MainActor
final class PublicationService {
    let sources: OfficialSources
    private let cache = PublicationCache()
    var latestComparison: String?

    init(sources: OfficialSources) {
        self.sources = sources
    }

    func document(at url: URL) async throws -> PublicationHTML {
        let pages: [PublicPage] = [.visaBulletins, .filingChart, .nvcTimeframes, .news, .forms]
        let response: Publication<Data>
        if let page = pages.first(where: { $0.url == url }) {
            response = try await sources.fetch(page)
        } else {
            response = try await download(url)
        }
        guard let html = String(data: response.value, encoding: .utf8) else {
            throw OfficialSources.Failure.invalidResponse
        }
        return PublicationHTML(source: response.source, fetchedAt: response.fetchedAt, html: html)
    }

    func pdf(at url: URL) async throws -> Data {
        let result = try await download(url)
        guard result.value.starts(with: Data("%PDF-".utf8)) else {
            throw OfficialSources.Failure.invalidResponse
        }
        return result.value
    }

    private func download(_ url: URL) async throws -> Publication<Data> {
        guard url.scheme == "https",
            url.host == PublicPage.forms.url.host || url.host == PublicPage.visaBulletins.url.host
        else { throw OfficialSources.Failure.invalidResponse }
        let log = ServiceLog(category: "Publications")
        log.event("Loading linked publication")
        let request = URLRequest(
            url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        let (data, response) = try await sources.session.data(for: request)
        guard let http = response as? HTTPURLResponse, let final = http.url, final.scheme == "https",
            final.host == url.host
        else { throw OfficialSources.Failure.invalidResponse }
        log.response(http.statusCode)
        if [401, 403].contains(http.statusCode) { throw OfficialSources.Failure.accessDenied }
        guard http.statusCode == 200, !data.isEmpty else { throw OfficialSources.Failure.unavailable }
        return Publication(value: data, source: final, fetchedAt: Date(), publishedOn: nil)
    }

    func cached(_ url: URL) async -> PublicationHTML? {
        await cache.read(url)
    }

    func save(_ document: PublicationHTML, for url: URL) async {
        await cache.write(document, at: url)
    }
}

// Only validated public documents go here. Neither the user's dates nor queries are part of the key.
private actor PublicationCache {
    private let folder = URL.cachesDirectory.appending(
        path: "Publications", directoryHint: .isDirectory)

    private func file(_ url: URL) -> URL {
        let key = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }
            .joined()
        return folder.appending(path: key)
    }

    func read(_ url: URL) -> PublicationHTML? {
        guard let data = try? Data(contentsOf: file(url)) else { return nil }
        return try? JSONDecoder().decode(PublicationHTML.self, from: data)
    }

    func write(_ document: PublicationHTML, at url: URL) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(document).write(to: file(url), options: .atomic)
        } catch {
            ServiceLog(category: "Publications").failure("Could not cache a publication")
        }
    }
}

@Observable
final class PublicationReader<Value: Sendable> {
    let url: URL
    let alternative: URL?
    private let parse: @Sendable (PublicationHTML) throws -> Value
    private(set) var value: Value?
    private(set) var source: URL?
    private(set) var fetched: Date?
    private(set) var loading = false
    private(set) var problem: String?
    private(set) var usingAlternative = false
    private(set) var savedCopy = false

    init(
        _ url: URL, alternative: URL? = nil,
        parse: @escaping @Sendable (PublicationHTML) throws -> Value
    ) {
        self.url = url
        self.alternative = alternative
        self.parse = parse
    }

    func load(_ service: PublicationService) async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        let addresses = [url, alternative].compactMap { $0 }
        if value == nil {
            for address in addresses {
                if let document = await service.cached(address),
                    let output = try? await Self.decode(document, with: parse)
                {
                    apply(output, document, at: address, saved: true)
                    break
                }
            }
        }
        for address in addresses {
            if Task.isCancelled { return }
            do {
                let document = try await service.document(at: address)
                try await accept(document, at: address, service: service)
                return
            } catch {
                if Task.isCancelled { return }
                problem = Self.description(error)
                savedCopy = value != nil
                ServiceLog(category: "Publications").failure("Publication could not be refreshed")
                // A cached pair of State Department charts is more complete than a single USCIS chart.
                if value != nil && !usingAlternative { return }
            }
        }
    }

    func validate(_ document: PublicationHTML) async throws {
        _ = try await Self.decode(document, with: parse)
    }

    func accept(_ document: PublicationHTML, at address: URL, service: PublicationService)
        async throws
    {
        let output = try await Self.decode(document, with: parse)
        try Task.checkCancellation()
        apply(output, document, at: address, saved: false)
        await service.save(document, for: address)
    }

    @concurrent
    private nonisolated static func decode(
        _ document: PublicationHTML, with parser: @Sendable (PublicationHTML) throws -> Value
    ) async throws -> Value {
        try parser(document)
    }

    private func apply(_ result: Value, _ document: PublicationHTML, at address: URL, saved: Bool) {
        value = result
        source = document.source
        fetched = document.fetchedAt
        usingAlternative = address != url
        savedCopy = saved
        if !saved && !usingAlternative { problem = nil }
    }

    private static func description(_ error: Error) -> String {
        if let error = error as? URLError, error.code == .notConnectedToInternet {
            return "You’re offline. Reconnect and try again."
        }
        if let failure = error as? OfficialSources.Failure {
            switch failure {
            case .accessDenied: return "The agency blocked the request. Check the official page."
            case .invalidResponse: return "We couldn’t read the published data. Check the official page."
            case .unavailable: break
            }
        }
        return "The agency’s page didn’t load. Try again."
    }
}
