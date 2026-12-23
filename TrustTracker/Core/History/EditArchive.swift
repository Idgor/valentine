import Foundation
import UIKit

actor EditArchive: EditRepository {
    private let folder = URL.applicationSupportDirectory.appendingPathComponent("Edits", isDirectory: true)
    private let files = FileManager.default

    private func directory(for record: EditRecord) -> URL {
        folder.appendingPathComponent(record.id.uuidString, isDirectory: true)
    }

    func thumbnail(_ record: EditRecord) -> UIImage? {
        UIImage(contentsOfFile: directory(for: record).appendingPathComponent("preview.png").path)
    }

    func entries() throws -> [EditRecord] {
        guard files.fileExists(atPath: folder.path) else { return [] }
        let directories = try files.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles)
        return directories.compactMap { folder -> EditRecord? in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("edit.json")),
                let entry = try? JSONDecoder().decode(EditRecord.self, from: data),
                entry.id.uuidString == folder.lastPathComponent
            else { return nil }
            return entry
        }.sorted { $0.date > $1.date }
    }

    func open(_ entry: EditRecord) throws -> ProjectPhoto {
        try autoreleasepool {
            func image(_ name: String) -> UIImage? {
                UIImage(contentsOfFile: directory(for: entry).appendingPathComponent(name).path)
            }
            guard let source = image("image.png") else { throw PhotoEngine.Failure.invalidPhoto }
            var matte = image("mask.png")
            if entry.wasEraser {
                matte = try? PhotoEngine.foreground(of: source)
            }
            let content = Composition(
                image: source, matte: matte,
                background: entry.wasEraser ? .original : entry.background)
            return ProjectPhoto(
                original: image("original.png") ?? source, content: content,
                fromHistory: true)
        }
    }

    func save(_ photo: Composition, project: ProjectPhoto, format: ExportFormat) async throws
        -> EditSaveResult
    {
        var folder = self.folder
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try folder.setResourceValues(attributes)
        let entry = EditRecord(
            id: UUID(), date: Date(), background: photo.background,
            wasEraser: project.isEraser)
        let data = try PhotoEngine.encode(photo, format: format)
        let pending = folder.appendingPathComponent(".\(entry.id.uuidString)", isDirectory: true)
        try files.createDirectory(at: pending, withIntermediateDirectories: false)
        do {
            try autoreleasepool {
                func store(_ image: UIImage, name: String) throws {
                    guard let png = image.pngData() else { throw PhotoEngine.Failure.writeFailed }
                    try png.write(to: pending.appendingPathComponent(name))
                }
                try store(photo.image, name: "image.png")
                if !project.isEraser && project.original !== photo.image {
                    try store(project.original, name: "original.png")
                }
                if !project.isEraser, let matte = PhotoEngine.mask(for: photo) {
                    try store(matte, name: "mask.png")
                }
                try store(PhotoEngine.decode(data, limit: 360), name: "preview.png")
                try JSONEncoder().encode(entry).write(to: pending.appendingPathComponent("edit.json"))
            }
            try await PhotoLibrary.save(data)
        } catch {
            try? files.removeItem(at: pending)
            throw error
        }
        do {
            try files.moveItem(at: pending, to: directory(for: entry))
            return .saved(entry)
        } catch {
            try? files.removeItem(at: pending)
            return .photosOnly
        }
    }

    func remove(_ record: EditRecord) throws {
        try files.removeItem(at: directory(for: record))
    }
}
