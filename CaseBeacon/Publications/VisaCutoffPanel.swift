import SwiftUI

struct VisaCutoffPanel: View {
  let charts: VisaCharts
  let category: VisaClass
  let group: VisaGroup
  let priority: Date
  let results: [VisaResult]
  let compare: () -> Void
  @AccessibilityFocusState private var readingResult: Bool
  @Environment(\.dynamicTypeSize) private var textSize

  var body: some View {
    BeaconPanel {
      HStack(spacing: 6) {
        VStack(alignment: .leading, spacing: 5) {
          Text(charts.issue.title.uppercased())
            .font(.caption.bold()).tracking(0.7)
          Text("Cutoff dates").font(.title2.bold())
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($readingResult)
        .layoutPriority(1)
        Spacer(minLength: 0)
        if !textSize.isAccessibilitySize {
          BeaconArt().frame(width: 84, height: 55)
        }
      }
      if !results.isEmpty {
        VStack(alignment: .leading, spacing: 5) {
          Text("\(category.rawValue) · \(group.rawValue)")
          Text("Priority date: \(priority.formatted(date: .abbreviated, time: .omitted))")
            .fontWeight(.semibold)
        }
        .font(.subheadline)
      }
      ForEach(VisaCharts.Kind.allCases, id: \.self) { kind in
        Divider().overlay(.white.opacity(0.35))
        chart(kind)
      }
      Divider().overlay(.white.opacity(0.35))
      if results.isEmpty {
        Button(action: compare) {
          HStack {
            Text("Compare dates").font(.headline)
            Spacer(minLength: 4)
            Image(systemName: "arrow.right").font(.headline)
          }
          .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Compare your priority date with both charts.")
      } else {
        VStack(alignment: .leading, spacing: 4) {
          if results.contains(where: { $0.gap != nil }) {
            Text("The date gap does not predict your wait.")
          }
          Text("Meeting a cutoff does not guarantee approval.")
        }
        .font(.footnote)
      }
    }
    .onChange(of: results.isEmpty) { _, empty in
      if !empty { readingResult = true }
    }
  }

  private func chart(_ kind: VisaCharts.Kind) -> some View {
    let cutoff = charts.cutoff(kind, for: category, country: group)
    let result = results.first { $0.title == kind.rawValue }
    return VStack(alignment: .leading, spacing: 8) {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Text(kind.rawValue).font(.subheadline).fixedSize()
          Spacer(minLength: 0)
          Text(cutoff.displayDate).font(.title3.bold()).fixedSize()
        }
        VStack(alignment: .leading, spacing: 4) {
          Text(kind.rawValue).font(.subheadline)
          Text(cutoff.displayDate).font(.title3.bold())
        }
      }
      if let result {
        HStack(alignment: .top, spacing: 6) {
          ComparisonBranch().frame(width: 16, height: 15)
          VStack(alignment: .leading, spacing: 4) {
            Text(result.verdict).font(.subheadline.weight(.semibold))
            if let gap = result.gap {
              Text("Date gap: \(gap)").font(.subheadline)
            }
          }
        }
      } else if cutoff == nil {
        Text("Check the full bulletin for this chart.").font(.footnote)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

private struct ComparisonBranch: View {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var drawn = false

  var body: some View {
    Path { path in
      path.move(to: CGPoint(x: 2, y: 0))
      path.addLine(to: CGPoint(x: 2, y: 10))
      path.addLine(to: CGPoint(x: 14, y: 10))
    }
    .trim(from: 0, to: reduced || drawn ? 1 : 0)
    .stroke(Beacon.gold, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    .onAppear {
      withAnimation(reduced ? nil : .easeOut(duration: 0.24)) { drawn = true }
    }
    .accessibilityHidden(true)
  }
}

extension Optional where Wrapped == VisaCutoff {
  fileprivate var displayDate: String {
    switch self {
    case .current: "C · Current"
    case .unavailable: "U · Unavailable"
    case .before(let date): date.formatted(date: .abbreviated, time: .omitted)
    case nil: "No verified cutoff"
    }
  }
}

struct VisaResult: Identifiable {
  let title: String
  let cutoff: String
  let explanation: String
  let verdict: String
  let gap: String?
  var id: String { title }

  init(
    kind: VisaCharts.Kind, priority: Date, cutoff: VisaCutoff?, comparison: VisaService.Comparison?
  ) {
    title = kind.rawValue
    self.cutoff = cutoff.displayDate
    switch (cutoff, comparison) {
    case (.current, .current):
      gap = nil
      explanation =
        kind == .filing
        ? "All priority dates meet this filing cutoff."
        : "Visa numbers are available to all qualified applicants in this group."
      verdict = explanation
    case (.unavailable, .unavailable):
      gap = nil
      explanation =
        kind == .filing
        ? "No priority dates qualify under this filing chart."
        : "No visa numbers are available for this group."
      verdict = explanation
    case (.before(let date), .dated(let eligible, let months)):
      let result: String
      if eligible {
        result = "Your priority date is earlier than the cutoff. It meets the date requirement."
        verdict =
          kind == .filing
          ? "Your date meets the filing cutoff." : "Your date meets the cutoff for a decision."
      } else if Calendar(identifier: .gregorian).isDate(priority, inSameDayAs: date) {
        result = "Your date matches the cutoff. Only earlier dates qualify."
        verdict = result
      } else {
        result = "Your date is after the cutoff. Only earlier dates qualify."
        verdict = result
      }
      let difference = abs(months) == 1 ? "1 full month" : "\(abs(months)) full months"
      gap = difference
      explanation = "\(result) Date gap: \(difference)."
    default:
      gap = nil
      explanation = "Check the full bulletin for this chart."
      verdict = explanation
    }
  }
}
