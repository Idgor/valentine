import CoreBluetooth
import Foundation

final class PeripheralWriter: NSObject, CBPeripheralDelegate {
  private let central: CBCentralManager
  private var pending = [UUID: Request]()
  private var connected = [UUID: LampState]()
  private var heartbeats = [UUID: Timer]()

  init(central: CBCentralManager) {
    self.central = central
    super.init()
  }

  var activeIDs: Set<UUID> { Set(connected.keys).union(pending.keys) }

  private final class Request {
    let lamp: LampState
    let family: ProtocolFamily
    let reply: CheckedContinuation<Void, Error>
    var commands = [Packet]()
    var timeout: Timer?
    init(_ lamp: LampState, _ family: ProtocolFamily, _ reply: CheckedContinuation<Void, Error>) {
      self.lamp = lamp
      self.family = family
      self.reply = reply
    }
  }

  @MainActor func apply(
    _ lamp: LampState, family: ProtocolFamily, to device: CBPeripheral
  ) async throws {
    let id = device.identifier
    guard pending[id] == nil else { throw LightError.busy }
    try await withCheckedThrowingContinuation { (reply: CheckedContinuation<Void, Error>) in
      let job = Request(lamp, family, reply)
      pending[id] = job
      device.delegate = self
      job.timeout = Timer.scheduledTimer(withTimeInterval: 9, repeats: false) {
        [weak self] _ in
        self?.finish(id, LightError.connection)
        self?.central.cancelPeripheralConnection(device)
      }
      if device.state != .connected {
        central.connect(device)
      } else if service(device, family)?.characteristics == nil {
        device.discoverServices([family.service])
      } else {
        prepare(device, job)
      }
    }
  }

  private func service(_ device: CBPeripheral, _ family: ProtocolFamily) -> CBService? {
    device.services?.first { $0.uuid == family.service }
  }

  func didConnect(_ peripheral: CBPeripheral) {
    guard let job = pending[peripheral.identifier] else { return }
    peripheral.discoverServices([job.family.service])
  }

  func didFailToConnect(_ peripheral: CBPeripheral, error: Error?) {
    finish(peripheral.identifier, error ?? LightError.connection)
  }

  func disconnect(_ id: UUID) {
    connected[id] = nil
    heartbeats.removeValue(forKey: id)?.invalidate()
    finish(id, LightError.connection)
  }

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let job = pending[peripheral.identifier] else { return }
    guard error == nil, let service = service(peripheral, job.family) else {
      finish(peripheral.identifier, error ?? LightError.unsupported)
      return
    }
    peripheral.discoverCharacteristics(nil, for: service)
  }
  func peripheral(
    _ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?
  ) {
    guard let job = pending[peripheral.identifier] else { return }
    if let error { finish(peripheral.identifier, error) } else { prepare(peripheral, job) }
  }
  private func prepare(_ device: CBPeripheral, _ job: Request) {
    job.commands = job.family.commands(for: job.lamp, after: connected[device.identifier])
    sendNext(device)
  }
  private func sendNext(_ device: CBPeripheral) {
    let id = device.identifier
    guard let job = pending[id] else { return }
    guard let command = job.commands.first else {
      connected[id] = job.lamp
      finish(id, nil)
      return
    }
    guard
      let attribute = service(device, job.family)?.characteristics?.first(where: {
        $0.uuid == command.target
      }),
      !attribute.properties.intersection([.write, .writeWithoutResponse]).isEmpty
    else {
      finish(id, LightError.unsupported)
      return
    }
    let fast = attribute.properties.contains(.writeWithoutResponse)
    if fast && !device.canSendWriteWithoutResponse { return }
    job.commands.removeFirst()
    device.writeValue(command.data, for: attribute, type: fast ? .withoutResponse : .withResponse)
    if job.family == .govee && fast && heartbeats[id] == nil {
      let pulse = Data([0xAA, 1] + Array(repeating: 0, count: 17) + [0xAB])
      heartbeats[id] = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
        if device.canSendWriteWithoutResponse && self?.pending[id] == nil {
          device.writeValue(pulse, for: attribute, type: .withoutResponse)
        }
      }
    }
    if fast { sendNext(device) }
  }
  func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
    sendNext(peripheral)
  }
  func peripheral(
    _ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?
  ) {
    if let error { finish(peripheral.identifier, error) } else { sendNext(peripheral) }
  }
  private func finish(_ id: UUID, _ error: Error?) {
    guard let job = pending.removeValue(forKey: id) else { return }
    job.timeout?.invalidate()
    if let error {
      connected[id] = nil
      job.reply.resume(throwing: error)
    } else {
      job.reply.resume()
    }
  }
}
