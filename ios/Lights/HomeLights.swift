import Foundation
import HomeKit
import UIKit

final class HomeLights: NSObject, HMHomeManagerDelegate, HMAccessoryDelegate {
  private let manager = HMHomeManager()
  private var initialized = false
  private var waiters = [CheckedContinuation<Bool, Never>]()
  private var applied = [String: LampState]()
  var lost: ((String) -> Void)?

  override init() {
    super.init()
    manager.delegate = self
  }

  var lights: [HMAccessory] {
    manager.homes.flatMap(\.accessories).filter { accessory in
      accessory.services.contains { $0.serviceType == HMServiceTypeLightbulb }
    }
  }

  @MainActor func ready() async -> Bool {
    if initialized { return manager.authorizationStatus.contains(.authorized) }
    return await withCheckedContinuation { continuation in
      waiters.append(continuation)
      DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in self?.resolve() }
    }
  }
  private func resolve() {
    let authorized = manager.authorizationStatus.contains(.authorized)
    for waiter in waiters { waiter.resume(returning: authorized) }
    waiters.removeAll()
  }
  func homeManagerDidUpdateHomes(_ manager: HMHomeManager) {
    initialized = true
    resolve()
  }
  func homeManager(_ manager: HMHomeManager, didUpdate status: HMHomeManagerAuthorizationStatus) {
    if status.contains(.determined) && !status.contains(.authorized) { resolve() }
  }
  func accessoryDidUpdateReachability(_ accessory: HMAccessory) {
    guard !accessory.isReachable else { return }
    let id = accessory.uniqueIdentifier.uuidString
    applied[id] = nil
    lost?(id)
  }
  @MainActor func apply(_ state: LampState) async throws {
    guard await ready() else { throw LightError.home }
    guard let device = lights.first(where: { $0.uniqueIdentifier.uuidString == state.id }),
      device.isReachable
    else { throw LightError.connection }
    device.delegate = self
    let previous = applied[state.id]
    let switching = previous?.power != state.power
    let services = device.services.filter { $0.serviceType == HMServiceTypeLightbulb }
    let channels = services.flatMap(\.characteristics)
    func set(_ key: String, _ value: Any) async throws {
      for channel in channels where channel.characteristicType == key {
        try await channel.writeValue(value)
      }
    }
    if switching { try await set(HMCharacteristicTypePowerState, state.power) }
    if state.power {
      if switching || previous?.brightness != state.brightness {
        try await set(HMCharacteristicTypeBrightness, Int((state.brightness * 100).rounded()))
      }
      if previous?.temperature != state.temperature, previous != nil,
        let white = channels.first(where: {
          $0.characteristicType == HMCharacteristicTypeColorTemperature
        })
      {
        let min = white.metadata?.minimumValue?.doubleValue ?? 153
        let max = white.metadata?.maximumValue?.doubleValue ?? 500
        try await white.writeValue(Int(min + state.temperature * (max - min)))
      } else if switching || previous?.color != state.color {
        let components = state.rgb.map { CGFloat($0) / 255 }
        let rgb = UIColor(red: components[0], green: components[1], blue: components[2], alpha: 1)
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        rgb.getHue(&hue, saturation: &saturation, brightness: nil, alpha: nil)
        try await set(HMCharacteristicTypeHue, hue * 360)
        try await set(HMCharacteristicTypeSaturation, saturation * 100)
      }
    }
    applied[state.id] = state
  }
}
