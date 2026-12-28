import SwiftUI

/// What the user agrees to before their words go anywhere new. Raise Consent.version when a meaning changes.
enum PersonalDisclosure {
    static let chat = "You’re chatting with AI. Our server keeps your chat until you delete it.\n\nPlease keep passwords, payment details and medical information out of chat. By continuing, you confirm you’re 18 or older and agree to this processing."
    static let memory = "Our server keeps each note for up to a year. You can review, edit or delete notes at any time.\n\nNotes help with chat replies. For calls, notes are shared with Nuance Labs for video and ElevenLabs for voice. You can control each separately."
    static let checkIns = "Mention a plan and you may get a question in chat the next day about how it went. Notifications only say “You have a new message”."
}

struct ChatView: View {
    let personal: Personal
    let minutes: Minutes
    let preferences: Preferences
    /// The message of a tapped notification.
    var target: UUID? = nil
    var shown: () -> Void = {}
    let back: () -> Void
    let call: (_ voice: Bool) -> Void
    let memory: () -> Void
    /// False while another sheet covers the chat and shows the problems itself.
    var uncovered = true
    var showBalance: (() -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var typing: Bool
    @State private var highlighted: UUID?
    @State private var preferencesFailed = false
    @State private var historyShown = false

    private var ready: Bool { personal.agreed(.chat) }
    private var active: Bool { ready && uncovered && scenePhase == .active }
    private var canRead: Bool { active && target == nil && personal.problem == nil }
    private var animateMessages: Bool { historyShown && canRead && highlighted == nil && !reduceMotion }
    private var tail: ChatTail? {
        personal.waiting ? .typing : personal.entries.last.map { .message($0.id) }
    }

    private var showsMemory: Bool {
        ready && (minutes.policy.memory || personal.memoryOn || personal.checkInsOn || personal.agreed(.memory))
    }

    var body: some View {
        VStack(spacing: 0) {
            ChatHeader(minutes: minutes, back: back, call: call, memory: showsMemory ? memory : nil,
                       memoryOn: personal.memoryOn, showBalance: showBalance)
            Divider()
            if ready {
                conversation
                // Keep the composer outside the viewport used to confirm message visibility.
                ChatComposer(personal: personal, focus: $typing, unlimited: minutes.policy.chatUnlimited == true) {
                    Task { await send() }
                }
            } else if personal.preferences == nil {
                waitingForServer
            } else { consent }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            if personal.preferences == nil || !ready { await loadPreferences() }
        }
        .task(id: ready && uncovered && scenePhase == .active) {
            guard ready, uncovered, scenePhase == .active else { return }
            // New check-ins, call cards and replies to another device appear without a notification too.
            // Opening from a notification already fetches the first page in reveal(_:).
            if target == nil { await personal.loadChat() }
            while !Task.isCancelled && ready {
                do { try await Task.sleep(for: .seconds(personal.waiting ? 3 : 20)) } catch { return }
                await personal.loadChat()
            }
        }
        .onChange(of: Push.shared.arrived) { if ready { Task { await personal.loadChat() } } }
        .onChange(of: uncovered) { if !uncovered { typing = false } }
        .onChange(of: active, initial: true) { Push.shared.chatVisible = active }
        .onDisappear { Push.shared.chatVisible = false }
        .personalNotice(personal, active: uncovered)
    }

    private func loadPreferences() async {
        preferencesFailed = false
        await personal.loadPreferences()
        if !Task.isCancelled { preferencesFailed = personal.preferences == nil }
    }

    private func send() async {
        await personal.send(tone: preferences.tone, length: preferences.length)
    }

    private var conversation: some View {
        ScrollViewReader { reader in
            ScrollView {
                ChatFeed(personal: personal, topics: minutes.policy.topics, highlighted: highlighted,
                         canRead: canRead, animateMessages: animateMessages) { entry in
                    Task { await personal.retry(entry, tone: preferences.tone, length: preferences.length) }
                }
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: personal.loaded, initial: true) { historyShown = personal.loaded }
            .onChange(of: tail) { _, last in
                guard let last, target == nil, highlighted == nil else { return }
                withAnimation(animateMessages ? .easeOut(duration: 0.22) : nil) {
                    reader.scrollTo(last, anchor: .bottom)
                }
            }
            .task(id: target) {
                guard let target else { return }
                if await personal.reveal(target), !Task.isCancelled,
                   let entry = personal.entries.first(where: { $0.message.id == target }) {
                    highlighted = target
                    reader.scrollTo(ChatTail.message(entry.id), anchor: .center)
                }
                if !Task.isCancelled { shown() }
            }
            .task(id: highlighted) {
                guard highlighted != nil else { return }
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                highlighted = nil
            }
        }
    }

    private var waitingForServer: some View {
        VStack(spacing: 18) {
            Spacer()
            if !preferencesFailed {
                ProgressView("Opening chat…")
            } else {
                Text("Couldn’t open chat").font(.headline)
                ActionButton(title: "Try again", prominent: false) { Task { await loadPreferences() } }
                    .frame(maxWidth: 240)
            }
            Spacer()
        }
    }

    private var consent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 38)).foregroundStyle(Color.rust)
                    .accessibilityHidden(true)
                Text("Before you chat").font(.custom("Georgia-Italic", size: 36, relativeTo: .largeTitle)).tracking(-1.2)
                    .accessibilityAddTraits(.isHeader)
                Label("Chat uses no call minutes", systemImage: "clock")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.rust)
                Text(PersonalDisclosure.chat).lineSpacing(3)
                    .foregroundStyle(Color.mutedInk).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 22) {
                    Link("Privacy", destination: minutes.policy.privacyURL ?? AppConfig.privacyURL)
                    Link("Terms of Use", destination: minutes.policy.termsURL ?? AppConfig.termsURL)
                }
                .foregroundStyle(Color.rust).font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                ActionButton(title: personal.working ? "Opening chat…" : "Agree & chat", symbol: "arrow.right") {
                    Task { _ = await personal.agree(to: [.chat]) }
                }
                .disabled(personal.working)
                .accessibilityIdentifier("agreeChat")
            }
            .padding(26).frame(maxWidth: 510)
        }
        .defaultScrollAnchor(.center)
    }
}

