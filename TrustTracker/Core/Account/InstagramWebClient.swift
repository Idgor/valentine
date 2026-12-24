import Foundation
import WebKit

struct ConnectedProfile: Equatable {
    let userID: String
    var username: String
    var fullName: String?
    var avatarURL: URL?
    var followerCount: Int
    var followingCount: Int
    var lastSync: Date
}

struct FriendshipsPage: Decodable {
    struct User: Decodable {
        let identifier: String
        let username: String
        let fullName: String?
        let avatar: String?

        private enum CodingKeys: String, CodingKey {
            case identifier = "id"
            case pk, username
            case fullName = "full_name"
            case avatar = "profile_pic_url"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let string = try? container.decode(String.self, forKey: .identifier) {
                identifier = string
            } else if let number = try? container.decode(Int64.self, forKey: .identifier) {
                identifier = String(number)
            } else if let string = try? container.decode(String.self, forKey: .pk) {
                identifier = string
            } else if let number = try? container.decode(Int64.self, forKey: .pk) {
                identifier = String(number)
            } else {
                identifier = ""
            }
            username = try container.decode(String.self, forKey: .username)
            fullName = try? container.decode(String.self, forKey: .fullName)
            avatar = try? container.decode(String.self, forKey: .avatar)
        }

        var person: AudienceFeed.Person {
            AudienceFeed.Person(
                id: identifier, username: username, name: fullName,
                avatar: avatar.flatMap(URL.init(string:)))
        }
    }

    let users: [User]
    let nextMaxID: String?
    let hasMore: Bool?

    private enum CodingKeys: String, CodingKey {
        case users
        case nextMaxID = "next_max_id"
        case hasMore = "has_more"
    }
}

@MainActor
final class InstagramWebClient {
    enum Failure: LocalizedError {
        case verification, authentication, unavailable, unreadable, webPage, incomplete
        case http(Int)

        var errorDescription: String? {
            switch self {
            case .verification: "Complete the verification to update your lists."
            case .authentication: "The service asked you to confirm your sign-in."
            case .unavailable: "Check your connection and try again."
            case .unreadable: "The service didn’t provide the expected data. Try again later."
            case .webPage: "The service didn’t return the list. Try again later."
            case .incomplete: "The list was incomplete. Try again later."
            case .http(429): "The service is limiting requests. Please wait before trying again."
            case .http(let code): "The service couldn’t complete the request (HTTP \(code))."
            }
        }
    }

    enum ListKind: String {
        case followers, following

        var path: String { rawValue }
        var count: Int { self == .followers ? 12 : 25 }
    }

    private let session: InstagramSession
    static let listPageLimit = 800

    init(session: InstagramSession) {
        self.session = session
    }

    func profile(userID: String) async throws -> ConnectedProfile {
        guard let view = session.webView else { throw Failure.unavailable }
        for delay in [0, 350, 750, 1500] {
            if delay > 0 { try await Task.sleep(for: .milliseconds(delay)) }
            try Task.checkCancellation()
            try checkPage(view)
            guard InstagramSession.page(at: view.url) == .account else { throw Failure.unreadable }
            let record = try await view.callAsyncJavaScript(
                Self.accountFields, arguments: ["owner": userID], contentWorld: .defaultClient)
            try checkPage(view)
            guard InstagramSession.page(at: view.url) == .account else { throw Failure.unreadable }
            guard let fields = record as? [String: String], let username = fields["username"] else {
                continue
            }
            let avatar = fields["avatar"].flatMap(URL.init(string:))
            return ConnectedProfile(
                userID: userID, username: username, fullName: fields["name"],
                avatarURL: avatar?.scheme == "https" ? avatar : nil,
                followerCount: 0, followingCount: 0, lastSync: Date())
        }
        throw Failure.unreadable
    }

    private func checkPage(_ view: WKWebView) throws {
        guard view === session.webView, let url = view.url, url.scheme == "https",
            url.host == InstagramSession.editURL.host
        else { throw Failure.unavailable }
        switch InstagramSession.page(at: url) {
        case .verification: throw Failure.verification
        case .login: throw Failure.authentication
        case .landing, .account, .unknown: break
        }
    }

    private static let accountFields = ScriptVault.accountFields

    func people(
        _ kind: ListKind, userID: String, username: String, update: @escaping @MainActor (Int) -> Void
    ) async throws -> [AudienceFeed.Person] {
        guard let view = session.webView,
            let url = URL(string: "https://www.instagram.com/\(username)/\(kind.path)/")
        else { throw Failure.unavailable }
        let loaded = await session.loadAndWait(url: url, timeout: 20)
        try checkPage(view)
        guard loaded else { throw Failure.unavailable }
        var people: [AudienceFeed.Person] = []
        var seen = Set<String>()
        var cursors = Set<String>()
        var cursor: String?
        for _ in 0..<Self.listPageLimit {
            try Task.checkCancellation()
            try checkPage(view)
            let data = try await run(get(list: kind, userID: userID, cursor: cursor), in: view)
            try Task.checkCancellation()
            try checkPage(view)
            let page = try JSONDecoder().decode(FriendshipsPage.self, from: data)
            for user in page.users where seen.insert(user.identifier).inserted {
                guard !user.identifier.isEmpty else { throw Failure.incomplete }
                people.append(user.person)
            }
            update(people.count)
            if page.hasMore == false { return people }
            guard let next = page.nextMaxID, !next.isEmpty else {
                if page.hasMore == true { throw Failure.incomplete }
                return people
            }
            guard cursors.insert(next).inserted else { throw Failure.incomplete }
            cursor = next
        }
        throw Failure.incomplete
    }

    private func get(list: ListKind, userID: String, cursor: String?) -> String {
        var address =
            "https://www.instagram.com/api/v1/friendships/\(userID)/\(list.path)/?count=\(list.count)"
        if let cursor {
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
            address +=
                "&max_id=" + (cursor.addingPercentEncoding(withAllowedCharacters: allowed) ?? cursor)
        }
        if list == .followers { address += "&search_surface=follow_list_page" }
        return ScriptVault.request(address: address)
    }

    private func run(_ body: String, in view: WKWebView) async throws -> Data {
        let script = ScriptVault.runner(body: body)
        guard let raw = try await view.callAsyncJavaScript(script, contentWorld: .page) as? String
        else {
            throw Failure.unreadable
        }
        let data = Data(raw.utf8)
        guard let result = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Failure.unreadable
        }
        switch result["__failure"] as? String {
        case "network": throw Failure.unavailable
        case "webPage": throw Failure.webPage
        case "incomplete": throw Failure.incomplete
        case "authentication": throw Failure.authentication
        case "verification": throw Failure.verification
        case .some: throw Failure.unreadable
        case nil: break
        }
        if let status = result["__httpError"] as? Int { throw Failure.http(status) }
        return data
    }

    nonisolated static let prelude = ScriptVault.prelude
}
