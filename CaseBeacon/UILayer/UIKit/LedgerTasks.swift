import SwiftUI

struct LedgerTasks: View {
  let item: ImmigrationCase
  @Binding var expanded: UUID?
  let scroll: ScrollViewProxy
  @Environment(CaseBoard.self) private var board
  @EnvironmentObject private var services: ServiceContainer
  @State private var adding = false
  @State private var title = ""
  @State private var saving = false

  private var pending: [CaseTask] { item.tasks.filter { !$0.completed } }
  private var done: [CaseTask] { item.tasks.filter(\.completed) }
  private var trimmed: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("Tasks").font(.title2.bold()).foregroundStyle(Beacon.ink)
        Spacer()
        Button(adding ? "Cancel" : "Add task") { adding.toggle() }.frame(minHeight: 44).disabled(
          saving)
      }
      if adding {
        BeaconField(title: "New task", text: $title)
          .disabled(saving)
          .submitLabel(.done)
          .onSubmit(add)
          .task {
            await Task.yield()
            guard !Task.isCancelled else { return }
            scroll.scrollTo(item.id, anchor: .top)
          }
        Button("Save task", action: add).buttonStyle(PrimaryAction()).disabled(
          trimmed.isEmpty || saving)
      }
      if item.tasks.isEmpty {
        if !adding { BeaconEmpty(title: "No tasks yet", symbol: "checklist") }
      } else {
        ProgressView(value: Double(done.count), total: Double(item.tasks.count))
          .tint(Beacon.blue).accessibilityLabel("Tasks completed")
          .accessibilityValue("\(done.count) of \(item.tasks.count)")
        Text("\(done.count) of \(item.tasks.count) done").font(.subheadline).foregroundStyle(
          Beacon.muted)
        ForEach(pending + done) { task in
          if task.id == pending.first?.id { marker("NEXT TASK") }
          if task.id == pending.dropFirst().first?.id { marker("LATER") }
          if task.id == done.first?.id { marker("DONE") }
          LedgerTaskRow(caseID: item.id, form: item.form, task: task, expanded: $expanded)
            .id(task.id)
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
      .id(item.id)
  }

  private func marker(_ label: String) -> some View {
    Text(label).font(.caption.bold()).tracking(0.8).foregroundStyle(Beacon.muted)
      .padding(.top, 10).accessibilityAddTraits(.isHeader)
  }

  private func add() {
    guard !saving, !trimmed.isEmpty else { return }
    let text = trimmed
    saving = true
    Task {
      defer { saving = false }
      await board.change(using: services.cases) {
        let id = try await services.cases.addTask(to: item.id, title: text)
        title = ""
        adding = false
        expanded = id
      }
    }
  }
}

private struct LedgerTaskRow: View {
  let caseID: UUID
  let form: String?
  let task: CaseTask
  @Binding var expanded: UUID?
  @Environment(CaseBoard.self) private var board
  @EnvironmentObject private var services: ServiceContainer
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var changing = false
  private var open: Bool { expanded == task.id }
  private var hasDetails: Bool {
    !task.completed || task.instruction != nil || task.officialDeadline != nil
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(alignment: .top, spacing: 4) {
        Button(action: toggleComplete) {
          Image(systemName: task.completed ? "checkmark.circle.fill" : "circle")
            .font(.title2).frame(width: 44, height: 44)
        }
        .accessibilityLabel(task.title)
        .accessibilityValue(task.completed ? "Done" : "Not done")
        .accessibilityHint(task.completed ? "Reopen this task" : "Mark this task done")
        .disabled(changing)
        Button {
          expanded = open ? nil : task.id
        } label: {
          HStack {
            Text(task.title).font(.headline).foregroundStyle(
              task.completed ? Beacon.muted : Beacon.ink
            )
            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if hasDetails {
              Image(systemName: open ? "chevron.up" : "chevron.down").font(.footnote.bold())
            }
          }.frame(minHeight: 44).contentShape(Rectangle())
        }.disabled(!hasDetails).accessibilityValue(open ? "Expanded" : "Collapsed")
      }
      VStack(alignment: .leading, spacing: 10) {
        if open, let instruction = task.instruction {
          Text(instruction)
          let guide =
            task.guideKey != nil && task.guideKey == form
            ? Endpoint.formGuide(form ?? "") : Endpoint.statusHelp
          Link("USCIS · Reviewed \(Preparation.reviewed) ↗", destination: guide).font(
            .footnote.weight(.medium))
        }
        if open && !task.completed {
          TaskReminder(caseID: caseID, task: task)
        } else {
          if let deadline = task.officialDeadline?.noticeDate {
            Text("USCIS deadline: \(deadline)")
          }
          if let date = task.reminder { Text("My reminder: \(date.formatted())") }
        }
      }
      .padding(.leading, typeSize.isAccessibilitySize ? 0 : 48)
      .foregroundStyle(Beacon.muted)
    }
  }

  private func toggleComplete() {
    guard !changing else { return }
    changing = true
    Task {
      defer { changing = false }
      await board.change(using: services.cases) {
        try await services.cases.setCompleted(!task.completed, caseID: caseID, taskID: task.id)
        if open { expanded = nil }
      }
    }
  }
}
