import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var lights: LightBridge?
  private var controls: Controls?
  private var muxer: MediaMuxer?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)
    guard let registrar = registry.registrar(forPlugin: "LEDController") else { return }
    lights = LightBridge(registrar.messenger())
    controls = Controls(registrar.messenger())
    muxer = MediaMuxer(registrar.messenger())
    AudioAnalysis.register(with: registry.registrar(forPlugin: "AudioAnalysis")!)
    VideoAnalysis.register(with: registry.registrar(forPlugin: "VideoAnalysis")!)
  }
}
