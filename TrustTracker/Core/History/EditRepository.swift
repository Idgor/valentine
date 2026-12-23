import UIKit

struct EditRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let background: Backplate
    let wasEraser: Bool
}

enum EditSaveResult {
    case saved(EditRecord)
    case photosOnly
}

protocol EditRepository: Actor {
    func entries() throws -> [EditRecord]
    func thumbnail(_ record: EditRecord) -> UIImage?
    func open(_ entry: EditRecord) throws -> ProjectPhoto
    func save(_ photo: Composition, project: ProjectPhoto, format: ExportFormat) async throws -> EditSaveResult
    func remove(_ record: EditRecord) throws
}
