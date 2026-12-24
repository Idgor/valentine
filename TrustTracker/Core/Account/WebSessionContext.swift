import Foundation
import WebKit

@MainActor
final class WebSessionContext: NSObject {
    enum Event {
        case committed, ready, failed
    }

    private struct PendingNavigation {
        let navigation: WKNavigation
        let continuation: CheckedContinuation<Bool, Never>
        let timeout: Task<Void, Never>
    }

    let webView: WKWebView
    private var locationObserver: NSKeyValueObservation?
    private var onEvent: ((WKWebView, Event) -> Void)?
    private var pending: PendingNavigation?

    init(configuration: WKWebViewConfiguration, userAgent: String) {
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.customUserAgent = userAgent
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = false
    }

    func setVisible(_ visible: Bool) {
        webView.isHidden = !visible
        webView.isUserInteractionEnabled = visible
        webView.accessibilityElementsHidden = !visible
    }

    func observe(_ handler: @escaping (WKWebView, Event) -> Void) {
        onEvent = handler
        locationObserver = webView.observe(\.url, options: [.new]) { [weak self] view, _ in
            Task { @MainActor in
                guard !view.isLoading else { return }
                self?.onEvent?(view, .ready)
            }
        }
    }

    func stopObserving() {
        locationObserver = nil
        onEvent = nil
    }

    func close() {
        stopObserving()
        cancelNavigation()
        webView.navigationDelegate = nil
        webView.stopLoading()
    }

    func loadAndWait(url: URL, timeout: TimeInterval) async -> Bool {
        cancelNavigation()
        let request = URLRequest(
            url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        guard let navigation = webView.load(request) else { return false }
        return await withCheckedContinuation { continuation in
            let timer = Task { [weak self] in
                try? await Task.sleep(for: .seconds(timeout))
                guard !Task.isCancelled, self?.pending?.navigation === navigation else { return }
                self?.cancelNavigation()
            }
            pending = PendingNavigation(navigation: navigation, continuation: continuation, timeout: timer)
        }
    }

    func cancelNavigation() {
        finishNavigation(success: false)
    }

    private func finishNavigation(success: Bool) {
        guard let pending else { return }
        self.pending = nil
        pending.timeout.cancel()
        pending.continuation.resume(returning: success)
    }
}

extension WebSessionContext: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        onEvent?(webView, .committed)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if pending?.navigation === navigation {
            finishNavigation(success: true)
        } else if pending == nil {
            onEvent?(webView, .ready)
        }
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        self.webView(webView, didFail: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if pending?.navigation === navigation {
            cancelNavigation()
        } else if pending == nil, (error as NSError).code != NSURLErrorCancelled {
            onEvent?(webView, .failed)
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        cancelNavigation()
        onEvent?(webView, .failed)
    }
}