struct ChatHeader: View {
    let minutes: Minutes
    let back: () -> Void
    let call: (_ voice: Bool) -> Void
    let memory: (() -> Void)?
    let memoryOn: Bool
    let showBalance: (() -> Void)?

    var body: some View {
        HStack(spacing: 0) {
            action("chevron.left", label: "Back", id: "closeChat", perform: back)
            HStack(spacing: 6) {
                Portrait().frame(width: 36, height: 36)
                Text("Mira")
                    .font(.custom("Georgia-Italic", fixedSize: 25)).tracking(-1)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text("AI").font(.system(size: 10, weight: .bold)).foregroundStyle(Color.mutedInk)
                    .padding(.horizontal, 4).padding(.vertical, 2)
                    .overlay(Capsule().stroke(Color.mutedInk.opacity(0.55)))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .layoutPriority(1)
            Spacer(minLength: 3)
            if let showBalance {
                Button(action: showBalance) { balance }
                    .buttonStyle(Press())
                    .accessibilityHint("View plans and minutes")
                    .accessibilityIdentifier("chatBalance")
            } else { balance }
            if let memory {
                action("brain.head.profile", label: "Memory", id: "offerMemory", active: memoryOn, perform: memory)
                    .accessibilityValue(memoryOn ? "On" : "Off")
            }
            if minutes.policy.voice {
                action("phone.fill", label: "Voice Call", id: "chatVoiceCall") { call(true) }
            }
            if minutes.policy.callsEnabled {
                action("video.fill", label: "Video Call", id: "chatVideoCall") { call(false) }
            }
        }
        .padding(.leading, 2).padding(.trailing, 8).padding(.vertical, 5)
    }

    private var balance: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                Text(minutes.user?.settling != nil ? "Updating…" : minutes.available)
                    .font(.footnote.weight(.semibold)).monospacedDigit()
                if showBalance != nil { Image(systemName: balanceSymbol).font(.footnote) }
            }
            .fixedSize().padding(.horizontal, 9)
            Image(systemName: "clock").font(.body.weight(.medium)).frame(width: 34)
        }
        .frame(height: 32)
        .foregroundStyle(Color.rust)
        .background(Color.vermilion.opacity(0.105), in: Capsule())
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(minutes.user?.settling != nil ? "Updating balance" : "Call time left: \(minutes.available)")
    }

    private var balanceSymbol: String { minutes.offersTime ? "plus.circle.fill" : "clock" }

    private func action(_ symbol: String, label: String, id: String, active: Bool = false,
                        perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(active ? Color.rust : Color.ink)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

private enum ChatTail: Hashable {
    case message(UUID)
    case typing
}

struct ChatFeed: View {
    let personal: Personal
    let topics: [Topic]
    var highlighted: UUID? = nil
    let canRead: Bool
    let animateMessages: Bool
    let retry: (Personal.Entry) -> Void

    var body: some View {
        LazyVStack(spacing: 9) {
            if personal.hasMore {
                Button(personal.loadingOlder ? "Loading…" : "Show earlier messages") { Task { await personal.loadOlder() } }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.rust).frame(minHeight: 44)
                    .disabled(personal.loadingOlder).accessibilityIdentifier("earlier")
            }
            if personal.entries.isEmpty {
                if personal.loaded {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What’s on your mind?").font(.custom("Georgia-Italic", size: 28, relativeTo: .title))
                        Text("Say hello or tell me about your day.")
                            .font(.subheadline).foregroundStyle(Color.mutedInk)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(10)
                } else {
                    ProgressView("Loading messages…").padding(.vertical, 24)
                }
            }
            ForEach(personal.entries) { entry in
                ChatRow(entry: entry, topics: topics, highlighted: highlighted == entry.message.id,
                        canRead: canRead, read: { personal.markRead(through: entry.message) },
                        retry: { retry(entry) })
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)), removal: .identity))
                    .id(ChatTail.message(entry.id))
            }
            if personal.waiting {
                TypingBubble(moving: animateMessages)
                    .transition(.opacity)
                    .id(ChatTail.typing)
            }
        }
        // Loading earlier pages leaves the tail unchanged, so old messages never replay the transition.
        .animation(animateMessages ? .easeOut(duration: 0.22) : nil, value: personal.entries.last?.id)
        .animation(animateMessages ? .easeInOut(duration: 0.18) : nil, value: personal.waiting)
        .padding(.horizontal, 16).padding(.vertical, 14)
    }
}

