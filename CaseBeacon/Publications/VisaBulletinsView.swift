import SwiftUI

struct VisaBulletinsView: View {
  @EnvironmentObject private var services: ServiceContainer
  @State private var selection: BulletinMonth?
  @Environment(\.dynamicTypeSize) private var textSize
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var archive = PublicationReader(
    PublicPage.visaBulletins.url, alternative: PublicPage.filingChart.url
  ) { document in
    try VisaIssue.archive(document, index: PublicPage.visaBulletins.url)
  }

  private var issue: VisaIssue? {
    guard let issues = archive.value else { return nil }
    return issues.first { $0.id == selection } ?? issues.first { $0.id <= .current } ?? issues.first
  }

  var body: some View {
    GeometryReader { bounds in
      let wide = bounds.size.width >= 734 && !textSize.isAccessibilitySize
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 22) {
            if let issue, let issues = archive.value {
              monthMenu(issue, issues: issues)
            }
            BulletinStatus(reader: archive, subject: "Bulletin archive")
            if let issue {
              VisaIssueView(issue: issue, wide: wide) {
                withAnimation(reduced ? nil : .easeOut(duration: 0.24)) {
                  proxy.scrollTo(issue.id, anchor: .top)
                }
              }.id(issue.bulletin)
            } else if !archive.loading, archive.problem != nil {
              FilingChartLink()
            }
            BulletinSource(reader: archive, title: "Bulletin archive")
          }
          .frame(maxWidth: wide ? 1000 : 650, alignment: .leading)
          .padding(20)
          .frame(maxWidth: .infinity)
        }
      }
    }
    .tint(Beacon.blue)
    .navigationTitle("Visa bulletin")
    .navigationBarTitleDisplayMode(.inline)
    .task { await archive.load(services.publications) }
    .refreshable { await archive.load(services.publications) }
  }

  private func monthMenu(_ issue: VisaIssue, issues: [VisaIssue]) -> some View {
    let month = issue.id
    let status =
      month == .current ? "Current issue" : month < .current ? "Archived issue" : "Upcoming issue"
    return Menu {
      Picker("Bulletin month", selection: Binding(get: { month }, set: { selection = $0 })) {
        ForEach(issues) { option in
          let title = option.id.title
          Text(option.id == .current ? "\(title) · Current" : title).tag(option.id)
        }
      }
    } label: {
      HStack(spacing: 14) {
        VStack(alignment: .leading, spacing: 4) {
          Text(status.uppercased())
            .font(.caption.bold()).tracking(0.7).foregroundStyle(Beacon.muted)
          Text(month.title).font(.title.bold()).foregroundStyle(Beacon.ink)
        }
        Spacer(minLength: 0)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 6) {
            Text("Archive")
            Image(systemName: "chevron.down").font(.caption.bold())
          }.fixedSize()
          Image(systemName: "calendar").frame(minWidth: 44, minHeight: 44)
        }
        .font(.headline).foregroundStyle(Beacon.blue)
        .layoutPriority(-1)
      }
      .multilineTextAlignment(.leading)
      .contentShape(Rectangle())
    }
    .menuOrder(.fixed)
    .accessibilityLabel("Bulletin month and archive")
    .accessibilityValue("\(month.title), \(status)")
  }
}

private struct VisaIssueView: View {
  @EnvironmentObject private var services: ServiceContainer
  @State private var reader: PublicationReader<VisaCharts>

  let wide: Bool
  let reveal: () -> Void

  init(issue: VisaIssue, wide: Bool, reveal: @escaping () -> Void) {
    self.wide = wide
    self.reveal = reveal
    _reader = State(
      initialValue: PublicationReader(issue.bulletin, alternative: issue.uscisChart) {
        try VisaCharts($0, issue: issue)
      })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      BulletinStatus(reader: reader, subject: "Visa charts")
      if let charts = reader.value {
        VisaComparisonForm(charts: charts, wide: wide, reveal: reveal).id(charts.fetchedAt)
      }
      FilingChartLink()
      VStack(spacing: 0) {
        Divider()
        NavigationLink {
          AgencyPage(url: reader.url)
        } label: {
          BeaconRow(title: "Read the full bulletin", symbol: "doc.text")
        }
        BulletinSource(reader: reader, title: "Visa charts")
      }
      .buttonStyle(.plain)
    }
    .task { await reader.load(services.publications) }
  }
}

