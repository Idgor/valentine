import Foundation

nonisolated struct VisaCharts: Sendable {
    enum Kind: String, Sendable, CaseIterable {
        case filing = "Dates for filing"
        case final = "Final action dates"
    }

    private struct Position: Hashable, Sendable {
        let category: VisaClass
        let country: VisaGroup
        let kind: Kind
    }

    let issue: BulletinMonth
    let source: URL
    let fetchedAt: Date
    private var cells: [Position: VisaCutoff] = [:]

    var categories: [VisaClass] {
        VisaClass.allCases.filter { category in cells.keys.contains { $0.category == category } }
    }

    func countries(for category: VisaClass) -> [VisaGroup] {
        VisaGroup.allCases.filter { country in
            cells.keys.contains { $0.category == category && $0.country == country }
        }
    }

    func cutoff(_ kind: Kind, for category: VisaClass, country: VisaGroup) -> VisaCutoff? {
        cells[Position(category: category, country: country, kind: kind)]
    }

    init(_ document: PublicationHTML, issue: VisaIssue) throws {
        let html = document.html
        let titles = html.captures(#"<(?:h1|title)\b[^>]*>(.*?)</(?:h1|title)>"#).compactMap {
            $0.first?.plainText
        }
        guard titles.contains(where: { BulletinMonth.read($0) == issue.id }) else {
            throw OfficialSources.Failure.invalidResponse
        }
        self.issue = issue.id
        source = document.source
        fetchedAt = document.fetchedAt
        let sections = html.replacingPattern(#"<table\b"#, with: "<table").components(
            separatedBy: "<table")
        for index in sections.indices.dropFirst() {
            let section = sections[index]
            guard let end = section.range(of: "</table>", options: .caseInsensitive) else { continue }
            let table = String(section[..<end.lowerBound])
            let previous = sections[index - 1]
            let offset =
                previous.range(of: "</table>", options: [.caseInsensitive, .backwards])?.upperBound
                ?? previous.startIndex
            let before = String(previous[offset...].suffix(10_000)).plainText
            let caption =
                table.captures(#"<caption\b[^>]*>(.*?)</caption>"#).first?.first?.plainText ?? ""
            let heading = (before + " " + caption).uppercased().filter(\.isLetter)
            let final = heading.range(of: "FINALACTIONDATES", options: .backwards)
            let filing = heading.range(of: "DATESFORFILING", options: .backwards)
            guard final != nil || filing != nil else { continue }
            let kind: Kind =
                (filing?.upperBound ?? heading.startIndex) > (final?.upperBound ?? heading.startIndex)
                ? .filing : .final
            try read(table: table, kind: kind)
        }
        guard !cells.isEmpty else { throw OfficialSources.Failure.invalidResponse }
    }

    private mutating func read(table: String, kind: Kind) throws {
        var headers: [VisaGroup?] = []
        for row in table.captures(#"<tr\b[^>]*>(.*?)</tr>"#) {
            let columns = row[0].captures(#"<t[dh]\b[^>]*>(.*?)</t[dh]>"#).map { $0[0].plainText }
            guard let name = columns.first else { continue }
            if headers.isEmpty {
                let groups = columns.dropFirst().map { VisaGroup(column: $0) }
                if groups.contains(.rest) && groups.contains(.india) { headers = groups }
                continue
            }
            guard let category = VisaClass(row: name), columns.count == headers.count + 1 else {
                continue
            }
            for (country, field) in zip(headers, columns.dropFirst()) {
                guard let country, let value = Self.readCutoff(field) else { continue }
                let position = Position(category: category, country: country, kind: kind)
                guard cells[position] == nil else { throw OfficialSources.Failure.invalidResponse }
                cells[position] = value
            }
        }
    }

    private static func readCutoff(_ raw: String) -> VisaCutoff? {
        let code = raw.uppercased().filter { !$0.isWhitespace && $0 != "*" }
        if code == "C" { return .current }
        if code == "U" { return .unavailable }
        guard let parts = code.captures(#"^(\d{1,2})([A-Z]{3})(\d{2}|\d{4})$"#).first,
            let day = Int(parts[0]), let year = Int(parts[2]),
            let index = BulletinMonth.names.firstIndex(where: { $0.uppercased().hasPrefix(parts[1]) })
        else { return nil }
        let fullYear = parts[2].count == 2 ? (year < 70 ? 2000 : 1900) + year : year
        let calendar = Calendar(identifier: .gregorian)
        let components = DateComponents(year: fullYear, month: index + 1, day: day, hour: 12)
        guard components.isValidDate(in: calendar), let date = calendar.date(from: components) else {
            return nil
        }
        return .before(date)
    }
}
