import SwiftUI

struct ProcessingTimesView: View {
    @EnvironmentObject private var services: ServiceContainer
    private let labels = ["Form", "Category", "Field office or service center"]

    var body: some View {
        @Bindable var model = services.processingTimes
        BeaconPage {
            ForEach(model.lists.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 6) {
                    Text(labels[index]).font(.subheadline.bold())
                    Menu {
                        ForEach(model.lists[index]) { choice in
                            Button(choice.title) { model.select(choice.id, at: index) }
                        }
                    } label: {
                        HStack {
                            Text(selection(index) ?? "Select").multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                        }.padding(14).background(Beacon.paper, in: RoundedRectangle(cornerRadius: 13))
                    }.disabled(model.loading)
                }
            }
            if model.loading { ProgressView("Checking USCIS…") }
            if let message = model.message {
                BeaconEmpty(title: message, symbol: "clock")
                Button("Try again") { model.fetch(restart: true) }
            }
            if let result = model.result {
                BeaconPanel {
                    Text(result.value).font(.title2.bold())
                    Text(result.published.map { "Published \($0)" } ?? "Publication date unavailable").font(
                        .footnote)
                    Text("Checked \(result.fetched.formatted())").font(.footnote)
                }
                Text("This estimate covers a group of cases. It does not predict your decision date.")
            }
            Link("USCIS processing times", destination: PublicPage.processingTimes.url)
        }
        .navigationTitle("Processing times")
        .onAppear { model.fetch(restart: true) }
        .onDisappear { model.stop() }
        .sheet(isPresented: $model.verification) {
            if let page = model.page {
                NavigationStack {
                    USCISPageView(page: page)
                        .navigationTitle("Verify with USCIS")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            Button("Continue") { model.verification = false }
                            Button("Cancel") { model.stop() }
                        }
                }.interactiveDismissDisabled()
            }
        }
    }

    private func selection(_ index: Int) -> String? {
        let model = services.processingTimes
        guard model.selections.indices.contains(index) else { return nil }
        return model.lists[index].first { $0.id == model.selections[index] }?.title
    }
}
