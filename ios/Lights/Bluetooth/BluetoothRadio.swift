import CoreBluetooth
import Foundation

final class BluetoothRadio: NSObject, CBCentralManagerDelegate {
  private lazy var central = CBCentralManager(delegate: self, queue: .main)
  private var waiters = [CheckedContinuation<Bool, Never>]()
  private var active = [UUID: CBPeripheral]()
  private var connecting = [UUID: LightConnection]()
  private var systemConnections = Set<UUID>()
  private lazy var writer = PeripheralWriter(central: central)
  var found: (([String: Any]) -> Void)?
  var lost: ((String) -> Void)?
  private var scanTimer: Timer?
  private var generation = 0

  @MainActor func ready() async -> Bool {
    if central.state != .unknown && central.state != .resetting {
      return central.state == .poweredOn
    }
    return await withCheckedContinuation { waiter in
      waiters.append(waiter)
    }
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    if central.state == .unknown || central.state == .resetting { return }
    for waiter in waiters { waiter.resume(returning: central.state == .poweredOn) }
    waiters.removeAll()
    if central.state != .poweredOn {
      for id in writer.activeIDs.union(connecting.keys) { disconnect(id) }
    }
  }

  @MainActor func scan() async throws {
    stopScan()
    let token = generation
    guard await ready() else { throw LightError.bluetooth }
    guard token == generation else { return }
    let connected = central.retrieveConnectedPeripherals(
      withServices: ProtocolFamily.allCases.map(\.service))
    systemConnections = Set(connected.map(\.identifier))
    for device in connected { report(device) }
    central.scanForPeripherals(withServices: nil)
    scanTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
      self?.stopScan()
    }
  }

  func stopScan() {
    generation += 1
    scanTimer?.invalidate()
    if central.isScanning { central.stopScan() }
  }

  func centralManager(
    _ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any], rssi _: NSNumber
  ) {
    guard central.isScanning else { return }
    report(peripheral, advertisementData: advertisementData)
  }

  private func report(_ peripheral: CBPeripheral, advertisementData: [String: Any] = [:]) {
    var services = Set(advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? [])
    let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
    var result: [String: Any] = [
      "id": peripheral.identifier.uuidString,
      "systemConnected": systemConnections.contains(peripheral.identifier),
    ]
    services.formUnion(
      advertisementData[CBAdvertisementDataOverflowServiceUUIDsKey] as? [CBUUID] ?? [])
    if let data = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
      services.formUnion(data.keys)
    }
    let family = ProtocolFamily.allCases.first(where: { services.contains($0.service) })
    result["family"] = family?.rawValue
    result["name"] = name
    found?(result)
  }

  @MainActor func connect(_ id: UUID) async throws -> ProtocolFamily {
    guard central.state == .poweredOn else { throw LightError.bluetooth }
    guard active[id] == nil else { throw LightError.busy }
    guard let device = central.retrievePeripherals(withIdentifiers: [id]).first else {
      throw LightError.connection
    }
    let connection = LightConnection()
    active[id] = device
    connecting[id] = connection
    defer { connecting[id] = nil }
    do {
      return try await connection.open(device, on: central)
    } catch {
      release(id)
      throw error
    }
  }

  @MainActor func apply(_ lamp: LampState) async throws {
    guard await ready() else { throw LightError.bluetooth }
    guard let id = UUID(uuidString: lamp.id), let family = ProtocolFamily(rawValue: lamp.family),
      let device = active[id] ?? central.retrievePeripherals(withIdentifiers: [id]).first
    else { throw LightError.connection }
    guard connecting[id] == nil else { throw LightError.busy }
    active[id] = device
    try await writer.apply(lamp, family: family, to: device)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    if let connection = connecting[peripheral.identifier] {
      connection.didConnect(peripheral)
    } else {
      writer.didConnect(peripheral)
    }
  }

  func centralManager(
    _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?
  ) {
    active[peripheral.identifier] = nil
    connecting[peripheral.identifier]?.fail(error ?? LightError.connection)
    writer.didFailToConnect(peripheral, error: error)
  }

  func centralManager(
    _ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?
  ) {
    disconnect(peripheral.identifier)
  }

  func release(_ id: UUID) {
    guard let device = active.removeValue(forKey: id) else { return }
    connecting[id]?.fail(LightError.connection)
    writer.disconnect(id)
    if central.state == .poweredOn && (device.state == .connecting || device.state == .connected) {
      central.cancelPeripheralConnection(device)
    }
  }

  private func disconnect(_ id: UUID) {
    guard active.removeValue(forKey: id) != nil else { return }
    connecting[id]?.fail(LightError.connection)
    writer.disconnect(id)
    lost?(id.uuidString)
  }
}
