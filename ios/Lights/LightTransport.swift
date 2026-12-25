@MainActor final class LightTransport {
  static let shared = LightTransport()
  lazy var radio: BluetoothRadio = {
    let radio = BluetoothRadio()
    radio.lost = { [weak self] id in self?.lost?(id) }
    return radio
  }()
  lazy var home: HomeLights = {
    let home = HomeLights()
    home.lost = { [weak self] id in self?.lost?(id) }
    return home
  }()
  var lost: ((String) -> Void)?
  func apply(_ lamp: LampState) async throws {
    if lamp.family == "HomeKit" { try await home.apply(lamp) } else { try await radio.apply(lamp) }
  }
}
