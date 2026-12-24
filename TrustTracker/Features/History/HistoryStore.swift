import Combine
import UIKit

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var entries: [EditRecord] = []
    private let repository: any EditRepository
    private let presentation: Presentation

    init(repository: any EditRepository, presentation: Presentation) {
        self.repository = repository
        self.presentation = presentation
    }

    func load() async {
        do {
            entries = try await repository.entries()
        } catch {
            presentation.notice = Notice(text: "Couldn't load History.")
        }
    }

    func thumbnail(_ record: EditRecord) async -> UIImage? {
        await repository.thumbnail(record)
    }

    func open(_ record: EditRecord) async throws -> ProjectPhoto {
        try await repository.open(record)
    }

    func save(_ photo: Composition, project: ProjectPhoto, format: ExportFormat) async throws -> EditSaveResult {
        let result = try await repository.save(photo, project: project, format: format)
        if case .saved(let entry) = result {
            entries.insert(entry, at: 0)
        }
        return result
    }

    func confirmDeletion(_ record: EditRecord) {
        presentation.notice = Notice(text: "Delete this photo?", primary: "Delete", cancel: "Cancel") { [weak self] in
            guard let self else { return }
            Task {
                do {
                    try await self.repository.remove(record)
                    self.entries.removeAll { $0.id == record.id }
                } catch {
                    self.presentation.notice = Notice(text: "Couldn't delete this photo.")
                }
            }
        }
    }
}
