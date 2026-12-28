import SwiftUI

@main
struct ParlaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    static let mode = ClientMode.launch()

    var body: some Scene {
        WindowGroup {
            switch Self.mode {
            case .server:
                ServerRoot()
            #if DEBUG && targetEnvironment(simulator)
            case .preview(let api):
                UserRoot(api: api)
                    .task {
                        if ProcessInfo.processInfo.arguments.contains("--open-check-in") {
                            let payload = ["messageID": BackendPreview.messageID.uuidString]
                            Push.shared.opened = Push.messageID(payload)
                        }
                    }
            case .demo(let storage):
                RootView(storage: storage, backend: nil).defaultAppStorage(storage)
            #endif
            case .unconfigured:
                ContentUnavailableView(Issue.configuration.title, systemImage: "lock",
                                       description: Text(Issue.configuration.message))
            }
        }
    }
}

/// How this launch runs. Normally the app server (AppConfig): Debug talks to stage, Release to prod. The other
/// modes exist only in Debug on the simulator, for UI tests; they never reach Nuance.
enum ClientMode {
    case server, unconfigured
    #if DEBUG && targetEnvironment(simulator)
    case preview(any UserAPI)  // --backend-preview: an offline user
    case demo(UserDefaults)  // --preview-test: local demo minutes, calls are simulated
    #endif

    static func launch(args: [String] = ProcessInfo.processInfo.arguments) -> Self {
        #if DEBUG
        // The unit tests' host app stays off the network.
        if args.contains("--unit-test") { return .unconfigured }
        #endif
        #if DEBUG && targetEnvironment(simulator)
        let modes = ["--backend-preview", "--preview-test", "--experience-preview"]
        guard modes.filter(args.contains).count < 2 else { return .unconfigured }
        if args.contains("--backend-preview") {
            let api = BackendPreview()
            let suite = "dev.parla.offline." + api.userID.uuidString
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
            return .preview(api)
        }
        let experience = args.contains("--experience-preview")
        if args.contains("--preview-test") || experience {
            let suite = experience ? "dev.parla.experience" : "dev.parla.previewUITest"
            let defaults = UserDefaults(suiteName: suite)!
            defaults.removePersistentDomain(forName: suite)
            defaults.set(true, forKey: "parla.silent")
            defaults.set(experience, forKey: "parla.experience")
            if experience && args.contains("--short-balance") {
                defaults.set(try? JSONEncoder().encode(Ledger(free: 59)), forKey: "parla.demo.v3")
            }
            return .demo(defaults)
        }
        #endif
        return AppConfig.isConfigured ? .server : .unconfigured
    }
}

/// Connects this install to its user on the app server (Installation), then shows the app for that user.
struct ServerRoot: View {
    @State private var client: UserClient?
    @State private var issue: Issue?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let client {
                UserRoot(api: client)
            } else {
                VStack(spacing: 22) {
                    Wordmark()
                    if let issue {
                        Text(issue.title).font(.title2.bold())
                        Text(issue.message).multilineTextAlignment(.center)
                        ActionButton(title: "Try again") {
                            self.issue = nil
                            attempt += 1
                        }
                    } else {
                        ProgressView()
                        Text("Connecting…")
                    }
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(Color.ink)
                .background(Color.paper.ignoresSafeArea())
            }
        }
        .task(id: attempt) {
            guard client == nil, issue == nil else { return }
            do { client = try await Installation.connect() }
            catch { issue = Issue.describe(error) }
        }
    }
}

/// The app for one user, with its own settings space.
struct UserRoot: View {
    let api: any UserAPI

    var body: some View {
        let scope = api is UserClient ? "dev.parla.account." : "dev.parla.offline."
        let storage = UserDefaults(suiteName: scope + api.userID.uuidString)!
        RootView(storage: storage, backend: api)
            .defaultAppStorage(storage).id(api.userID)
    }
}

struct RootView: View {
    enum Sheet: Int, Identifiable {
        case topics, settings, plus, empty, shortVoice, videoConsent, voiceConsent
        var id: Int { rawValue }
    }
    private enum PersonalPage: String, Identifiable { case memory; var id: String { rawValue } }
    private enum Mode { case video, voice }
    private enum AfterSheet {
        case replay, dial(Topic), chat, video(Topic?), confirmed(Topic?, Mode)
    }

