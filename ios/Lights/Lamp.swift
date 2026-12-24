import Foundation

struct LampState: Codable, Equatable {
  let id: String
  let name: String
  let family: String
  var power: Bool
  var color: Int
  var brightness: Double
  var temperature: Double

  var rgb: [UInt8] {
    [16, 8, 0].map { UInt8((color >> $0) & 255) }
  }

  var map: [String: Any] {
    [
      "id": id, "name": name, "family": family, "power": power, "color": color,
      "brightness": brightness, "temperature": temperature,
    ]
  }
}

enum LightError: String, LocalizedError {
  case bluetooth = "Turn on Bluetooth and allow access in Settings."
  case connection = "Could not reach this light. Check its power and distance."
  case unsupported = "This light does not expose a supported control service."
  case home = "Allow Home access in Settings and check your Apple Home."
  case invalidCode = "Invalid setup code. Check the label on the device."
  case busy = "Please wait for the previous command to finish."
  case inactive = "Choose a connected light in LED Remote."
  var errorDescription: String? { rawValue }
}
