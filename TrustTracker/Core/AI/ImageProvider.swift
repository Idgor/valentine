import Foundation
import ImageIO
import UIKit

actor ImageProvider: ImageEditing {
    nonisolated var isConfigured: Bool { ImageGateway.isConfigured }

    private let maximumSide = 4096
    private let dailyLimit = 50
    private let usageKey = "TrustTracker.imageProvider.usage"
    private var busy = false

    func erase(image: UIImage, selection: UIImage, apply: ApplyImageEdit) async throws {
        try await process(image, selection: selection, factor: 1, apply: apply)
    }

    func upscale(image: UIImage, factor: Int, apply: ApplyImageEdit) async throws {
        guard factor == 2 || factor == 4 else { throw ImageProviderError.invalidFactor }
        try await process(image, selection: nil, factor: factor, apply: apply)
    }

    private func process(_ image: UIImage, selection: UIImage?, factor: Int, apply: ApplyImageEdit) async throws {
        try Task.checkCancellation()
        let request = try ImageRequest()
        guard !busy else { throw ImageProviderError.busy }
        guard usage(on: Date()) < dailyLimit else { throw ImageProviderError.dailyLimit }
        guard image.imageOrientation == .up, let original = image.cgImage,
            max(original.width, original.height) <= maximumSide
        else { throw ImageProviderError.invalidImage }

        busy = true
        defer { busy = false }
        let size = outputSize(original, factor: factor)
        let mask = try selection.map { selection in
            guard selection.imageOrientation == .up, let mask = selection.cgImage,
                mask.width == original.width, mask.height == original.height
            else { throw ImageProviderError.invalidSelection }
            return mask
        }
        let region =
            try mask.map { try region(of: $0, in: original) }
            ?? CGRect(x: 0, y: 0, width: original.width, height: original.height)
        let area = try crop(original, to: region)
        let selectionCrop = try mask.map { try crop($0, to: region) }
        let prompt: String
        if mask != nil {
            prompt = """
                The semi-transparent magenta highlight marks an object to remove. Remove the object under \
                the highlight completely and reconstruct the background seamlessly, matching nearby \
                texture, perspective, lighting and shadows. The highlight is only a marker: never keep it. \
                Keep everything outside the highlighted area unchanged. Return the full image with its \
                exact original aspect ratio and framing, without borders, text or watermarks.
                """
        } else {
            prompt = """
                Restore this photograph for \(factor)x upscaling to \(Int(size.width))x\(Int(size.height)). \
                Reduce noise and motion blur, recover fine natural detail without sharpening halos. \
                Preserve identities, text, colors, shapes, exact composition, framing and aspect ratio. \
                Do not crop, add borders, text, watermarks, invent content or change the scene.
                """
        }
        let input = try autoreleasepool {
            let source = try selectionCrop.map { try highlight($0, on: area) } ?? area
            guard let jpeg = UIImage(cgImage: source).jpegData(compressionQuality: 0.9) else {
                throw ImageProviderError.encodingFailed
            }
            return jpeg
        }
        try Task.checkCancellation()
        let output =
            mask == nil
            ? size
            : CGSize(width: area.width, height: area.height)
        let response = try await request.edit(image: input, prompt: prompt, size: output)
        try Task.checkCancellation()
        let result = try autoreleasepool {
            let patch = try render(response, size: output, original: area, selection: selectionCrop)
            guard region.width < CGFloat(original.width) || region.height < CGFloat(original.height)
            else { return patch }
            return try merge(patch, into: original, at: region)
        }
        try Task.checkCancellation()
        try await apply(result)
        let now = Date()
        let count = usage(on: now) + 1
        let usage: [String: Any] = ["date": now, "count": count]
        UserDefaults.standard.set(usage, forKey: usageKey)
    }

    private func region(of mask: CGImage, in image: CGImage) throws -> CGRect {
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let canvas = try context(size: full.size, colorSpace: CGColorSpaceCreateDeviceRGB())
        canvas.draw(mask, in: full)
        guard let pixels = canvas.data else { throw ImageProviderError.invalidSelection }
        var minX = image.width
        var minY = image.height
        var maxX = -1
        var maxY = -1
        for y in 0..<image.height {
            let line = pixels.advanced(by: y * canvas.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            for x in 0..<image.width where line[x * 4 + 3] > 8 {
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard minX <= maxX, minY <= maxY else { throw ImageProviderError.invalidSelection }
        let bounds = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        let margin = max(48, max(bounds.width, bounds.height) / 2)
        let expanded = bounds.insetBy(dx: -margin, dy: -margin).intersection(full).integral
        guard expanded.width * expanded.height < full.width * full.height * 0.85 else { return full }
        return expanded
    }

    private func crop(_ image: CGImage, to rect: CGRect) throws -> CGImage {
        if rect == CGRect(x: 0, y: 0, width: image.width, height: image.height) { return image }
        guard let cropped = image.cropping(to: rect) else { throw ImageProviderError.invalidImage }
        return cropped
    }

    private func merge(_ patch: UIImage, into original: CGImage, at region: CGRect) throws -> UIImage {
        guard let pixels = patch.cgImage else { throw ImageProviderError.renderingFailed }
        let size = CGSize(width: original.width, height: original.height)
        let canvas = try context(
            size: size, colorSpace: original.colorSpace ?? CGColorSpaceCreateDeviceRGB())
        canvas.draw(original, in: CGRect(origin: .zero, size: size))
        canvas.interpolationQuality = .none
        canvas.draw(
            pixels,
            in: CGRect(
                x: region.minX, y: size.height - region.maxY, width: region.width,
                height: region.height))
        guard let output = canvas.makeImage() else { throw ImageProviderError.renderingFailed }
        return UIImage(cgImage: output)
    }

    private func usage(on date: Date) -> Int {
        guard let usage = UserDefaults.standard.dictionary(forKey: usageKey),
            let lastUse = usage["date"] as? Date, Calendar.current.isDate(lastUse, inSameDayAs: date)
        else { return 0 }
        return usage["count"] as? Int ?? 0
    }

    private func outputSize(_ image: CGImage, factor: Int) -> CGSize {
        let longer = max(image.width, image.height)
        let target = min(maximumSide, longer * factor)
        func scaled(_ side: Int) -> Int {
            max(1, (side * target + longer / 2) / longer)
        }
        return CGSize(width: scaled(image.width), height: scaled(image.height))
    }

    private func context(size: CGSize, colorSpace: CGColorSpace) throws -> CGContext {
        guard
            let context = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                bytesPerRow: Int(size.width) * 4, space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { throw ImageProviderError.renderingFailed }
        return context
    }

    private func highlight(_ selection: CGImage, on original: CGImage) throws -> CGImage {
        let size = CGSize(width: selection.width, height: selection.height)
        let rect = CGRect(origin: .zero, size: size)
        let tint = try context(size: size, colorSpace: CGColorSpaceCreateDeviceRGB())
        tint.draw(selection, in: rect)
        tint.setBlendMode(.sourceIn)
        tint.setFillColor(red: 1, green: 0, blue: 1, alpha: 1)
        tint.fill(rect)
        guard let marker = tint.makeImage() else { throw ImageProviderError.renderingFailed }
        let canvas = try context(
            size: size, colorSpace: original.colorSpace ?? CGColorSpaceCreateDeviceRGB())
        canvas.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        canvas.fill(rect)
        canvas.draw(original, in: rect)
        canvas.setAlpha(0.55)
        canvas.draw(marker, in: rect)
        guard let output = canvas.makeImage() else { throw ImageProviderError.renderingFailed }
        return output
    }

    private func render(_ data: Data, size: CGSize, original: CGImage, selection: CGImage?) throws
        -> UIImage
    {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(max(size.width, size.height)),
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let edited = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw ImageProviderError.invalidResponse }

        let rgb = original.colorSpace.flatMap { $0.model == .rgb ? $0 : nil }
        let canvas = try context(size: size, colorSpace: rgb ?? CGColorSpaceCreateDeviceRGB())
        let scale = max(size.width / CGFloat(edited.width), size.height / CGFloat(edited.height))
        let width = CGFloat(edited.width) * scale
        let height = CGFloat(edited.height) * scale
        let frame = CGRect(
            x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
        canvas.interpolationQuality = .high
        canvas.setBlendMode(.copy)
        canvas.draw(edited, in: frame)
        if let selection {
            let rect = CGRect(origin: .zero, size: size)
            canvas.interpolationQuality = .none
            canvas.setBlendMode(.destinationIn)
            canvas.draw(PhotoEngine.softEdge(for: selection), in: rect)
            canvas.setBlendMode(.destinationOver)
            canvas.draw(original, in: rect)
        }
        guard let output = canvas.makeImage() else { throw ImageProviderError.renderingFailed }
        return UIImage(cgImage: output)
    }
}