private struct TypingBubble: View {
    let moving: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !moving)) { tick in
            let phase = tick.date.timeIntervalSinceReferenceDate * 5.4
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    let lift = moving ? max(0, sin(phase - Double(index) * 0.85)) : 0
                    Circle()
                        .fill(Color.ink.opacity(0.45 + lift * 0.45))
                        .frame(width: 6, height: 6)
                        .offset(y: -4 * lift)
                }
            }
            .padding(.horizontal, 15).frame(height: 37)
            .background(Color.wash, in: UnevenRoundedRectangle(topLeadingRadius: 19, bottomLeadingRadius: 6,
                                                              bottomTrailingRadius: 19, topTrailingRadius: 19))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mira is typing")
        .accessibilityIdentifier("typingIndicator")
    }
}

struct ChatRow: View {
    let entry: Personal.Entry
    let topics: [Topic]
    var highlighted = false
    let canRead: Bool
    let read: () -> Void
    let retry: () -> Void
    private var message: ChatMessage { entry.message }

    var body: some View {
        if message.role == .call {
            card
        } else if message.role == .assistant {
            if entry.state != .sending {
                bubble.modifier(ReadWhenVisible(enabled: canRead && entry.state == .sent, read: read))
            }
        } else { bubble }
    }

    private var card: some View {
        let voice = message.source == .voice
        let topic = topics.first { $0.id == message.call?.topic }?.title
        return VStack(spacing: 3) {
            Label("\(voice ? "Voice" : "Video") call · \(clockString(message.call?.seconds ?? 0))",
                  systemImage: voice ? "phone.fill" : "video.fill").font(.footnote.weight(.semibold)).monospacedDigit()
            Text([topic, time].compactMap { $0 }.joined(separator: " · ")).font(.caption)
        }
        .foregroundStyle(Color.mutedInk)
        .padding(.horizontal, 16).padding(.vertical, 9)
        .background(Color.wash, in: RoundedRectangle(cornerRadius: 16))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var bubble: some View {
        let mine = message.role == .user
        return VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
            if message.source == .checkIn {
                Label("Check-in", systemImage: "bell.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(Color.rust)
            }
            Text(message.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.horizontal, 15).padding(.vertical, 10)
                .foregroundStyle(mine ? Color.paper : Color.ink)
                .background(mine ? Color.ink : Color.wash, in: bubbleShape)
                .overlay(bubbleShape.stroke(Color.vermilion, lineWidth: highlighted ? 2 : 0))
                .opacity(entry.state == .sent ? 1 : 0.72)
            switch entry.state {
            case .sent: Text(time).font(.caption2).foregroundStyle(Color.mutedInk)
            case .sending: EmptyView() // The typing bubble follows the last message.
            case .failed:
                Button(action: retry) {
                    Label("No reply. Tap to try again", systemImage: "arrow.clockwise").font(.caption.weight(.semibold))
                        .foregroundStyle(Color.rust).frame(minHeight: 44)
                }.accessibilityIdentifier("retry")
            case .refused: Text("The AI provider can’t answer this message.").font(.caption).foregroundStyle(Color.rust)
            }
        }
        .frame(maxWidth: 480, alignment: mine ? .trailing : .leading)
        .padding(mine ? .leading : .trailing, 34)
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }

    private var bubbleShape: UnevenRoundedRectangle {
        let mine = message.role == .user
        return UnevenRoundedRectangle(topLeadingRadius: 19, bottomLeadingRadius: mine ? 19 : 6,
                                      bottomTrailingRadius: mine ? 6 : 19, topTrailingRadius: 19)
    }

    private var time: String {
        let date = Date(timeIntervalSince1970: Double(message.createdAt))
        return Calendar.current.isDateInToday(date) ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(.dateTime.day().month(.abbreviated).hour().minute())
    }
}

/// LazyVStack also prepares rows outside the visible area. Only count an assistant reply once it
/// stays in the viewport, including after a sheet closes or a notification scrolls to its target.
private struct ReadWhenVisible: ViewModifier {
    let enabled: Bool
    let read: () -> Void
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Bool.self) { proxy in
                guard let viewport = proxy.bounds(of: .scrollView(axis: .vertical)) else { return false }
                let area = CGRect(origin: .zero, size: proxy.size).intersection(viewport)
                return area.height > min(proxy.size.height * 0.5, 32)
            } action: { visible = $0 }
            .task(id: enabled && visible) {
                guard enabled, visible else { return }
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                if !Task.isCancelled { read() }
            }
    }
}

