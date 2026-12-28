import Foundation

/// Where the app's server is and how the app signs its calls to it, as in our other apps (backwhen-app).
/// Debug builds talk to stage, Release builds to prod.
enum AppConfig {
    static let appStoreURL = URL(string: "https://apps.apple.com/app/id6849797654")!
    static let reviewURL = appStoreURL.appending(queryItems: [URLQueryItem(name: "action", value: "write-review")])
    static let privacyURL = URL(string: "https://nuancelabs.online/privacy")!
    static let termsURL = URL(string: "https://nuancelabs.online/terms")!


    #if DEBUG
    static let environment = "stage"
    static let baseURL = URL(string: "https://backend-stage.nuancelabs.online")!
    #else
    static let environment = "prod"
    static let baseURL = URL(string: "https://backend-prod.nuancelabs.online")!
    #endif

    /// The app key: HS512 secret of the app's JWT, the same value as the server's JWT_SECRET
    /// (SSM /apps/nuance/jwt_secret). Ask the backend owner for it; never commit the real value.
    #if DEBUG
    static let signingSecret = (Bundle.main.object(forInfoDictionaryKey: "ParlaStageSecret") as? String)
        ?? ProcessInfo.processInfo.environment["PARLA_STAGE_JWT_SECRET"] ?? ""
    #else
    static let signingSecret = Bundle.main.object(forInfoDictionaryKey: "ParlaProductionSecret") as? String ?? ""
    #endif
    static var qonversionKey: String? {
        guard let key = Bundle.main.object(forInfoDictionaryKey: "QonversionProjectKey") as? String,
              !key.isEmpty else { return nil }
        return key
    }

    static let jwtSubject = "parla"
    static let jwtLifetime: TimeInterval = 43_200  // 12 hours; the server refuses more than 48

    /// An unconfigured build must not contact the server.
    static var isConfigured: Bool {
        !signingSecret.isEmpty && signingSecret != "REPLACE_WITH_JWT_SECRET"
    }

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }
}
