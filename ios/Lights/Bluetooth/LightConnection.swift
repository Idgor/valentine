import CoreBluetooth
import Foundation

final class LightConnection: NSObject, CBPeripheralDelegate {
  private var reply: CheckedContinuation<ProtocolFamily, Error>?
  private var timeout: DispatchWorkItem?
  private var remaining = Set<ObjectIdentifier>()

  @MainActor func open(_ device: CBPeripheral, on central: CBCentralManager) async throws
    -> ProtocolFamily
  {
    try await withCheckedThrowingContinuation { reply in
      self.reply = reply
      let limit = DispatchWorkItem { [weak self] in self?.fail(LightError.connection) }
      timeout = limit
      DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: limit)
      device.delegate = self
      if device.state == .connected {
        didConnect(device)
      } else {
        central.connect(device)
      }
    }
  }

  func didConnect(_ device: CBPeripheral) {
    device.discoverServices(ProtocolFamily.allCases.map(\.service))
  }

  func fail(_ error: Error) {
    finish(.failure(error))
  }

  private func finish(_ result: Result<ProtocolFamily, Error>) {
    timeout?.cancel()
    reply?.resume(with: result)
    reply = nil
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard reply != nil else { return }
    if let error {
      fail(error)
      return
    }
    for service in peripheral.services ?? [] {
      let targets = ProtocolFamily.allCases.filter { $0.service == service.uuid }.map(\.writeID)
      guard !targets.isEmpty else { continue }
      remaining.insert(ObjectIdentifier(service))
      peripheral.discoverCharacteristics(targets, for: service)
    }
    if remaining.isEmpty { fail(LightError.unsupported) }
  }

  func peripheral(
    _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
  ) {
    guard reply != nil, remaining.remove(ObjectIdentifier(service)) != nil else { return }
    if let error {
      fail(error)
      return
    }
    guard remaining.isEmpty else { return }
    let matches = ProtocolFamily.allCases.filter { family in
      peripheral.services?.contains(where: family.matches) == true
    }
    guard matches.count == 1 else {
      fail(LightError.unsupported)
      return
    }
    finish(.success(matches[0]))
  }
}
