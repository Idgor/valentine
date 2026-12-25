import Flutter
import Foundation

final class VideoAnalysis: NSObject, FlutterPlugin {
  private static let channelName = "led_controller/video_analysis"
  private let channel: FlutterMethodChannel
  private var jobs: [String: Progress] = [:]
  private let workers: OperationQueue = {
    let queue = OperationQueue()
    queue.name = "Aura video analysis"
    queue.qualityOfService = .utility
    // Bound simultaneous hardware decoders, including for 4K video.
    queue.maxConcurrentOperationCount = 2
    return queue
  }()

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(VideoAnalysis(channel: channel), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard let args = call.arguments as? [String: String], let id = args["id"] else {
      result(FlutterError(code: "arguments", message: "Missing video ID", details: nil))
      return
    }
    if call.method == "cancel" {
      jobs[id]?.cancel()
      result(nil)
      return
    }
    guard call.method == "prepare", let path = args["source"], let target = args["folder"] else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard jobs[id] == nil, jobs.values.filter({ !$0.isCancelled }).count < 5 else {
      result(
        FlutterError(code: "busy", message: "Please wait for a video to finish.", details: nil))
      return
    }
    let token = Progress(totalUnitCount: 100)
    jobs[id] = token
    workers.addOperation {
      let analysis = FrameWriter(
        source: URL(fileURLWithPath: path), folder: URL(fileURLWithPath: target))
      var failure: FlutterError?
      do {
        try analysis.run(token: token) { percent in
          DispatchQueue.main.async {
            guard !token.isCancelled else { return }
            self.channel.invokeMethod("progress", arguments: ["id": id, "percent": percent])
          }
        }
      } catch {
        failure = FlutterError(
          code: token.isCancelled ? "cancelled" : "video", message: error.localizedDescription,
          details: nil)
      }
      let response = failure
      DispatchQueue.main.async {
        self.jobs.removeValue(forKey: id)
        result(response)
      }
    }
  }
}
