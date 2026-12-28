import CryptoKit
import Foundation
import Security

/// The app-wide token of every call to the app server, as in backwhen-app: a JWT the app signs itself with the
/// app key (HS512, `sub` and a short `exp`). It says the call comes from the app; `X-User-Id` says who the user is.
struct JWTSigner: Sendable {
    var secret = AppConfig.signingSecret
    var subject = AppConfig.jwtSubject
    var lifetime = AppConfig.jwtLifetime

    func token(at date: Date = Date()) throws -> String {
        guard !secret.isEmpty else { throw Issue.configuration }
        let header = try JSONSerialization.data(withJSONObject: ["typ": "JWT", "alg": "HS512"], options: [.sortedKeys])
        let claims = try JSONSerialization.data(withJSONObject: [
            "sub": subject,
            "iat": Int(date.timeIntervalSince1970),
            "exp": Int(date.timeIntervalSince1970 + lifetime)
        ], options: [.sortedKeys])
        let message = Self.encode(header) + "." + Self.encode(claims)
        let signature = HMAC<SHA512>.authenticationCode(for: Data(message.utf8),
                                                        using: SymmetricKey(data: Data(secret.utf8)))
        return message + "." + Self.encode(Data(signature))
    }

    static func encode(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "=", with: "")
            .replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "+", with: "-")
    }
}

/// This install's user, kept in the Keychain per environment, so a reinstall keeps the user: the `uuid` from
/// POST /v1/users, and the secret that proves the user is ours (`X-User-Token`). The app makes the secret; the server
/// keeps only its hash, so a lost secret can't be recovered: it is never overwritten or deleted.
struct InstallationStore: Sendable {
    var service = "dev.parla.nuancelive." + AppConfig.environment
    var key = "user"

    private func attributes(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: false]
    }

    /// Nil when there is none. Throws when the Keychain can't tell, e.g. before the first unlock.
    private func text(_ account: String) throws -> String? {
        var query = attributes(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &result) {
        case errSecSuccess:
            guard let data = result as? Data, let value = String(data: data, encoding: .utf8),
                  !value.isEmpty else { throw Issue.storage }
            return value
        case errSecItemNotFound: return nil
        default: throw Issue.storage
        }
    }

    private func add(_ text: String, _ account: String) throws {
        var query = attributes(account)
        query[kSecValueData as String] = Data(text.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else { throw Issue.storage }
    }

    // A locked or corrupt item must never lead to replacing a paying user's account.
    func read() throws -> UUID? {
        guard let value = try text(key) else { return nil }
        guard let id = UUID(uuidString: value) else { throw Issue.storage }
        return id
    }

    func write(_ id: UUID) throws {
        let text = id.uuidString.lowercased()
        let status = SecItemUpdate(attributes(key) as CFDictionary, [kSecValueData as String: Data(text.utf8)] as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw Issue.storage }
        try add(text, key)
    }

    /// The user's secret: 32 random bytes, made once, before the user is created.
    func secret() throws -> String {
        if let known = try text(key + ".secret") { return known }
        let made = JWTSigner.encode(SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
        try add(made, key + ".secret")
        return made
    }

    /// For tests: a real install keeps both.
    func delete() {
        SecItemDelete(attributes(key) as CFDictionary)
        SecItemDelete(attributes(key + ".secret") as CFDictionary)
    }
}

/// POST /v1/users and PUT /v1/users/{uuid}: the user of this install on the app server.
struct InstallationClient: Sendable {
    var baseURL = AppConfig.baseURL
    var signer = JWTSigner()
    var http = HTTPClient()
    var secret: String?

    private var headers: [String: String] { secret.map { ["X-User-Token": $0] } ?? [:] }

    struct User: Decodable, Sendable {
        let uuid: UUID
    }

    func create() async throws -> UUID {
        let token = try signer.token()
        let data = try body()
        let user: User = try await http.request(baseURL.appending(path: "v1/users"), bearer: token, body: data,
                                                headers: headers)
        return user.uuid
    }

    /// The app version on every launch; `qonversionID` once the Qonversion SDK has it (its `userInfo`). Purchases
    /// are credited on the server to the user with that Qonversion ID.
    func update(_ id: UUID, qonversionID: String? = nil) async throws {
        let token = try signer.token()
        let data = try body(qonversionID: qonversionID)
        let url = baseURL.appending(path: "v1/users/" + id.uuidString.lowercased())
        let _: User = try await http.request(url, bearer: token, method: "PUT", body: data, headers: headers)
    }

    private func body(qonversionID: String? = nil) throws -> Data {
        var fields = ["app_version": AppConfig.appVersion]
        if let qonversionID, !qonversionID.isEmpty { fields["qonversion_id"] = qonversionID }
        return try JSONSerialization.data(withJSONObject: fields)
    }
}

enum Installation {
    /// The user of this install: the stored one (its app version is sent on every launch), or a new one when there
    /// is none or the server doesn't know it. Without a network a stored user is still used, so the app can show
    /// its own "try again" screen; a first launch needs the server.
    static func user(store: InstallationStore = InstallationStore(), users: InstallationClient = InstallationClient()) async throws -> UUID {
        var users = users
        let storedID = try store.read()
        users.secret = try store.secret()
        if let id = storedID {
            do {
                try await users.update(id)
                return id
            } catch let failure as ServiceFailure where failure.status == 404 || failure.code == "unknown_user" {
                // The server lost this user (e.g. stage was reset): start over below.
            } catch let failure as ServiceFailure where failure.code == "invalid_user_token" {
                throw Issue.invalidSecret  // never a new user on our own: this one may have paid minutes
            } catch let failure as ServiceFailure where failure.status == 401 {
                throw Issue.configuration
            } catch {
                return id
            }
        }
        let id: UUID
        do {
            id = try await users.create()
        } catch let failure as ServiceFailure where failure.status == 401 {
            throw Issue.configuration
        }
        try store.write(id)
        return id
    }

    /// Tell the server this install's Qonversion ID (call it once the Qonversion SDK is launched and has the
    /// user): Qonversion's webhooks name the user by it. Also give the SDK our id as its custom user id
    /// (`InstallationStore().read()`). Safe to repeat.
    static func report(qonversionID: String, store: InstallationStore = InstallationStore(),
                       client: InstallationClient = InstallationClient()) async throws {
        guard let id = try store.read() else { return }
        var client = client
        client.secret = try store.secret()
        try await client.update(id, qonversionID: qonversionID)
    }

    /// The user client of this install's user.
    static func connect() async throws -> UserClient {
        guard AppConfig.isConfigured else { throw Issue.configuration }
        let id = try await user()
        return try UserClient(baseURL: AppConfig.baseURL, userID: id, secret: InstallationStore().secret())
    }
}

extension Issue {
    static let invalidSecret = Issue("Couldn’t verify your account", "This iPhone can’t open your account. Contact us so we can help you get your minutes back.")
    static let storage = Issue("Couldn’t save your account", "Nuance couldn’t use the Keychain. Restart the app and try again.")
}
