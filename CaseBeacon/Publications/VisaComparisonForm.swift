import SwiftUI

struct VisaComparisonForm: View {
  let charts: VisaCharts
  @EnvironmentObject private var services: ServiceContainer
  @AppStorage("visa.preference") private var storedCategory = VisaClass.f1.rawValue
  @AppStorage("visa.chargeability") private var storedGroup = VisaGroup.rest.rawValue
  @AppStorage("visa.priorityDay") private var day = ""
  @State private var results: [VisaResult] = []
  @Environment(\.dynamicTypeSize) private var textSize
  @State private var pendingBasis: VisaBasis?
  let wide: Bool
  let reveal: () -> Void

  private var basis: VisaBasis? {
    pendingBasis ?? VisaClass(rawValue: storedCategory).map { $0.basis }
  }

  private var category: VisaClass? {
    charts.categories.first { $0.rawValue == storedCategory && $0.basis == basis }
  }

  private var group: VisaGroup? {
    guard let category else { return nil }
    return charts.countries(for: category).first { $0.rawValue == storedGroup }
  }

  private var dateFormat: DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    return formatter
  }

  var body: some View {
    let layout =
      wide
      ? AnyLayout(HStackLayout(alignment: .top, spacing: 32))
      : AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
    layout {
      fields.frame(maxWidth: .infinity, alignment: .leading)
      if let category, let group {
        VisaCutoffPanel(
          charts: charts, category: category, group: group,
          priority: dateFormat.date(from: day) ?? Date(), results: results, compare: compare
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(charts.issue)
        .task(id: results.isEmpty) {
          guard !wide, !results.isEmpty else { return }
          await Task.yield()
          if !Task.isCancelled { reveal() }
        }
      }
    }
    .onChange(of: storedCategory) { reset() }
    .onChange(of: storedGroup) { reset() }
  }

  private var fields: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text("Your visa").font(.title2.bold()).accessibilityAddTraits(.isHeader)
        .padding(.bottom, 12)
      Divider()
      let bases = VisaBasis.allCases.filter { item in
        charts.categories.contains { $0.basis == item }
      }
      field("Category", value: basis, choices: bases) { next in
        if next != basis {
          pendingBasis = next
          reset()
        }
      }
      Divider()
      field("Subcategory", value: category, choices: charts.categories.filter { $0.basis == basis })
      { next in
        storedCategory = next.rawValue
        pendingBasis = nil
      }
      Divider()
      field(
        "Country of chargeability", value: group,
        choices: category.map { charts.countries(for: $0) } ?? []
      ) { next in
        storedGroup = next.rawValue
      }
      Text("Use your country of birth unless a different country applies to your visa quota.")
        .font(.footnote).foregroundStyle(Beacon.muted).padding(.bottom, 14)
        .fixedSize(horizontal: false, vertical: true)
      Divider()
      let layout =
        textSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
        : AnyLayout(HStackLayout(spacing: 6))
      layout {
        Text("Priority date").font(.body.weight(.medium))
          .accessibilityHidden(true)
          .frame(maxWidth: .infinity, alignment: .leading)
        DatePicker(
          "Priority date",
          selection: Binding(
            get: { dateFormat.date(from: day) ?? Date() },
            set: {
              day = dateFormat.string(from: $0)
              reset()
            }),
          in: ...Date(), displayedComponents: .date
        )
        .datePickerStyle(.compact).labelsHidden().fixedSize()
        .accessibilityLabel("Priority date")
      }
      .padding(.vertical, 10)
      Divider()
      if category == nil || group == nil {
        Text(missingSelection).font(.subheadline).foregroundStyle(Beacon.muted)
          .padding(.top, 12)
      }
    }
    .foregroundStyle(Beacon.ink)
  }

  private var missingSelection: String {
    if let basis, !charts.categories.contains(where: { $0.basis == basis }) {
      return "This issue has no data for that category. Choose another category or month."
    }
    if basis == nil { return "Choose a category to see the available visa types." }
    return category == nil
      ? "Choose a subcategory for this issue." : "Choose a country for this issue."
  }

  private func field<Item: RawRepresentable & Hashable>(
    _ title: String, value: Item?, choices: [Item], select: @escaping (Item) -> Void
  ) -> some View where Item.RawValue == String {
    Menu {
      ForEach(choices, id: \.self) { item in
        Button {
          select(item)
        } label: {
          if item == value {
            Label(item.rawValue, systemImage: "checkmark")
          } else {
            Text(item.rawValue)
          }
        }
      }
    } label: {
      let label = Text(title).font(.body.weight(.medium)).foregroundStyle(Beacon.ink)
      let choice = Text(value?.rawValue ?? "Choose").font(.body.weight(.semibold)).foregroundStyle(
        Beacon.blue)
      HStack(spacing: 8) {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) {
            label.fixedSize()
            Spacer(minLength: 2)
            choice.fixedSize()
          }
          VStack(alignment: .leading, spacing: 4) {
            label
            choice
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).foregroundStyle(
          Beacon.blue)
      }
      .multilineTextAlignment(.leading).padding(.vertical, 10).frame(minHeight: 52)
      .contentShape(Rectangle())
    }
    .menuOrder(.fixed)
    .disabled(choices.isEmpty)
    .opacity(choices.isEmpty ? 0.55 : 1)
    .accessibilityLabel(title)
    .accessibilityValue(value?.rawValue ?? "Not selected")
  }

  private func reset() {
    results = []
    services.publications.latestComparison = nil
  }

  private func compare() {
    guard let category, let group else { return }
    let priority = dateFormat.date(from: day) ?? Date()
    if day.isEmpty { day = dateFormat.string(from: priority) }
    results = VisaCharts.Kind.allCases.map { kind in
      let value = charts.cutoff(kind, for: category, country: group)
      return VisaResult(
        kind: kind, priority: priority, cutoff: value,
        comparison: value.map { services.visa.compare(priority, $0) })
    }
    let text = results.map { "\($0.title): \($0.cutoff). \($0.explanation)" }.joined(
      separator: "\n")
    services.publications.latestComparison = [
      charts.issue.title, category.rawValue, group.rawValue, text,
      "Source: \(charts.source.absoluteString)", "Retrieved: \(charts.fetchedAt.ISO8601Format())",
    ].joined(separator: "\n")
  }
}

private enum VisaBasis: String, CaseIterable {
  case family = "Family-based"
  case employment = "Employment-based"
}

extension VisaClass {
  fileprivate var basis: VisaBasis {
    switch self {
    case .f1, .f2a, .f2b, .f3, .f4: .family
    case .first, .second, .third, .other, .fourth, .religious, .fifth,
      .unreserved, .rural, .unemployment, .infrastructure:
      .employment
    }
  }
}
