#!/usr/bin/env swift
import AppKit

// Same three ellipses as ParlaMark in the SwiftUI header.
let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
context.setFillColor(red: 0.96, green: 0.27, blue: 0.11, alpha: 1)
context.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
context.setStrokeColor(red: 1, green: 0.98, blue: 0.91, alpha: 1)
context.setLineWidth(52)
for offset in [-164, 0, 164] {
    context.saveGState()
    context.translateBy(x: 512 + CGFloat(offset), y: 512)
    context.rotate(by: -21 * .pi / 180)
    context.strokeEllipse(in: CGRect(x: -148, y: -305, width: 296, height: 610))
    context.restoreGState()
}
let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
let png = bitmap.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: "Parla/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))
