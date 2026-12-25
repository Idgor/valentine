import Foundation
import WidgetKit

struct WidgetState: Codable, Equatable {
  var lamp: LampState?
  var error: String?

  private static let defaults: UserDefaults? = {
    guard let group = Bundle.main.object(forInfoDictionaryKey: "LEDAppGroup") as? String,
      !group.isEmpty
    else { return nil }
    return UserDefaults(suiteName: group)
  }()
  private static let key = "activeLamp"
  private static let resultKey = "lastWidgetCommand"
  static var current: Self {
    guard let data = defaults?.data(forKey: key),
      let item = try? JSONDecoder().decode(Self.self, from: data)
    else { return Self() }
    return item
  }
  static func consume() -> LampState? {
    guard let data = defaults?.data(forKey: resultKey) else { return nil }
    defaults?.removeObject(forKey: resultKey)
    return try? JSONDecoder().decode(LampState.self, from: data)
  }
  func save(fromWidget: Bool = false) throws {
    if fromWidget, let lamp {
      Self.defaults?.set(try JSONEncoder().encode(lamp), forKey: Self.resultKey)
    }
    if Self.current != self {
      Self.defaults?.set(try JSONEncoder().encode(self), forKey: Self.key)
      WidgetCenter.shared.reloadTimelines(ofKind: "LedWidget")
    }
  }
}
