import SwiftUI

@main
struct TrustTrackerApp: App {
    private let archive = EditArchive()
    private let imageEditor = ImageProvider()

    var body: some Scene {
        WindowGroup {
            LaunchFlow(archive: archive, imageEditor: imageEditor)
                .preferredColorScheme(.light)
                .foregroundStyle(Color.ink)
                .tint(.rose)
                .environment(\.locale, Locale(identifier: "en"))
        }
    }
}
