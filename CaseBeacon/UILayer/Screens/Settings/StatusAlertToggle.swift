import SwiftUI
import UIKit

struct StatusAlertToggle: View {
    @EnvironmentObject private var alerts: CaseAlerts
    @Environment(\.openURL) private var openURL
    @State private var requesting = false
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Case status alerts", isOn: Binding(get: { alerts.enabled }, set: update))
                .disabled(requesting).tint(Beacon.blue).frame(minHeight: 52)
            if alerts.denied {
                Text("Allow notifications in iOS Settings, then turn on case alerts.").font(.footnote)
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                } label: {
                    BeaconRow(title: "Notification settings", symbol: "bell", external: true)
                }
            } else if failed {
                Text("Couldn’t turn on alerts. Try again.").font(.footnote)
            }
        }
    }

    private func update(_ enabled: Bool) {
        failed = false
        if enabled {
            requesting = true
            Task {
                let granted = await alerts.enable()
                failed = !granted
                requesting = false
            }
        } else {
            alerts.disable()
        }
    }
}
