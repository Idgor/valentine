import Combine
import Foundation

@MainActor
final class ServiceContainer: ObservableObject {
    let alerts = CaseAlerts()
    let processingTimes = ProcessingTimes()
    let uscis = USCISStatusSource()
    let cases: CaseService
    let sources: OfficialSources
    let visa = VisaService()
    let civics = CivicsService()
    let documents = DocumentService()
    let assistant = CaseAssistantService()
    let civicsProgress = CivicsProgress()
    let publications: PublicationService

    init(statusSource: (any CaseStatusSource)? = nil, store: CaseStore = CaseStore()) {
        cases = CaseService(
            store: store, source: statusSource ?? uscis, reminders: ReminderService(), alerts: alerts)
        sources = OfficialSources(session: URLSession(configuration: .ephemeral))
        publications = PublicationService(sources: sources)
        alerts.start(cases: cases)
    }
}
