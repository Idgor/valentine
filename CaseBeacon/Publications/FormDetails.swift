import Foundation

nonisolated struct FormDetails: Sendable {
    enum Topic: String, CaseIterable, Sendable {
        case edition = "Edition date"
        case fee = "Filing fee"
        case address = "Where to file"
        case timing = "When to file"
        case evidence = "Required documents"
        case tips = "Filing tips"
        case instructions = "Special instructions"

        init?(heading: String) {
            switch heading.lowercased() {
            case let text where text.contains("edition date"): self = .edition
            case let text where text.contains("filing fee"): self = .fee
            case let text where text.contains("where to file"): self = .address
            case let text where text.contains("when to file"): self = .timing
            case let text where text.contains("evidence") || text.contains("required documents"):
                self = .evidence
            case let text where text.contains("filing tips"): self = .tips
            case let text where text.contains("special instructions"): self = .instructions
            default: return nil
            }
        }
    }

    struct Section: Sendable {
        let text: String
        let links: [OfficialLink]
    }

    let sections: [Topic: Section]
    let downloads: [OfficialLink]
    let alerts: [String]
    let online: URL?

    static func read(_ document: PublicationHTML) throws -> Self {
        guard let article = document.article, article.contains("node--type-immigration-form") else {
            throw OfficialSources.Failure.invalidResponse
        }
        let parts = article.components(separatedBy: "class=\"accordion__header\"")
        let introduction = parts.first ?? ""
        let alerts = introduction.captures(#"<div class="messages__text">(.*?)</div>"#).map {
            $0[0].publicationText
        }.filter { !$0.isEmpty }
        let online = document.links(in: introduction).first { $0.title.lowercased() == "file online" }?
            .url
        var sections: [Topic: Section] = [:]
        for part in parts.dropFirst() {
            guard let heading = part.captures(#"^[^>]*>(.*?)</(?:div|h[1-6])>"#).first?.first,
                let topic = Topic(heading: heading.plainText),
                let panel = part.range(of: "class=\"accordion__panel\">")
            else { continue }
            let fragment = String(part[panel.upperBound...])
            var links = Set<URL>()
            sections[topic] = Section(
                text: fragment.publicationText,
                links: document.links(in: fragment).filter {
                    !$0.title.isEmpty && links.insert($0.url).inserted
                })
        }
        var seen = Set<URL>()
        let downloads = document.links(in: article).filter {
            $0.url.pathExtension.lowercased() == "pdf" && $0.url.path.contains("/document/forms/")
                && seen.insert($0.url).inserted
        }
        guard !sections.isEmpty || !downloads.isEmpty else {
            throw OfficialSources.Failure.invalidResponse
        }
        return Self(sections: sections, downloads: downloads, alerts: alerts, online: online)
    }

    static func feeSchedule(_ document: PublicationHTML) throws -> URL {
        guard let article = document.article,
            let file = document.links(in: article).first(where: {
                $0.url.lastPathComponent.lowercased() == "g-1055.pdf"
            })
        else { throw OfficialSources.Failure.invalidResponse }
        return file.url
    }
}
