import Foundation

struct ImageRequest: Sendable {
    private struct Generation: Decodable {
        struct Output: Decodable {
            let urls: [URL]?
        }

        let id: String?
        let status: String?
        let urls: [URL]?
        let result: Output?
        let error: String?
    }

    private final class RedirectBlocker: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void
        ) {
            completionHandler(nil)
        }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 120
        configuration.timeoutIntervalForResource = 180
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration, delegate: RedirectBlocker(), delegateQueue: nil)
    }()

    private let base: URL
    private let pollInterval: TimeInterval = 3
    private let pollTimeout: TimeInterval = 240

    init() throws {
        guard ImageGateway.isConfigured, let base = ImageGateway.baseURL else {
            throw ImageProviderError.notConfigured
        }
        self.base = base
    }

    func edit(image: Data, prompt: String, size: CGSize) async throws -> Data {
        let body: [String: Any] = [
            "prompt": prompt,
            "image_urls": ["data:image/jpeg;base64,\(image.base64EncodedString())"],
            "model": "default",
            "image_size": ["width": Int(size.width.rounded()), "height": Int(size.height.rounded())],
            "num_images": 1,
            "output_format": "png",
            "sync_mode": false,
        ]
        var submit = try authorized("/media/image2image/async")
        submit.httpMethod = "POST"
        submit.setValue("application/json", forHTTPHeaderField: "Content-Type")
        submit.httpBody = try JSONSerialization.data(withJSONObject: body)
        var generation = try Self.generation(from: try await Self.load(submit))
        if generation.status == "queued" || generation.status == "in_progress" {
            guard let id = generation.id, !id.isEmpty else { throw ImageProviderError.invalidResponse }
            generation = try await poll(id)
        }
        if let error = generation.error, !error.isEmpty { throw ImageProviderError.failed }
        guard let url = (generation.result?.urls ?? generation.urls)?.first, Self.isSecure(url) else {
            throw ImageProviderError.invalidResponse
        }
        return try await Self.load(URLRequest(url: url))
    }

    private func authorized(_ path: String) throws -> URLRequest {
        guard let url = URL(string: base.absoluteString + path) else {
            throw ImageProviderError.notConfigured
        }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(ImageGateway.bearerToken())", forHTTPHeaderField: "Authorization")
        return request
    }

    private func poll(_ id: String) async throws -> Generation {
        let deadline = Date().addingTimeInterval(pollTimeout)
        while Date() < deadline {
            try await Task.sleep(for: .seconds(pollInterval))
            try Task.checkCancellation()
            let generation = try Self.generation(
                from: try await Self.load(try authorized("/media/status/\(id)")))
            if generation.status == "completed" || generation.status == "failed" { return generation }
        }
        throw ImageProviderError.timeout
    }

    private static func generation(from data: Data) throws -> Generation {
        guard let generation = try? JSONDecoder().decode(Generation.self, from: data) else {
            throw ImageProviderError.invalidResponse
        }
        return generation
    }

    private static func isSecure(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.isEmpty == false && url.user == nil
            && url.password == nil && url.fragment == nil
    }

    private static func load(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw ImageProviderError.invalidResponse
            }
            switch http.statusCode {
            case 200..<300:
                guard !data.isEmpty, data.count <= 80 * 1024 * 1024 else {
                    throw ImageProviderError.invalidResponse
                }
                return data
            case 408, 504:
                throw ImageProviderError.timeout
            default:
                throw ImageProviderError.http(http.statusCode)
            }
        } catch let error as ImageProviderError {
            throw error
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            if error.code == .timedOut { throw ImageProviderError.timeout }
            throw ImageProviderError.network
        } catch {
            if Task.isCancelled { throw CancellationError() }
            throw ImageProviderError.network
        }
    }
}
