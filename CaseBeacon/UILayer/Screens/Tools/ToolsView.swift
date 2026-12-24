import SwiftUI

struct ToolsView: View {
    private struct Page: Identifiable {
        let id: URL
    }

    @State private var browser: Page?

    var body: some View {
        NavigationStack {
            BeaconPage {
                BeaconSection(title: "Processing & visas") {
                    destination("Processing times", "clock") { ProcessingTimesView() }
                    destination("Visa bulletin", "calendar") { VisaBulletinsView() }
                    destination("NVC timeframes", "hourglass") { NVCTimeframesView() }
                    official("Filing chart", "doc.text", PublicPage.filingChart.url)
                }
                BeaconSection(title: "Forms & services") {
                    destination("Forms", "doc.on.doc") { FormsView() }
                    destination("USCIS news", "newspaper") { NewsView() }
                    official("I-94 travel record", "airplane", Endpoint.arrivalRecord)
                    official("USCIS offices", "building.columns", Endpoint.fieldOffices)
                    official("Civil surgeons", "stethoscope", Endpoint.civilSurgeons)
                    official("Fee calculator", "dollarsign.circle", Endpoint.feeCalculator)
                }
                BeaconSection(title: "Citizenship test") {
                    destination("Study and practice test", "graduationcap") { CivicsView() }
                    official("2008 practice test", "book", Endpoint.civics2008)
                    official("2025 study materials", "books.vertical", Endpoint.civics2025)
                }
            }
            .navigationTitle("Tools")
        }
        .environment(
            \.openURL,
            OpenURLAction { url in
                guard url.scheme == "https", url.host?.hasSuffix(".gov") == true else { return .systemAction }
                browser = Page(id: url)
                return .handled
            }
        )
        .sheet(item: $browser) { page in
            OfficialBrowser(url: page.id).ignoresSafeArea()
        }
    }

    private func destination<Content: View>(
        _ title: String, _ symbol: String, @ViewBuilder content: () -> Content
    )
        -> some View
    {
        NavigationLink(destination: content) { BeaconRow(title: title, symbol: symbol) }
    }

    private func official(_ title: String, _ symbol: String, _ url: URL) -> some View {
        Link(destination: url) { BeaconRow(title: title, symbol: symbol) }
    }
}
