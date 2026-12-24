import CryptoKit
import Foundation

enum HashAlgorithm: String, CaseIterable, Codable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"

    func signature(of counter: Data, key: SymmetricKey) -> [UInt8] {
        switch self {
        case .sha1:
            Array(HMAC<Insecure.SHA1>.authenticationCode(for: counter, using: key))
        case .sha256:
            Array(HMAC<SHA256>.authenticationCode(for: counter, using: key))
        case .sha512:
            Array(HMAC<SHA512>.authenticationCode(for: counter, using: key))
        }
    }
}

struct CodeSettings: Equatable, Sendable {
    var algorithm: HashAlgorithm = .sha1
    var digits = 6
    var period = 30

    func window(at date: Date) -> CodeWindow {
        let seconds = max(0, date.timeIntervalSince1970)
        let step = UInt64(seconds / Double(period))
        let end = Date(timeIntervalSince1970: Double(step + 1) * Double(period))
        return CodeWindow(counter: step, expiration: end)
    }

    func code(secret: Data, counter: UInt64) -> String {
        let message = withUnsafeBytes(of: counter.bigEndian) { Data($0) }
        let hash = algorithm.signature(of: message, key: SymmetricKey(data: secret))
        let offset = Int(hash[hash.count - 1] & 0x0f)
        let binary = hash[offset..<(offset + 4)].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        let value = (binary & 0x7fff_ffff) % (digits == 8 ? 100_000_000 : 1_000_000)
        let number = String(value)
        return String(repeating: "0", count: digits - number.count) + number
    }
}

struct CodeWindow: Equatable, Sendable {
    let counter: UInt64
    let expiration: Date

    func remaining(at date: Date) -> Int {
        max(0, Int(ceil(expiration.timeIntervalSince(date))))
    }
}

enum SetupKey {
    static func decode(_ input: String) throws -> Data {
        guard input.utf8.count <= 2048 else { throw SetupError.invalidKey }
        let key = input.utf8.filter { ![9, 10, 13, 32, 45].contains($0) }
        let symbols = key.prefix { $0 != 61 }
        let padding = key.dropFirst(symbols.count)
        guard !symbols.isEmpty, [0, 2, 4, 5, 7].contains(symbols.count % 8),
            padding.isEmpty || (padding.allSatisfy { $0 == 61 } && padding.count < 7 && key.count % 8 == 0)
        else { throw SetupError.invalidKey }

        var decoded = Data()
        var bits = 0
        var buffer: UInt16 = 0
        for symbol in symbols {
            let value: UInt8
            switch symbol {
            case 65...90: value = symbol - 65
            case 97...122: value = symbol - 97
            case 50...55: value = symbol - 50 + 26
            default: throw SetupError.invalidKey
            }
            buffer = (buffer << 5) | UInt16(value)
            bits += 5
            if bits >= 8 {
                bits -= 8
                decoded.append(UInt8(truncatingIfNeeded: buffer >> bits))
            }
        }
        guard buffer & ((1 << bits) - 1) == 0 else { throw SetupError.invalidKey }
        return decoded
    }
}
