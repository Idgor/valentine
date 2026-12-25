import AVFoundation
import Accelerate
import Flutter

/// Decode in bounded chunks. Only one RMS value per 50 ms crosses the channel.
final class AudioAnalysis: NSObject, FlutterPlugin {
  private let registrar: FlutterPluginRegistrar

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "led_controller/rhythm", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AudioAnalysis(registrar: registrar), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "levels" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let input = call.arguments as? [String: String]
    let path: String?
    if let asset = input?["asset"] {
      let key = registrar.lookupKey(forAsset: asset)
      path = Bundle.main.path(forResource: key, ofType: nil)
    } else {
      path = input?["file"]
    }
    guard let path else {
      result(FlutterError(code: "missing_file", message: "Audio not found", details: nil))
      return
    }
    Task {
      do {
        let data = try await Self.analyze(URL(fileURLWithPath: path))
        await MainActor.run { result(FlutterStandardTypedData(float32: data)) }
      } catch {
        await MainActor.run {
          result(
            FlutterError(code: "audio_decode", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private enum AnalysisError: Error {
    case noAudio, invalidSamples
  }

  private static func analyze(_ url: URL) async throws -> Data {
    let asset = AVURLAsset(url: url)
    guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
      throw AnalysisError.noAudio
    }
    let reader = try AVAssetReader(asset: asset)
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVLinearPCMBitDepthKey: 32,
      AVLinearPCMIsFloatKey: true,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { throw AnalysisError.noAudio }
    reader.add(output)
    guard reader.startReading() else { throw AnalysisError.noAudio }
    var meter = Meter()
    while let buffer = output.copyNextSampleBuffer() {
      try autoreleasepool { try meter.append(buffer) }
    }
    guard reader.status == .completed else { throw AnalysisError.invalidSamples }
    return try meter.finish()
  }

  private struct Meter {
    var levels = [Float]()
    var sum: Float = 0
    var count = 0
    var scratch = [Float]()

    mutating func append(_ sample: CMSampleBuffer) throws {
      guard let block = CMSampleBufferGetDataBuffer(sample),
        let format = CMSampleBufferGetFormatDescription(sample),
        let stream = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee
      else { throw AnalysisError.invalidSamples }
      let window = Int(stream.mSampleRate / 20) * Int(stream.mChannelsPerFrame)
      let bytes = CMBlockBufferGetDataLength(block)
      guard bytes > 0 else { return }
      let size = bytes / MemoryLayout<Float>.stride
      guard window > count, size * MemoryLayout<Float>.stride == bytes else {
        throw AnalysisError.invalidSamples
      }
      if scratch.count < size { scratch = Array(repeating: 0, count: size) }
      let status = scratch.withUnsafeMutableBytes { raw in
        CMBlockBufferCopyDataBytes(
          block, atOffset: 0, dataLength: bytes, destination: raw.baseAddress!)
      }
      guard status == noErr else { throw AnalysisError.invalidSamples }
      var offset = 0
      while offset < size {
        let n = min(window - count, size - offset)
        var power: Float = 0
        scratch.withUnsafeBufferPointer { buffer in
          vDSP_svesq(buffer.baseAddress! + offset, 1, &power, vDSP_Length(n))
        }
        sum += power
        count += n
        offset += n
        if count == window { emit() }
      }
    }

    mutating func emit() {
      levels.append(sqrt(sum / Float(count)))
      sum = 0
      count = 0
    }

    mutating func finish() throws -> Data {
      if count != 0 { emit() }
      guard !levels.isEmpty else { throw AnalysisError.noAudio }
      return levels.withUnsafeBytes { Data($0) }
    }
  }
}
