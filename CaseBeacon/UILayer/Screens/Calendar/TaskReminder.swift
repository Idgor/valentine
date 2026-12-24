import SwiftUI

struct TaskReminder: View {
  let caseID: UUID
  let task: CaseTask
  @Environment(CaseBoard.self) private var board
  @EnvironmentObject private var services: ServiceContainer
  @State private var date = Date.now
  @State private var busy = false
  @State private var failure: String?
  @State private var expanded = false

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      LabeledContent("USCIS deadline", value: task.officialDeadline?.noticeDate ?? "Not listed")
        .frame(minHeight: 36)
      Divider()
      Button {
        if !expanded {
          date = max(
            task.reminder ?? Date.now.addingTimeInterval(3600), Date.now.addingTimeInterval(60))
          failure = nil
        }
        expanded.toggle()
      } label: {
        HStack {
          LabeledContent("My reminder") {
            Text(task.reminder?.formatted(date: .abbreviated, time: .shortened) ?? "Add")
              .fontWeight(.semibold).foregroundStyle(Beacon.blue)
          }
          Image(systemName: expanded ? "chevron.up" : "chevron.right").font(.footnote.bold())
        }.frame(minHeight: 44).contentShape(Rectangle())
      }
      if expanded {
        VStack(alignment: .leading, spacing: 10) {
          DatePicker("Reminder date", selection: $date, in: Date.now..., displayedComponents: .date)
            .labelsHidden()
          DatePicker("Reminder time", selection: $date, displayedComponents: .hourAndMinute)
            .labelsHidden()
          if let failure { Text(failure).font(.footnote) }
          Button("Save reminder") { save(date) }.buttonStyle(PrimaryAction())
          if task.reminder != nil {
            Button("Remove reminder", role: .destructive) { save(nil) }
              .frame(maxWidth: .infinity, minHeight: 44)
          }
          if busy { ProgressView() }
        }
      }
    }
    .font(.subheadline)
    .padding(12)
    .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 14))
    .disabled(busy)
  }

  private func save(_ target: Date?) {
    guard !busy else { return }
    busy = true
    Task {
      defer { busy = false }
      do {
        try await services.cases.setReminder(target, caseID: caseID, taskID: task.id)
        await board.reload(services.cases)
        expanded = false
      } catch ReminderService.Failure.denied {
        failure = "Allow notifications in Settings to set a reminder."
      } catch ReminderService.Failure.pastDate {
        failure = "Choose a future time."
      } catch {
        ServiceLog(category: "Reminders").failure("Could not update a task reminder")
        failure = "Couldn’t save the reminder. Try again."
      }
    }
  }
}
