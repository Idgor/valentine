import SwiftData
import SwiftUI

struct AccountHome: View {
    @Binding var darkMode: Bool
    let show: (AppRoute) -> Void

    @Query(sort: \Account.createdAt, order: .reverse) private var accounts: [Account]
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var menuOpen = false
    @State private var search = ""
    @State private var deleting: Account?
    @State private var errorMessage: String?
    @FocusState private var searching: Bool

    var body: some View {
        Drawer(isOpen: $menuOpen, darkMode: $darkMode, show: show) {
            VStack(spacing: 0) {
                header
                if accounts.isEmpty {
                    EmptyAccounts { show(.add($0)) }
                } else {
                    codes
                }
            }
            .frame(maxWidth: 900)
        }
        .background(Palette.canvas.ignoresSafeArea())
        .onChange(of: menuOpen) {
            if menuOpen { searching = false }
        }
        .onChange(of: accounts.count) { oldCount, newCount in
            if newCount > oldCount || newCount < 4 { search = "" }
        }
        .alert(
            "Remove account?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { account in
            Button("Remove", role: .destructive) {
                Task {
                    do {
                        try await AccountStore.delete(account, in: context)
                        Haptics.success()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { account in
            Text(
                "This deletes the key for \(account.name) at \(account.service) from this device. It does not turn off two-step verification. Make sure you have another way to sign in."
            )
        }
        .notice($errorMessage)
    }

    private var header: some View {
        HStack(spacing: 8) {
            IconAction(symbol: "line.3.horizontal", label: "Menu") {
                Haptics.tap()
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { menuOpen = true }
            }
            Spacer(minLength: 0)
            BrandLockup(size: 34)
            Spacer(minLength: 0)
            IconAction(symbol: "plus", label: "Add account", filled: true) { show(.add(.scan)) }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private var filtered: [Account] {
        let query = search.trimmed
        guard !query.isEmpty else { return accounts }
        return accounts.filter {
            $0.service.localizedCaseInsensitiveContains(query) || $0.name.localizedCaseInsensitiveContains(query)
        }
    }

    private var columns: [GridItem] {
        if UIDevice.current.userInterfaceIdiom == .pad && horizontalSizeClass == .regular {
            return Array(repeating: GridItem(.flexible(), spacing: 16), count: 2)
        }
        return [GridItem(.adaptive(minimum: 294), spacing: 16)]
    }

    private var codes: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text("My codes")
                        .font(.system(.title, weight: .bold))
                        .tracking(-0.7)
                    Spacer()
                    Label("Tap to copy", systemImage: "doc.on.doc")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Palette.muted)
                }
                if accounts.count > 3 || !search.isEmpty { searchField }
                if filtered.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").font(.title2)
                        Text("No matching accounts").font(.headline)
                        Button("Clear search") { search = "" }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .panel()
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(filtered) { account in
                            CodeCard(account: account) { deleting = account }
                        }
                    }
                }
            }
            .padding(18)
            .foregroundStyle(Palette.ink)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Palette.muted)
            TextField("Search accounts", text: $search)
                .focused($searching)
                .autocorrectionDisabled()
            if !search.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { search = "" }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        .panel(radius: 14)
    }
}