private struct FilingChartLink: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Filing in the U.S.").font(.title3.bold()).foregroundStyle(Beacon.ink)
        .accessibilityAddTraits(.isHeader)
      Text(
        "Use the chart USCIS lists for your green card category and filing month."
      )
      .foregroundStyle(Beacon.ink).fixedSize(horizontal: false, vertical: true)
      Link(destination: PublicPage.filingChart.url) {
        HStack {
          Text("Check the USCIS filing chart").font(.headline).multilineTextAlignment(.leading)
          Image(systemName: "arrow.up.right").font(.subheadline.bold())
        }
        .frame(minHeight: 44)
      }
    }
  }
}

private struct BulletinSource<Value: Sendable>: View {
  let reader: PublicationReader<Value>
  let title: String

  var body: some View {
    if let source = reader.source, let date = reader.fetched {
      VStack(spacing: 0) {
        Divider()
        Link(destination: source) {
          HStack(spacing: 14) {
            Image(systemName: "globe").font(.title3).frame(width: 26)
            VStack(alignment: .leading, spacing: 4) {
              Text("\(title) · \(source.host ?? "")").font(.body.weight(.medium)).foregroundStyle(
                Beacon.ink)
              let time = date.formatted(date: .abbreviated, time: .shortened)
              Text(reader.savedCopy ? "Saved \(time)" : "Retrieved \(time)").font(.footnote)
            }
            Spacer(minLength: 0)
            Image(systemName: "arrow.up.right").font(.footnote.bold())
          }
          .foregroundStyle(Beacon.muted).multilineTextAlignment(.leading)
          .padding(.vertical, 12).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
  }
}

private struct BulletinStatus<Value: Sendable>: View {
  @EnvironmentObject private var services: ServiceContainer
  let reader: PublicationReader<Value>
  let subject: String
  @State private var reviewing = false

  var body: some View {
    if reader.loading || reader.value == nil && reader.problem == nil {
      HStack(spacing: 12) {
        ProgressView()
        Text(
          reader.value == nil
            ? "Loading \(subject.lowercased())…" : "Updating \(subject.lowercased())…"
        )
        .font(.subheadline).foregroundStyle(Beacon.muted)
      }
      .frame(maxWidth: .infinity, minHeight: reader.value == nil ? 112 : 44)
      .accessibilityElement(children: .combine)
    } else if let problem = reader.problem {
      VStack(alignment: .leading, spacing: 0) {
        if reader.value == nil {
          BeaconEmpty(title: "\(subject) unavailable", symbol: "calendar", message: problem)
          Button("Try again", action: retry).buttonStyle(PrimaryAction())
        } else {
          DisclosureGroup {
            Text(problem).font(.subheadline).padding(.vertical, 8)
            actions
          } label: {
            Label(
              reader.savedCopy ? "\(subject) · Saved copy" : "\(subject) · USCIS only",
              systemImage: "info.circle"
            )
            .font(.headline).frame(minHeight: 44)
          }
        }
        if reader.value == nil { actions }
      }
      .foregroundStyle(Beacon.ink)
      .padding(.horizontal, 16).padding(.vertical, 8)
      .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 16))
      .sheet(isPresented: $reviewing) {
        NavigationStack {
          AgencyPage(
            url: reader.url,
            accept: { document in
              try await reader.accept(document, at: reader.url, service: services.publications)
            })
        }
      }
    }
  }

  private var actions: some View {
    VStack(spacing: 0) {
      if reader.value != nil {
        Divider()
        Button(action: retry) { BeaconRow(title: "Try again", symbol: "arrow.clockwise") }
      }
      Divider()
      Button {
        reviewing = true
      } label: {
        BeaconRow(title: "Check on travel.state.gov", symbol: "doc.text.magnifyingglass")
      }
      Divider()
      Link(destination: reader.url) {
        BeaconRow(title: "Official page", symbol: "globe", external: true)
      }
    }
    .buttonStyle(.plain)
  }

  private func retry() {
    Task { await reader.load(services.publications) }
  }
}
