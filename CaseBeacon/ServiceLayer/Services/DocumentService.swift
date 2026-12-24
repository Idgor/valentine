import Foundation
import PDFKit

actor DocumentService {
    enum Failure: Error {
        case unsupported, unreadable, tooLong
    }

    func extract(from url: URL) throws -> String {
        let log = ServiceLog(category: "Documents")
        log.event("Reading document")
        do {
            let text = try read(url)
            log.event("Text extracted")
            return text
        } catch {
            switch error {
            case Failure.unsupported: log.failure("Unsupported format")
            case Failure.tooLong: log.failure("Text limit exceeded")
            default: log.failure("Unable to read document")
            }
            throw error
        }
    }

    private func read(_ url: URL) throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        let limit = 20_000
        var text = ""
        switch url.pathExtension.lowercased() {
        case "pdf":
            guard let pdf = PDFDocument(url: url), !pdf.isLocked else { throw Failure.unreadable }
            for index in 0..<pdf.pageCount {
                guard let page = pdf.page(at: index)?.string else { throw Failure.unreadable }
                if !text.isEmpty { text.append("\n") }
                text.append(page)
                guard text.count <= limit else { throw Failure.tooLong }
            }
        case "txt":
            text = try String(contentsOf: url, encoding: .utf8)
            guard text.count <= limit else { throw Failure.tooLong }
        default:
            throw Failure.unsupported
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.unreadable }
        return text
    }
}
