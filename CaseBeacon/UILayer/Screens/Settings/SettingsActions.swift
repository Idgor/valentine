import SwiftUI
import UIKit

struct SettingsActions: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var shareItem: StoreShare?
    @State private var showEmail = false

    var body: some View {
        let layout =
            stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            Button {
                guard let storeURL else { return }
                openURL(
                    storeURL.appending(queryItems: [
                        URLQueryItem(name: "action", value: "write-review")
                    ]))
            } label: {
                actionLabel("Rate Us", symbol: "star.fill", color: Beacon.gold)
            }
            .accessibilityHint("Opens the App Store to write a review.")
            separator
            Button {
                guard let storeURL else { return }
                shareItem = StoreShare(url: storeURL)
            } label: {
                actionLabel("Share App", symbol: "square.and.arrow.up")
            }
            .accessibilityHint("Shares the App Store link.")
            .popover(item: $shareItem, attachmentAnchor: .rect(.bounds)) { item in
                item.presentationCompactAdaptation(.sheet)
            }
            separator
            Button(action: contact) {
                actionLabel("Contact Us", symbol: "envelope")
            }
            .accessibilityHint("Opens an email to support.")
            .contextMenu {
                Button("Copy email address", systemImage: "doc.on.doc", action: copyEmail)
            }
        }
        .foregroundStyle(.white)
        .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 20))
        .alert("Couldn’t open email", isPresented: $showEmail) {
            Button("Copy email address", action: copyEmail)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Write to \(email) from your preferred email service.")
        }
    }

    private var stacked: Bool { typeSize >= .xxLarge }

    private var separator: some View {
        Rectangle().fill(.white.opacity(0.25))
            .frame(width: stacked ? nil : 1, height: stacked ? 1 : 40)
            .padding(.horizontal, stacked ? 16 : 0)
            .accessibilityHidden(true)
    }

    private func actionLabel(_ title: String, symbol: String, color: Color = .white) -> some View {
        let layout =
            stacked ? AnyLayout(HStackLayout(spacing: 14)) : AnyLayout(VStackLayout(spacing: 8))
        return layout {
            Image(systemName: symbol)
                .font(.system(size: 24, weight: .medium))
                .frame(width: 30, height: 30)
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(title).font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, stacked ? 16 : 4)
        .padding(.vertical, 12)
        .frame(
            maxWidth: .infinity, minHeight: stacked ? 64 : 96,
            alignment: stacked ? .leading : .center
        )
        .contentShape(Rectangle())
    }

    private var storeURL: URL? {
        guard let id = Bundle.main.object(forInfoDictionaryKey: "CaseBeaconAppStoreID") as? String,
            let number = UInt64(id), number > 0, String(number) == id
        else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(id)")
    }

    private var email: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "CaseBeaconSupportEmail") as? String
        guard let address = value?.trimmingCharacters(in: .whitespacesAndNewlines),
            address.wholeMatch(of: #/[a-zA-Z0-9._+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/#) != nil
        else { return "" }
        return address
    }

    private func contact() {
        guard !email.isEmpty, let url = URL(string: "mailto:\(email)") else { return }
        openURL(url) { accepted in
            if !accepted { showEmail = true }
        }
    }

    private func copyEmail() {
        guard !email.isEmpty else { return }
        UIPasteboard.general.string = email
    }
}

// The button's bounds anchor the system activity controller on iPad.
private struct StoreShare: UIViewControllerRepresentable, Identifiable {
    let url: URL
    var id: URL { url }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
