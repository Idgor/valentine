import Foundation
import Observation

/// Only immutable snapshots from the authenticated backend can change funds.
/// The one piece of durable call state is a non-secret request UUID, per user.
@MainActor @Observable
final class ManagedUser {
    let api: any UserAPI
    private let defaults: UserDefaults
    private let pendingKey: String
    private(set) var state: UserState?
    private(set) var problem: Issue?
    private(set) var syncing = false
    private(set) var pending: UUID?
    /// The pending call is over, and the server is waiting to learn how long it lasted: in how many seconds to ask
    /// again. The app stays usable, but no new call starts.
    private(set) var settling: Int?
    private var active: UUID?
    private var updatedAt: ContinuousClock.Instant?

    init(api: any UserAPI, defaults: UserDefaults) {
        self.api = api
        self.defaults = defaults
        pendingKey = "parla.pending." + api.userID.uuidString
        pending = defaults.string(forKey: pendingKey).flatMap(UUID.init(uuidString:))
    }

    var ready: Bool {
        guard let state, let updatedAt, problem == nil, pending == nil else { return false }
        let periodEnded = state.balance.plan.map { Date().timeIntervalSince1970 >= Double($0.nextChangeAt) } ?? false
        return !periodEnded && updatedAt.duration(to: .now) < .seconds(state.policy.refreshSeconds)
    }

    var nextRefresh: TimeInterval {
        if let settling { return Double(settling) }
        guard let state, let updatedAt, problem == nil else { return 15 }
        let age = updatedAt.duration(to: .now).components
        var delay = Double(state.policy.refreshSeconds) - Double(age.seconds) - Double(age.attoseconds) / 1e18
        if let plan = state.balance.plan {
            delay = min(delay, Double(plan.nextChangeAt) - Date().timeIntervalSince1970)
        }
        return max(1, delay)
    }

    func apply(_ value: UserState) throws {
        try value.validate(owner: api.userID)
        if let state {
            guard value.revision >= state.revision,
                  value.revision != state.revision || value == state else { throw Issue.invalidState }
        }
        let build = Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "") ?? 0
        if let minimum = value.policy.minimumBuild, build < minimum {
            throw Issue("Update required", "Install the latest version of Nuance to continue.")
        }
        if let plan = value.balance.plan, Double(plan.nextChangeAt) <= Date().timeIntervalSince1970 {
            throw Issue.invalidState
        }
        state = value
        updatedAt = .now
        problem = nil
    }

    /// The backend guarantees that finish is idempotent even if the original
    /// POST timed out. A failed finish remains pending across app launches.
    func refresh() async {
        guard !syncing, active == nil else { return }
        syncing = true
        defer { syncing = false }
        let before = state?.revision
        do {
            if let pending {
                let value: UserState
                do {
                    value = try await api.finish(pending)
                } catch let wait as Settling {
                    settling = min(30, max(1, wait.retryAfter))
                    let current = try await api.state()
                    if let state, current.revision < state.revision { return }
                    try apply(current)
                    return
                }
                try apply(value)
                defaults.removeObject(forKey: pendingKey)
                self.pending = nil
                settling = nil
            } else {
                let value = try await api.state()
                guard active == nil, pending == nil else { return }
                if let state, value.revision < state.revision, before != state.revision { return }
                try apply(value)
            }
        } catch {
            if error is CancellationError || Task.isCancelled { return }
            if before == state?.revision || pending != nil { problem = error as? Issue ?? .sync }
        }
    }

    func open(id: UUID, plan: ConversationPlan) async throws -> CallGrant {
        try await open(id: id, plan: plan) { [api] request in
            let grant = try await api.reserve(request)
            try grant.validate(owner: api.userID, request: request)
            return grant
        }
    }

    func openVoice(id: UUID, plan: ConversationPlan) async throws -> VoiceGrant {
        guard state?.policy.voice == true else { throw Issue.paused }
        return try await open(id: id, plan: plan) { [api] request in
            let grant = try await api.reserveVoice(request)
            try grant.validate(owner: api.userID, request: request)
            return grant
        }
    }

    /// Video or voice, one call at a time: both use the same reservation and the same pending UUID.
    private func open<Grant: Sendable>(id: UUID, plan: ConversationPlan,
                                       reserve: (CallRequest) async throws -> Grant) async throws -> Grant {
        guard let state, ready, !syncing, active == nil, state.policy.callsEnabled,
              plan.seconds > 0, plan.seconds <= min(state.policy.maxCallSeconds, state.balance.total),
              plan.topic == nil || state.policy.topics.contains(where: { $0.id == plan.topic }) else {
            throw Issue.paused
        }
        let request = CallRequest(requestID: id, revision: state.revision, plan: plan,
                                  timezone: TimeZone.current.identifier)
        pending = id
        active = id
        defaults.set(id.uuidString, forKey: pendingKey)
        do {
            return try await reserve(request)
        } catch {
            // Network errors do not tell us if the server created the conversation.
            await close(id: id)
            throw error
        }
    }

    func close(id: UUID) async {
        guard active == id else { return }
        active = nil
        await refresh()
    }
}
