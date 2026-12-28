import FirebaseCore
import FirebaseMessaging
import Observation
import UIKit
import UserNotifications

/// Notifications about new chat messages. They say only "You have a new message" and carry the message's ID; the message
/// itself comes from the server, and only to its owner. The app asks for permission when the user turns on check-ins.
@MainActor @Observable
final class Push {
    static let shared = Push()
    private(set) var token: String?  // the FCM registration token; the server sends through Firebase
    var opened: UUID?  // the message of a tapped notification, until the chat shows it
    var arrived = 0  // grows with every notification received while the app is open
    var chatVisible = false

    /// Only the real app: UI tests and previews never ask or register.
    func ask() async -> Bool {
        let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
        if allowed { UIApplication.shared.registerForRemoteNotifications() }
        return allowed
    }

    func allowed() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }

    /// Apple may change the token, so it is asked for on every launch.
    func refresh() async {
        if await allowed() { UIApplication.shared.registerForRemoteNotifications() }
    }

    /// Firebase turns Apple's token into its own. Asked for each time, so a request that failed offline is repeated.
    func received(apns data: Data) {
        guard FirebaseApp.app() != nil else { return }
        Messaging.messaging().apnsToken = data
        Messaging.messaging().token { @Sendable token, _ in
            Task { @MainActor in Push.shared.received(token: token) }
        }
    }

    func received(token new: String?) {
        if let new, !new.isEmpty { token = new }
    }

    nonisolated static func messageID(_ info: [AnyHashable: Any]) -> UUID? {
        (info["messageID"] as? String).flatMap(UUID.init(uuidString:))
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        // Tests and previews stay off the network.
        if case .server = ParlaApp.mode {
            FirebaseApp.configure()  // GoogleService-Info.plist
            Messaging.messaging().delegate = self
        }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        Push.shared.received(apns: token)
    }

    /// At launch and whenever Firebase replaces the token.
    nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken token: String?) {
        Task { @MainActor in Push.shared.received(token: token) }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await MainActor.run {
            Push.shared.arrived += 1
            return Push.shared.chatVisible ? [] : [.banner, .sound]
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let id = Push.messageID(response.notification.request.content.userInfo) else { return }
        await MainActor.run { Push.shared.opened = id }
    }
}
