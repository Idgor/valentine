import Foundation

enum VisaCutoff: Sendable, Codable {
    case current
    case unavailable
    case before(Date)
}

struct VisaRow: Sendable, Codable {
    let issue: Date
    let category: String
    let countryGroup: String
    let filing: VisaCutoff
    let finalAction: VisaCutoff
}

struct VisaService: Sendable {
    enum Comparison: Sendable, Equatable {
        case current
        case unavailable
        case dated(eligible: Bool, monthDifference: Int)
    }

    func compare(priorityDate: Date, row: VisaRow) -> (filing: Comparison, finalAction: Comparison) {
        ServiceLog(category: "Visa").event("Comparing filing and decision dates")
        return (compare(priorityDate, row.filing), compare(priorityDate, row.finalAction))
    }

    func compare(_ priority: Date, _ cutoff: VisaCutoff) -> Comparison {
        switch cutoff {
        case .current:
            return .current
        case .unavailable:
            return .unavailable
        case .before(let date):
            let calendar = Calendar(identifier: .gregorian)
            let first = calendar.startOfDay(for: priority)
            let last = calendar.startOfDay(for: date)
            let months = calendar.dateComponents([.month], from: first, to: last).month ?? 0
            return .dated(eligible: first < last, monthDifference: months)
        }
    }
}
