import SwiftData
import SwiftUI

struct AssistantView: View {
    private struct Submission {
        let question: String
        let fromDraft: Bool
    }

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \ChatTurn.position) private var turns: [ChatTurn]
    @AppStorage("assistantProcessing") private var processing = ""
    @State private var showConsent = false
    @State private var awaitingConsent: Submission?
    @State private var pendingOnline = false
    @State private var assistant = SecurityAssistant()
    @State private var draft = ""
    @State private var pending: ChatTurn?
    @State private var confirmClear = false
    @State private var storageError: String?
    @State private var warning: String?
    @FocusState private var editing: Bool

    private let suggestions = [
        "How do I add an account?",
        "Why was my code rejected?",
        "How do I move to a new phone?",
    ]

    private var online: Bool {
        guard let gateway = AssistantGateway.shared else { return false }
        return processing == gateway.host
    }

    var body: some View {
        VStack(spacing: 0) {
            chat
            composer
        }
        .detailPage("AI assistant")
        .toolbar {
            if AssistantGateway.shared != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Online AI", systemImage: online ? "checkmark" : "cloud") {
                            if !online { showConsent = true }
                        }
                        Button("On device only", systemImage: processing == "local" ? "checkmark" : "lock") {
                            chooseProcessing(online: false)
                        }
                    } label: {
                        Image(systemName: online ? "cloud.fill" : "cloud.slash")
                    }
                    .accessibilityLabel("AI processing")
                    .disabled(pending != nil)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Clear chat", systemImage: "trash") {
                    editing = false
                    confirmClear = true
                }
                .disabled(turns.isEmpty)
            }
        }
        .alert("Allow online AI?", isPresented: $showConsent) {
            Button("Allow") { chooseProcessing(online: true) }
            Button("On device only") { chooseProcessing(online: false) }
            Button("Cancel", role: .cancel) { awaitingConsent = nil }
        } message: {
            Text(
                "CodeLatch sends each question and up to one previous online exchange in this session to our AI provider via \(AssistantGateway.shared?.host ?? ""). Saved accounts and keys aren’t attached. Change this anytime using the cloud menu."
            )
        }
        .alert("Clear chat?", isPresented: $confirmClear) {
            Button("Clear chat", role: .destructive, action: clearChat)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This deletes all messages and your draft from this device. Your accounts won’t change.")
        }
        .onAppear {
            if pending == nil, let last = turns.last, last.answer == nil {
                pendingOnline = false
                pending = last
            }
        }
        .task(id: pending?.persistentModelID) {
            guard let turn = pending else { return }
            let previous = turns.last { $0.position < turn.position }?.question
            let answer = await assistant.reply(to: turn.question, previous: previous, online: pendingOnline && online)
            guard !Task.isCancelled, pending === turn else { return }
            turn.answer = answer
            _ = saveChanges()
            pending = nil
        }
        .sensoryFeedback(.warning, trigger: warning) { _, warning in warning != nil }
        .notice($warning, title: "Keep your credentials private")
        .notice($storageError, title: "Unable to save chat")
    }

    private var chat: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 16) {
                    if turns.isEmpty {
                        greeting
                    }
                    ForEach(turns) { turn in
                        bubble(turn.question, fromUser: true)
                        if let answer = turn.answer {
                            bubble(answer, fromUser: false)
                        }
                    }
                    if pending != nil {
                        ProgressView("Looking up guidance…")
                            .font(.footnote)
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(maxWidth: 590)
                .frame(maxWidth: .infinity)
                .padding(18)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: pending?.persistentModelID)
            }
            .defaultScrollAnchor(turns.isEmpty ? .top : .bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: pending?.persistentModelID) {
                guard !turns.isEmpty else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    proxy.scrollTo("end", anchor: .bottom)
                }
            }
        }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 13) {
                Image(systemName: "sparkles")
                    .font(.title2.weight(.medium))
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.17), in: .rect(cornerRadius: 14))
                Text("How can I help?").font(.title2.bold())
                Text(greetingText)
                    .font(.subheadline)
                    .lineSpacing(3)
                Label("Chat history is saved on this device.", systemImage: "lock")
                    .font(.caption)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background { Linework() }
            .clipShape(.rect(cornerRadius: 20))
            Overline("Suggested questions").padding(.top, 10)
            ForEach(suggestions, id: \.self) { suggestion in
                Button {
                    send(suggestion: suggestion)
                } label: {
                    HStack(spacing: 12) {
                        Text(suggestion)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(Palette.ink)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(Palette.accent)
                            .frame(width: 30, height: 30)
                            .background(Palette.tint, in: .rect(cornerRadius: 9))
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .panel(radius: 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var greetingText: String {
        if AssistantGateway.shared != nil && processing != "local" {
            return "Ask about account security and two-step verification. Online AI is optional and can make mistakes."
        }
        return SecurityAssistant.canGenerate
            ? "Ask about account security. On-device AI can make mistakes."
            : "Ask in English to search the on-device security guide."
    }

    private func bubble(_ text: String, fromUser: Bool) -> some View {
        let corners = UnevenRoundedRectangle(
            cornerRadii: .init(
                topLeading: 18, bottomLeading: fromUser ? 18 : 4,
                bottomTrailing: fromUser ? 4 : 18, topTrailing: 18))
        return Text(verbatim: text)
            .lineSpacing(3)
            .foregroundStyle(fromUser ? .white : Palette.ink)
            .padding(14)
            .background(fromUser ? Palette.blue : Palette.card, in: corners)
            .padding(fromUser ? .leading : .trailing, 30)
            .frame(maxWidth: .infinity, alignment: fromUser ? .trailing : .leading)
            .privacySensitive()
            .transition(.opacity.combined(with: .offset(y: 6)))
    }

    private var composer: some View {
        VStack(spacing: 10) {
            Text("Never enter passwords, keys or sign-in codes here.")
                .font(.caption)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
            HStack(alignment: .bottom) {
                TextField("Ask about security", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .focused($editing)
                    .frame(minHeight: 44)
                    .padding(.leading, 12)
                    .onChange(of: draft) {
                        if draft.count > 800 { draft = String(draft.prefix(800)) }
                    }
                IconAction(symbol: "arrow.up", label: "Send", filled: true) { send() }
                    .disabled(draft.trimmed.isEmpty || pending != nil)
                    .opacity(draft.trimmed.isEmpty || pending != nil ? 0.45 : 1)
            }
            .padding(6)
            .panel(radius: 18)
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(editing ? Palette.accent : .clear) }
        }
        .frame(maxWidth: 590)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func send(suggestion: String? = nil) {
        let question = suggestion ?? draft.trimmed
        guard !question.isEmpty, pending == nil else { return }
        if SecurityAssistant.containsCredentials(question) {
            warning = "This looks like a code or setup key. Ask your question without including any secrets."
            return
        }
        let submission = Submission(question: question, fromDraft: suggestion == nil)
        if AssistantGateway.shared != nil && !online && processing != "local" {
            editing = false
            awaitingConsent = submission
            showConsent = true
        } else {
            submit(submission, online: online)
        }
    }

    private func chooseProcessing(online: Bool) {
        guard let gateway = AssistantGateway.shared else { return }
        processing = online ? gateway.host : "local"
        if !online { assistant = SecurityAssistant() }
        if let submission = awaitingConsent {
            awaitingConsent = nil
            submit(submission, online: online)
        }
    }

    private func submit(_ submission: Submission, online: Bool) {
        let turn = ChatTurn(position: (turns.last?.position ?? 0) + 1, question: submission.question)
        context.insert(turn)
        guard saveChanges() else { return }
        Haptics.tap()
        if submission.fromDraft { draft = "" }
        editing = false
        pendingOnline = online
        pending = turn
    }

    private func clearChat() {
        for turn in turns { context.delete(turn) }
        guard saveChanges() else { return }
        pending = nil
        awaitingConsent = nil
        assistant = SecurityAssistant()
        draft = ""
        Haptics.success()
    }

    private func saveChanges() -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            storageError = "Your changes couldn’t be saved. Please try again."
            return false
        }
    }
}
