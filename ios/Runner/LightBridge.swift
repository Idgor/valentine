import Flutter
import HomeKit
import Matter

@MainActor final class LightBridge {
  private let channel: FlutterMethodChannel
  private let transport = LightTransport.shared
  init(_ messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "led/lights", binaryMessenger: messenger)
    transport.radio.found = { [weak self] in self?.channel.invokeMethod("found", arguments: $0) }
    transport.lost = { [weak self] in self?.channel.invokeMethod("lost", arguments: $0) }
    channel.setMethodCallHandler { [weak self] call, reply in
      Task { @MainActor in
        do {
          let result = try await self?.handle(call)
          reply(result)
        } catch {
          reply(FlutterError(code: call.method, message: error.localizedDescription, details: nil))
        }
      }
    }
  }
  private func handle(_ call: FlutterMethodCall) async throws -> Any? {
    switch call.method {
    case "bluetooth": return await transport.radio.ready()
    case "home": return await transport.home.ready()
    case "scan": try await transport.radio.scan()
    case "stopScan": transport.radio.stopScan()
    case "connect", "disconnect":
      guard let value = call.arguments as? String, let id = UUID(uuidString: value) else {
        throw LightError.connection
      }
      if call.method == "connect" { return try await transport.radio.connect(id).rawValue }
      transport.radio.release(id)
    case "send":
      let data = try JSONSerialization.data(withJSONObject: call.arguments as Any)
      try await transport.apply(JSONDecoder().decode(LampState.self, from: data))
    case "homeLights": return try await homeLights(call.arguments as? String)
    case "publish":
      let data = try JSONSerialization.data(withJSONObject: call.arguments as Any)
      try JSONDecoder().decode(WidgetState.self, from: data).save()
    case "widgetChange": return WidgetState.consume()?.map
    default: return FlutterMethodNotImplemented
    }
    return nil
  }

  private func homeLights(_ code: String?) async throws -> [[String: String]] {
    let home = transport.home
    guard await home.ready() else { throw LightError.home }
    var paired: Set<UUID>?
    if let code {
      let request = HMAccessorySetupRequest()
      #if !SYSTEM_HOMEKIT_SETUP
        if code.hasPrefix("X-HM://") {
          guard let payload = HMAccessorySetupPayload(url: URL(string: code)) else {
            throw LightError.invalidCode
          }
          request.payload = payload
        } else if !code.isEmpty {
          request.matterPayload = try MTRSetupPayload(onboardingPayload: code)
        }
      #endif
      let setup = HMAccessorySetupManager()
      let response = try await setup.performAccessorySetup(using: request)
      paired = Set(response.accessoryUniqueIdentifiers)
    }
    return home.lights.filter { paired?.contains($0.uniqueIdentifier) ?? true }.map {
      ["id": $0.uniqueIdentifier.uuidString, "name": $0.name, "family": "HomeKit"]
    }
  }
}
