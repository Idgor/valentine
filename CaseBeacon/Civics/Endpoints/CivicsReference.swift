import Foundation

enum CivicsReference: String, Decodable {
    case updates, senator, representative, governor, capital, tax

    var url: URL {
        switch self {
        case .updates:
            URL(string: "https://www.uscis.gov/citizenship/find-study-materials-and-resources/check-for-test-updates")!
        case .senator:
            URL(string: "https://www.senate.gov/senators/senators-contact.htm")!
        case .representative:
            URL(string: "https://www.house.gov/representatives/find-your-representative")!
        case .governor, .capital:
            URL(string: "https://www.usa.gov/states-and-territories")!
        case .tax:
            URL(string: "https://www.irs.gov/filing/individuals/when-to-file")!
        }
    }

    var label: String {
        switch self {
        case .updates: "USCIS test updates"
        case .senator: "Find your senators on Senate.gov"
        case .representative: "Find your representative on House.gov"
        case .governor, .capital: "Find your state or territory on USA.gov"
        case .tax: "Check IRS filing dates"
        }
    }

    func instruction(checkedOn: String) -> String {
        switch self {
        case .updates:
            "Use the USCIS answer we checked on \(checkedOn). Check again before your interview."
        case .tax:
            "Choose the date in the USCIS study guide. Your actual tax deadline may differ."
        case .senator, .representative, .governor, .capital:
            "For practice, choose where to look up the answer. At the interview, answer for where you live."
        }
    }
}
