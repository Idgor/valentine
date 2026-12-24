import SafariServices
import SwiftUI

struct OfficialBrowser: UIViewControllerRepresentable {
    let url: URL
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let options = SFSafariViewController.Configuration()
        options.barCollapsingEnabled = false
        let browser = SFSafariViewController(url: url, configuration: options)
        browser.preferredBarTintColor = UIColor(Beacon.navy)
        browser.preferredControlTintColor = .white
        browser.dismissButtonStyle = .close
        browser.delegate = context.coordinator
        return browser
    }

    func updateUIViewController(_ browser: SFSafariViewController, context: Context) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let dismiss: DismissAction

        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            dismiss()
        }
    }
}