    @State private var profile: Profile
    @State private var minutes: Minutes
    @State private var personal: Personal?
    private let live: Bool  // the real server, not a preview: notifications may be registered

    init(storage: UserDefaults, backend: (any UserAPI)?) {
        _profile = State(initialValue: Profile(defaults: storage))
        #if DEBUG && targetEnvironment(simulator)
        let args = ProcessInfo.processInfo.arguments
        _replaying = State(initialValue: args.contains("--show-introduction"))
        #endif
        _minutes = State(initialValue: Minutes(defaults: storage, backend: backend))
        var personalAPI = backend as? any PersonalAPI
        #if DEBUG && targetEnvironment(simulator)
        if backend == nil && storage.bool(forKey: "parla.experience") {
            personalAPI = BackendPreview(simulateFailures: false)
        }
        #endif
        _personal = State(initialValue: personalAPI.map {
            Personal(api: $0, defaults: storage, outbox: (backend as? UserClient).map { Outbox(user: $0.userID) })
        })
        live = backend is UserClient
    }
    @State private var call: CallSession?
    @State private var voice: VoiceSession?
    @State private var callBudget: CallBudget?
    @State private var recap: Recap?
    /// The chat is the page behind a call and its recap, so the user comes back to it.
    @State private var chatting = false
    @State private var personalPage: PersonalPage?
    @State private var sheet: Sheet?
    @State private var afterSheet: AfterSheet?
    @State private var pending: Topic?
    @State private var choosing: Topic?
    @State private var voiceTopic: Topic?
    @State private var replaying = false
    @State private var notice: Issue?
    @AppStorage("parla.introduced") private var introduced = false
    @AppStorage("parla.callConsent.v1") private var consent = false
    // Another provider, so another consent. Raise the version when the voice disclosure changes its meaning.
    @AppStorage("parla.voiceConsent.v2") private var voiceConsent = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var mira

    @ViewBuilder private var page: some View {
        if let call {
            ConversationView(call: call, mira: mira)
        } else if let voice {
            VoiceCallView(call: voice, mira: mira)
        } else if chatting, recap == nil, let personal, minutes.policy.chat {
            // Before the balance's own problems: the chat needs no minutes.
            ChatView(personal: personal, minutes: minutes, preferences: minutes.policy.preferences(profile.preferences),
                     target: Push.shared.opened, shown: { Push.shared.opened = nil },
                     back: { chatting = false }, call: { request(nil, $0 ? .voice : .video) },
                     memory: { personalPage = .memory },
                     uncovered: personalPage == nil && sheet == nil && choosing == nil, showBalance: { sheet = .plus })
        } else if let user = minutes.user, user.state == nil || user.problem != nil || (user.pending != nil && user.settling == nil) {
            VStack(spacing: 22) {
                Wordmark()
                if let issue = user.problem {
                    Text(issue.title).font(.title2.bold())
                    Text(issue.message).multilineTextAlignment(.center)
                    ActionButton(title: "Try again") { Task { await minutes.refresh() } }
                        .disabled(user.syncing)
                } else {
                    ProgressView()
                    Text(user.pending == nil ? "Loading your account…" : "Updating your balance…")
                }
            }.padding(28)
        } else if minutes.policy.introduction && (!introduced || replaying) {
            Introduction(profile: profile, minutes: minutes) {
                introduced = true
                replaying = false
            }
        } else if let recap {
            RecapView(recap: recap, minutes: minutes, home: { self.recap = nil; chatting = false },
                      again: { request(recap.topic, $0 ? .voice : .video) }, plus: { sheet = .plus },
                      chat: offersChat ? { self.recap = nil; chatting = true } : nil)
        } else {
            Welcome(minutes: minutes, mira: mira, personal: personal, uncovered: sheet == nil && choosing == nil,
                    camera: minutes.policy.camera && profile.preferences.camera, start: { request(nil) },
                    voice: { request(nil, .voice) },
                    topics: { sheet = .topics }, options: { sheet = .settings }, plus: { sheet = .plus },
                    chat: { chatting = true })
        }
    }

