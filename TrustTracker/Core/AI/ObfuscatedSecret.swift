import CryptoKit
import Foundation

enum ObfuscatedSecret {
    static func string(_ sealed: [UInt8], key: [UInt8], shift: UInt8) -> String {
        guard let box = try? AES.GCM.SealedBox(combined: Data(sealed)),
            let opened = try? AES.GCM.open(box, using: SymmetricKey(data: Data(key)))
        else { return "" }
        return String(decoding: opened.map { byte in
            if (65...90).contains(byte) { return (byte - 65 + 26 - shift) % 26 + 65 }
            if (97...122).contains(byte) { return (byte - 97 + 26 - shift) % 26 + 97 }
            return byte
        }, as: UTF8.self)
    }
}
