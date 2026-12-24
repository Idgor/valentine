import SwiftUI

@main
struct CaseBeaconApp: App {
    private let services = ServiceContainer()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(services)
                .environmentObject(services.alerts)
        }
    }
}
