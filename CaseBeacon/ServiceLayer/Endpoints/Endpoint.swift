import Foundation

private enum GovernmentBase {
    static let uscis = URL(string: "https://www.uscis.gov/")!
    static let egov = URL(string: "https://egov.uscis.gov/")!
    static let travel = URL(string: "https://travel.state.gov/content/travel/en/")!
}

enum PublicPage: Sendable {
    case processingTimes, forms, news, visaBulletins, filingChart, nvcTimeframes

    var url: URL {
        switch self {
        case .processingTimes:
            GovernmentBase.egov.appending(path: "processing-times/")
        case .forms:
            GovernmentBase.uscis.appending(path: "forms/all-forms")
        case .news:
            GovernmentBase.uscis.appending(path: "newsroom/all-news")
        case .visaBulletins:
            GovernmentBase.travel.appending(path: "legal/visa-law0/visa-bulletin.html")
        case .filingChart:
            GovernmentBase.uscis.appending(path: "visabulletininfo")
        case .nvcTimeframes:
            GovernmentBase.travel.appending(path: "us-visas/immigrate/nvc-timeframes.html")
        }
    }
}

enum Endpoint {
    static let statusHelp = GovernmentBase.uscis.appending(path: "tools/checking-your-case-status-online")

    static func formGuide(_ form: String) -> URL {
        GovernmentBase.uscis.appending(component: form.lowercased())
    }

    static let caseStatus = GovernmentBase.egov
    static let arrivalRecord = URL(string: "https://i94.cbp.dhs.gov/")!
    static let fieldOffices = GovernmentBase.uscis.appending(path: "about-us/find-a-uscis-office/field-offices")
    static let civilSurgeons = GovernmentBase.uscis.appending(path: "tools/find-a-civil-surgeon")
    static let feeCalculator = GovernmentBase.uscis.appending(path: "feecalculator")
    static let civics2008 = GovernmentBase.uscis.appending(path: "citizenship/civics-practice-test-2008")
    static let civics2025 = GovernmentBase.uscis.appending(path: "citizenship-resource-center/naturalization-test-and-study-resources/2025-civics-test")
}
