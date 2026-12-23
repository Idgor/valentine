import SwiftUI

struct SharedFile: Identifiable {
    var id: URL { url }
    let url: URL
    var removeAfterSharing = false
}

struct ActivitySheet: UIViewControllerRepresentable {
    let item: SharedFile
    var completion: (Bool) -> Void = { _ in }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let sheet = UIActivityViewController(activityItems: [item.url], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, done, _, error in
            if item.removeAfterSharing { try? FileManager.default.removeItem(at: item.url) }
            DispatchQueue.main.async { completion(done && error == nil) }
        }
        return sheet
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
