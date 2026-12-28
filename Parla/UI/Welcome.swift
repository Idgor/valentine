import SwiftUI

struct Press: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.84 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

func clockString(_ seconds: Int) -> String {
    String(format: "%02lld:%02lld", Int64(seconds / 60), Int64(seconds % 60))
}

struct AboutCall: View {
    let policy: AppPolicy
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Talk to Mira").font(.largeTitle.bold())
                    Text("Mira is an AI from Nuance Labs. Say hello in English. You can interrupt her at any time.")
                    Group {
                        Text("Your call").font(.headline)
                        Text(policy.timeDescription)
                        Text("Nuance receives your voice and any video you share. Calls may be recorded and transcribed by Nuance. Nuance doesn’t save the conversation on your phone.")
                        if policy.voice {
                            Text(VoiceDisclosure.line + " A voice call never uses your camera. ElevenLabs processes your voice and keeps a transcript.")
                        }
                        if policy.chat { Text("Chat: " + PersonalDisclosure.chat) }
                        if policy.memory { Text("Memory, only if you turn it on: " + PersonalDisclosure.memory) }
                        HStack(spacing: 12) {
                            Link("Privacy", destination: policy.privacyURL ?? AppConfig.privacyURL)
                            Link("Terms of Use", destination: policy.termsURL ?? AppConfig.termsURL)
                        }
                    }
                    Group {
                        Text("Need help?").font(.headline)
                        Text("Mira can’t provide crisis support. For immediate danger, contact local emergency services.")
                        Text("Crisis support in Poland (24/7)\n[+48 89 527 00 00](tel:+48895270000?oai_link_source=model_response_hotline)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 26).padding(.bottom, 30)
            }
            .background(Color.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(Color(red: 0.67, green: 0.19, blue: 0.06))
        .preferredColorScheme(.light)
    }
}

extension Color {
    static let rust = Color(red: 0.72, green: 0.21, blue: 0.065)
    static let mutedInk = Color.ink.opacity(0.69)
    static let wash = Color.ink.opacity(0.055)
}

struct Wordmark: View {
    var body: some View {
        HStack(spacing: 6) {
            ParlaMark()
            Text("Nuance AI")
                .font(.system(size: 26, weight: .semibold)).tracking(-1.3)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

struct ActionButton: View {
    let title: String
    var symbol: String? = nil
    var prominent = true
    var detail: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                if let symbol { Image(systemName: symbol).font(.system(size: 18, weight: .semibold)) }
                VStack(spacing: 1) {
                    Text(title).font(.headline)
                    if let detail { Text(detail).font(.caption.weight(.medium)).opacity(0.75) }
                }
                .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(prominent ? Color.paper : Color.ink)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(prominent ? Color.ink : Color.clear, in: Capsule())
            .overlay(Capsule().stroke(Color.ink.opacity(prominent ? 0 : 0.25)))
            .contentShape(Capsule())
        }
        .buttonStyle(Press())
    }
}

struct RoundButton: View {
    let icon: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 40, height: 40).background(Color.wash, in: Circle())
                .frame(width: 44, height: 44)
        }
        .buttonStyle(Press())
        .accessibilityLabel(label)
    }
}

struct Welcome: View {
    let minutes: Minutes
    let mira: Namespace.ID
    let personal: Personal?
    let uncovered: Bool
    let camera: Bool
    let start: () -> Void
    let voice: () -> Void
    let topics: () -> Void
    let options: () -> Void
    let plus: () -> Void
    var chat: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("parla.homePreview") private var homePreview = false
    @State private var inboxReady = false

    private var unread: ChatMessage? {
        guard minutes.policy.chat, scenePhase == .active, uncovered, inboxReady else { return nil }
        return personal?.unread
    }

    // Both the opt-in and read position use the current account's defaults suite.
    private var inboxTrigger: Int? {
        guard uncovered, scenePhase == .active, minutes.policy.chat else { return nil }
        return Push.shared.arrived
    }

