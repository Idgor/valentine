import SwiftUI

struct AssistantTaskReview: View {
    let item: ImmigrationCase
    let turn: AssistantTurn
    let proposal: String
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var services: ServiceContainer
    @Environment(CaseBoard.self) private var board
    @State private var title: String
    @State private var deadline = Date.now
    @State private var includeDeadline = false
    @State private var confirmedDeadline = false
    @State private var wantsReminder = false
    @State private var reminder = Date.now.addingTimeInterval(3600)
    @State private var saving = false
    @State private var failure: String?
    @State private var saved = false

    init(item: ImmigrationCase, turn: AssistantTurn, proposal: String) {
        self.item = item
        self.turn = turn
        self.proposal = proposal
        _title = State(initialValue: proposal)
    }

    private var name: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var deadlineSources: [AssistantAnswer.Finding] {
        turn.answer?.findings.filter { $0.deadline != nil } ?? []
    }

    var body: some View {
        NavigationStack {
            BeaconPage {
                Text(item.displayName).font(.title3.bold())
                Text(item.reference).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                BeaconField(title: "Task", text: $title)
                if !deadlineSources.isEmpty {
                    Toggle("Save a deadline from the notice", isOn: $includeDeadline)
                    if includeDeadline {
                        ForEach(deadlineSources.indices, id: \.self) { index in
                            let source = deadlineSources[index]
                            if let date = source.deadline {
                                Text(verbatim: date).font(.headline)
                                Text(verbatim: source.quote).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        DatePicker("USCIS deadline", selection: $deadline, displayedComponents: .date)
                            .onChange(of: deadline) { confirmedDeadline = false }
                        Toggle("I checked this date against my notice", isOn: $confirmedDeadline)
                    }
                }
                Toggle("Set a reminder", isOn: $wantsReminder)
                if wantsReminder {
                    DatePicker("Remind me", selection: $reminder, in: Date.now...)
                    Text("Choose a time for yourself. This doesn’t set or change a USCIS deadline.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let failure { Label(failure, systemImage: "exclamationmark.triangle") }
                if !saved {
                    Button(wantsReminder ? "Add task and reminder" : "Add task") { save() }
                        .buttonStyle(PrimaryAction())
                        .disabled(
                            name.isEmpty || (wantsReminder && reminder <= Date())
                                || (includeDeadline && !confirmedDeadline))
                }
            }
            .disabled(saving || saved)
            .interactiveDismissDisabled(saving)
            .navigationTitle("Review task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(saved ? "Done" : "Cancel") { dismiss() }.disabled(saving)
                }
            }
        }
    }

    private func save() {
        guard !saving, !saved, !includeDeadline || confirmedDeadline else { return }
        saving = true
        failure = nil
        Task {
            defer { saving = false }
            do {
                let items = try await services.cases.all()
                guard let current = items.first(where: { $0.id == item.id }),
                    current.current.id == (turn.eventID ?? item.current.id)
                else {
                    failure = "The case changed. Check the latest status before you add a task."
                    return
                }
                guard
                    !current.tasks.contains(where: {
                        $0.title.localizedCaseInsensitiveCompare(name) == .orderedSame
                    })
                else {
                    failure = "This task is already in your list."
                    return
                }
                let due =
                    includeDeadline
                    ? Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: deadline)
                    : nil
                let id = try await services.cases.addTask(to: item.id, title: name, officialDeadline: due)
                saved = true
                services.assistant.markSaved(taskID: id, proposedTitle: proposal, turnID: turn.id)
                if wantsReminder {
                    do {
                        try await services.cases.setReminder(reminder, caseID: item.id, taskID: id)
                    } catch ReminderService.Failure.denied {
                        failure =
                            "Task added without a reminder. Allow notifications in iOS Settings to set one."
                    } catch {
                        failure = "Task added without a reminder. Open the task to try again."
                    }
                }
                await board.reload(services.cases)
                if failure == nil { dismiss() }
            } catch {
                failure = "Couldn’t add this task. Try again."
            }
        }
    }
}
