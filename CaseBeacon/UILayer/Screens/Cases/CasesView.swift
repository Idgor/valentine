import SwiftUI

struct CasesView: View {
  @Environment(CaseBoard.self) private var board
  @EnvironmentObject private var services: ServiceContainer
  @Environment(\.horizontalSizeClass) private var size
  @State private var sort = SortOrder.newest
  @State private var form: String?
  @State private var websiteCase: ImmigrationCase?

  private enum SortOrder: String, CaseIterable {
    case newest = "Newest first"
    case oldest = "Oldest first"
    case priority = "Priority"
    case name = "Name"
  }

  private var forms: [String] {
    Set(board.items.compactMap(\.form)).sorted()
  }

  private var ordered: [ImmigrationCase] {
    board.items.sorted { lhs, rhs in
      if let form, (lhs.form == form) != (rhs.form == form) { return lhs.form == form }
      switch sort {
      case .newest: return lhs.addedAt > rhs.addedAt
      case .oldest: return lhs.addedAt < rhs.addedAt
      case .priority: return lhs.priority.rawValue > rhs.priority.rawValue
      case .name:
        return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
      }
    }
  }

  var body: some View {
    @Bindable var board = board
    GeometryReader { bounds in
      if size == .regular && bounds.size.width >= 700 && !board.items.isEmpty {
        HStack(spacing: 0) {
          NavigationStack { registry(split: true) }
            .frame(width: min(366, max(300, bounds.size.width * 0.33)))
          Divider()
          NavigationStack {
            if let item = selected {
              CaseDetail(id: item.id).id(item.id)
            }
          }
        }
      } else {
        NavigationStack {
          registry(split: false).navigationDestination(item: $board.selection) { id in
            CaseDetail(id: id)
          }
        }
      }
    }
    .tint(Beacon.blue)
    .onChange(of: forms) { _, available in
      if let form, !available.contains(form) { self.form = nil }
    }
    .sheet(item: $websiteCase) { item in USCISBrowser(receipt: item.receipt) }
  }

  private var selected: ImmigrationCase? {
    board.items.first { $0.id == board.selection } ?? ordered.first
  }

  @ViewBuilder private func registry(split: Bool) -> some View {
    if board.items.isEmpty {
      GeometryReader { bounds in
        ScrollView {
          VStack(spacing: 12) {
            BeaconEmpty(
              title: "Track your first case", symbol: "doc.text",
              message: "Use the receipt number on your USCIS notice.")
            Button("Add a case") { board.adding = true }.buttonStyle(PrimaryAction())
          }
          .frame(maxWidth: 420).padding(20)
          .frame(maxWidth: .infinity, minHeight: bounds.size.height)
        }
      }
      .navigationBarTitleDisplayMode(.inline)
    } else {
      ScrollView {
        let items = ordered
        let active = split ? selected?.id : nil
        LazyVStack(alignment: .leading, spacing: 0) {
          controls.padding(.horizontal, 20)
          ForEach(items) { item in
            row(item, active: active == item.id)
            Divider().padding(.horizontal, 20)
          }
        }
      }
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  private var controls: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Cases").font(.largeTitle.bold()).foregroundStyle(Beacon.ink).accessibilityAddTraits(
          .isHeader)
        Spacer()
        Button("Add a case", systemImage: "plus") { board.adding = true }
          .font(.headline).frame(minHeight: 44)
      }
      Menu {
        Picker("Order", selection: $sort) {
          ForEach(SortOrder.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        Picker("Show first", selection: $form) {
          Text("All forms").tag(nil as String?)
          ForEach(forms, id: \.self) {
            Text($0).tag(Optional($0))
          }
        }
      } label: {
        HStack(spacing: 6) {
          Text(form.map { "\($0) first · \(sort.rawValue)" } ?? sort.rawValue)
          Image(systemName: "chevron.down").font(.caption)
        }.frame(minHeight: 44)
      }.font(.subheadline.weight(.semibold))
      Divider()
    }
  }

  private func row(_ item: ImmigrationCase, active: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Button {
        board.selection = item.id
      } label: {
        VStack(alignment: .leading, spacing: 12) {
          LedgerIdentity(item: item, showPriority: true)
          VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
              if CaseMeaning.classify(item.current.status.title) == .approved {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                  .accessibilityHidden(true)
              }
              Text(item.current.status.title).font(.title3.weight(.semibold)).foregroundStyle(
                Beacon.ink)
              Spacer(minLength: 0)
              Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(
                Beacon.blue)
            }
            if !item.name.isEmpty { Text(item.receipt.value).font(.caption.monospacedDigit()) }
            Text("Last checked \(item.checkedAt.formatted(date: .abbreviated, time: .shortened))")
              .font(.subheadline)
            if board.checking == item.id {
              ProgressView("Checking…")
            } else if let next = item.tasks.first(where: { !$0.completed }) {
              Text("Next: \(next.title)").font(.subheadline.weight(.semibold)).foregroundStyle(
                Beacon.blue)
            }
          }.padding(.horizontal, 20)
        }
        .foregroundStyle(Beacon.muted).multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      if let failure = board.failures[item.id], board.checking != item.id {
        VStack(alignment: .leading, spacing: 4) {
          Label(failure.message, systemImage: "exclamationmark.triangle").font(.callout)
          LedgerBar {
            Button("Retry") { Task { await board.check(item.id, using: services.cases) } }
              .disabled(board.checking != nil).frame(minHeight: 44)
            Button("Open USCIS") { websiteCase = item }.frame(minHeight: 44)
          }
        }.padding(.horizontal, 20).padding(.top, 12)
      }
    }
    .padding(.vertical, 20)
    .background(active ? Beacon.paper : Color.clear)
    .overlay(alignment: .trailing) {
      if active { Rectangle().fill(Beacon.blue).frame(width: 4) }
    }
  }
}
