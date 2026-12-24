import Combine
import SwiftUI
import WebKit

// The user completes any verification on the live agency page. No cookies leave the web view.
struct AgencyPage: View {
    let url: URL
    var validate: ((PublicationHTML) async throws -> Void)? = nil
    var accept: ((PublicationHTML) async throws -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @StateObject private var page = AgencyBrowser()
    @State private var status: Status = .loading
    @State private var saving = false

    private enum Status {
        case loading, verification, unreadable
        case ready(UUID, PublicationHTML)
    }

    var body: some View {
        VStack(spacing: 0) {
            PageView(page: page, url: url)
                .overlay {
                    if page.unavailable {
                        VStack {
                            BeaconEmpty(title: "Page unavailable", symbol: "globe")
                            Button("Try again") { page.load(url) }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.white)
                    }
                }
            if accept != nil, !page.unavailable {
                Divider()
                footer
                    .frame(maxWidth: 520, minHeight: 54)
                    .padding(.horizontal, 20).padding(.vertical, 10)
            }
        }
        .task(id: page.revision) { await prepare() }
        .navigationTitle("travel.state.gov")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if accept != nil {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            ToolbarItem(placement: .primaryAction) {
                Link("Open in Safari", destination: url)
                    .environment(\.openURL, OpenURLAction { _ in .systemAction })
            }
        }
    }

    @ViewBuilder private var footer: some View {
        if saving {
            ProgressView("Saving…")
        } else if let revision = page.revision {
            switch status {
            case .ready(let id, let document) where id == revision:
                Button("Use this page") { save(document, revision: id) }
                    .buttonStyle(PrimaryAction())
            case .verification:
                prompt("Finish the check above.", symbol: "checkmark.shield", action: "Continue")
            case .unreadable:
                prompt("Couldn’t find the published data.", symbol: "doc.text.magnifyingglass", action: "Retry")
            default:
                ProgressView("Reading page…")
            }
        } else {
            ProgressView("Loading…")
        }
    }

    private func prompt(_ title: String, symbol: String, action: String) -> some View {
        HStack(spacing: 12) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Beacon.navy)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action) { page.recheck(url) }
                .font(.subheadline.bold()).frame(minHeight: 44).tint(Beacon.blue)
        }
    }

    private func prepare() async {
        status = .loading
        guard accept != nil, let revision = page.revision else { return }
        do {
            let result = try await page.capture(url)
            try Task.checkCancellation()
            guard let result else {
                status = .verification
                return
            }
            try await validate?(result)
            guard page.revision == revision, !Task.isCancelled else { return }
            status = .ready(revision, result)
        } catch {
            guard page.revision == revision, !Task.isCancelled else { return }
            status = .unreadable
            ServiceLog(category: "Publications").failure("Could not read the agency page")
        }
    }

    private func save(_ document: PublicationHTML, revision: UUID) {
        guard !saving, page.revision == revision, let accept else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                try await accept(document)
                dismiss()
            } catch {
                if page.revision == revision { status = .unreadable }
                ServiceLog(category: "Publications").failure("Could not use the agency page")
            }
        }
    }
}

@MainActor
private final class AgencyBrowser: NSObject, ObservableObject, WKNavigationDelegate {
    @Published private(set) var unavailable = false
    @Published private(set) var revision: UUID?

    func load(_ url: URL) {
        revision = nil
        unavailable = false
        webView.load(URLRequest(url: url))
    }

    func recheck(_ url: URL) {
        if matches(url) {
            revision = UUID()
        } else {
            load(url)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        revision = nil
        unavailable = false
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        revision = UUID()
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        revision = nil
        unavailable = true
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error
    ) {
        if (error as? URLError)?.code != .cancelled { unavailable = true }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as? URLError)?.code != .cancelled { unavailable = true }
    }

    lazy var webView: WKWebView = {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = self
        return view
    }()

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async
        -> WKNavigationActionPolicy
    {
        guard navigationAction.targetFrame?.isMainFrame == true else { return .allow }
        guard let url = navigationAction.request.url, url.scheme == "https",
            url.host == PublicPage.visaBulletins.url.host
        else { return .cancel }
        return .allow
    }

    private func matches(_ url: URL) -> Bool {
        guard let current = webView.url, current.scheme == "https", current.host == url.host,
            current.port == url.port, current.user == nil, current.password == nil
        else { return false }
        return current.path == url.path
    }

    func capture(_ url: URL) async throws -> PublicationHTML? {
        guard matches(url), let revision,
            let file = Bundle.main.url(forResource: "PublicationContent", withExtension: "js")
                ?? Bundle.main.url(
                    forResource: "PublicationContent", withExtension: "js", subdirectory: "Scripts"),
            let result = try await webView.evaluateJavaScript(
                String(contentsOf: file, encoding: .utf8), in: nil, contentWorld: .defaultClient
            ) as? [String: Any],
            matches(url), self.revision == revision
        else { throw OfficialSources.Failure.invalidResponse }
        if result["verification"] as? Bool == true { return nil }
        guard let html = result["html"] as? String, !html.isEmpty else {
            throw OfficialSources.Failure.invalidResponse
        }
        return PublicationHTML(source: url, fetchedAt: Date(), html: html)
    }
}

private struct PageView: UIViewRepresentable {
    let page: AgencyBrowser
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        page.load(url)
        return page.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
