import SwiftUI

struct PublicationPage<Value: Sendable, Content: View>: View {
    @EnvironmentObject private var services: ServiceContainer
    @State private var reader: PublicationReader<Value>
    private let content: (Value) -> Content

    init(
        _ url: URL, alternative: URL? = nil,
        parse: @escaping @Sendable (PublicationHTML) throws -> Value,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        _reader = State(initialValue: PublicationReader(url, alternative: alternative, parse: parse))
        self.content = content
    }

    var body: some View {
        BeaconPage {
            PublicationStatus(reader: reader)
            if let value = reader.value {
                content(value)
                PublicationSource(reader: reader)
            }
        }
        .task { await reader.load(services.publications) }
        .refreshable { await reader.load(services.publications) }
    }
}

struct PublicationStatus<Value: Sendable>: View {
    @EnvironmentObject private var services: ServiceContainer
    let reader: PublicationReader<Value>
    @State private var reviewing = false

    var body: some View {
        if reader.loading || reader.value == nil && reader.problem == nil {
            ProgressView(reader.value == nil ? "Loading published data" : "Checking for updates")
                .frame(maxWidth: .infinity)
        }
        if let problem = reader.problem, !reader.loading {
            VStack(alignment: .leading, spacing: 12) {
                if reader.value == nil {
                    BeaconEmpty(title: "Page unavailable", symbol: "doc.text", message: problem)
                } else {
                    Label(
                        reader.savedCopy ? "Showing a saved copy" : "Showing USCIS data only",
                        systemImage: "info.circle"
                    )
                    .font(.headline)
                    Text(problem).font(.subheadline)
                }
                if reader.url.host == PublicPage.visaBulletins.url.host {
                    Button("Check the State Department page") { reviewing = true }
                        .disabled(reader.loading)
                        .sheet(isPresented: $reviewing) {
                            NavigationStack {
                                AgencyPage(
                                    url: reader.url,
                                    accept: { document in
                                        try await reader.accept(
                                            document, at: reader.url, service: services.publications)
                                    })
                            }
                        }
                }
                HStack {
                    Button("Try again") { Task { await reader.load(services.publications) } }
                        .disabled(reader.loading)
                    Spacer()
                    Link("Official page", destination: reader.url)
                }
            }
            .padding(16)
            .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 16))
        }
        if reader.savedCopy, let date = reader.fetched {
            Text(
                "Saved \(date.formatted(date: .abbreviated, time: .shortened)). Check the official page for updates."
            )
            .font(.footnote).foregroundStyle(Beacon.muted)
        }
    }
}

struct PublicationSource<Value: Sendable>: View {
    let reader: PublicationReader<Value>

    var body: some View {
        if let url = reader.source, let date = reader.fetched {
            VStack(alignment: .leading, spacing: 6) {
                Link(destination: url) {
                    Label(
                        url.host == PublicPage.forms.url.host ? "View on USCIS" : "View on travel.state.gov",
                        systemImage: "arrow.up.right.square")
                }
                Text("Retrieved \(date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
