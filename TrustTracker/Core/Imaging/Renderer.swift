import SwiftUI
import UIKit

extension PhotoEngine {
    private static func bitmap(size: CGSize, opaque: Bool = false) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    static func mask(for photo: Composition, selecting: Bool = false) -> UIImage? {
        if photo.strokes.isEmpty { return selecting ? nil : photo.matte }
        let rect = CGRect(origin: .zero, size: photo.size)
        return bitmap(size: photo.size).image { renderer in
            let context = renderer.cgContext
            if !selecting {
                if let matte = photo.matte {
                    matte.draw(in: rect)
                } else {
                    UIColor.white.setFill()
                    context.fill(rect)
                }
            }
            UIColor.white.setFill()
            UIColor.white.setStroke()
            context.setLineCap(.round)
            context.setLineJoin(.round)
            for stroke in photo.strokes {
                context.setBlendMode(stroke.mode == .erase ? .clear : .normal)
                context.setLineWidth(stroke.relativeWidth * rect.width)
                context.addPath(stroke.path(in: photo.size).cgPath)
                context.drawPath(using: stroke.enclosesArea(in: photo.size) ? .fillStroke : .stroke)
            }
        }
    }

    static func compose(_ photo: Composition, format: ExportFormat) -> UIImage {
        let rect = CGRect(origin: .zero, size: photo.size)
        let foreground: UIImage
        if let matte = mask(for: photo) {
            foreground = bitmap(size: photo.size).image { _ in
                photo.image.draw(in: rect)
                matte.draw(in: rect, blendMode: .destinationIn, alpha: 1)
            }
        } else {
            foreground = photo.image
        }
        if format == .png && photo.background == .transparent { return foreground }
        return bitmap(size: photo.size, opaque: format == .jpg).image { renderer in
            if format == .jpg {
                UIColor.white.setFill()
                renderer.fill(rect)
            }
            switch photo.background {
            case .transparent:
                break
            case .color(let rgb):
                UIColor(Color(rgb: rgb)).setFill()
                renderer.fill(rect)
            case .picture(let index):
                if let backdrop = UIImage(named: "Backdrop\(index)") {
                    let ratio = max(rect.width / backdrop.size.width, rect.height / backdrop.size.height)
                    let w = backdrop.size.width * ratio
                    let h = backdrop.size.height * ratio
                    backdrop.draw(in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h))
                }
            case .original:
                photo.image.draw(in: rect)
            }
            foreground.draw(in: rect)
        }
    }

    static func encode(_ photo: Composition, format: ExportFormat) throws -> Data {
        try autoreleasepool {
            let output = compose(photo, format: format)
            let data = format == .jpg ? output.jpegData(compressionQuality: 0.98) : output.pngData()
            guard let data else { throw Failure.writeFailed }
            return data
        }
    }
}
