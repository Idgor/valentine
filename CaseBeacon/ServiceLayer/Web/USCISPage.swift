import Foundation
import WebKit

@MainActor
final class USCISPage: NSObject, WKNavigationDelegate {
    let view: WKWebView
    private let origin: URL
    private var loadError: CaseError?
    private var ready = false
    private var httpStatus = 0
    private(set) var revision = 0

    init(_ origin: URL, store: WKWebsiteDataStore? = nil) {
        self.origin = origin
        let config = WKWebViewConfiguration()
        config.websiteDataStore = store ?? .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        view = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 820), configuration: config)
        super.init()
        view.navigationDelegate = self
        view.allowsLinkPreview = false
    }

    func load(timeout: TimeInterval = 25) {
        ready = false
        loadError = nil
        view.load(URLRequest(url: origin, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout))
    }

    private func trusted(_ url: URL?) -> Bool {
        guard let url else { return false }
        return url.scheme == "https" && url.host == origin.host && (url.port == nil || url.port == 443)
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async
        -> WKNavigationActionPolicy
    {
        if action.targetFrame?.isMainFrame == false { return .allow }
        guard trusted(action.request.url) else { return .cancel }
        return .allow
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        ready = false
        httpStatus = 0
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async
        -> WKNavigationResponsePolicy
    {
        if response.isForMainFrame {
            guard trusted(response.response.url) else { return .cancel }
            httpStatus = (response.response as? HTTPURLResponse)?.statusCode ?? 0
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        ready = trusted(webView.url)
        revision += 1
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) {
        record(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        record(error)
    }

    private func record(_ error: Error) {
        let code = (error as? URLError)?.code
        if code == .cancelled { return }
        revision += 1
        loadError = code == .notConnectedToInternet ? .offline : .unavailable
    }

    func read(_ script: String, arguments: [String: Any]) async throws -> [String: Any]? {
        try Task.checkCancellation()
        if let loadError { throw loadError }
        guard ready, trusted(view.url) else { return nil }
        var arguments = arguments
        arguments["httpStatus"] = httpStatus
        do {
            let world: WKContentWorld = origin == PublicPage.processingTimes.url ? .page : .defaultClient
            return try await view.callAsyncJavaScript(
                script, arguments: arguments, in: nil, contentWorld: world) as? [String: Any]
        } catch {
            if view.isLoading || !ready { return nil }
            throw CaseError.unavailable
        }
    }
}
