import CoreImage
import Foundation

enum EffectRenderer {
    // One set of luminance maps for the viewfinder, the editor and each video frame.
    private static let maps: [Effect: CIImage] = [
        .night: ramp([0x000602, 0x04280A, 0x0E5A19, 0x279634, 0x47CA40, 0x7CF35B, 0xB3FF88, 0xE0FFD1]),
        .thermal: ramp([
            0x000216, 0x170859, 0x390F9B, 0x830BB0, 0xD20C81, 0xFA2746, 0xFF6410, 0xFFAB00, 0xFFED29, 0xFFFFD8,
        ]),
        .whiteHot: ramp([0x000000, 0x1B1B1B, 0x555555, 0xB2B2B2, 0xEFEFEF, 0xFFFFFF]),
        .neon: ramp([0x030313, 0x220E58, 0x902CFC, 0xFF27CB, 0x765BFF, 0x00DBFF, 0xABFFFF]),
        .iron: ramp([0x080305, 0x32140E, 0x62250F, 0xA84914, 0xDF7723, 0xFFB441, 0xFFF5B9]),
        .xray: ramp([0xEFFCFF, 0x9EE8FF, 0x49AEF5, 0x1868B6, 0x082C6D, 0x000720, 0x00020C]),
        .ultraviolet: ramp([0x020110, 0x190951, 0x4616AD, 0x9A15E7, 0xFF47C2, 0x8176FF, 0x28E2FF, 0xE8FFFF]),
        .infrared: ramp([0x080219, 0x230727, 0x600C38, 0xB91C38, 0xFF4C5A, 0xFFD0B3, 0xFFF7E5]),
        .lidar: ramp([0x010418, 0x032461, 0x0067D8, 0x00C0FF, 0x59FBFF, 0xD2FFFF]),
    ]

