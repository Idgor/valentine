import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var services: ServiceContainer
    @EnvironmentObject private var alerts: CaseAlerts
    @Environment(\.scenePhase) private var phase
    @AppStorage("finishedIntroduction") private var introduced = false
    @State private var board = CaseBoard()
    @State private var tab = BeaconTab.cases
    @FocusState private var assistantTyping: Bool
    @State private var guide = false

    var body: some View {
        Group {
            if !introduced && !guide {
                FirstLaunch(add: { board.adding = true }, skip: { guide = true })
            } else if guide || board.learning {
                QuickGuide(enableAlerts: { await alerts.enable() }) {
                    introduced = true
                    board.learning = false
                    guide = false
                }
            } else {
                tabs
            }
        }
        .tint(Beacon.blue)
        .foregroundStyle(Beacon.ink)
        .preferredColorScheme(.light)
        .sheet(
            isPresented: $board.adding,
            onDismiss: {
                if !introduced { guide = true }
            }
        ) { CaseEditor() }
        .sheet(item: $board.editing) { item in CaseEditor(item: item) }
        .environment(board)
        .task(id: phase) {
            guard phase == .active else { return }
            await alerts.syncPermission()
            guard !Task.isCancelled else { return }
            await board.reload(services.cases)
        }
        .onChange(of: alerts.route, initial: true) {
            guard let route = alerts.route else { return }
            alerts.route = nil
            openCase(route.caseID, taskID: route.taskID)
        }
        .alert(
            "Case update failed",
            isPresented: Binding(get: { board.error != nil }, set: { if !$0 { board.error = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(board.error ?? "")
        }
    }

    private var tabs: some View {
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                CasesView().modifier(VerificationSheet()).tag(BeaconTab.cases)
                    .toolbar(.hidden, for: .tabBar)
                ToolsView().tag(BeaconTab.tools).toolbar(.hidden, for: .tabBar)
                CaseCalendar { openCase($0, taskID: board.taskSelection) }.tag(BeaconTab.calendar)
                    .toolbar(.hidden, for: .tabBar)
                CaseAssistantView(typing: $assistantTyping)
                    .tag(BeaconTab.assistant).toolbar(.hidden, for: .tabBar)
                #if DEBUG
                    SettingsView(selectedTab: $tab).tag(BeaconTab.settings).toolbar(.hidden, for: .tabBar)
                #else
                    SettingsView().tag(BeaconTab.settings).toolbar(.hidden, for: .tabBar)
                #endif
            }
            if tab != .assistant || !assistantTyping {
                BeaconNavigation(selection: $tab)
            }
        }
    }

    private func openCase(_ id: UUID, taskID: UUID? = nil) {
        Task {
            await board.reload(services.cases)
            guard let item = board.items.first(where: { $0.id == id }) else {
                board.error = CaseError.missingCase.message
                return
            }
            if let taskID, !item.tasks.contains(where: { $0.id == taskID }) {
                board.error = CaseError.missingTask.message
                return
            }
            guide = false
            board.learning = false
            introduced = true
            board.taskSelection = taskID
            board.selection = id
            tab = .cases
        }
    }
}
