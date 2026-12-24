import Combine
import Foundation

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var draft = "" {
        didSet {
            if errorMessage != nil { errorMessage = nil }
        }
    }
    @Published var needsConsent = false
    @Published private(set) var exchanges: [ChatExchange] = []
    @Published private(set) var pendingQuestion: String?
    @Published private(set) var errorMessage: String?

    private var approvedHost: String?
    private var request: Task<Void, Never>?

    var isSending: Bool { pendingQuestion != nil }
    var canClear: Bool { approvedHost != nil || !draft.isEmpty }
    var canSend: Bool {
        !isSending && lengthWarning == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var lengthWarning: String? {
        guard draft.utf8.count <= 8000, draft.count <= 2000 else {
            return "Please shorten your question to 2,000 characters or fewer."
        }
        return nil
    }

    var consentMessage: String {
        "For this chat, your question and up to \(ChatClient.historyLimit) recent exchanges will be sent through "
            + "\(ChatClient.host) to an external AI service. Don’t include passwords or personal information."
    }

    deinit {
        request?.cancel()
    }

    func allowAndSend() {
        needsConsent = false
        approvedHost = ChatClient.host
        send()
    }

    func send() {
        guard canSend else { return }
        guard ChatClient.isConfigured else {
            errorMessage = ChatClient.Failure.unavailable.errorDescription
            return
        }
        guard let approvedHost, approvedHost == ChatClient.host else {
            needsConsent = true
            return
        }

        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let history = Array(exchanges.suffix(ChatClient.historyLimit))
        pendingQuestion = question
        draft = ""
        request = Task { [weak self] in
            do {
                let answer = try await ChatClient.reply(to: question, history: history, approvedHost: approvedHost)
                guard !Task.isCancelled, let self else { return }
                self.exchanges.append(ChatExchange(question: question, answer: answer))
                self.pendingQuestion = nil
                self.request = nil
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.restoreDraft()
                if let failure = error as? ChatClient.Failure {
                    self.errorMessage = failure.errorDescription
                } else if (error as? URLError)?.code == .timedOut {
                    self.errorMessage = ChatClient.Failure.timeout.errorDescription
                } else {
                    self.errorMessage = "Couldn’t reach the assistant. Check your connection and try again."
                }
            }
        }
    }

    func cancel() {
        request?.cancel()
        restoreDraft()
    }

    func clear() {
        cancel()
        exchanges.removeAll()
        draft = ""
        approvedHost = nil
        needsConsent = false
    }

    private func restoreDraft() {
        if let pendingQuestion { draft = pendingQuestion }
        pendingQuestion = nil
        request = nil
    }
}
