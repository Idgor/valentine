import SwiftUI

struct NVCTimeframesView: View {
    @EnvironmentObject private var services: ServiceContainer
    @Environment(\.dismiss) private var dismiss
    @State private var reader = PublicationReader(
        PublicPage.nvcTimeframes.url, parse: { try NVCUpdate.read($0) })
    @State private var reviewing = false

    var body: some View {
        BeaconPage {
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    dismiss()
                } label: {
                    Label("Back", systemImage: "chevron.left").font(.body.weight(.medium)).frame(minHeight: 44)
                }
                .buttonStyle(.plain).foregroundStyle(Beacon.blue)
                Text("NVC timeframes").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            }
            BeaconPanel {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("National Visa Center").font(.title2.bold())
                        Text("General processing dates, not your case status.").font(.subheadline)
                    }
                    Spacer(minLength: 0)
                    BeaconArt().frame(width: 94, height: 62)
                }
                if let date = reader.fetched {
                    Divider().overlay(Color.white.opacity(0.35))
                    Text(
                        "\(reader.savedCopy ? "Saved" : "Checked") \(date.formatted(date: .abbreviated, time: .shortened))"
                    )
                    .font(.footnote)
                }
            }
            if reader.loading {
                ProgressView("Checking NVC…").frame(maxWidth: .infinity)
            }
            if let updates = reader.value {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(updates) { update in
                        VStack(alignment: .leading, spacing: 8) {
                            Label(update.title, systemImage: update.symbol).font(.headline).foregroundStyle(
                                Beacon.navy)
                            Text(update.statement).textSelection(.enabled)
                            if let date = update.date, !update.statement.localizedCaseInsensitiveContains(date)
                            {
                                Text("Updated \(date)").font(.footnote).foregroundStyle(Beacon.muted)
                            }
                        }.padding(.vertical, 16)
                        Divider()
                    }
                }
                if updates.count < 3 {
                    Text("See the NVC page for other categories.").font(.footnote).foregroundStyle(Beacon.muted)
                }
            } else if reader.problem != nil && !reader.loading {
                BeaconEmpty(
                    title: "NVC dates unavailable", symbol: "calendar",
                    message: reader.problem ?? "Check the official page or try again.")
            }
            VStack(spacing: 0) {
                if reader.problem != nil && !reader.loading {
                    Button {
                        reviewing = true
                    } label: {
                        BeaconRow(title: "Check the NVC page", symbol: "doc.text.magnifyingglass")
                    }
                    Button {
                        Task { await reader.load(services.publications) }
                    } label: {
                        BeaconRow(title: "Try again", symbol: "arrow.clockwise")
                    }
                }
                Link(destination: reader.url) {
                    BeaconRow(title: "travel.state.gov", symbol: "globe", external: true)
                }
            }.buttonStyle(.plain)
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await reader.load(services.publications) }
        .refreshable { await reader.load(services.publications) }
        .sheet(isPresented: $reviewing) {
            NavigationStack {
                AgencyPage(url: reader.url, validate: reader.validate) { document in
                    try await reader.accept(document, at: reader.url, service: services.publications)
                }
            }
        }
    }
}

extension NVCUpdate {
    fileprivate var symbol: String {
        switch title {
        case "Case creation": "folder.badge.plus"
        case "Document review": "doc.text.magnifyingglass"
        default: "envelope"
        }
    }
}

private nonisolated struct NVCUpdate: Identifiable, Sendable {
    let title: String
    let date: String?
    let statement: String
    var id: String { title }

    static func read(_ document: PublicationHTML) throws -> [Self] {
        var updates: [Self] = []
        var section: String?
        let html = document.html.replacingPattern(#"<(script|style)\b[^>]*>.*?</\1>"#, with: "")
        let calendarDate =
            #"(?:\d{1,2}[-/ ](?:[a-z]{3,9}|\d{1,2})[-/ ]\d{2,4}|"#
            + #"[a-z]{3,9}\.?\s+\d{1,2},?\s+\d{4}|\d{4}-\d{2}-\d{2})"#
        let duration = #"\d+\s*(?:business |calendar )?(days?|weeks?|months?)\b"#
        let updated = html.plainText.captures(#"\blast updated\s*:?\s*("# + calendarDate + ")").first?.first
        for match in html.captures(#"<(tr|h[1-6]|p|li|strong)\b[^>]*>(.*?)</\1>"#) {
            if match[0].lowercased() == "tr" {
                let cells = match[1].captures(#"<t[dh]\b[^>]*>(.*?)</t[dh]>"#).map { $0[0].plainText }
                guard cells.count >= 2, let name = category(cells[0]),
                    !updates.contains(where: { $0.title == name })
                else { continue }
                let statement = cells.dropFirst().joined(separator: " · ")
                guard
                    statement.range(
                        of: calendarDate + "|" + duration, options: [.regularExpression, .caseInsensitive])
                        != nil
                else { continue }
                updates.append(Self(title: name, date: updated, statement: statement))
                continue
            }
            let text = match[1].plainText
            let lower = text.lowercased()
            if let name = category(text) { section = name }
            guard let parts = text.captures(#"\bAs of\s*:?\s+("# + calendarDate + #")\b"#).first
            else { continue }
            let title: String?
            if lower.contains("inquiries") || lower.contains("responding") {
                title = "Public inquiries"
            } else if lower.contains("documents") || lower.contains("reviewing") {
                title = "Document review"
            } else if lower.contains("received from uscis") {
                title = "Case creation"
            } else {
                title = section
            }
            guard let title, !updates.contains(where: { $0.title == title }) else { continue }
            updates.append(Self(title: title, date: parts[0], statement: text))
        }
        guard !updates.isEmpty else { throw OfficialSources.Failure.invalidResponse }
        return updates
    }

    private static func category(_ text: String) -> String? {
        let label = text.lowercased()
        if label.contains("case creation") { return "Case creation" }
        if label.contains("case review") || label.contains("document review") { return "Document review" }
        if label.contains("inquiry response") || label.contains("public inquir") { return "Public inquiries" }
        return nil
    }
}
