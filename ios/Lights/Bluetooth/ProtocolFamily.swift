import CoreBluetooth
import Foundation

struct Packet {
  let target: CBUUID
  let data: Data
}

enum ProtocolFamily: String, CaseIterable {
  case govee = "Govee"
  case blk = "Blk"
  case sengled = "Sengled"
  case triones = "Triones"
  case zengge = "Zengge"

  private var identifiers: (String, String) {
    switch self {
    case .govee:
      return ("00010203-0405-0607-0809-0A0B0C0D1910", "00010203-0405-0607-0809-0A0B0C0D2B11")
    case .blk: return ("FFF0", "FFF3")
    case .sengled:
      return ("00010203-0405-0607-0809-0A0B0C0D1912", "00010203-0405-0607-0809-0A0B0C0D2B12")
    case .triones: return ("FFD5", "FFD9")
    case .zengge: return ("FFFF", "FF01")
    }
  }
  var service: CBUUID { CBUUID(string: identifiers.0) }
  var writeID: CBUUID { CBUUID(string: identifiers.1) }

  func matches(_ candidate: CBService) -> Bool {
    guard candidate.uuid == service, let attributes = candidate.characteristics else {
      return false
    }
    return attributes.contains {
      $0.uuid == writeID && !$0.properties.intersection([.write, .writeWithoutResponse]).isEmpty
    }
  }

  func commands(for lamp: LampState, after last: LampState?) -> [Packet] {
    let on: UInt8 = lamp.power ? 1 : 0
    let level = UInt8((lamp.brightness * 100).rounded())
    let scaled = UInt8((lamp.brightness * 255).rounded())
    let rgb = lamp.rgb
    let dimmed = rgb.map { UInt8((Double($0) * lamp.brightness).rounded()) }
    let switching = last?.power != lamp.power
    let color = lamp.power && (switching || lamp.color != last?.color)
    let brightness = lamp.power && (switching || lamp.brightness != last?.brightness)
    var packets = [Packet]()
    func send(_ bytes: [UInt8]) {
      packets.append(Packet(target: writeID, data: Data(bytes)))
    }
    switch self {
    case .blk:
      if switching { send([0x7E, 0, 4, lamp.power ? 0xF0 : 0, 0, on, 255, 0, 0xEF]) }
      if color { send([0x7E, 7, 5, 3] + rgb + [0x10, 0xEF]) }
      if brightness { send([0x7E, 0, 1, level, 0, 0, 0, 0, 0xEF]) }
    case .govee, .sengled:
      func frame(_ body: [UInt8]) -> [UInt8] {
        body + Array(repeating: 0, count: 19 - body.count) + [body.reduce(0, ^)]
      }
      if switching { send(frame([0x33, 1, on])) }
      if color { send(frame([0x33, 5, 13] + rgb)) }
      if brightness { send(frame([0x33, 4, scaled])) }
    case .triones:
      if switching { send([0xCC, lamp.power ? 0x23 : 0x24, 0x33]) }
      if color || brightness { send([0x56] + dimmed + [1, 0xF0, 0xAA]) }
    case .zengge:
      if switching {
        send([
          0, 0x1D, 0x80, 0, 0, 13, 14, 11, 0x3B, lamp.power ? 0x23 : 0x24, 0, 0, 0, 0, 0, 0, 0,
          0x32, 0, 0, 0x90,
        ])
      }
      if color || brightness {
        let prefix: [UInt8] = [0, color ? 0x28 : 0xAD, 0x80, 0, 0, 8, 9, 11, 0x31]
        send(prefix + dimmed + [0, 0, 15, color ? 0x3F : 0x40])
      }
    }
    return packets
  }
}
