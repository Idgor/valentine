import Foundation
import SwiftData

@MainActor
final class AccountStore: ObservableObject {
    enum Status: Equatable {
        case disconnected, expired, sample, connected
    }

    enum Sync: Equatable {
        case idle, preparing, profile, verification, saving
        case followers(Int)
        case following(Int)
        case failed(String, String)

        func failure(_ detail: String) -> Sync {
            let title =
                switch self {
                case .profile: "Couldn’t load your profile"
                case .followers: "Couldn’t load your followers"
                case .following: "Couldn’t load who you follow"
                case .saving: "Couldn’t save your lists"
                default: "Couldn’t reach your account"
                }
            return .failed(title, detail)
        }
    }

    enum StoreError: Error {
        case noStore
    }

    @Published private(set) var status: Status
    @Published private(set) var sync: Sync = .idle
    @Published var showConnect = false
    @Published private(set) var pendingProfile: ConnectedProfile?
    private var profile: ConnectedProfile?
    private var people: [StoredMember] = []
    private var days: [StoredDay] = []
    private var operation: Task<Void, Never>?
    private var ownerID: String?

    let session = InstagramSession()
    private let container: ModelContainer?
    private var context: ModelContext?
    private static let modeKey = "dataMode"

    init() {
        container = try? ModelContainer(for: StoredAccount.self, StoredMember.self, StoredDay.self)
        context = container.map { ModelContext($0) }
        let restoreAccount = UserDefaults.standard.string(forKey: Self.modeKey) == "account"
        let owner = restoreAccount ? SessionVault.load()?.userID : nil
        ownerID = owner
        status = owner == nil ? .disconnected : .connected
        loadFromStore()
    }

    func useSample() {
        status = .sample
        UserDefaults.standard.removeObject(forKey: Self.modeKey)
        showConnect = false
    }

    func beginSignIn() {
        showConnect = true
    }

    func refresh() {
        guard status == .connected else { return }
        switch sync {
        case .idle, .failed, .verification: break
        default: return
        }
        guard let saved = SessionVault.load(), saved.userID == ownerID else {
            requireSignIn()
            return
        }
        sync = .preparing
        operation = Task {
            if session.webView == nil { await session.restore(saved) }
            guard !Task.isCancelled else { return }
            guard let current = await validate() else { return }
            await download(current)
        }
    }

    private func validate() async -> SavedSession? {
        let result = await session.validate()
        guard !Task.isCancelled else { return nil }
        switch result {
        case .valid(let current) where current.userID == ownerID: return current
        case .signedOut, .valid: requireSignIn()
        case .verification: sync = .verification
        case .unavailable: sync = sync.failure("Check your connection and try again.")
        }
        return nil
    }

    private func requireSignIn() {
        session.signOut()
        ownerID = nil
        pendingProfile = nil
        sync = .idle
        showConnect = false
        status = .expired
    }

    func completeSignIn(_ saved: SavedSession) {
        operation?.cancel()
        ownerID = saved.userID
        pendingProfile = nil
        loadFromStore()
        UserDefaults.standard.set("account", forKey: Self.modeKey)
        sync = .profile
        showConnect = false
        status = .connected
        operation = Task { await download(saved) }
    }

    private func download(_ saved: SavedSession) async {
        guard !Task.isCancelled else { return }
        let client = InstagramWebClient(session: session)
        do {
            sync = .profile
            var me = try await client.profile(userID: saved.userID)
            try await confirmOwner(saved.userID)
            pendingProfile = me
            sync = .followers(0)
            let followers = try await client.people(.followers, userID: me.userID, username: me.username) { count in
                self.sync = .followers(count)
            }
            sync = .following(0)
            let following = try await client.people(.following, userID: me.userID, username: me.username) { count in
                self.sync = .following(count)
            }
            sync = .saving
            let current = try await confirmOwner(me.userID)
            try SessionVault.save(
                SavedSession(
                    userID: current.userID, username: me.username, cookies: current.cookies, savedAt: Date()))
            me.followerCount = followers.count
            me.followingCount = following.count
            me.lastSync = Date()
            try persist(profile: me, followers: followers, following: following)
            pendingProfile = nil
            sync = .idle
        } catch {
            guard !Task.isCancelled else { return }
            if let failure = error as? InstagramWebClient.Failure {
                switch failure {
                case .verification, .authentication:
                    if InstagramSession.page(at: session.webView?.url) == .verification {
                        sync = .verification
                    } else if await validate() != nil {
                        sync = sync.failure("Confirm your account with the service, then try again.")
                    }
                default: sync = sync.failure(failure.localizedDescription)
                }
            } else if sync == .saving {
                context?.rollback()
                sync = sync.failure("Check the available storage on this iPhone and try again.")
            } else {
                sync = sync.failure("The data couldn’t be read. Try again later.")
            }
        }
    }

