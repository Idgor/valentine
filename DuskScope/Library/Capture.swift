import Foundation
import SwiftData

@Model
final class Capture {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    private var effectKey: String
    var isVideo: Bool
    var strength: Double
    @Attribute(.externalStorage) var thumbnail: Data

    init(id: UUID, effect: Effect, isVideo: Bool, thumbnail: Data) {
        self.id = id
        createdAt = Date()
        effectKey = effect.rawValue
        self.isVideo = isVideo
        self.thumbnail = thumbnail
        strength = 1
    }

    var effect: Effect { Effect(rawValue: effectKey) ?? .night }
    var source: URL { Self.location(id: id, isVideo: isVideo) }

    static func location(id: UUID, isVideo: Bool) -> URL {
        URL.applicationSupportDirectory
            .appending(path: "Captures", directoryHint: .isDirectory)
            .appending(path: id.uuidString)
            .appendingPathExtension(isVideo ? "mov" : "image")
    }

    @MainActor
    static func create(from temporary: URL, video: Bool, effect: Effect, context: ModelContext) async throws -> Capture
    {
        let id = UUID()
        let destination = location(id: id, isVideo: video)
        defer { try? FileManager.default.removeItem(at: temporary) }
        do {
            let thumbnail = try await MediaProcessor.shared.prepare(
                source: temporary, destination: destination, video: video, effect: effect
            )
            try Task.checkCancellation()
            let capture = Capture(id: id, effect: effect, isVideo: video, thumbnail: thumbnail)
            context.insert(capture)
            do {
                try context.save()
            } catch {
                context.rollback()
                throw error
            }
            return capture
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
    }

    @MainActor
    func delete(in context: ModelContext) throws {
        let url = source
        let files = FileManager.default
        let backup = URL.temporaryDirectory.appending(path: id.uuidString)
        let exists = files.fileExists(atPath: url.path)
        if exists { try files.moveItem(at: url, to: backup) }
        context.delete(self)
        do {
            try context.save()
            if exists { try? files.removeItem(at: backup) }
        } catch {
            context.rollback()
            if exists { try? files.moveItem(at: backup, to: url) }
            throw error
        }
    }
}
