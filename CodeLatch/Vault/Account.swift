import Foundation
import SwiftData

@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var service: String
    var name: String
    var createdAt: Date
    private var algorithm: String
    private var digits: Int
    private var period: Int

    init(setup: AuthenticatorSetup) {
        id = UUID()
        service = setup.service.trimmed
        name = setup.name.trimmed
        createdAt = .now
        algorithm = setup.settings.algorithm.rawValue
        digits = setup.settings.digits
        period = setup.settings.period
    }

    var settings: CodeSettings {
        CodeSettings(algorithm: HashAlgorithm(rawValue: algorithm) ?? .sha1, digits: digits, period: period)
    }
}

@MainActor
enum AccountStore {
    static func add(_ setup: AuthenticatorSetup, in context: ModelContext) async throws {
        guard setup.isComplete else { throw SetupError.missingLabels }
        let secret = try SetupKey.decode(setup.setupKey)
        let account = Account(setup: setup)
        let id = account.id
        try await KeyVault.shared.insert(secret, for: id)
        do {
            context.insert(account)
            try context.save()
        } catch {
            context.rollback()
            try await KeyVault.shared.remove(id)
            throw error
        }
    }

    static func delete(_ account: Account, in context: ModelContext) async throws {
        let id = account.id
        let setup = AuthenticatorSetup(service: account.service, name: account.name, settings: account.settings)
        let createdAt = account.createdAt
        do {
            context.delete(account)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        do {
            try await KeyVault.shared.remove(id)
        } catch {
            let restored = Account(setup: setup)
            restored.id = id
            restored.createdAt = createdAt
            context.insert(restored)
            try context.save()
            throw error
        }
    }
}
