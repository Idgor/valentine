import AppIntents
import Foundation

@available(iOS 17.0, *)
struct LightIntent: AppIntent {
  static let title: LocalizedStringResource = "Control LED light"
  @Parameter(title: "Action") var action: String
  @Parameter(title: "Value") var value: Int
  @Parameter(title: "Light") var id: String

  init() {}
  init(_ lamp: LampState, _ action: String, _ value: Int = 0) {
    self.id = lamp.id
    self.action = action
    self.value = value
  }
  @MainActor func perform() async throws -> some IntentResult {
    var state = WidgetState.current
    guard var lamp = state.lamp, lamp.id == id else { throw LightError.inactive }
    switch action {
    case "power": lamp.power.toggle()
    case "color" where lamp.power: lamp.color = value
    case "brightness" where lamp.power: lamp.brightness = Double(min(100, max(0, value))) / 100
    default: return .result()
    }
    do {
      try await LightTransport.shared.apply(lamp)
      guard WidgetState.current.lamp?.id == id else { return .result() }
      state.lamp = lamp
      state.error = nil
      try state.save(fromWidget: true)
    } catch {
      state.error = "Connection Error"
      try state.save()
      throw error
    }
    return .result()
  }
}

#if !WIDGET
  @available(iOS 17.0, *)
  extension LightIntent: ForegroundContinuableIntent {}
#endif
