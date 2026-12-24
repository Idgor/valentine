import SwiftUI

struct SettingsView: View {
    let presentation: Presentation
    @EnvironmentObject private var account: AccountStore
    @Environment(\.openURL) private var openURL
    @AppStorage(ExportFormat.key) private var format = ExportFormat.ask
    @State private var legal: LegalPage?
    @State private var sharing: SharedFile?
    @State private var confirmSignOut = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                PageHeading(title: "Settings")
                VStack(alignment: .leading, spacing: 6) {
                    Menu {
                        Picker("Save format", selection: $format) {
                            ForEach(ExportFormat.allCases, id: \.self) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                    } label: {
                        row("Save format", icon: "photo", detail: format.rawValue)
                    }
                    .background(Color.panel, in: RoundedRectangle(cornerRadius: 19))
                    Text("Object Eraser always saves as JPG.")
                        .font(.footnote).foregroundStyle(Color.secondaryText).padding(.horizontal, 16)
                }
                VStack(spacing: 0) {
                    if account.status == .connected {
                        Button {
                            confirmSignOut = true
                        } label: {
                            row("Sign out", icon: "rectangle.portrait.and.arrow.right")
                        }
                    } else {
                        Button {
                            account.beginSignIn()
                        } label: {
                            row("Sign in", icon: "person.crop.circle")
                        }
                    }
                }
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 19))
                VStack(spacing: 0) {
                    Button {
                        useStoreLink(.rate)
                    } label: {
                        row("Rate App", icon: "star")
                    }
                    Divider().padding(.leading, 54)
                    Button {
                        useStoreLink(.share)
                    } label: {
                        row("Share App", icon: "square.and.arrow.up")
                    }
                    link(.support, icon: "bubble.left.and.bubble.right")
                    link(.privacy, icon: "lock.shield")
                    link(.terms, icon: "doc.text")
                }
                .background(Color.panel, in: RoundedRectangle(cornerRadius: 19))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .sheet(item: $legal) { LegalSheet(page: $0) }
        .sheet(item: $sharing) { ActivitySheet(item: $0) }
        .alert("Sign out of Trust Tracker?", isPresented: $confirmSignOut) {
            Button("Sign out", role: .destructive) {
                Task { await account.signOut() }
            }
        } message: {
            Text("Your lists and the saved session will be removed from this iPhone.")
        }
    }

    private func row(_ title: String, icon: String, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).frame(width: 24).foregroundStyle(Color.rose)
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.ink)
            Spacer(minLength: 2)
            if let detail { Text(detail).font(.footnote).foregroundStyle(Color.secondaryText) }
            Image(systemName: detail == nil ? "chevron.right" : "chevron.up.chevron.down")
                .font(.caption.weight(.semibold)).foregroundStyle(Color.secondaryText)
        }
        .padding(.horizontal, 16).frame(minHeight: 55).contentShape(Rectangle())
    }

    @ViewBuilder private func link(_ page: LegalPage, icon: String) -> some View {
        Divider().padding(.leading, 54)
        Button {
            if page == .support, let url = AppConfig.supportURL {
                openURL(url) { opened in
                    if !opened { legal = .support }
                }
            } else {
                legal = page
            }
        } label: {
            row(page.rawValue, icon: icon)
        }
    }

    private enum StoreAction {
        case rate, share
    }

    private func useStoreLink(_ action: StoreAction) {
        guard let link = AppStoreLink(id: AppConfig.appStoreID) else {
            presentation.notice = Notice(text: "The App Store link is not available yet.")
            return
        }
        switch action {
        case .rate:
            openURL(link.review)
        case .share:
            sharing = SharedFile(url: link.product)
        }
    }
}
