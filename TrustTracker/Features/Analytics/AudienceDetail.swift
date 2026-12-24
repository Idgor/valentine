import SwiftUI

struct AudienceDetail: View {
    let metric: AudienceMetric
    let feed: AudienceFeed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if metric == .growth {
                VStack(spacing: 0) {
                    AudienceHeader(metric: metric, summary: "\(feed.period.title) · \(sourceTitle)") {
                        dismiss()
                    }
                    .padding(.horizontal, 16)
                    growth
                        .contentMargins(.top, 16, for: .scrollContent)
                        .scrollContentBackground(.hidden)
                }
            } else {
                AudienceList(metric: metric, people: feed.people(for: metric), isDemo: feed.isDemo)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityAction(.escape) { dismiss() }
        .background(Color.workspace.ignoresSafeArea())
    }

    private var growth: some View {
        List {
            Section {
                HStack {
                    total("New Followers", value: feed.newFollowers)
                    Divider()
                    total("Lost Followers", value: -feed.lostFollowers)
                }
                .padding(.vertical, 10)
            }
            Section {
                ForEach(feed.days.reversed()) { day in
                    HStack {
                        Text(day.date, format: .dateTime.month(.abbreviated).day())
                        Spacer()
                        Text("+\(day.gained)").foregroundStyle(Color.rose).frame(minWidth: 62)
                        Text("−\(day.lost)").foregroundStyle(Color.secondaryText).frame(minWidth: 62)
                    }
                    .monospacedDigit()
                }
            } header: {
                Text("Daily changes")
            }
        }
    }

    private var sourceTitle: String {
        feed.isDemo ? "Demo data" : "Updated on this device"
    }

    private func total(_ title: String, value: Int) -> some View {
        VStack(spacing: 6) {
            Text(value, format: .number.sign(strategy: .always()))
                .font(.title.bold())
                .foregroundStyle(value < 0 ? Color.ink : Color.rose)
            Text(title).font(.subheadline.weight(.medium)).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct AudienceHeader: View {
    let metric: AudienceMetric
    let summary: String
    let back: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: back) {
                Image(systemName: "arrow.left")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color.rose)
                    .frame(width: 44, height: 44)
                    .background(Color.panel, in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            VStack(alignment: .leading, spacing: 4) {
                Text(metric.rawValue)
                    .font(.system(size: 25, weight: .bold))
                    .tracking(-0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                    .accessibilityAddTraits(.isHeader)
                Text(summary)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.secondaryText)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.top, 14)
    }
}

private struct AudienceList: View {
    let metric: AudienceMetric
    let people: [AudienceFeed.Person]
    let isDemo: Bool
    @Environment(\.dismiss) private var dismiss
    @FocusState private var searching: Bool
    @State private var query = ""

    var body: some View {
        let filter = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = filter.isEmpty ? people : people.filter { $0.matches(filter) }
        VStack(spacing: 0) {
            AudienceHeader(metric: metric, summary: summary(count: matches.count, filtered: !filter.isEmpty)) {
                searching = false
                dismiss()
            }
            searchField
                .padding(.vertical, 16)
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 9) {
                    if matches.isEmpty {
                        emptyState
                    } else {
                        ForEach(matches) { person in
                            row(person)
                        }
                    }
                }
                .padding(.bottom, 20)
            }
            .id(filter)
            .scrollDismissesKeyboard(.interactively)
            .contentShape(Rectangle())
            .onTapGesture { searching = false }
        }
        .padding(.horizontal, 16)
        .foregroundStyle(Color.ink)
        .buttonStyle(.plain)
    }

    private func summary(count: Int, filtered: Bool) -> String {
        let label = people.count == 1 ? "profile" : "profiles"
        let source = isDemo ? "demo " + label : label
        return filtered ? "\(count) of \(people.count) \(source)" : "\(count) \(source)"
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(searching ? Color.rose : Color.tabLabel)
                .accessibilityHidden(true)
            TextField("Search by name or @username", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($searching)
                .submitLabel(.search)
                .onSubmit { searching = false }
            if !query.isEmpty {
                Button {
                    query = ""
                    searching = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.tabLabel)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, query.isEmpty ? 16 : 3)
        .frame(minHeight: 50)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color.rose.opacity(searching ? 0.46 : 0.12)))
        .contentShape(Rectangle())
        .onTapGesture { searching = true }
        .tint(.rose)
    }

    private func row(_ person: AudienceFeed.Person) -> some View {
        HStack(spacing: 13) {
            PersonAvatar(person: person, size: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(person.displayName)
                    .font(.system(size: 17, weight: .semibold))
                Text(person.handle)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.secondaryText)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: people.isEmpty ? "person.2" : "magnifyingglass")
                .font(.system(size: 24, weight: .medium))
                .foregroundStyle(Color.rose)
                .frame(width: 58, height: 58)
                .background(Color.control, in: Circle())
                .padding(.bottom, 4)
            Text(people.isEmpty ? "No profiles yet" : "No matches")
                .font(.title3.bold())
            Text(people.isEmpty ? "Try refreshing your lists later." : "Try another name or username.")
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(30)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 22))
    }
}

enum DemoMember {
    static func names(for metric: AudienceMetric, count: Int) -> [String] {
        let first = ["Ava", "Eli", "Imani", "Jon", "Sofia", "Kai", "Leo", "Zoe", "Chloe", "Mateo", "Maya", "Luca"]
        let last = [
            "Reed", "Lin", "King", "Lee", "Sato", "Reyes", "Park", "Rose", "Chen", "Singh", "Jones", "Fox",
            "Hill", "Patel", "Wang", "Hale", "Bell", "Lopez", "Costa", "Parkes", "White", "Brown", "Diaz",
        ]
        let start =
            switch metric {
            case .notFollowing: 0
            case .mutual: 40
            case .notFollowed: 174
            case .growth: 0
            }
        return (0..<count).map { item in
            let index = start + item
            let surname = (index / first.count + index) % last.count
            return first[index % first.count] + " " + last[surname]
        }
    }
}
