import AVFoundation
import CoreImage
import ImageIO

enum MediaError: LocalizedError {
    case photo, video, preview, photosDenied, photosRestricted

    var errorDescription: String? {
        switch self {
        case .photo: "The photo could not be read. Try another image."
        case .video: "The video could not be processed. Try another clip."
        case .preview: "Couldn’t create a preview. Please try again."
        case .photosDenied: "Allow DuskScope to add photos and videos in Settings, then try again."
        case .photosRestricted: "Saving to Photos is restricted on this device."
        }
    }
}

struct PhotoLayers {
    let original: CGImage
    let filtered: CGImage
}

actor MediaProcessor {
    static let shared = MediaProcessor()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    func prepare(source: URL, destination: URL, video: Bool, effect: Effect) async throws -> Data {
        try Task.checkCancellation()
        let directory = destination.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if video {
            try await renderMovie(source: source, destination: destination, effect: effect)
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: destination))
            generator.maximumSize = CGSize(width: 600, height: 600)
            generator.appliesPreferredTrackTransform = true
            let frame: CGImage
            do {
                frame = try await generator.image(at: .zero).image
            } catch {
                try Task.checkCancellation()
                throw MediaError.preview
            }
            return try thumbnail(CIImage(cgImage: frame))
        }
        let data = try photoThumbnail(source: source, effect: effect, strength: 1)
        try FileManager.default.copyItem(at: source, to: destination)
        return data
    }

    func layers(source: URL, effect: Effect) throws -> PhotoLayers {
        let first = try decode(source, dimension: 1920)
        let result = EffectRenderer.apply(effect, to: CIImage(cgImage: first))
        guard let last = context.createCGImage(result, from: result.extent, format: .RGBA8, colorSpace: colorSpace)
        else {
            throw MediaError.preview
        }
        return PhotoLayers(original: first, filtered: last)
    }

    func photoThumbnail(source: URL, effect: Effect, strength: Double) throws -> Data {
        let preview = try decode(source, dimension: 600)
        let output = EffectRenderer.mix(effect, into: CIImage(cgImage: preview), strength: strength)
        return try thumbnail(output)
    }

    func exportPhoto(source: URL, effect: Effect, strength: Double) throws -> URL {
        guard let input = CIImage(contentsOf: source, options: [.applyOrientationProperty: true]) else {
            throw MediaError.photo
        }
        let result = EffectRenderer.mix(effect, into: input, strength: strength)
        let url = URL.temporaryDirectory.appending(path: "DuskScope-\(UUID().uuidString).jpg")
        do {
            try context.writeJPEGRepresentation(of: result, to: url, colorSpace: colorSpace)
            return url
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    private func decode(_ source: URL, dimension: Int) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: dimension,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let file = CGImageSourceCreateWithURL(source as CFURL, nil),
            let preview = CGImageSourceCreateThumbnailAtIndex(file, 0, options as CFDictionary)
        else {
            throw MediaError.photo
        }
        return preview
    }

    private func thumbnail(_ image: CIImage) throws -> Data {
        guard let jpeg = context.jpegRepresentation(of: image, colorSpace: colorSpace) else {
            throw MediaError.preview
        }
        return jpeg
    }

    private func renderMovie(source: URL, destination: URL, effect: Effect) async throws {
        let asset = AVURLAsset(url: source)
        guard try await !asset.loadTracks(withMediaType: .video).isEmpty,
            let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality)
        else {
            throw MediaError.video
        }
        let renderContext = context
        let composition = try await AVVideoComposition.videoComposition(with: asset) { request in
            let image = EffectRenderer.apply(effect, to: request.sourceImage)
            request.finish(with: image, context: renderContext)
        }
        export.videoComposition = composition
        if #available(iOS 18.0, *) {
            try await export.export(to: destination, as: .mov)
        } else {
            try await exportLegacy(export, to: destination)
        }
    }

    @available(iOS, introduced: 17, obsoleted: 18)
    private func exportLegacy(_ export: AVAssetExportSession, to destination: URL) async throws {
        export.outputURL = destination
        export.outputFileType = .mov
        try Task.checkCancellation()
        try await withTaskCancellationHandler {
            await export.export()
            if export.status != .completed {
                throw export.error ?? MediaError.video
            }
        } onCancel: {
            export.cancelExport()
        }
    }
}
