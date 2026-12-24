import Foundation

struct Publication<Value: Sendable>: Sendable {
    let value: Value
    let source: URL
    let fetchedAt: Date
    let publishedOn: DateComponents?
}

struct OfficialSources: Sendable {
    enum Failure: Error {
        case invalidResponse, accessDenied, unavailable
    }

    let session: URLSession

    func fetch(_ page: PublicPage) async throws -> Publication<Data> {
        let log = ServiceLog(category: "OfficialSources")
        switch page {
        case .processingTimes: log.event("Loading processing times")
        case .news: log.event("Loading news")
        case .forms: log.event("Loading forms")
        case .visaBulletins: log.event("Loading visa bulletins")
        case .filingChart: log.event("Loading filing chart")
        case .nvcTimeframes: log.event("Loading NVC timeframes")
        }
        do {
            let publication = try await download(page, log: log)
            log.event("Download completed")
            return publication
        } catch {
            if let error = error as? URLError, error.code == .notConnectedToInternet {
                log.failure("Offline")
            } else {
                log.failure("Download failed")
            }
            throw error
        }
    }

    private func download(_ page: PublicPage, log: ServiceLog) async throws -> Publication<Data> {
        let request = URLRequest(url: page.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, let url = http.url,
              url.scheme == "https", url.host == request.url?.host else { throw Failure.invalidResponse }
        log.response(http.statusCode)
        switch http.statusCode {
        case 200 where !data.isEmpty:
            return Publication(value: data, source: url, fetchedAt: Date(), publishedOn: nil)
        case 401, 403:
            throw Failure.accessDenied
        default:
            throw Failure.unavailable
        }
    }
}
