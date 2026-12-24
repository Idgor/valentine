import Foundation

enum StatusReader {
    static func read(title: String, text: String) -> OfficialStatus {
        let form = text.firstMatch(of: /\bForm\s+([A-Z]{1,4}-\d{1,4}[A-Z]{0,2})\b/).map { String($0.1) }
        return OfficialStatus(title: title, text: text, eventDate: eventDate(text), form: form,
                              source: Endpoint.caseStatus, stage: CaseMeaning.classify(title)?.stage ?? .unknown)
    }

    private static func eventDate(_ text: String) -> DateComponents? {
        guard let match = text.firstMatch(of: /^\s*(?:On|As of) ([A-Za-z]+ \d{1,2}, \d{4})\b/) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "MMMM d, yyyy"
        guard let date = formatter.date(from: String(match.1)) else { return nil }
        return formatter.calendar.dateComponents([.day, .month, .year], from: date)
    }
}