    private var sheetContainer: some View {
        ZStack { page }
            .foregroundStyle(inCall ? Color.paper : Color.ink)
            .background((inCall ? Color.ink : .paper).ignoresSafeArea())
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: inCall)
            .preferredColorScheme(inCall ? .dark : .light)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .sheet(item: $sheet, onDismiss: resume) { destination in
                switch destination {
                case .topics:
                    TopicList(topics: orderedTopics, voice: minutes.policy.voice) { topic in
                        afterSheet = .dial(topic)
                        sheet = nil
                    }
                case .settings:
                    SettingsView(profile: profile, minutes: minutes, personal: personal) {
                        afterSheet = .replay
                        sheet = nil
                    }
                case .plus: Plus(minutes: minutes)
                case .empty:
                    Plus(minutes: minutes, reason: .empty, alternative: offersChat ? {
                        afterSheet = .chat
                        sheet = nil
                    } : nil)
                case .shortVoice:
                    Plus(minutes: minutes, reason: .shortVoice) {
                        afterSheet = .video(voiceTopic)
                        sheet = nil
                    }
                case .videoConsent, .voiceConsent:
                    CallConsentSheet(voice: destination == .voiceConsent, policy: minutes.policy) {
                        if destination == .voiceConsent { voiceConsent = true } else { consent = true }
                        afterSheet = .confirmed(pending, destination == .voiceConsent ? .voice : .video)
                        sheet = nil
                    }
                }
            }
            .sheet(item: $personalPage) { _ in
                if let personal {
                    NavigationStack {
                        MemoryView(personal: personal, policy: minutes.policy)
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { personalPage = nil } } }
                    }
                    .tint(Color.rust)
                    .personalNotice(personal)
                }
            }
    }

    // The FCM token and the server preferences can arrive in either order. Re-evaluate on foreground
    // even if Firebase returns the same token after a failed upload.
    private struct PushRegistration: Equatable {
        let token: String?
        let optedIn: Bool
    }

    private var canRefreshPush: Bool { live && minutes.policy.checkIns && scenePhase == .active }

    private var pushRegistration: PushRegistration? {
        guard canRefreshPush, let personal else { return nil }
        return PushRegistration(token: Push.shared.token, optedIn: personal.checkInsOn && personal.agreed(.chat))
    }

    private var presentedPage: some View {
        sheetContainer
            .task(id: canRefreshPush) {
                guard canRefreshPush else { return }
                await Push.shared.refresh()
            }
            .task(id: pushRegistration) {
                guard let registration = pushRegistration, let token = registration.token, let personal else { return }
                if personal.preferences == nil {
                    // A change to optedIn restarts this task using the resolved preferences.
                    await personal.loadPreferences()
                    return
                }
                guard registration.optedIn, await Push.shared.allowed(), !Task.isCancelled else { return }
                await personal.register(push: token)
            }
            .onChange(of: Push.shared.opened, initial: true) { openChat() }
            .onChange(of: minutes.policy.chat) { openChat() }
            .onChange(of: personal?.quotaUntil) {
                if personal?.quotaUntil != nil { minutes.chatQuotaReported = true }
            }
            .onChange(of: inCall) { if !inCall { openChat() } }
            .onChange(of: settledAtLimit) {
                guard settledAtLimit, let recap, sheet == nil, Push.shared.opened == nil,
                      minutes.needsTopUp(voice: recap.voice) else { return }
                showCallOffer(recap.topic)
            }
            .confirmationDialog(choosing?.title ?? "", isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } }),
                                titleVisibility: .visible, presenting: choosing) { topic in
                Button("Voice Call") { request(topic, .voice) }
                Button("Video Call") { request(topic) }
                Button("Cancel", role: .cancel) {}
            }
            .alert(item: Binding(get: { call?.issue ?? notice }, set: { call?.issue = $0; notice = nil })) { issue in
                if issue.settings {
                    return Alert(title: Text(issue.title), message: Text(issue.message),
                                 primaryButton: .default(Text("Settings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }, secondaryButton: .cancel())
                }
                return Alert(title: Text(issue.title), message: Text(issue.message), dismissButton: .default(Text("OK")))
            }
    }

    private struct Refresh: Equatable {
        let phase: ScenePhase
        let settling: Int?
    }

    private func refreshBalance() async {
        guard scenePhase == .active, let user = minutes.user else { return }
        if !inCall && !minutes.busy && user.settling == nil { await minutes.refresh() }
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(user.nextRefresh)) } catch { return }
            if !inCall && !minutes.busy { await minutes.refresh() }
        }
    }

    var body: some View {
        presentedPage
            // A 202 after a voice call replaces the normal refresh interval with Retry-After.
            .task(id: Refresh(phase: scenePhase, settling: minutes.user?.settling)) { await refreshBalance() }
            .onChange(of: minutes.user?.problem?.id) { _, problem in
                if problem != nil { sheet = nil; afterSheet = nil; pending = nil; choosing = nil }
            }
            .task(id: minutes.ledger.access) {
                // Refresh even if the balance sheet stays open across a subscription boundary.
                while let access = minutes.ledger.access {
                    let delay = max(0.5, access.nextChange(at: Date()).timeIntervalSinceNow)
                    do { try await Task.sleep(for: .seconds(delay)) } catch { break }
                    minutes.refreshDate()
                }
            }
            .onChange(of: scenePhase) { _, phase in
                // Video ends with the app. A live voice call goes on in the background and on the lock screen.
                if phase == .background { call?.finish(); voice?.enteredBackground() }
                if phase == .active { minutes.refreshDate() }
            }
            .onChange(of: call?.phase) { _, phase in
                UIApplication.shared.isIdleTimerDisabled = call?.active == true
                guard phase == .finished, let session = call else { return }
                if let duration = session.endedDuration {
                    if let callBudget {
                        minutes.spend(duration, from: callBudget, interrupted: session.issue != nil && !session.reachedTimeLimit)
                        minutes.refreshDate()
                    }
                    recap = Recap(duration: duration, topic: session.topic, friendly: session.issue == nil,
                                  reachedLimit: session.reachedTimeLimit)
                }
                callBudget = nil
                notice = session.reachedTimeLimit && session.endedDuration != nil ? nil : session.issue
                call = nil
            }
            .onChange(of: voice?.phase) { _, phase in
                // The screen may lock once the call is live, but locking ends a call that is still connecting.
                UIApplication.shared.isIdleTimerDisabled = voice?.active == true && phase != .live
                guard phase == .finished, let session = voice else { return }
                if let duration = session.endedDuration {
                    if minutes.isDemo { minutes.spend(duration) }
                    recap = Recap(duration: duration, topic: session.topic,
                                  friendly: session.issue == nil, voice: true, reachedLimit: session.issue?.id == Issue.timeUp.id)
                }
                notice = session.issue?.id == Issue.timeUp.id && session.endedDuration != nil ? nil : session.issue
                voice = nil
            }
    }

    private var offersChat: Bool { personal != nil && minutes.policy.chat }
    private var orderedTopics: [Topic] {
        let policy = minutes.policy
        guard policy.personalization else { return policy.topics }
        return Topic.sorted(for: profile.preferences.interest, in: policy.topics)
    }

    /// A tapped notification opens the chat, never a call. During a call it waits: the chat is behind it.
    private func openChat() {
        guard Push.shared.opened != nil, offersChat else { return }
        chatting = true
        guard !inCall else { return }
        recap = nil
        personalPage = nil
        afterSheet = nil
        sheet = nil
    }

    private var inCall: Bool { call != nil || voice != nil }

    /// A duration cap alone is not evidence that the wallet is empty. Wait for /finish, including HTTP 202.
    private var settledAtLimit: Bool {
        !inCall && recap?.reachedLimit == true && minutes.user?.pending == nil && minutes.user?.problem == nil
    }

    private func showCallOffer(_ topic: Topic?) {
        voiceTopic = topic
        sheet = minutes.remaining > 0 ? .shortVoice : .empty
    }

    private func resume() {
        let next = afterSheet
        afterSheet = nil
        voiceTopic = nil
        pending = nil
        switch next {
        case .replay: replaying = true
        case .chat:
            if offersChat { recap = nil; chatting = true }
        case .video(let topic): request(topic)
        case .confirmed(let topic, let mode):
            guard Push.shared.opened == nil, scenePhase == .active else { return }
            begin(topic, mode)
        case .dial(let topic):
            if minutes.policy.voice { choosing = topic } else { request(topic) }
        case nil: break
        }
    }

    private func eligible(_ topic: Topic?, _ mode: Mode) -> Bool {
        guard minutes.user?.settling == nil else {
            Task { await minutes.refresh() }
            notice = .settling
            return false
        }
        guard minutes.unlocked, !minutes.busy else {
            Task { await minutes.refresh() }
            notice = Issue("Updating balance", "Please try again in a moment.")
            return false
        }
        guard minutes.policy.callsEnabled else {
            notice = Issue("Calls paused", minutes.policy.message ?? Issue.paused.message)
            return false
        }
        guard topic == nil || minutes.policy.topics.contains(where: { $0.id == topic?.id }) else {
            notice = Issue("Topic unavailable", "Please choose a different topic.")
            return false
        }
        guard minutes.remaining > 0 else {
            if minutes.needsTopUp(voice: false) { showCallOffer(topic) } else { sheet = .plus }
            return false
        }
        if mode == .voice {
            guard minutes.policy.voice else {
                notice = Issue("Voice calls unavailable", "Voice calls aren’t available right now. Try a video call instead.")
                return false
            }
            guard minutes.policy.voiceLimit(balance: minutes.remaining) != nil else {
                if minutes.needsTopUp(voice: true) { showCallOffer(topic) }
                else { notice = minutes.policy.voiceTooShort }
                return false
            }
        }
        return true
    }

    private func request(_ topic: Topic?, _ mode: Mode = .video) {
        guard !inCall else { return }
        minutes.refreshDate()
        guard eligible(topic, mode) else { return }
        switch mode {
        case .video where consent, .voice where voiceConsent: begin(topic, mode)
        case .video: pending = topic; sheet = .videoConsent
        case .voice: pending = topic; sheet = .voiceConsent
        }
    }

    private func begin(_ topic: Topic?, _ mode: Mode = .video) {
        guard !inCall, scenePhase != .background else { return }
        minutes.refreshDate()
        pending = nil
        guard eligible(topic, mode) else { return }
        #if DEBUG && targetEnvironment(simulator)
        // UI tests must never request the microphone or spend Nuance credits.
        if minutes.user == nil {
            if mode == .voice {
                do {
                    let session = try minutes.previewVoice(topic: topic, preferences: profile.preferences)
                    recap = nil
                    voice = session
                    session.start()
                } catch { notice = .describe(error) }
                return
            }
            // Exercise the post-call UI with the isolated test balance.
            let duration = min(10, minutes.remaining)
            minutes.spend(duration)
            recap = Recap(duration: duration, topic: topic, friendly: true)
            return
        }
        guard live else {
            notice = Issue("Offline preview", "Calls are unavailable in this test account.")
            return
        }
        #endif
        // Calls go through the app server only: the local demo minutes can't call.
        guard let user = minutes.user else { notice = .configuration; return }
        callBudget = nil
        let policy = minutes.policy
        let preferences = policy.preferences(profile.preferences)
        let selected = policy.topics.first { $0.id == topic?.id }
        let plan = ConversationPlan(preferences, topic: selected, seconds: minutes.remaining, limit: policy.maxCallSeconds)
        if mode == .voice {
            // The server picks the agent and its limit; plan.seconds is only the most the call may last.
            let session = VoiceSession(user: user, plan: plan, topic: selected, policy: policy)
            recap = nil
            voice = session
            session.start()
            return
        }
        let session = CallSession(user: user, plan: plan, preferences: preferences,
                                  topic: selected, policy: policy)
        recap = nil
        call = session
        session.start()
    }
}
