import Foundation

nonisolated struct OfficialLink: Hashable, Sendable {
    let title: String
    let url: URL
}

// Keep document origin and retrieval time together, including in the offline cache.
nonisolated struct PublicationHTML: Codable, Sendable {
    let source: URL
    let fetchedAt: Date
    let html: String

    func links(in fragment: String) -> [OfficialLink] {
        fragment.captures(#"<a\b[^>]*?\bhref\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>"#).compactMap {
            parts in
            var address = parts[0].decodedEntities
            // Some previous-month links in the USCIS archive still name the editorial host.
            if address.hasPrefix("https://edit.uscis.gov/") {
                address = String(address.dropFirst("https://edit.uscis.gov".count))
            }
            guard let url = URL(string: address, relativeTo: source)?.absoluteURL,
                url.scheme == "https", url.user == nil, url.password == nil,
                let host = url.host,
                host == "travel.state.gov" || host == "uscis.gov" || host.hasSuffix(".uscis.gov")
            else { return nil }
            return OfficialLink(title: parts[1].plainText, url: url)
        }
    }
}

nonisolated extension String {
    func captures(_ pattern: String) -> [[String]] {
        guard
            let regex = try? NSRegularExpression(
                pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators])
        else { return [] }
        return regex.matches(in: self, range: NSRange(startIndex..., in: self)).map { match in
            (1..<match.numberOfRanges).map { position in
                guard let range = Range(match.range(at: position), in: self) else { return "" }
                return String(self[range])
            }
        }
    }

    func replacingPattern(_ pattern: String, with value: String) -> String {
        replacingOccurrences(of: "(?is)" + pattern, with: value, options: .regularExpression)
    }

    var decodedEntities: String {
        guard contains("&") else { return self }
        var text = self
        let codes: [String: String] = [
            "nbsp": " ", "quot": "\"", "apos": "'", "lt": "<", "gt": ">", "ndash": "–", "mdash": "—",
            "rsquo": "’", "lsquo": "‘", "ldquo": "“", "rdquo": "”", "hellip": "…", "bull": "•",
            "shy": "", "amp": "&",
        ]
        for entity in Set(captures(#"&(#x[0-9a-f]+|#\d+|[a-z]+);"#).compactMap(\.first)) {
            var value = codes[entity]
            if entity.hasPrefix("#") {
                let hex = entity.lowercased().hasPrefix("#x")
                if let code = UInt32(entity.dropFirst(hex ? 2 : 1), radix: hex ? 16 : 10),
                    let scalar = UnicodeScalar(code)
                {
                    value = String(scalar)
                }
            }
            if let value { text = text.replacingOccurrences(of: "&\(entity);", with: value) }
        }
        return text
    }

    var plainText: String {
        replacingPattern(#"<[^>]*>"#, with: " ").decodedEntities
            .replacingPattern(#"\s+"#, with: " ")
            .replacingPattern(#" +([.,;:!?])"#, with: "$1")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var publicationText: String {
        replacingPattern(#"<(?:style|script)\b[^>]*>.*?</(?:style|script)>"#, with: "")
            .replacingPattern(#"\s+"#, with: " ")
            .replacingPattern(#"<li\b[^>]*>"#, with: "\n• ")
            .replacingPattern(#"<(?:br\b|/p\b|/li\b|/div\b|/h[1-6]\b|/tr\b)[^>]*>"#, with: "\n")
            .replacingPattern(#"</t[dh]>"#, with: "   ")
            .replacingPattern(#"<[^>]*>"#, with: "").decodedEntities
            .replacingPattern(#"[\t ]*\n[\t \n]*"#, with: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
