import AVFoundation
import Accelerate
import CoreImage

struct FrameWriter {
  let source: URL
  let folder: URL
  private let invalidVideo = NSError(
    domain: "Aura", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not read video frames."])

  // The composition applies the same track transform as AVPlayer, before
  // resampling to 5 Hz. The resulting pixel buffers are top-to-bottom BGRA.
  private func composition(_ track: AVAssetTrack, duration: CMTime) throws -> AVVideoComposition {
    let transform = track.preferredTransform
    let rect = CGRect(origin: .zero, size: track.naturalSize).applying(transform)
    guard rect.width.isFinite, rect.height.isFinite, rect.width > 0, rect.height > 0 else {
      throw invalidVideo
    }
    let scale = 384 / max(rect.width, rect.height)
    let size = CGSize(
      width: max(2, (rect.width * scale / 2).rounded() * 2),
      height: max(2, (rect.height * scale / 2).rounded() * 2))
    let origin = CGAffineTransform(translationX: -rect.minX, y: -rect.minY)
    let resize = CGAffineTransform(scaleX: size.width / rect.width, y: size.height / rect.height)
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
    layer.setTransform(transform.concatenating(origin).concatenating(resize), at: .zero)
    let instruction = AVMutableVideoCompositionInstruction()
    instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
    instruction.layerInstructions = [layer]
    let composition = AVMutableVideoComposition()
    composition.renderSize = size
    composition.frameDuration = CMTime(value: 1, timescale: 5)
    composition.instructions = [instruction]
    return composition
  }

  private func grid(_ buffer: CVPixelBuffer) throws -> Data {
    guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA,
      CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess
    else { throw invalidVideo }
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    guard let address = CVPixelBufferGetBaseAddress(buffer) else { throw invalidVideo }
    var input = vImage_Buffer(
      data: address, height: vImagePixelCount(CVPixelBufferGetHeight(buffer)),
      width: vImagePixelCount(CVPixelBufferGetWidth(buffer)),
      rowBytes: CVPixelBufferGetBytesPerRow(buffer))
    var data = Data(count: 24 * 16 * 4)
    let error = data.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
      var output = vImage_Buffer(data: bytes.baseAddress, height: 16, width: 24, rowBytes: 24 * 4)
      return vImageScale_ARGB8888(&input, &output, nil, vImage_Flags(kvImageHighQualityResampling))
    }
    guard error == kvImageNoError else { throw invalidVideo }
    return data
  }

  func run(token: Progress, report: (Int) -> Void) throws {
    guard !token.isCancelled else { throw CancellationError() }
    let asset = AVURLAsset(url: source)
    let duration = asset.duration
    guard let track = asset.tracks(withMediaType: .video).first,
      duration.seconds.isFinite, duration.seconds > 0,
      duration.seconds < Double(Int64.max) / 1000
    else { throw invalidVideo }
    let output = AVAssetReaderVideoCompositionOutput(
      videoTracks: [track],
      videoSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
    output.videoComposition = try composition(track, duration: duration)
    output.alwaysCopiesSampleData = false
    let reader = try AVAssetReader(asset: asset)
    guard reader.canAdd(output) else { throw invalidVideo }
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? invalidVideo }
    defer { if reader.status == .reading { reader.cancelReading() } }

    // AUR1 + Int64 LE milliseconds, then one 24x16 BGRA grid per 200 ms.
    let temp = folder.appendingPathComponent("frames.partial")
    defer { try? FileManager.default.removeItem(at: temp) }
    let ms = max(1, Int64((duration.seconds * 1000).rounded()))
    var header = Data("AUR1".utf8)
    withUnsafeBytes(of: ms.littleEndian) { header.append(contentsOf: $0) }
    try header.write(to: temp)
    let file = try FileHandle(forWritingTo: temp)
    defer { try? file.close() }
    try file.seekToEnd()
    let count = Int((ms - 1) / 200 + 1)
    var written = 0
    var previous: Data?
    var lastProgress = -1
    while !token.isCancelled && written < count {
      let received = try autoreleasepool { () throws -> Bool in
        guard let sample = output.copyNextSampleBuffer() else { return false }
        guard let buffer = CMSampleBufferGetImageBuffer(sample) else { throw invalidVideo }
        let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard time.isFinite, abs(time) < Double(Int.max) / 5 else { throw invalidVideo }
        let index = max(0, min(count - 1, Int((time * 5).rounded())))
        if index < written { return true }
        if previous == nil {
          let image = CIImage(cvPixelBuffer: buffer)
          let context = CIContext(options: [.cacheIntermediates: false])
          try context.writeJPEGRepresentation(
            of: image, to: folder.appendingPathComponent("cover.jpg"),
            colorSpace: CGColorSpaceCreateDeviceRGB(), options: [:])
        }
        let colors = try grid(buffer)
        while written < index && !token.isCancelled {
          try file.write(contentsOf: previous ?? colors)
          written += 1
        }
        try file.write(contentsOf: colors)
        previous = colors
        written += 1
        return true
      }
      if !received { break }
      let percent = Int(Double(written) / Double(count) * 100)
      if percent > lastProgress {
        lastProgress = percent
        report(percent)
      }
    }
    guard !token.isCancelled else { throw CancellationError() }
    guard reader.status != .failed, let previous else { throw reader.error ?? invalidVideo }
    // The track may end slightly before the audio.
    while written < count {
      guard !token.isCancelled else { throw CancellationError() }
      try file.write(contentsOf: previous)
      written += 1
    }
    try file.synchronize()
    let ready = folder.appendingPathComponent("frames")
    if FileManager.default.fileExists(atPath: ready.path) {
      try FileManager.default.removeItem(at: ready)
    }
    try FileManager.default.moveItem(at: temp, to: ready)
  }
}
