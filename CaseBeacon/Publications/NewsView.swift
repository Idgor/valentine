import SwiftUI

struct NewsView: View {
    @EnvironmentObject private var services: ServiceContainer
    @State private var query = ""
    @State private var pages = [PublicationReader(PublicPage.news.url, parse: { try NewsBatch.read($0) })]

    private var nextPage: URL? {
        guard let next = pages.last?.value?.next, !pages.contains(where: { $0.url == next }) else { return nil }
        return next
    }

    private var stories: [USCISListing] {
        var seen = Set<URL>()
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return pages.flatMap { $0.value?.stories ?? [] }.filter { item in
            seen.insert(item.id).inserted
                && (search.isEmpty || item.link.title.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        BeaconPage {
            BeaconField(title: "Search loaded headlines", text: $query, hint: "Enter a word or phrase")
            if let first = pages.first {
                PublicationStatus(reader: first)
                if first.value != nil {
                    if stories.isEmpty {
                        BeaconEmpty(
                            title: "No matching headlines", symbol: "newspaper",
                            message: nextPage == nil
                                ? "Try a different word." : "Try a different word or load earlier stories.")
                    }
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(stories) { story in
                            NavigationLink {
                                ArticleView(story: story)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(story.date ?? "").font(.subheadline.weight(.medium)).foregroundStyle(
                                        Beacon.muted)
                                    HStack {
                                        Text(story.link.title).font(.headline).foregroundStyle(Beacon.ink)
                                        Spacer()
                                        Image(systemName: "chevron.right").foregroundStyle(Beacon.blue)
                                    }
                                    if !story.summary.isEmpty {
                                        Text(story.summary).font(.subheadline).foregroundStyle(.secondary)
                                            .lineLimit(3)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                    ForEach(pages.dropFirst(), id: \.url) { page in
                        PublicationStatus(reader: page)
                    }
                    if let next = nextPage {
                        Button("Load earlier stories") {
                            let reader = PublicationReader(next, parse: { try NewsBatch.read($0) })
                            pages.append(reader)
                            Task { await reader.load(services.publications) }
                        }
                        .buttonStyle(PrimaryAction())
                        .disabled(pages.contains { $0.loading })
                    }
                    PublicationSource(reader: first)
                }
            }
        }
        .navigationTitle("USCIS news")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if let first = pages.first, first.value == nil { await first.load(services.publications) }
        }
        .refreshable {
            guard let first = pages.first, !pages.contains(where: { $0.loading }) else { return }
            await first.load(services.publications)
            if first.problem == nil { pages = [first] }
        }
    }
}

private struct ArticleView: View {
    let story: USCISListing

    var body: some View {
        PublicationPage(story.link.url, parse: { try NewsBatch.body($0) }) { body in
            Text(story.date ?? "").font(.subheadline.weight(.medium)).foregroundStyle(Beacon.muted)
            Text(story.link.title).font(.title2.bold()).foregroundStyle(Beacon.ink)
            Text(body).textSelection(.enabled)
        }
        .navigationTitle("USCIS news")
        .navigationBarTitleDisplayMode(.inline)
    }
}