    static func apply(_ effect: Effect, to image: CIImage) -> CIImage {
        let extent = image.extent
        let center = CIVector(x: extent.midX, y: extent.midY)
        let unit = min(extent.width, extent.height) / 1000
        let filtered: CIImage
        switch effect {
        case .night, .thermal, .whiteHot, .neon, .iron, .xray, .ultraviolet, .infrared, .lidar:
            filtered = spectrum(effect, image: image, unit: unit, center: center)
        case .blur:
            filtered = image.clampedToExtent().applyingFilter(
                "CIGaussianBlur", parameters: [kCIInputRadiusKey: 25 * unit])
        case .pixel:
            filtered = image.clampedToExtent().applyingFilter(
                "CIPixellate",
                parameters: [
                    kCIInputCenterKey: center, kCIInputScaleKey: max(2, 29 * unit),
                ])
        case .halftone:
            filtered = image.applyingFilter(
                "CICMYKHalftone",
                parameters: [
                    kCIInputCenterKey: center, kCIInputWidthKey: max(2, 16 * unit), kCIInputAngleKey: 0.25,
                    "inputSharpness": 0.9,
                ])
        case .dotScreen:
            filtered = image.applyingFilter(
                "CIDotScreen",
                parameters: [
                    kCIInputCenterKey: center, kCIInputWidthKey: max(2, 21 * unit), kCIInputAngleKey: 0.78,
                    "inputSharpness": 0.92,
                ])
        case .comic:
            filtered = image.applyingFilter("CIComicEffect")
        case .crystal:
            filtered = image.clampedToExtent().applyingFilter(
                "CICrystallize",
                parameters: [
                    kCIInputCenterKey: center, kCIInputRadiusKey: max(2, 25 * unit),
                ])
        case .sketch:
            filtered = image.clampedToExtent()
                .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0])
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 1.8 * unit])
                .applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 14])
                .applyingFilter("CIColorInvert")
        case .poster:
            filtered = image.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.45])
                .applyingFilter("CIColorPosterize", parameters: ["inputLevels": 6])
        case .bloom:
            filtered = image.clampedToExtent().applyingFilter(
                "CIBloom",
                parameters: [
                    kCIInputRadiusKey: 38 * unit, kCIInputIntensityKey: 1.1,
                ])
        case .twirl:
            filtered = image.clampedToExtent().applyingFilter(
                "CITwirlDistortion",
                parameters: [
                    kCIInputCenterKey: center, kCIInputRadiusKey: 530 * unit, kCIInputAngleKey: 4.3,
                ])
        case .kaleidoscope:
            filtered = image.applyingFilter(
                "CITriangleKaleidoscope",
                parameters: [
                    "inputPoint": center, "inputSize": max(4, 300 * unit), "inputRotation": 0.3,
                ])
        case .negative:
            filtered = image.applyingFilter("CILinearToSRGBToneCurve")
                .applyingFilter("CIColorInvert")
                .applyingFilter("CISRGBToneCurveToLinear")
        case .prism:
            filtered = splitChannels(image, offset: 16 * unit)
        }
        return filtered.cropped(to: extent)
    }

    private static func splitChannels(_ image: CIImage, offset: CGFloat) -> CIImage {
        let zero = CIVector(x: 0, y: 0, z: 0, w: 0)
        let source = image.clampedToExtent()
        let red = source.transformed(by: CGAffineTransform(translationX: offset, y: 0))
            .applyingFilter("CIColorMatrix", parameters: ["inputGVector": zero, "inputBVector": zero])
        let cyan = source.transformed(by: CGAffineTransform(translationX: -offset, y: 0))
            .applyingFilter("CIColorMatrix", parameters: ["inputRVector": zero])
        return red.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: cyan])
    }

    private static func spectrum(_ effect: Effect, image: CIImage, unit: CGFloat, center: CIVector) -> CIImage {
        guard let map = maps[effect] else { return image }
        var luma =
            image
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0])
            .applyingFilter("CIGammaAdjust", parameters: ["inputPower": effect == .night ? 0.37 : 0.5])

        switch effect {
        case .neon:
            luma = luma.clampedToExtent()
                .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: max(0.8, image.extent.width / 1400)])
                .applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 9])
                .applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.62])
                .applyingFilter("CIBloom", parameters: [kCIInputRadiusKey: 4, kCIInputIntensityKey: 0.5])
        case .xray, .night:
            luma = luma.clampedToExtent()
                .applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: 2.5, kCIInputIntensityKey: 0.65])
        case .lidar:
            let points = luma.applyingFilter("CIExposureAdjust", parameters: ["inputEV": -0.55])
                .applyingFilter(
                    "CIDotScreen",
                    parameters: [
                        kCIInputCenterKey: center, kCIInputWidthKey: max(3, 9 * unit), "inputSharpness": 0.85,
                    ])
            let edges = luma.clampedToExtent().applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 4.0])
            luma = points.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: edges])
                .applyingFilter("CIBloom", parameters: [kCIInputRadiusKey: 5 * unit, kCIInputIntensityKey: 0.48])
                .applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.65])
        case .ultraviolet:
            luma = luma.clampedToExtent().applyingFilter(
                "CIBloom",
                parameters: [
                    kCIInputRadiusKey: 9 * unit, kCIInputIntensityKey: 0.3,
                ])
        default:
            break
        }
        return luma.applyingFilter("CIColorMap", parameters: ["inputGradientImage": map])
    }

    static func mix(_ effect: Effect, into source: CIImage, strength: Double) -> CIImage {
        guard strength > 0 else { return source }
        let filtered = apply(effect, to: source)
        guard strength < 1 else { return filtered }
        return source.applyingFilter(
            "CIDissolveTransition",
            parameters: [
                kCIInputTargetImageKey: filtered, kCIInputTimeKey: strength,
            ]
        ).cropped(to: source.extent)
    }

    private static func ramp(_ colors: [Int]) -> CIImage {
        var data = Data(capacity: 1024)
        for sample in 0..<256 {
            let position = Double(sample * (colors.count - 1)) / 255
            let i = min(colors.count - 2, Int(position))
            for shift in [16, 8, 0] {
                let a = (colors[i] >> shift) & 255
                let b = (colors[i + 1] >> shift) & 255
                let interpolated = Double(a) + Double(b - a) * (position - Double(i))
                data.append(UInt8(clamping: Int(interpolated.rounded())))
            }
            data.append(255)
        }
        return CIImage(
            bitmapData: data, bytesPerRow: 1024, size: CGSize(width: 256, height: 1),
            format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
    }
}
