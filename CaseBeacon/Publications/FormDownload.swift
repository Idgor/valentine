import PDFKit
import SwiftUI
import UniformTypeIdentifiers

struct FormDownload: View {
    let file: OfficialLink
    @EnvironmentObject private var services: ServiceContainer
    @State private var document: FormPDF?
    @State private var exporting = false
    @State private var loading = false
    @State private var failed = false

    var body: some View {
        Button {
            Task {
                failed = false
                loading = true
                defer { loading = false }
                do {
                    document = FormPDF(data: try await services.publications.pdf(at: file.url))
                    exporting = true
                } catch {
                    ServiceLog(category: "Publications").failure("Official PDF download failed")
                    failed = true
                }
            }
        } label: {
            HStack {
                Label(
                    file.title.isEmpty ? file.url.lastPathComponent : file.title,
                    systemImage: "arrow.down.doc")
                if loading { ProgressView() }
            }
        }
        .disabled(loading)
        .fileExporter(
            isPresented: $exporting, document: document, contentType: .pdf,
            defaultFilename: file.url.lastPathComponent
        ) { result in
            if case .failure = result { failed = true }
            document = nil
        }
        if failed { Link("Can’t save the file. Open the USCIS PDF", destination: file.url) }
    }
}

private nonisolated struct FormPDF: FileDocument {
    static let readableContentTypes = [UTType.pdf]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// Keep the complete fee table, exceptions and footnotes together. Never turn a conditional
// fee into a single amount or ship a fixed price list.
struct FilingFeesView: View {
    let source: URL
    let number: String

    var body: some View {
        PublicationPage(source, parse: { try FormDetails.feeSchedule($0) }) { url in
            Text(
                "Find \(number) and check the row for your filing category. Review the exceptions before you pay."
            )
            FeeSchedulePDF(url: url, number: number)
            Link("Calculate your fee on USCIS", destination: Endpoint.feeCalculator)
        }
        .navigationTitle("USCIS fee schedule")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct FeeSchedulePDF: View {
    let url: URL
    let number: String
    @EnvironmentObject private var services: ServiceContainer
    @State private var document: PDFDocument?
    @State private var failed = false
    @State private var loadedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let document {
                ScheduleViewer(document: document, number: number).frame(height: 540)
            } else if failed {
                BeaconEmpty(
                    title: "Fee schedule unavailable", symbol: "doc.text",
                    message: "Open the official PDF or try again.")
                Button("Try again") { Task { await fetch() } }
            } else {
                ProgressView("Loading the USCIS fee schedule")
            }
            Link("Open the fee schedule PDF", destination: url)
            if let loadedAt {
                Text("Retrieved \(loadedAt.formatted(date: .abbreviated, time: .shortened))").font(
                    .footnote
                ).foregroundStyle(.secondary)
            }
        }
        .task(id: url) { await fetch() }
    }

    private func fetch() async {
        failed = false
        do {
            let data = try await services.publications.pdf(at: url)
            guard let pdf = PDFDocument(data: data), pdf.pageCount > 0 else {
                throw OfficialSources.Failure.invalidResponse
            }
            document = pdf
            loadedAt = Date()
        } catch {
            ServiceLog(category: "Publications").failure("Fee schedule unavailable")
            failed = true
        }
    }
}

private struct ScheduleViewer: UIViewRepresentable {
    let document: PDFDocument
    let number: String

    func makeUIView(context: Context) -> PDFView {
        let viewer = PDFView()
        viewer.autoScales = true
        return viewer
    }

    func updateUIView(_ viewer: PDFView, context: Context) {
        guard viewer.document !== document else { return }
        viewer.document = document
        if let match = document.findString(number, withOptions: .caseInsensitive).first {
            viewer.setCurrentSelection(match, animate: false)
            viewer.go(to: match)
        }
    }
}