    private var offersVoice: Bool { minutes.policy.voice && minutes.remaining > 0 }
    private var canStartCall: Bool { minutes.policy.callsEnabled && minutes.remaining > 0 }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 670 || typeSize >= .xxLarge
            let diameter = min(geo.size.width, geo.size.height * (compact ? 0.41 : 0.47), 430)
            ScrollView {
                VStack(spacing: 0) {
                    header.padding(.top, compact ? 4 : 12)
                    Spacer(minLength: 4)
                    VoicePortrait(calling: false, mira: reduceMotion ? nil : mira).frame(width: diameter, height: diameter)
                    Text("Mira")
                        .font(.custom("Georgia-Italic", fixedSize: compact ? 54 : 72)).tracking(-3)
                        .accessibilityAddTraits(.isHeader)
                    if homePreview, let unread, !unread.text.isEmpty {
                        Button(action: openChat) {
                            HStack(spacing: 9) {
                                Image(systemName: "bubble.left.fill").foregroundStyle(Color.rust)
                                Text(unread.text).lineLimit(1).privacySensitive()
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.mutedInk)
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 15).frame(minHeight: 44)
                            .background(Color.vermilion.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(Press())
                        .padding(.horizontal, 26).frame(maxWidth: 380)
                        .accessibilityIdentifier("unreadPreview")
                    } else {
                        Text("AI companion  ·  English")
                            .font(.callout).foregroundStyle(Color.mutedInk)
                            .padding(.top, 3)
                    }
                    Spacer(minLength: compact ? 16 : 27)
                    VStack(spacing: compact ? 20 : 29) {
                        actions(compact: compact)
                        if !minutes.policy.topics.isEmpty && (minutes.remaining > 0 || !minutes.policy.chat) {
                            topicButton
                        }
                    }
                    .frame(maxWidth: 450)
                    .padding(.horizontal, 22)
                    status
                        .font(.footnote.weight(.medium)).foregroundStyle(Color.mutedInk)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.top, compact ? 10 : 16)
                }
                .padding(.bottom, compact ? 16 : 28)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .task(id: inboxTrigger) {
            inboxReady = false
            guard inboxTrigger != nil, let personal else { return }
            guard await personal.loadPreferences(), !Task.isCancelled, personal.agreed(.chat) else { return }
            repeat {
                await personal.refreshInbox()
                guard !Task.isCancelled else { return }
                inboxReady = true
                // Refresh even with notifications disabled when follow-ups are enabled.
                guard personal.checkInsOn, minutes.policy.checkIns else { return }
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
            } while !Task.isCancelled
        }
    }

    private func openChat() { UISelectionFeedbackGenerator().selectionChanged(); chat() }
    private func openVoice() { UISelectionFeedbackGenerator().selectionChanged(); voice() }
    private func openVideo() {
        if canStartCall { UISelectionFeedbackGenerator().selectionChanged() }
        start()
    }

