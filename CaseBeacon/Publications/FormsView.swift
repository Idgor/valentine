import SwiftUI

struct FormsView: View {
    @State private var query = ""
    @State private var topic = USCISForm.Topic.all

    var body: some View {
        PublicationPage(PublicPage.forms.url, parse: { try USCISForm.catalog($0) }) { forms in
            BeaconField(title: "Form number or name", text: $query, hint: "Search forms")
            Picker("Category", selection: $topic) {
                ForEach(USCISForm.Topic.allCases, id: \.self) { option in Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.menu)
            let matches = forms.filter { $0.matches(query, topic: topic) }
            if matches.isEmpty {
                BeaconEmpty(
                    title: "No matching forms", symbol: "doc.text.magnifyingglass",
                    message: "Check the form number or try another category.")
                Button("Clear search and category") {
                    topic = .all
                    query = ""
                }
            } else {
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(matches) { form in
                        NavigationLink {
                            FormView(form: form)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(form.number).font(.headline).foregroundStyle(Beacon.blue)
                                    Text(form.title).foregroundStyle(Beacon.ink)
                                    if form.listing.online != nil {
                                        Label("Online filing available", systemImage: "globe")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Beacon.muted)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Divider()
                    }
                }
            }
        }
        .navigationTitle("USCIS forms")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct FormView: View {
    let form: USCISForm

    var body: some View {
        PublicationPage(form.listing.link.url, parse: { try FormDetails.read($0) }) { details in
            BeaconPanel {
                Text(form.title).font(.title3.bold())
                if !form.listing.summary.isEmpty { Text(form.listing.summary) }
            }
            ForEach(details.alerts.indices, id: \.self) { index in
                DisclosureGroup("USCIS notice \(index + 1)") {
                    Text(details.alerts[index]).padding(.top, 8)
                }
                .font(.subheadline)
            }
            if let online = details.online ?? form.listing.online {
                Link(destination: online) { Label("File online with USCIS", systemImage: "globe") }
                Text("Check whether your filing category qualifies.").font(.footnote).foregroundStyle(
                    .secondary)
            } else {
                Text("USCIS doesn’t list an online filing option here.")
                Link("Check filing options", destination: form.id)
            }
            if details.downloads.isEmpty {
                Link("Check USCIS for the form PDF", destination: form.id)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Download from USCIS").font(.headline)
                    ForEach(details.downloads, id: \.url) { file in
                        FormDownload(file: file)
                    }
                }
            }
            ForEach(FormDetails.Topic.allCases, id: \.self) { topic in
                if let section = details.sections[topic], !section.text.isEmpty {
                    Divider()
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(section.text).textSelection(.enabled)
                            ForEach(section.links, id: \.url) { link in
                                if topic == .fee && link.url.lastPathComponent.lowercased() == "g-1055" {
                                    NavigationLink {
                                        FilingFeesView(source: link.url, number: form.number)
                                    } label: {
                                        Label(
                                            "Find \(form.number) in the fee schedule",
                                            systemImage: "doc.text.magnifyingglass")
                                    }
                                } else {
                                    Link(link.title, destination: link.url)
                                }
                            }
                            if topic == .fee {
                                Link("Calculate your fee on USCIS", destination: Endpoint.feeCalculator)
                            }
                        }
                        .padding(.top, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } label: {
                        Text(topic.rawValue).font(.headline).foregroundStyle(Beacon.ink)
                    }
                } else if topic != .instructions && topic != .timing {
                    Link("\(topic.rawValue) on USCIS", destination: form.id)
                }
            }
        }
        .navigationTitle(form.number)
        .navigationBarTitleDisplayMode(.inline)
    }
}
