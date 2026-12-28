import Foundation
@preconcurrency import Qonversion

@MainActor
protocol BillingProvider {
    func load() async throws -> [String: String]
    func diagnostic(for key: String) -> String?
    func purchase(_ item: StoreItem) async -> Billing.Outcome
    func restore() async throws -> Bool
}

extension BillingProvider {
    func diagnostic(for key: String) -> String? { nil }
}

/// The SDK processes payments. Only the authenticated Parla server awards time.
@MainActor
final class Billing: BillingProvider {
    enum Outcome { case purchased, cancelled, pending, failed, alreadyActive, awaitingPremium }
    static let premiumID = "premium"
    private static var owner: UUID?
    private let userID: UUID
    private let secret: String?
    private var linked = false
    private var catalog: [String: Qonversion.Product] = [:]

    init?(api: (any UserAPI)?) {
        guard let api = api as? UserClient, let key = AppConfig.qonversionKey else { return nil }
        guard Self.owner == nil || Self.owner == api.userID else { return nil }
        userID = api.userID
        secret = api.secret
        if Self.owner == nil {
            let config = Qonversion.Configuration(projectKey: key, launchMode: .subscriptionManagement)
            #if DEBUG
            config.setEnvironment(.sandbox)
            #else
            config.setEnvironment(.production)
            #endif
            Qonversion.initWithConfig(config)
            Self.owner = userID
        }
    }

    private func link() async throws {
        guard !linked else { return }
        let sdk = Qonversion.shared()
        sdk.setUserProperty(.userID, value: userID.uuidString.lowercased())
        let id: String = try await withCheckedThrowingContinuation { continuation in
            sdk.userInfo { user, error in
                guard error == nil, let id = user?.qonversionId, !id.isEmpty else {
                    continuation.resume(throwing: error ?? Issue.configuration)
                    return
                }
                continuation.resume(returning: id)
            }
        }
        try await InstallationClient(secret: secret).update(userID, qonversionID: id)
        linked = true
    }

    private var diagnostics: [String: String] = [:]
    func diagnostic(for key: String) -> String? { diagnostics[key] }

    static func isWeekly(unit: Qonversion.SubscriptionPeriodUnit, count: UInt) -> Bool {
        (unit == .week && count == 1) || (unit == .day && count == 7)
    }

    private static func rejection(_ product: Qonversion.Product, for offer: Offer) -> String? {
        guard product.storeID == offer.id else {
            return "Expected \(offer.id), received \(product.storeID)."
        }
        guard !product.prettyPrice.isEmpty else { return "The product has no localized price." }
        switch offer {
        case .subscription(.weekly):
            guard let period = product.subscriptionPeriod else { return "Subscription period missing." }
            guard isWeekly(unit: period.unit, count: period.unitCount) else {
                return "Expected one week. Received \(period.unitCount) units (unit code \(period.unit.rawValue))."
            }
        case .pack(.thirty):
            guard product.type == .oneTime else { return "Expected a one-time purchase." }
        default: return "Unsupported product."
        }
        return nil
    }

    func load() async throws -> [String: String] {
        diagnostics.removeAll()
        try await link()
        let products = try await Qonversion.shared().products()
        catalog.removeAll()
        for offer in Offer.catalog {
            guard let key = offer.qonversionID else { continue }
            if let product = products.values.first(where: { $0.qonversionID == key }) {
                if let reason = Self.rejection(product, for: offer) {
                    diagnostics[key] = reason
                } else {
                    catalog[key] = product
                }
                #if DEBUG
                let period = product.subscriptionPeriod.map { "\($0.unitCount) × unit \($0.unit.rawValue)" } ?? "none"
                print("[Qonversion] \(key) id=\(product.storeID) price=\(product.prettyPrice) period=\(period) \(diagnostics[key] ?? "OK")")
                #endif
            } else {
                let found = products.values.first { $0.storeID == offer.id }
                diagnostics[key] = found.map { "Product ID in Qonversion is \($0.qonversionID)." } ?? "Product missing from Qonversion catalog."
                #if DEBUG
                print("[Qonversion] \(key) \(diagnostics[key] ?? "")")
                #endif
            }
        }
        return catalog.mapValues { $0.prettyPrice }
    }

    private func product(for item: StoreItem) -> Qonversion.Product? {
        guard let offer = item.storefrontOffer, let key = offer.qonversionID,
              let product = catalog[key], product.storeID == offer.id else { return nil }
        return product
    }

    func purchase(_ item: StoreItem) async -> Outcome {
        guard linked, let product = product(for: item) else { return .failed }
        let subscription = item.pass == .weekly
        if subscription {
            do {
                let current = try await Qonversion.shared().checkEntitlements()
                if current[Self.premiumID]?.isActive == true { return .alreadyActive }
            } catch { return .failed }
        }
        let premium = Self.premiumID
        return await withCheckedContinuation { continuation in
            Qonversion.shared().purchase(product) { result in
                if result.isCanceledByUser { continuation.resume(returning: .cancelled) }
                else if result.isPending { continuation.resume(returning: .pending) }
                else if !result.isSuccessful { continuation.resume(returning: .failed) }
                else if subscription && result.entitlements?[premium]?.isActive != true {
                    continuation.resume(returning: .awaitingPremium)
                } else { continuation.resume(returning: .purchased) }
            }
        }
    }

    func restore() async throws -> Bool {
        try await link()
        let restored = try await Qonversion.shared().restore()
        return restored[Self.premiumID]?.isActive == true
    }
}
