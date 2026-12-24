import SwiftUI

struct AssistantExchange: View {
    let item: ImmigrationCase?
    let turn: AssistantTurn
    let assistant: CaseAssistantService
    let retry: () -> Void

    private var stale: Bool { turn.eventID != nil && turn.eventID != item?.current.id }

    private var savedChange: String? {
        if let change = turn.localChange { return change }
        guard let item, !stale, let failure = turn.failure, !turn.usedDocument,
            let topic = AssistantTopic.matching(turn.question), failure == .unverified || topic == .change
        else {
            return nil
        }
        return topic.details(for: item)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .trailing, spacing: 5) {
                if turn.usedDocument { Label("Document included", systemImage: "doc.text").font(.caption) }
                Text(verbatim: turn.question).textSelection(.enabled)
            }
            .padding(14).foregroundStyle(.white)
            .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 17))
            .padding(.leading, 24).frame(maxWidth: .infinity, alignment: .trailing)

            Text(turn.sentAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption).foregroundStyle(.secondary)

            if stale {
                Label(
                    "Earlier status. Check the latest update before you act.",
                    systemImage: "clock.arrow.circlepath"
                )
                .font(.subheadline.bold()).foregroundStyle(Beacon.navy)
                .padding(12).background(Beacon.gold.opacity(0.22), in: RoundedRectangle(cornerRadius: 12))
            }
            if assistant.activeID == turn.id {
                ProgressView("Waiting for a reply…")
            } else if let savedChange {
                Label("Saved case details", systemImage: "clock.arrow.circlepath")
                    .font(.headline).foregroundStyle(Beacon.muted)
                if turn.failure != nil {
                    Text("No AI reply was saved. These details come from your case on this device.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: savedChange).textSelection(.enabled)
            } else if let answer = turn.answer {
                reply(answer)
            } else {
                Text((turn.failure ?? .interrupted).message)
                if !stale, turn.pendingRequest != nil {
                    Button("Try again", systemImage: "arrow.clockwise", action: retry)
                        .disabled(assistant.activeID != nil)
                }
            }
            Divider()
        }
    }

    @ViewBuilder
    private func reply(_ answer: AssistantAnswer) -> some View {
        Text(stale ? "Earlier AI reply" : "AI reply").font(.headline).foregroundStyle(Beacon.muted)
        Text(verbatim: answer.summary).textSelection(.enabled)
        ForEach(answer.findings.indices, id: \.self) { index in
            finding(answer.findings[index])
        }
        if turn.eventID != nil || turn.usedDocument {
            Text("This is not legal advice or an official instruction. Follow your agency notice.")
                .font(.footnote).foregroundStyle(.secondary)
        }
        if !stale, turn.eventID != nil || turn.usedDocument, !answer.tasks.isEmpty {
            Text("Suggested tasks").font(.headline)
            ForEach(answer.tasks, id: \.self) { title in
                AssistantSuggestion(item: item, turn: turn, title: title)
            }
        }
    }

    private func finding(_ finding: AssistantAnswer.Finding) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: finding.requirement).font(.headline)
            if let deadline = finding.deadline {
                Label("Deadline in the text: \(deadline)", systemImage: "calendar")
            }
            Text("From your document").font(.caption.bold()).foregroundStyle(Beacon.muted)
            Text(verbatim: finding.quote).textSelection(.enabled)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct AssistantSuggestion: View {
    let item: ImmigrationCase?
    let turn: AssistantTurn
    let title: String
    @Environment(CaseBoard.self) private var board
    @State private var reviewing: ImmigrationCase?
    @State private var choosingCase = false

    private var savedTask: (owner: ImmigrationCase, task: CaseTask)? {
        if let savedID = turn.savedTasks[title] {
            for owner in board.items {
                if let task = owner.tasks.first(where: { $0.id == savedID }) { return (owner, task) }
            }
        } else if let item,
            let task = item.tasks.first(where: {
                $0.title.localizedCaseInsensitiveCompare(title) == .orderedSame
            })
        {
            return (item, task)
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let (owner, task) = savedTask {
                Label(task.title, systemImage: task.completed ? "checkmark.circle.fill" : "checklist")
                    .font(.headline)
                if item == nil { Text(owner.displayName).font(.subheadline) }
                Text(task.completed ? "Completed" : "In your task list").font(.footnote)
                if !task.completed { TaskReminder(caseID: owner.id, task: task) }
            } else {
                Text(verbatim: title).font(.headline)
                if let item {
                    Button("Review task", systemImage: "plus.circle") { reviewing = item }
                } else if board.items.isEmpty {
                    Text("Add a case to save this task.").font(.footnote)
                } else {
                    Button("Choose a case", systemImage: "plus.circle") { choosingCase = true }
                }
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 14))
        .confirmationDialog("Save task to", isPresented: $choosingCase, titleVisibility: .visible) {
            ForEach(board.items) { option in
                Button("\(option.displayName) · \(option.receipt.value.suffix(4))") { reviewing = option }
            }
        }
        .sheet(item: $reviewing) { selected in
            AssistantTaskReview(item: selected, turn: turn, proposal: title)
        }
    }
}
