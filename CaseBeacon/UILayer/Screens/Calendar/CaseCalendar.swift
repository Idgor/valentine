import SwiftUI

struct CaseCalendar: View {
  let open: (UUID) -> Void
  @Environment(CaseBoard.self) private var board
  @State private var day = Date.now
  @State private var showAll = false
  private let calendar = Calendar(identifier: .gregorian)

  private struct Entry: Identifiable {
    var id: String { task.id.uuidString + (isDeadline ? "-deadline" : "-reminder") }
    let item: ImmigrationCase
    let task: CaseTask
    let date: Date
    let isDeadline: Bool
  }

  private var entries: [Entry] {
    var result: [Entry] = []
    for item in board.items {
      for task in item.tasks where !task.completed {
        if var deadline = task.officialDeadline, deadline.noticeDate != nil {
          deadline.timeZone = .current
          if let date = calendar.date(from: deadline) {
            result.append(Entry(item: item, task: task, date: date, isDeadline: true))
          }
        }
        if let date = task.reminder {
          result.append(Entry(item: item, task: task, date: date, isDeadline: false))
        }
      }
    }
    return result.sorted { $0.date < $1.date }
  }

  var body: some View {
    NavigationStack {
      let events = entries
      GeometryReader { geometry in
        let wide = geometry.size.width >= 800
        let layout =
          wide
          ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
          : AnyLayout(VStackLayout(alignment: .leading, spacing: 26))
        ScrollView {
          layout {
            LedgerMonth(day: $day, marked: Set(events.map { calendar.startOfDay(for: $0.date) }))
              .padding(.horizontal, 16)
              .frame(maxWidth: wide ? 464 : .infinity)
            agenda(events)
          }
          .frame(maxWidth: wide ? 1140 : 540)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 16)
        }
      }
      .navigationTitle("Calendar")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Today") {
            day = .now
            showAll = false
          }
        }
      }
      .onChange(of: day) { showAll = false }
    }
  }

  private func agenda(_ events: [Entry]) -> some View {
    let shown = showAll ? events : events.filter { calendar.isDate($0.date, inSameDayAs: day) }
    return VStack(alignment: .leading, spacing: 14) {
      HStack {
        Text(showAll ? "All dates" : day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
          .font(.title2.bold()).foregroundStyle(Beacon.ink)
        Spacer()
        if !events.isEmpty {
          Button(showAll ? "Selected day" : "All dates") { showAll.toggle() }
            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
      }.padding(.horizontal, 20)
      if shown.isEmpty {
        BeaconEmpty(
          title: events.isEmpty ? "No deadlines or reminders" : "Nothing scheduled for this day",
          symbol: "calendar", message: events.isEmpty ? "Open a task to add a reminder." : nil
        )
        .padding(.horizontal, 20)
      }
      ForEach(shown) { entry in
        Button {
          board.taskSelection = entry.task.id
          open(entry.item.id)
        } label: {
          VStack(alignment: .leading, spacing: 12) {
            Text(caption(entry)).font(.caption.bold()).tracking(0.5).foregroundStyle(Beacon.muted)
              .padding(.horizontal, 20)
            LedgerIdentity(item: entry.item)
            HStack {
              Text(entry.task.title).font(.headline).foregroundStyle(Beacon.ink)
              Spacer()
              Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(
                Beacon.blue)
            }.padding(.horizontal, 20)
            if !entry.isDeadline {
              Text("USCIS deadline: \(entry.task.officialDeadline?.noticeDate ?? "Not listed")")
                .font(.subheadline).foregroundStyle(Beacon.muted).padding(.horizontal, 20)
            }
          }.multilineTextAlignment(.leading).contentShape(Rectangle())
        }.buttonStyle(.plain)
        Divider().padding(.horizontal, 20)
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }

  private func caption(_ entry: Entry) -> String {
    if entry.isDeadline {
      return "USCIS DEADLINE   /   " + entry.date.formatted(date: .abbreviated, time: .omitted)
    }
    return "MY REMINDER   /   "
      + entry.date.formatted(date: showAll ? .abbreviated : .omitted, time: .shortened)
  }
}
