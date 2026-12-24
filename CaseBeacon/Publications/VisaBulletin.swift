import Foundation

nonisolated struct BulletinMonth: Hashable, Comparable, Sendable {
    let year: Int
    let month: Int
    static let names = [
        "January", "February", "March", "April", "May", "June", "July", "August", "September",
        "October", "November", "December",
    ]
    var title: String { "\(Self.names[month - 1]) \(year)" }
    private var index: Int { year * 12 + month }

    static var current: Self {
        let calendar = Calendar(identifier: .gregorian)
        let today = Date()
        return Self(
            year: calendar.component(.year, from: today), month: calendar.component(.month, from: today))
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.index < rhs.index }

    static func read(_ text: String) -> Self? {
        guard let parts = text.captures(#"\b([a-z]+)[\s-]+(20\d{2})\b"#).first,
            let index = names.firstIndex(of: parts[0].capitalized), let year = Int(parts[1])
        else { return nil }
        return Self(year: year, month: index + 1)
    }

    var isRecent: Bool { (-1...24).contains(Self.current.index - index) }
}

nonisolated struct VisaIssue: Identifiable, Sendable {
    let id: BulletinMonth
    let bulletin: URL
    let uscisChart: URL?

    // A link inferred from a USCIS archive entry is only a request address. The page heading
    // must confirm the month before we use any of its dates.
    static func archive(_ document: PublicationHTML, index: URL) throws -> [Self] {
        var bulletins: [BulletinMonth: URL] = [:]
        var charts: [BulletinMonth: URL] = [:]
        for link in document.links(in: document.html) {
            guard
                let month = BulletinMonth.read(link.title)
                    ?? BulletinMonth.read(link.url.lastPathComponent), month.isRecent
            else { continue }
            if link.url.host == index.host && link.url.path.contains("/visa-bulletin/")
                && link.url.pathExtension == "html"
            {
                bulletins[month] = link.url
            } else if link.url.host == document.source.host
                && link.url.path.contains("/when-to-file-your-adjustment-of-status-application")
            {
                charts[month] = link.url
            }
        }
        let months = Set(bulletins.keys).union(charts.keys)
        guard !months.isEmpty else { throw OfficialSources.Failure.invalidResponse }
        return months.sorted(by: >).map { month in
            let fiscalYear = month.month >= 10 ? month.year + 1 : month.year
            let slug = month.title.lowercased().replacingOccurrences(of: " ", with: "-")
            let link =
                bulletins[month]
                ?? index.deletingPathExtension().appending(
                    path: "\(fiscalYear)/visa-bulletin-for-\(slug).html")
            return Self(id: month, bulletin: link, uscisChart: charts[month])
        }
    }
}

nonisolated enum VisaGroup: String, CaseIterable, Sendable {
    case rest = "All other countries"
    case china = "China, mainland born"
    case india = "India"
    case mexico = "Mexico"
    case philippines = "Philippines"

    init?(column: String) {
        let name = column.uppercased()
        if name.contains("CHARGEABILITY") || name.contains("ALL OTHER") {
            self = .rest
        } else if name.contains("CHINA") {
            self = .china
        } else if name.contains("INDIA") {
            self = .india
        } else if name.contains("MEXICO") {
            self = .mexico
        } else if name.contains("PHILIPPINES") {
            self = .philippines
        } else {
            return nil
        }
    }
}

nonisolated enum VisaClass: String, CaseIterable, Sendable {
    case f1 = "F1"
    case f2a = "F2A"
    case f2b = "F2B"
    case f3 = "F3"
    case f4 = "F4"
    case first = "EB-1"
    case second = "EB-2"
    case third = "EB-3"
    case other = "EB-3 other workers"
    case fourth = "EB-4"
    case religious = "EB-4 certain religious workers"
    case fifth = "EB-5"
    case unreserved = "EB-5 unreserved"
    case rural = "EB-5 rural"
    case unemployment = "EB-5 high unemployment"
    case infrastructure = "EB-5 infrastructure"

    init?(row: String) {
        let name = row.uppercased().filter { $0.isLetter || $0.isNumber }
        if let category = Self(rawValue: name) {
            self = category
        } else if name == "1ST" {
            self = .first
        } else if name == "2ND" {
            self = .second
        } else if name == "3RD" {
            self = .third
        } else if name.hasPrefix("OTHERWORKER") {
            self = .other
        } else if name == "4TH" {
            self = .fourth
        } else if name.contains("RELIGIOUSWORKER") {
            self = .religious
        } else if name == "5TH" {
            self = .fifth
        } else if name.contains("UNRESERVED") {
            self = .unreserved
        } else if name.contains("RURAL") {
            self = .rural
        } else if name.contains("HIGHUNEMPLOYMENT") {
            self = .unemployment
        } else if name.contains("INFRASTRUCTURE") {
            self = .infrastructure
        } else {
            return nil
        }
    }
}
