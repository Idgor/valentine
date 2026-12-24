import SwiftData
import SwiftUI

@main
struct DuskScopeApp: App {
    @AppStorage("didFinishWelcome") private var didFinishWelcome = false

    var body: some Scene {
        WindowGroup {
            Group {
                if didFinishWelcome {
                    EffectsHome()
                } else {
                    WelcomeView { didFinishWelcome = true }
                }
            }
            .background(Color.canvas.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .tint(.heatAccent)
        }
        .modelContainer(for: Capture.self)
    }
}
