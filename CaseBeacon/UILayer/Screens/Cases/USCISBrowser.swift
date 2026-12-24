import SwiftUI
import WebKit

struct USCISPageView: UIViewRepresentable {
    let page: USCISPage
    func makeUIView(context: Context) -> WKWebView { page.view }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct USCISBrowser: View {
    let receipt: ReceiptNumber
    @State private var page = USCISPage(Endpoint.caseStatus)
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            USCISPageView(page: page)
                .navigationTitle("USCIS")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
                .task {
                    guard let script = try? AgencyScript.caseStatus.load() else { return }
                    page.load()
                    while !Task.isCancelled {
                        do {
                            try await Task.sleep(for: .milliseconds(500))
                            let value = try await page.read(
                                script,
                                arguments: [
                                    "receipt": receipt.value, "submitted": false, "send": false,
                                    "manual": false,
                                ])
                            if value?["state"] as? String == "filled" { break }
                        } catch { break }
                    }
                }
        }
    }
}

struct VerificationSheet: ViewModifier {
    @EnvironmentObject private var services: ServiceContainer
    @Environment(CaseBoard.self) private var board
    var inEditor = false

    func body(content: Content) -> some View {
        let source = services.uscis
        let presented = Binding(
            get: { board.adding == inEditor && source.challenge != nil },
            set: { if !$0 { source.closeChallenge(cancel: true) } }
        )
        content.sheet(isPresented: presented) {
            if let page = source.challenge {
                NavigationStack {
                    USCISPageView(page: page)
                        .navigationTitle(source.awaitingVerification ? "Verify with USCIS" : "Check on USCIS")
                        .navigationBarTitleDisplayMode(.inline)
                        .safeAreaInset(edge: .bottom) {
                            if source.manualEntry && !source.awaitingVerification {
                                Text("Use the same receipt number and tap Check Status on this page.")
                                    .font(.subheadline)
                                    .padding()
                                    .frame(maxWidth: .infinity)
                                    .background(.bar)
                            }
                        }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { source.closeChallenge(cancel: true) }
                            }
                            if source.awaitingVerification {
                                ToolbarItem(placement: .confirmationAction) {
                                    Button("Continue") { source.closeChallenge(cancel: false) }
                                }
                            }
                        }
                }
            }
        }
    }
}
