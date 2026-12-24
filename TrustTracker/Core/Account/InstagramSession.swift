import Foundation
import WebKit

@MainActor
final class InstagramSession: ObservableObject {
    enum Phase: Equatable {
        case opening, form, confirming, failed
    }

    enum Page {
        case login, verification, landing, account, unknown
    }

    enum Validation {
        case valid(SavedSession)
        case signedOut, verification, unavailable
    }

    @Published private(set) var phase: Phase = .opening {
        didSet { context?.setVisible(phase == .form) }
    }
    var webView: WKWebView? { context?.webView }
    private var context: WebSessionContext?
    private var onSignedIn: ((SavedSession) -> Void)?
    private var confirmation: Task<Void, Never>?

    nonisolated static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/26.6.1 Mobile/15E148 Safari/604.1"
    nonisolated static let appID = "936619743392459"
    nonisolated static let loginURL = URL(string: "https://www.instagram.com/accounts/login/")!
    nonisolated static let editURL = URL(string: "https://www.instagram.com/accounts/edit/")!

    nonisolated static func page(at url: URL?) -> Page {
        guard let url, url.scheme == "https", let host = url.host?.lowercased(),
            host == "www.instagram.com" || host == "instagram.com"
        else { return .unknown }
        let path = url.path.lowercased()
        let fields = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let verificationPaths = [
            "/challenge", "/checkpoint", "/two_factor", "/two-factor", "/two_step", "/two-step",
            "/authenticator", "/consent", "/password", "/auth_platform", "/confirm", "/captcha",
            "/accounts/suspended", "/accounts/update_risky_contactpoint",
        ]
        if fields.contains(where: {
            ["coig_challenged", "challenge_node_id"].contains($0.name.lowercased())
        })
            || verificationPaths.contains(where: path.contains)
        {
            return .verification
        }
        if path.hasPrefix("/accounts/login") || path.hasPrefix("/accounts/signup") || path == "/login" {
            return .login
        }
        if path == "/accounts/edit" || path == "/accounts/edit/" { return .account }
        if path.isEmpty || path == "/" || path.hasPrefix("/accounts/onetap")
            || path.hasPrefix("/direct/")
        {
            return .landing
        }
        return .unknown
    }

    nonisolated static let harvestScript = ScriptVault.harvestScript

    private func makeContext() -> WebSessionContext {
        if let context { return context }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.addUserScript(
            WKUserScript(
                source: Self.harvestScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let context = WebSessionContext(configuration: configuration, userAgent: Self.userAgent)
        self.context = context
        return context
    }

    func startLogin(onSignedIn: @escaping (SavedSession) -> Void) {
        let resumeVerification = Self.page(at: webView?.url) == .verification
        if !resumeVerification { discardWebView() }
        let context = makeContext()
        self.onSignedIn = onSignedIn
        phase = resumeVerification ? .form : .opening
        context.observe { [weak self] view, event in
            guard let self, view === self.webView else { return }
            switch event {
            case .committed: self.presentPage(in: view, committed: true)
            case .ready: self.presentPage(in: view)
            case .failed: self.phase = .failed
            }
        }
        if !resumeVerification { context.webView.load(URLRequest(url: Self.loginURL)) }
    }

    func cancel() {
        guard onSignedIn != nil else { return }
        discardWebView()
    }

    func retryLogin() {
        guard let webView, phase == .failed, onSignedIn != nil else { return }
        phase = .opening
        switch Self.page(at: webView.url) {
        case .account, .landing:
            presentPage(in: webView)
        case .login, .verification:
            webView.reload()
        case .unknown:
            webView.load(URLRequest(url: Self.loginURL))
        }
    }

    func restore(_ session: SavedSession) async {
        discardWebView()
        let store = makeContext().webView.configuration.websiteDataStore.httpCookieStore
        for cookie in session.cookies {
            if let restored = cookie.httpCookie { await store.setCookie(restored) }
        }
    }

    func signOut() {
        discardWebView()
        SessionVault.clear()
    }

    private func discardWebView() {
        onSignedIn = nil
        confirmation?.cancel()
        confirmation = nil
        context?.close()
        context = nil
    }

    func validate() async -> Validation {
        guard let view = webView, await loadAndWait(url: Self.editURL, timeout: 30), view === webView
        else {
            return .unavailable
        }
        switch Self.page(at: view.url) {
        case .login: return .signedOut
        case .verification: return .verification
        case .unknown, .landing: return .unavailable
        case .account:
            let cookies = await readCookies()
            guard view === webView, Self.page(at: view.url) == .account,
                let saved = Self.session(from: cookies)
            else { return .unavailable }
            return .valid(saved)
        }
    }

    func loadAndWait(url: URL, timeout: TimeInterval) async -> Bool {
        await context?.loadAndWait(url: url, timeout: timeout) ?? false
    }

    func readCookies() async -> [HTTPCookie] {
        guard let store = webView?.configuration.websiteDataStore.httpCookieStore else { return [] }
        return await withCheckedContinuation { continuation in
            store.getAllCookies { continuation.resume(returning: $0) }
        }
    }

    nonisolated private static func belongsToService(_ cookie: HTTPCookie) -> Bool {
        let domain = cookie.domain.lowercased()
        return domain == "instagram.com" || domain.hasSuffix(".instagram.com")
    }

    nonisolated static func session(from cookies: [HTTPCookie]) -> SavedSession? {
        let service = cookies.filter { belongsToService($0) && !$0.value.isEmpty }
        guard let session = service.first(where: { $0.name == "sessionid" }) else { return nil }
        let identifier =
            service.first(where: { $0.name == "ds_user_id" })?.value
            ?? String(session.value.prefix(while: \.isNumber))
        guard !identifier.isEmpty, identifier.allSatisfy(\.isNumber) else { return nil }
        return SavedSession(
            userID: identifier, username: "",
            cookies: service.map(StoredCookie.init),
            savedAt: Date())
    }

    private func presentPage(in view: WKWebView, committed: Bool = false) {
        guard onSignedIn != nil, view === webView else { return }
        switch Self.page(at: view.url) {
        case .login, .verification:
            if confirmation != nil {
                confirmation?.cancel()
                confirmation = nil
                context?.cancelNavigation()
            }
            phase = .form
        case .landing, .account:
            guard confirmation == nil, phase != .failed else { return }
            phase = .confirming
            guard !committed else { return }
            confirmation = Task { [weak self] in
                guard let self, !Task.isCancelled else { return }
                let result = await self.validate()
                guard !Task.isCancelled, view === self.webView, let finish = self.onSignedIn else { return }
                self.confirmation = nil
                switch result {
                case .valid(let session):
                    do {
                        try SessionVault.save(session)
                        self.onSignedIn = nil
                        self.context?.stopObserving()
                        finish(session)
                    } catch {
                        self.phase = .failed
                    }
                case .signedOut, .verification:
                    self.phase = .form
                case .unavailable:
                    self.phase = .failed
                }
            }
        case .unknown:
            phase = .failed
        }
    }
}
