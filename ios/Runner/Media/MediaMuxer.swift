import AVFoundation
import Flutter

@MainActor final class MediaMuxer {
  private var jobs: [String: Task<Void, Never>] = [:]
  private let channel: FlutterMethodChannel

  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "led/muxer", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "cancel", let id = call.arguments as? String {
        self?.jobs[id]?.cancel()
        result(nil)
        return
      }
      guard call.method == "join", let paths = call.arguments as? [String: String],
        let video = paths["video"], let audio = paths["audio"], let output = paths["output"]
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.jobs[output] = Task { @MainActor in
        defer { self?.jobs[output] = nil }
        do {
          try await Self.join(video: video, audio: audio, output: output)
          result(nil)
        } catch {
          result(FlutterError(code: "mux", message: error.localizedDescription, details: nil))
        }
      }
    }
  }

  private static func join(video: String, audio: String, output: String) async throws {
    let composition = AVMutableComposition()
    let inputs: [(String, AVMediaType)] = [(video, .video), (audio, .audio)]
    for (path, type) in inputs {
      try Task.checkCancellation()
      let asset = AVURLAsset(url: URL(fileURLWithPath: path))
      guard let source = try await asset.loadTracks(withMediaType: type).first,
        let target = composition.addMutableTrack(
          withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid)
      else { throw CocoaError(.fileReadCorruptFile) }
      let range = try await source.load(.timeRange)
      try target.insertTimeRange(range, of: source, at: .zero)
    }
    guard
      let export = AVAssetExportSession(
        asset: composition, presetName: AVAssetExportPresetPassthrough)
    else { throw CocoaError(.fileWriteUnknown) }
    export.outputURL = URL(fileURLWithPath: output)
    export.outputFileType = .mp4
    try Task.checkCancellation()
    await withTaskCancellationHandler {
      await export.export()
    } onCancel: {
      export.cancelExport()
    }
    guard export.status == .completed else { throw export.error ?? CocoaError(.fileWriteUnknown) }
  }
}
