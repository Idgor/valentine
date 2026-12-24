import CoreImage
import ImageIO
import UIKit
import Vision

struct PhotoEngine {
    enum Failure: Error {
        case invalidPhoto, noSubject, writeFailed
    }

    static let maxSide = 4096
    private static let context = CIContext(options: [.cacheIntermediates: false])

    static func softEdge(for mask: CGImage) -> CGImage {
        let source = CIImage(cgImage: mask)
        let radius = min(5, max(1, CGFloat(max(mask.width, mask.height)) / 800))
        let softened = source.clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: radius])
            .cropped(to: source.extent)
            .applyingFilter("CISourceInCompositing", parameters: [kCIInputBackgroundImageKey: source])
        return context.createCGImage(softened, from: source.extent) ?? mask
    }

    static func decode(_ data: Data, limit: Int = maxSide) throws -> UIImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: limit,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw Failure.invalidPhoto }
        return UIImage(cgImage: image)
    }

    static func foreground(of image: UIImage) throws -> UIImage {
        guard let pixels = image.cgImage else { throw Failure.invalidPhoto }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let deadline = DispatchWorkItem { [weak request] in request?.cancel() }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 5, execute: deadline)
        defer { deadline.cancel() }
        let handler = VNImageRequestHandler(cgImage: pixels, orientation: .up)
        try handler.perform([request])
        guard let result = request.results?.first, !result.allInstances.isEmpty else {
            throw Failure.noSubject
        }
        let subject = mainSubject(result)
        let buffer = try result.generateScaledMaskForImage(forInstances: subject, from: handler)
        let alpha = CIImage(cvPixelBuffer: buffer).applyingFilter("CIMaskToAlpha")
        guard let matte = context.createCGImage(alpha, from: alpha.extent) else { throw Failure.noSubject }
        return UIImage(cgImage: matte)
    }

    private static func mainSubject(_ result: VNInstanceMaskObservation) -> IndexSet {
        let labels = result.instanceMask
        guard result.allInstances.count > 1,
            CVPixelBufferGetPixelFormatType(labels) == kCVPixelFormatType_OneComponent8,
            CVPixelBufferLockBaseAddress(labels, .readOnly) == kCVReturnSuccess
        else { return result.allInstances }
        defer { CVPixelBufferUnlockBaseAddress(labels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(labels) else { return result.allInstances }
        let width = CVPixelBufferGetWidth(labels)
        let height = CVPixelBufferGetHeight(labels)
        let stride = CVPixelBufferGetBytesPerRow(labels)
        var scores = [Int](repeating: 0, count: 256)
        for y in 0..<height {
            let row = base.advanced(by: y * stride).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width where row[x] != 0 {
                let center = abs(2 * x - width) < width / 2 && abs(2 * y - height) < height / 2
                scores[Int(row[x])] += center ? 3 : 1
            }
        }
        guard let best = result.allInstances.filter({ $0 < scores.count }).max(by: { scores[$0] < scores[$1] })
        else { return result.allInstances }
        return IndexSet(integer: best)
    }
}
