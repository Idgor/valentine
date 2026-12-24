import SwiftData
import SwiftUI

@main
struct CodeLatchApp: App {
    var body: some Scene {
        WindowGroup {
            AppRoot()
        }
        .modelContainer(for: [Account.self, ChatTurn.self])
    }
}

enum AppRoute: Hashable {
    case add(AddMethod)
    case generator
    case assistant
    case contact
    case legal(LegalPage)

    @MainActor @ViewBuilder
    var screen: some View {
        switch self {
        case .add(let method): AddAccountView(method: method)
        case .generator: PasswordGeneratorView()
        case .assistant: AssistantView()
        case .contact: ContactView()
        case .legal(let page): LegalView(page: page)
        }
    }
}

extension NavigationPath {
    fileprivate mutating func add(_ route: AppRoute) {
        append(route)
    }
}

private struct AppRoot: View {
    @AppStorage("introComplete") private var introComplete = false
    @AppStorage("darkMode") private var darkMode = false
    @State private var navigationPath = NavigationPath()

    var body: some View {
        let scheme: ColorScheme = darkMode ? .dark : .light
        NavigationStack(path: $navigationPath) {
            Group {
                if introComplete {
                    AccountHome(darkMode: $darkMode) { navigationPath.add($0) }
                } else {
                    WelcomeView(openLegal: { navigationPath.add(.legal($0)) }) {
                        introComplete = true
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                route.screen
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: navigationPath.count) { old, new in new > old }
        .tint(Palette.accent)
        .modifier(PrivacyShield())
        .environment(\.colorScheme, scheme)
        .preferredColorScheme(scheme)
    }
}