    @ViewBuilder private var badge: some View {
        if unread != nil {
            Circle().fill(Color.vermilion).frame(width: 11, height: 11)
                .overlay(Circle().stroke(Color.paper, lineWidth: 2))
                .accessibilityHidden(true)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Wordmark()
            Spacer(minLength: 0)
            Button(action: plus) {
                HStack(spacing: 7) {
                    Text(minutes.balanceLabel)
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.26), value: minutes.remaining)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Image(systemName: minutes.offersTime ? "plus.circle.fill" : "clock.fill")
                        .font(.system(size: 21)).foregroundStyle(Color.rust)
                }
                .padding(.leading, 14).padding(.trailing, 10).frame(minHeight: 40)
                .background(Color.vermilion.opacity(0.1), in: Capsule())
                .frame(minHeight: 44)
            }
            .buttonStyle(Press())
            .accessibilityLabel("Plans and minutes, \(minutes.available) left")
            .accessibilityIdentifier("balance")
            RoundButton(icon: "gearshape", label: "Settings", action: options)
                .accessibilityIdentifier("settings")
        }
        .padding(.leading, 22).padding(.trailing, 18)
    }

    @ViewBuilder private func actions(compact: Bool) -> some View {
        if canStartCall && (offersVoice || minutes.policy.chat) && typeSize < .xxLarge {
            HStack(alignment: .top, spacing: 4) {
                if offersVoice {
                    channel("Voice", symbol: "phone.fill", compact: compact, action: openVoice)
                        .accessibilityLabel("Voice Call")
                        .accessibilityIdentifier("voiceCall")
                }
                channel("Video", symbol: "video.fill", primary: true, compact: compact, action: openVideo)
                    .accessibilityLabel("Video Call")
                    .accessibilityIdentifier("call")
                if minutes.policy.chat {
                    channel("Chat", symbol: "bubble.left.fill", compact: compact, isChat: true, action: openChat)
                        .accessibilityValue(unread != nil ? "New message" : "")
                        .accessibilityIdentifier("chat")
                }
            }
        } else {
            VStack(spacing: 10) {
                if minutes.policy.chat && !canStartCall {
                    ActionButton(title: "Continue in Chat", symbol: "bubble.left.fill", action: openChat)
                        .overlay(alignment: .trailing) { badge.padding(.trailing, 22) }
                        .accessibilityValue(unread != nil ? "New message" : "")
                        .accessibilityIdentifier("chat")
                }
                ActionButton(title: !minutes.policy.callsEnabled ? "Calls paused" : canStartCall ? "Video Call" : minutes.emptyAction,
                             symbol: minutes.remaining > 0 ? "video.fill" : "plus",
                             prominent: canStartCall || !minutes.policy.chat, action: openVideo)
                    .accessibilityIdentifier("call")
                if offersVoice {
                    ActionButton(title: "Voice Call", symbol: "phone.fill", prominent: false, action: openVoice)
                        .accessibilityIdentifier("voiceCall")
                }
                if minutes.policy.chat && canStartCall {
                    ActionButton(title: "Chat", symbol: "bubble.left.fill", prominent: false, action: openChat)
                        .overlay(alignment: .trailing) { badge.padding(.trailing, 22) }
                        .accessibilityValue(unread != nil ? "New message" : "")
                        .accessibilityIdentifier("chat")
                }
            }
        }
    }

    private func channel(_ title: String, symbol: String, primary: Bool = false,
                         compact: Bool, isChat: Bool = false, action: @escaping () -> Void) -> some View {
        let size: CGFloat = compact ? 66 : 78
        let circle = primary ? size : size - 12
        return Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: primary ? 27 : 23, weight: .medium))
                    .foregroundStyle(primary ? Color.paper : Color.ink)
                    .frame(width: circle, height: circle)
                    .background(primary ? Color.ink : Color.wash, in: Circle())
                    .overlay(alignment: .topTrailing) { if isChat { badge.padding(4) } }
                    .frame(height: size)
                    .accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(Press())
    }

    private var topicButton: some View {
        Button(action: topics) {
            HStack(spacing: 9) {
                Image(systemName: "rectangle.stack").foregroundStyle(Color.rust)
                Text("Pick a topic").font(.subheadline.weight(.semibold))
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Color.mutedInk)
            }
            .padding(.horizontal, 20).padding(.vertical, 8).frame(minHeight: 46)
            .overlay(Capsule().stroke(Color.ink.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(Press()).accessibilityIdentifier("topics")
    }

    @ViewBuilder private var status: some View {
        if minutes.user?.settling != nil {
            Label("Finishing your last call…", systemImage: "clock")
        } else if let message = minutes.policy.message, !message.isEmpty {
            Text(message)
        } else if canStartCall && camera {
            Label("Camera on for video calls", systemImage: "video")
        }
    }
}

struct TopicList: View {
    let topics: [Topic]
    var voice = false
    let choose: (Topic) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var filter: Interest?
    @Namespace private var filters
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var interests: [Interest] {
        Interest.allCases.filter { interest in topics.contains { $0.interest == interest } }
    }

    private var visibleTopics: [Topic] {
        guard let filter, interests.contains(filter) else { return topics }
        return topics.filter { $0.interest == filter }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Pick a topic").font(.custom("Georgia-Italic", fixedSize: 41)).tracking(-1.6)
                    .lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
                Spacer()
                RoundButton(icon: "xmark", label: "Close") { dismiss() }
            }
            .padding(.top, 24)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(voice ? "Choose a topic, then call by voice or video." : "Tap to call. Mira will start the conversation.")
                        .font(.subheadline).foregroundStyle(Color.mutedInk)
                        .padding(.vertical, 12)
                    if interests.count > 1 {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                filterButton(nil, title: "All")
                                ForEach(interests) { interest in
                                    filterButton(interest, title: filterTitle(interest))
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                        .padding(.bottom, 8)
                    }
                    ForEach(visibleTopics) { topic in
                        topicRow(topic)
                        Divider().padding(.leading, 62)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 22)
        .foregroundStyle(Color.ink)
        .background(Color.paper.ignoresSafeArea())
        .presentationDragIndicator(.visible)
    }

    private func filterButton(_ interest: Interest?, title: String) -> some View {
        let selected = filter == interest
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { filter = interest }
        } label: {
            Text(title).font(.subheadline.weight(.medium))
                .foregroundStyle(selected ? Color.paper : Color.ink)
                .padding(.horizontal, 15).padding(.vertical, 9)
                .background {
                    if selected { Capsule().fill(Color.ink).matchedGeometryEffect(id: "selected", in: filters) }
                    else { Capsule().fill(Color.wash) }
                }
                .frame(minHeight: 44)
        }
        .buttonStyle(Press())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("filter." + (interest?.rawValue ?? "all"))
    }

    private func topicRow(_ topic: Topic) -> some View {
        Button { choose(topic) } label: {
            HStack(spacing: 14) {
                let color = tint(topic.interest)
                Image(systemName: topic.icon)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(color)
                    .frame(width: 48, height: 48)
                    .background(color.opacity(0.095), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(topic.title).font(.headline)
                    if !topic.detail.isEmpty {
                        Text(topic.detail).foregroundStyle(Color.mutedInk).font(.subheadline)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: voice ? "chevron.right" : "video.fill")
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(Color.mutedInk)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityIdentifier("topic." + topic.id)
        .accessibilityHint(voice ? "Choose a voice or video call" : "Start a video call with Mira")
    }

    private func filterTitle(_ interest: Interest) -> String {
        switch interest {
        case .chat: "Life"
        case .english: "English"
        case .imagination: "Ideas"
        }
    }

    private func tint(_ interest: Interest) -> Color {
        switch interest {
        case .chat: .rust
        case .english: Color(red: 0.13, green: 0.41, blue: 0.35)
        case .imagination: Color(red: 0.36, green: 0.29, blue: 0.67)
        }
    }
}