    @discardableResult
    private func confirmOwner(_ userID: String) async throws -> SavedSession {
        let current = InstagramSession.session(from: await session.readCookies())
        try Task.checkCancellation()
        guard let current, current.userID == userID, ownerID == userID else {
            throw InstagramWebClient.Failure.authentication
        }
        return current
    }

    func signOut() async {
        operation?.cancel()
        session.signOut()
        if let context {
            let accounts = (try? context.fetch(FetchDescriptor<StoredAccount>())) ?? []
            for account in accounts { context.delete(account) }
            try? context.save()
        }
        ownerID = nil
        pendingProfile = nil
        profile = nil
        people = []
        days = []
        sync = .idle
        status = .disconnected
        UserDefaults.standard.removeObject(forKey: Self.modeKey)
        showConnect = false
    }

    func feed(for period: AudiencePeriod) -> AudienceFeed? {
        if status == .sample { return .demo(period: period) }
        guard status == .connected, let profile, profile.userID == ownerID else { return nil }
        let lists: [AudienceMetric: [AudienceFeed.Person]] = [
            .notFollowing: people.filter { $0.isFollowing && !$0.isFollower }.map(\.person),
            .mutual: people.filter { $0.isFollowing && $0.isFollower }.map(\.person),
            .notFollowed: people.filter { $0.isFollower && !$0.isFollowing }.map(\.person),
        ]
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let recorded = Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
        let series = (0..<period.rawValue).reversed().map { offset -> AudienceFeed.Day in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            return AudienceFeed.Day(
                date: date, gained: recorded[date]?.gained ?? 0, lost: recorded[date]?.lost ?? 0)
        }
        return AudienceFeed(
            username: profile.username, avatar: .remote(profile.avatarURL), isDemo: false, period: period,
            lastSync: profile.lastSync, counts: lists.mapValues(\.count), members: lists, days: series)
    }

    private func loadFromStore() {
        profile = nil
        people = []
        days = []
        guard let context, let ownerID else { return }
        let descriptor = FetchDescriptor<StoredAccount>(predicate: #Predicate { $0.userID == ownerID })
        guard let account = (try? context.fetch(descriptor))?.first else { return }
        profile = account.profile
        people = account.members.sorted { $0.username.lowercased() < $1.username.lowercased() }
        days = account.days.sorted { $0.day < $1.day }
    }

    private func persist(
        profile me: ConnectedProfile, followers: [AudienceFeed.Person], following: [AudienceFeed.Person]
    ) throws {
        guard let context else { throw StoreError.noStore }
        let existing = try context.fetch(FetchDescriptor<StoredAccount>()).first
        let previousFollowers = Set(existing?.members.filter(\.isFollower).map(\.memberID) ?? [])
        let followerIDs = Set(followers.map(\.id))
        let followingIDs = Set(following.map(\.id))
        let gained = followerIDs.subtracting(previousFollowers).count
        let lost = previousFollowers.subtracting(followerIDs).count

        let account: StoredAccount
        if let existing, existing.userID == me.userID {
            account = existing
        } else {
            if let existing { context.delete(existing) }
            account = StoredAccount(
                userID: me.userID, username: me.username, fullName: me.fullName,
                avatarURL: me.avatarURL?.absoluteString,
                followerCount: me.followerCount, followingCount: me.followingCount, lastSync: me.lastSync)
            context.insert(account)
        }
        account.username = me.username
        account.fullName = me.fullName ?? ""
        account.avatarURL = me.avatarURL?.absoluteString ?? ""
        account.followerCount = me.followerCount
        account.followingCount = me.followingCount
        account.lastSync = me.lastSync
        for member in account.members { context.delete(member) }

        var seen = Set<String>()
        for person in followers + following where seen.insert(person.id).inserted {
            context.insert(
                StoredMember(
                    owner: account, id: person.id, username: person.username, fullName: person.name,
                    avatarURL: person.avatar?.absoluteString, isFollower: followerIDs.contains(person.id),
                    isFollowing: followingIDs.contains(person.id)))
        }

        if existing?.userID == me.userID {
            let today = Calendar.current.startOfDay(for: Date())
            if let day = account.days.first(where: { $0.day == today }) {
                day.gained += gained
                day.lost += lost
            } else {
                context.insert(StoredDay(owner: account, day: today, gained: gained, lost: lost))
            }
        }
        try context.save()
        loadFromStore()
    }
}
