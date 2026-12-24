import SwiftUI
import UniformTypeIdentifiers

struct AssistantChat: View {
    let item: ImmigrationCase?
    let assistant: CaseAssistantService
    @Binding var selection: UUID?
    @EnvironmentObject private var services: ServiceContainer
    @Environment(CaseBoard.self) private var board
    @AppStorage("assistantConsent") private var consent = false
    @State private var draft = ""
    @State private var importing = false
    @State private var selectedFile: URL?
    @State private var attachment: String?
    @State private var fileError: String?
    @State private var history = false
    @State private var tasks = false
    @State private var comparison: String?
    @State private var followUp = false
    @State private var includeCase = false
    @State private var choosingCase = false
    @State private var pendingTopic: AssistantTopic?
    @State private var review: AssistantSubmission?
    @FocusState.Binding var typing: Bool
    @Binding var inputFrame: CGRect

    private var turns: [AssistantTurn] { assistant.turns(for: item?.id) }
    private var previous: AssistantTurn? {
        turns.last(where: { $0.eventID == item?.current.id && $0.answer != nil })
    }
    private var question: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var localTopic: AssistantTopic? {
        guard attachment == nil, let topic = AssistantTopic.matching(question) else { return nil }
        return !hasExtras || topic == .change ? topic : nil
    }
    private var hasExtras: Bool {
        includeCase || history || tasks || comparison != nil || followUp || attachment != nil
    }
    private var canSend: Bool {
        !question.isEmpty && selectedFile == nil && fileError == nil && assistant.activeID == nil
    }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if turns.isEmpty {
                        BeaconEmpty(
                            title: "How can I help?", symbol: "bubble.left",
                            message: "Ask a question or attach a notice."
                        )
                    }
                    ForEach(turns) { turn in
                        AssistantExchange(item: item, turn: turn, assistant: assistant) {
                            guard let request = turn.pendingRequest else { return }
                            let retry = AssistantSubmission(
                                caseID: turn.caseID, eventID: turn.eventID, request: request, retryID: turn.id)
                            dispatch(retry)
                        }
                        .id(turn.id)
                    }
                    Color.clear.frame(height: 1).id("end")
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 20).padding(.vertical, 14)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onAppear {
                if !turns.isEmpty { reader.scrollTo("end", anchor: .bottom) }
            }
            .onChange(of: assistant.activeID) { previousID, activeID in
                if let id = activeID ?? previousID {
                    withAnimation { reader.scrollTo(id, anchor: .top) }
                }
            }
            .onChange(of: turns.last?.id) {
                if let last = turns.last, last.localChange != nil {
                    withAnimation { reader.scrollTo(last.id, anchor: .top) }
                }
            }
            .onChange(of: typing) {
                if typing && !turns.isEmpty { withAnimation { reader.scrollTo("end", anchor: .bottom) } }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { composer }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .plainText]) { result in
            do {
                selectedFile = try result.get()
                fileError = nil
                attachment = nil
            } catch {
                fileError = "Can’t open this file. Choose a PDF or TXT file."
            }
        }
        .task(id: selectedFile) {
            guard let selectedFile else { return }
            await load(selectedFile)
        }
        .sheet(item: $review) { submission in
            AssistantReview(submission: submission) { submit(submission) }
        }
        .confirmationDialog("Which case?", isPresented: $choosingCase, titleVisibility: .visible) {
            ForEach(board.items) { option in
                Button("\(option.displayName) · \(option.receipt.value.suffix(4))") {
                    if let pendingTopic { show(pendingTopic, for: option) } else { prepare(using: option) }
                }
            }
        }
        .onChange(of: item?.current.id) {
            if let review, !review.isCurrent(on: board) { self.review = nil }
            includeCase = false
            followUp = false
            history = false
            tasks = false
            comparison = nil
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !board.items.isEmpty && (!typing || turns.isEmpty) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(AssistantTopic.allCases, id: \.self) { topic in
                            Button(topic.rawValue) {
                                typing = false
                                if attachment != nil || selectedFile != nil || (hasExtras && topic != .change) {
                                    draft = topic.prompt
                                } else {
                                    show(topic, for: currentCase)
                                }
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14).frame(minHeight: 44)
                            .background(Beacon.paper, in: Capsule())
                            .disabled(assistant.activeID != nil)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            if selectedFile != nil {
                ProgressView("Reading document…")
            } else if let fileError {
                HStack {
                    Label(fileError, systemImage: "exclamationmark.triangle").font(.footnote)
                    Spacer()
                    Button("Dismiss") { self.fileError = nil }
                }
            } else if let attachment {
                HStack {
                    let unit = attachment.count == 1 ? "character" : "characters"
                    Label("Document · \(attachment.count) \(unit)", systemImage: "doc.text").font(.footnote)
                    Spacer()
                    Button("Remove") { self.attachment = nil }
                }
            }
            HStack(alignment: .bottom, spacing: 6) {
                contextMenu
                TextField("Message", text: $draft, axis: .vertical)
                    .lineLimit(1...5).focused($typing)
                    .padding(.horizontal, 14).padding(.vertical, 11)
                    .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 19))
                    .onGeometryChange(for: CGRect.self) {
                        $0.frame(in: .global)
                    } action: { frame in
                        inputFrame = frame
                    }
                if assistant.activeID != nil {
                    Button {
                        assistant.stop()
                    } label: {
                        Image(systemName: "stop.circle.fill").font(.title).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Stop waiting")
                } else {
                    Button {
                        prepare()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.largeTitle).frame(width: 44, height: 44)
                    }
                    .disabled(!canSend)
                    .accessibilityLabel(sendLabel)
                }
            }
        }
        .frame(maxWidth: 680)
        .padding(.horizontal, 16).padding(.vertical, 10)
        .frame(maxWidth: .infinity).background(.bar)
    }

    private var sendLabel: String {
        if localTopic != nil && !board.items.isEmpty { return "Show saved case details" }
        return consent && !hasExtras ? "Send" : "Review request"
    }

    private var contextMenu: some View {
        Menu {
            Button("Attach PDF or TXT", systemImage: "paperclip") { importing = true }
                .disabled(selectedFile != nil)
            Section("Include with this question") {
                if previous != nil { Toggle("Last exchange", isOn: $followUp) }
                if !board.items.isEmpty {
                    Toggle("Current status", isOn: $includeCase)
                    if currentCase?.previous.isEmpty != true { Toggle("Status history", isOn: $history) }
                    if currentCase?.tasks.isEmpty != true { Toggle("Tasks and reminders", isOn: $tasks) }
                }
                if let result = services.publications.latestComparison, !result.isEmpty {
                    Toggle(
                        "Last visa comparison",
                        isOn: Binding(
                            get: { comparison != nil }, set: { comparison = $0 ? result : nil }
                        ))
                }
            }
        } label: {
            Image(systemName: hasExtras ? "checkmark.circle.fill" : "plus.circle")
                .font(.title2).frame(width: 44, height: 44)
        }
        .accessibilityLabel("Attach a document or include case details")
    }

    private var currentCase: ImmigrationCase? {
        item ?? (board.items.count == 1 ? board.items.first : nil)
    }

    private func show(_ topic: AssistantTopic, for record: ImmigrationCase?) {
        guard let record else {
            pendingTopic = topic
            choosingCase = true
            return
        }
        selection = record.id
        assistant.show(topic, for: record)
    }

    private func prepare(using choice: ImmigrationCase? = nil) {
        guard canSend else { return }
        typing = false
        if let localTopic, !board.items.isEmpty {
            let record = choice ?? currentCase
            show(localTopic, for: record)
            if record != nil { draft = "" }
            return
        }
        let needsCase =
            includeCase || history || tasks || (followUp && previous?.eventID != nil)
            || AssistantTopic.asksAboutCase(question)
        let context = needsCase ? (choice ?? currentCase) : nil
        if needsCase, context == nil, !board.items.isEmpty {
            pendingTopic = nil
            choosingCase = true
            return
        }
        let request = AssistantQuestion(
            question: question, item: context, includeHistory: history, includeTasks: tasks,
            comparison: comparison, previous: followUp ? previous : nil, document: attachment)
        dispatch(
            AssistantSubmission(
                caseID: context?.id ?? item?.id, eventID: context?.current.id, request: request))
    }

    private func dispatch(_ submission: AssistantSubmission) {
        let request = submission.request
        let retryWithStatus = submission.retryID != nil && request.currentStatus != nil
        if !consent || retryWithStatus || (submission.retryID == nil && hasExtras)
            || request.document != nil || request.history != nil
            || request.tasks != nil
            || request.comparison != nil || request.previousExchange != nil
        {
            review = submission
        } else {
            submit(submission)
        }
    }

    private func submit(_ submission: AssistantSubmission) {
        assistant.send(submission, board: board)
        guard submission.retryID == nil, assistant.activeID == submission.id else { return }
        selection = submission.caseID
        draft = ""
        attachment = nil
        includeCase = false
        history = false
        tasks = false
        comparison = nil
        followUp = false
    }

    private func load(_ file: URL) async {
        defer { selectedFile = nil }
        do {
            let text = try await services.documents.extract(from: file)
            guard !Task.isCancelled else { return }
            attachment = text
            if question.isEmpty {
                draft = "What does this notice require? Quote each requirement and deadline."
            }
        } catch DocumentService.Failure.tooLong {
            fileError = "This file exceeds 20,000 characters. Choose a shorter excerpt."
        } catch DocumentService.Failure.unsupported {
            fileError = "Choose a PDF or TXT file."
        } catch {
            fileError = "Can’t read this document. Choose a PDF with selectable text or a UTF-8 TXT file."
        }
    }
}
