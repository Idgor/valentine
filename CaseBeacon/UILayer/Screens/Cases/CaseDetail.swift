import SwiftUI

struct CaseDetail: View {
  let id: UUID
  @Environment(CaseBoard.self) private var board

  var body: some View {
    if let item = board.items.first(where: { $0.id == id }) {
      CaseDetailContent(item: item)
    }
  }
}

private struct CaseDetailContent: View {
  let item: ImmigrationCase
  @Environment(CaseBoard.self) private var board
  @EnvironmentObject private var services: ServiceContainer
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var showWebsite = false
  @State private var fullStatus = false
  @State private var expanded: UUID?

  private var status: OfficialStatus { item.current.status }
  private var requestedTask: UUID? {
    guard board.selection == item.id, let id = board.taskSelection,
      item.tasks.contains(where: { $0.id == id })
    else { return nil }
    return id
  }

  var body: some View {
    GeometryReader { geometry in
      let wide = geometry.size.width >= 734 && !typeSize.isAccessibilitySize
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 22) {
            identity
            if wide {
              HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 22) {
                  summary
                  history
                }.frame(maxWidth: .infinity)
                LedgerTasks(item: item, expanded: $expanded, scroll: proxy)
                  .frame(maxWidth: .infinity)
              }
            } else {
              summary
              LedgerTasks(item: item, expanded: $expanded, scroll: proxy)
              history
            }
          }
          .frame(maxWidth: wide ? 1080 : 650, alignment: .leading)
          .padding(20)
          .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .task(id: requestedTask) {
          guard let id = requestedTask else { return }
          expanded = id
          await Task.yield()
          guard !Task.isCancelled, requestedTask == id else { return }
          proxy.scrollTo(id, anchor: .top)
          board.taskSelection = nil
        }
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItemGroup(placement: .topBarTrailing) {
        Button {
          Task { await board.check(item.id, using: services.cases) }
        } label: {
          if board.checking == item.id {
            ProgressView().accessibilityLabel("Checking")
          } else {
            Text(board.failures[item.id] == nil ? "Check now" : "Retry")
          }
        }.disabled(board.checking != nil || status.source.isFileURL)
        Button("Edit") { board.editing = item }
      }
    }
    .sheet(isPresented: $showWebsite) { USCISBrowser(receipt: item.receipt) }
  }

  private var identity: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(item.displayName).font(.title.bold()).foregroundStyle(Beacon.ink).accessibilityAddTraits(
        .isHeader)
      ViewThatFits(in: .horizontal) {
        HStack {
          Text(item.reference).fixedSize()
          Spacer(minLength: 10)
          PriorityLabel(priority: item.priority).fixedSize()
        }
        VStack(alignment: .leading) {
          Text(item.reference)
          PriorityLabel(priority: item.priority)
        }
      }.foregroundStyle(Beacon.muted).textSelection(.enabled)
    }
  }

  @ViewBuilder private var summary: some View {
    BeaconPanel {
      #if DEBUG
        Text(status.source.isFileURL ? "LOCAL TEST CASE" : "USCIS ONLINE STATUS")
          .font(.caption.bold()).tracking(0.7)
      #else
        Text("USCIS ONLINE STATUS").font(.caption.bold()).tracking(0.7)
      #endif
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 4) {
          comparison.frame(minWidth: 194, maxWidth: .infinity, alignment: .leading)
          BeaconArt().frame(width: 105, height: 69)
        }
        VStack(alignment: .leading, spacing: 8) {
          BeaconArt().frame(width: 92, height: 61)
          comparison
        }
      }
      VStack(alignment: .leading, spacing: 6) {
        if let date = status.eventDate?.noticeDate { Text("Event date: \(date)") }
        Text("Last checked \(item.checkedAt.formatted(date: .abbreviated, time: .shortened))")
      }.font(.subheadline)
      Divider().overlay(.white.opacity(0.3))
      HStack(spacing: 12) {
        Button {
          fullStatus.toggle()
        } label: {
          HStack(spacing: 5) {
            Text(fullStatus ? "Hide full status" : "Read full status")
            Image(systemName: fullStatus ? "chevron.up" : "chevron.down").font(.caption)
          }.frame(minHeight: 44)
        }
        Spacer(minLength: 0)
        if !status.source.isFileURL {
          Button("Open USCIS") { showWebsite = true }.frame(minHeight: 44)
        }
      }.font(.subheadline.weight(.semibold))
      if fullStatus { Text(status.text).textSelection(.enabled) }
    }
    if let failure = board.failures[item.id] {
      Label(failure.message, systemImage: "exclamationmark.triangle").font(.callout)
    }
    if let meaning = CaseMeaning.classify(status.title) {
      VStack(alignment: .leading, spacing: 9) {
        Text("What this means").font(.title2.bold()).foregroundStyle(Beacon.ink)
        Text(meaning.explanation)
      }
    }
  }

  @ViewBuilder private var comparison: some View {
    if let previous = item.previous.last {
      VStack(alignment: .leading, spacing: 14) {
        Text("Previously: \(previous.status.title)").font(.subheadline)
        currentTitle
      }
      .padding(.leading, 18)
      .background(alignment: .topLeading) {
        GeometryReader { geometry in
          let anchor = max(12, geometry.size.height - 16)
          Path { path in
            path.move(to: CGPoint(x: 4, y: 10))
            path.addLine(to: CGPoint(x: 4, y: anchor))
            path.addLine(to: CGPoint(x: 12, y: anchor))
          }.stroke(.white, lineWidth: 1.5)
          Circle().fill(Beacon.navy).stroke(.white, lineWidth: 1.5).frame(width: 8, height: 8)
            .offset(y: 6)
        }
      }
    } else {
      currentTitle
    }
  }

  private var currentTitle: some View {
    Text(status.title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder private var history: some View {
    Divider()
    StatusAlertToggle()
    Divider()
    CaseTimeline(item: item)
    Link(destination: Endpoint.statusHelp) {
      HStack {
        Text("USCIS status guide")
        Spacer()
        Image(systemName: "arrow.up.right")
      }.frame(minHeight: 44)
    }
  }
}
