import Foundation

nonisolated extension PublicationHTML {
    var article: String? {
        guard let start = html.range(of: "<article", options: .caseInsensitive),
            let end = html.range(of: "</article>", options: [.caseInsensitive, .backwards]),
            start.lowerBound < end.lowerBound
        else { return nil }
        return String(html[start.lowerBound..<end.lowerBound])
    }

    var listing: [USCISListing] {
        guard let article else { return [] }
        return article.components(separatedBy: "<div class=\"views-row").dropFirst().compactMap {
            item in
            let links = self.links(in: item)
            guard let link = links.first, !link.title.isEmpty, link.url.host == source.host else {
                return nil
            }
            let summary =
                item.captures(#"views-field-body[^>]*>\s*<div[^>]*>(.*?)</div>"#).first?.first?.plainText
                ?? ""
            let date = item.captures(#"<time\b[^>]*>(.*?)</time>"#).first?.first?.plainText
            let online = links.first { $0.title.lowercased() == "file online" }?.url
            return USCISListing(link: link, summary: summary, date: date, online: online)
        }
    }
}

nonisolated struct USCISListing: Identifiable, Sendable {
    let link: OfficialLink
    let summary: String
    let date: String?
    let online: URL?
    var id: URL { link.url }
}

nonisolated struct NewsBatch: Sendable {
    let stories: [USCISListing]
    let next: URL?

    static func read(_ document: PublicationHTML) throws -> Self {
        let stories = document.listing.filter { $0.date != nil }
        guard !stories.isEmpty else { throw OfficialSources.Failure.invalidResponse }
        let next = document.links(in: document.article ?? "").first {
            $0.title == "Next" && $0.url.host == document.source.host
                && $0.url.path == document.source.path
        }?.url
        return Self(stories: stories, next: next)
    }

    static func body(_ document: PublicationHTML) throws -> String {
        guard let article = document.article, let start = article.range(of: "field--name-body"),
            let bodyStart = article[start.upperBound...].firstIndex(of: ">")
        else { throw OfficialSources.Failure.invalidResponse }
        let body = article[article.index(after: bodyStart)...]
        let end = body.range(of: "<div class=\"reviewed-date\"")?.lowerBound ?? body.endIndex
        let text = String(body[..<end]).publicationText
        guard !text.isEmpty else { throw OfficialSources.Failure.invalidResponse }
        return text
    }
}

nonisolated struct USCISForm: Identifiable, Sendable {
    let listing: USCISListing
    let number: String
    let title: String
    var id: URL { listing.id }

    enum Topic: String, CaseIterable, Sendable {
        case all = "All forms"
        case permanent = "Green cards"
        case family = "Family immigration"
        case work = "Employment immigration"
        case citizenship = "Citizenship"
        case other = "Other applications"
    }

    private var topics: Set<Topic> {
        var matches = Set<Topic>()
        if [
            "I-90", "I-407", "I-485", "I-485 Supplement A", "I-485 Supplement J", "I-693", "I-751",
            "I-829", "I-508", "I-698", "I-687",
        ].contains(number) {
            matches.insert(.permanent)
        }
        if [
            "I-129F", "I-130", "I-360", "I-600", "I-600A", "I-730", "I-751", "I-800", "I-800A", "I-817",
            "I-864", "I-864A", "I-864EZ", "I-864P", "I-865", "I-929",
        ].contains(number) {
            matches.insert(.family)
        }
        if [
            "I-9", "I-129", "I-129CW", "I-129CWR", "I-129S", "I-140", "I-140G", "I-360",
            "I-485 Supplement J", "I-526", "I-526E", "I-527", "I-765", "I-765V", "I-829", "I-907",
            "I-941",
        ].contains(number) || number.hasPrefix("I-956") {
            matches.insert(.work)
        }
        if number.hasPrefix("N-") { matches.insert(.citizenship) }
        return matches.isEmpty ? [.other] : matches
    }

    func matches(_ query: String, topic: Topic) -> Bool {
        guard topic == .all || topics.contains(topic) else { return false }
        let term = query.lowercased().filter { $0.isLetter || $0.isNumber }
        return term.isEmpty
            || listing.link.title.lowercased().filter { $0.isLetter || $0.isNumber }.contains(term)
    }

    static func catalog(_ document: PublicationHTML) throws -> [Self] {
        let forms = document.listing.compactMap { listing -> Self? in
            let parts = listing.link.title.split(separator: "|", maxSplits: 1)
            guard parts.count == 2 else { return nil }
            return Self(
                listing: listing, number: parts[0].trimmingCharacters(in: .whitespaces),
                title: parts[1].trimmingCharacters(in: .whitespaces))
        }
        guard !forms.isEmpty else { throw OfficialSources.Failure.invalidResponse }
        return forms
    }
}
