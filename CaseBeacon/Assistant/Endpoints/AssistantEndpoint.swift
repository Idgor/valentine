import CryptoKit
import Foundation

nonisolated enum AssistantEndpoint: String {
    case question
    case access

    func open() throws -> URL {
        guard let identifier = Bundle.main.bundleIdentifier else { throw AssistantFailure.configuration }
        let scope = Data("\(identifier):\(rawValue)".utf8)
        let key = SymmetricKey(data: SHA256.hash(data: scope))
        guard let bytes = Data(base64Encoded: fragments.joined()),
            let box = try? AES.GCM.SealedBox(combined: bytes),
            let plain = try? AES.GCM.open(box, using: key, authenticating: scope),
            let address = String(data: plain, encoding: .utf8),
            let url = URL(string: address), url.scheme == "https", url.host != nil, !url.path.isEmpty
        else { throw AssistantFailure.configuration }
        return url
    }

    private var fragments: [String] {
        switch self {
        case .question:
            [
                "dJSpKmghIoc+UmW2RLXY",
                "NwgvkFOUAJAXF2JBmX40",
                "V4bMYG0jIc+lhXXMA2Yk",
                "RttzBgiQst2N36Q7j/st",
                "3oKPH9ii78pPhfUVxAx1",
            ]
        case .access:
            [
                "gRnTusyK+Tfxtsqw8TWGukSbZxE9oTu4c1w8wJZcX",
                "HEN9xzP43shrQi1lqQXT0Ov2IYkW19b2sUhNeHdST",
                "LYJDfzIPud66yzh9hwPNhmN3tuyCzlgq7NXsxp6Zh",
                "B7/TytRG4y28cE8GAyhqeEJE262MYh9eU9ywdEkXw",
                "NmuQ8ltzM2GPP3OzB9abIL9O0EiABewxWu7uw/Y=",
            ]
        }
    }
}