struct ChatComposer: View {
    @Bindable var personal: Personal
    var focus: FocusState<Bool>.Binding
    let unlimited: Bool
    let send: () -> Void
    @State private var now = Date()

    private var blockedUntil: Date? {
        guard let until = personal.quotaUntil, until > now else { return nil }
        return until
    }

    private var canSend: Bool {
        !personal.sending && blockedUntil == nil && !personal.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 8) {
            Divider()
            if let until = blockedUntil {
                let date = Calendar.current.isDateInToday(until) ? Date.FormatStyle.DateStyle.omitted : .abbreviated
                Text("Message limit reached. Try again at \(until.formatted(date: date, time: .shortened)).")
                    .font(.footnote.weight(.medium)).foregroundStyle(Color.rust).multilineTextAlignment(.center)
                    .padding(.horizontal, 20).accessibilityIdentifier("quota")
            } else if !unlimited, personal.quotaUntil == nil, let left = personal.remaining, (0...5).contains(left) {
                Text(left == 1 ? "1 message left today" : "\(left) messages left today")
                    .font(.footnote).foregroundStyle(Color.mutedInk)
            }
            HStack(alignment: .bottom, spacing: 9) {
                TextField("Message", text: $personal.draft, axis: .vertical)
                    .lineLimit(1...5).focused(focus)
                    .padding(.horizontal, 15).padding(.vertical, 11)
                    .background(Color.wash, in: RoundedRectangle(cornerRadius: 21))
                    .onChange(of: personal.draft) { _, text in
                        if text.count > 2000 { personal.draft = String(text.prefix(2000)) }
                    }
                    .accessibilityIdentifier("message")
                Button(action: send) {
                    Image(systemName: "arrow.up").font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.paper).frame(width: 44, height: 44)
                        .background(canSend ? Color.rust : Color.ink.opacity(0.3), in: Circle())
                }
                .disabled(!canSend)
                .accessibilityLabel("Send").accessibilityIdentifier("send")
            }
            .padding(.horizontal, 14).padding(.bottom, 10)
        }
        .background(Color.paper)
        // A server limit may expire while the draft is still open, without another server update.
        .task(id: personal.quotaUntil) {
            now = Date()
            guard let until = blockedUntil else { return }
            do { try await Task.sleep(for: .seconds(until.timeIntervalSince(now))) } catch { return }
            now = Date()
        }
    }
}
