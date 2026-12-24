import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(CaseBoard.self) private var board
    @EnvironmentObject private var services: ServiceContainer
    @EnvironmentObject private var alerts: CaseAlerts
    @Environment(\.openURL) private var openURL
    @AppStorage("assistantEnabled") private var enabled = true
    @AppStorage("assistantConsent") private var consent = false
    #if DEBUG
        @Binding var selectedTab: BeaconTab
        @State private var openingTestCase = false
    #endif

    var body: some View {
        NavigationStack {
            BeaconPage {
                SettingsActions()
                preferences
                #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-showDebugCases") {
                        debugCases
                    }
                #endif
                about
            }
            .background(Beacon.paper.ignoresSafeArea())
            .navigationTitle("Settings")
            .buttonStyle(.plain)
            .tint(Beacon.blue)
            .onChange(of: enabled) {
                if !enabled {
                    consent = false
                    services.assistant.stop()
                }
            }
            .onChange(of: consent) {
                if !consent { services.assistant.stop() }
            }
        }
    }

    #if DEBUG
        private var debugCases: some View {
            VStack(alignment: .leading, spacing: 10) {
                Text("Debug").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                card {
                    Button {
                        guard !openingTestCase else { return }
                        openingTestCase = true
                        Task {
                            defer { openingTestCase = false }
                            do {
                                let id = try await services.cases.openTestCase()
                                await board.reload(services.cases)
                                guard board.items.contains(where: { $0.id == id }) else { return }
                                board.taskSelection = nil
                                board.selection = id
                                selectedTab = .cases
                            } catch {
                                board.error = CaseError.storage.message
                            }
                        }
                    } label: {
                        BeaconRow(title: "Open test case · N-400", symbol: "ladybug")
                    }
                    Divider().padding(.leading, 40)
                    Button {
                        selectedTab = .cases
                        board.adding = true
                    } label: {
                        BeaconRow(title: "Check a receipt with USCIS", symbol: "doc.text.magnifyingglass")
                    }
                }
                .disabled(openingTestCase)
            }
        }
    #endif

    private var preferences: some View {
        card {
            if alerts.denied {
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                } label: {
                    HStack(spacing: 14) {
                        icon("bell.slash")
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Case status alerts").font(.body.weight(.medium))
                            Text("Allow notifications in iOS Settings").font(.footnote)
                                .foregroundStyle(Beacon.blue)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right").font(.footnote.bold())
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, 12)
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle())
                }
                .accessibilityHint(
                    "Return here to turn on case alerts after allowing notifications.")
            } else {
                HStack(spacing: 14) {
                    icon("bell")
                    StatusAlertToggle()
                }
                .frame(minHeight: 56)
            }
            Divider().padding(.leading, 40)
            Button {
                board.learning = true
            } label: {
                BeaconRow(title: "How to track a case", symbol: "questionmark.circle")
            }
            Divider().padding(.leading, 40)
            Toggle(isOn: $enabled) {
                HStack(spacing: 14) {
                    icon("bubble.left")
                    Text("AI assistant")
                }
            }
            .frame(minHeight: 56)
            if consent {
                Divider().padding(.leading, 40)
                Button {
                    consent = false
                } label: {
                    HStack(spacing: 14) {
                        icon("hand.raised")
                        Text("Withdraw AI consent").foregroundStyle(Beacon.blue)
                    }
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                    .contentShape(Rectangle())
                }
            }
        }
        .font(.body.weight(.medium))
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .medium))
            .frame(width: 26)
            .foregroundStyle(Beacon.muted)
            .accessibilityHidden(true)
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("About").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                if let version = Bundle.main.object(
                    forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                {
                    Text("Version \(version)").font(.footnote).foregroundStyle(Beacon.muted)
                }
            }
            card {
                NavigationLink {
                    AboutCaseBeacon(privacy: true)
                } label: {
                    BeaconRow(title: "Privacy policy", symbol: "lock")
                }
                Divider().padding(.leading, 40)
                NavigationLink {
                    AboutCaseBeacon(privacy: false)
                } label: {
                    BeaconRow(title: "Terms of use", symbol: "doc.text")
                }
                Divider()
                Text(
                    "This app is independent of USCIS, CBP and the U.S. Department of State. Follow the instructions in your official notices."
                )
                .font(.footnote).foregroundStyle(Beacon.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 14)
            }
        }
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.horizontal, 16)
            .background(.white, in: RoundedRectangle(cornerRadius: 20))
    }
}

private struct AboutCaseBeacon: View {
    let privacy: Bool

    private var sections: [String] {
        let name = privacy ? "CaseBeacon-Privacy" : "CaseBeacon-Terms"
        let url =
            Bundle.main.url(forResource: name, withExtension: "txt")
            ?? Bundle.main.url(forResource: name, withExtension: "txt", subdirectory: "Legal")
        guard let url, let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return Array(text.trimmingCharacters(in: .newlines).components(separatedBy: "\n\n").dropFirst())
    }

    var body: some View {
        let content = sections
        BeaconPage {
            if content.isEmpty {
                Text("Can’t open this document. Please contact support in Settings.")
            }
            ForEach(content, id: \.self) { section in
                if let newline = section.firstIndex(of: "\n") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section[..<newline]).font(.headline).accessibilityAddTraits(.isHeader)
                        Text(section[section.index(after: newline)...])
                    }
                } else {
                    Text(section).font(.subheadline).foregroundStyle(Beacon.muted)
                }
            }
        }
        .textSelection(.enabled)
        .navigationTitle(privacy ? "Privacy policy" : "Terms of use")
        .navigationBarTitleDisplayMode(.inline)
    }
}
