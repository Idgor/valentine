import Combine
import Photos
import UIKit

@MainActor
final class EditorViewModel: ObservableObject {
    enum Operation {
        case erase
        case upscale(Int)
    }

    @Published var session: EditSession
    @Published var tool = EditorTool.background
    @Published var askingFormat = false
    @Published var share: SharedFile?
    @Published private(set) var busy: String?
    @Published private(set) var toast = false

    private let imageEditor: any ImageEditing
    private let history: HistoryStore
    private let presentation: Presentation
    private var toastTask: Task<Void, Never>?

    init(project: ProjectPhoto, imageEditor: any ImageEditing, history: HistoryStore, presentation: Presentation) {
        session = EditSession(project: project)
        self.imageEditor = imageEditor
        self.history = history
        self.presentation = presentation
    }

    func requestClose(_ close: @escaping () -> Void) {
        if session.changed {
            presentation.notice = Notice(
                text: "Discard changes?", primary: "Discard", cancel: "Cancel", action: close)
        } else {
            close()
        }
    }

    func select(_ item: EditorTool) {
        switch item {
        case .background, .refine, .upscale:
            tool = item
        case .share:
            Task { await prepareShare() }
        }
    }

    func request(_ operation: Operation) {
        guard busy == nil else { return }
        if case .upscale = operation, !session.canUpscale { return }
        guard imageEditor.isConfigured else {
            presentation.notice = Notice(text: "Online editing is currently unavailable.")
            return
        }
        if AIConsent.isGranted {
            Task { await process(operation) }
        } else {
            presentation.notice = Notice.aiConsent { [weak self] in
                AIConsent.grant()
                Task { await self?.process(operation) }
            }
        }
    }

    private func process(_ operation: Operation) async {
        guard busy == nil else { return }
        defer { busy = nil }
        let photo = session.content
        do {
            switch operation {
            case .upscale(let factor):
                busy = "Enhancing..."
                try await imageEditor.upscale(image: photo.image, factor: factor, apply: applyResult)
                tool = .background
            case .erase:
                busy = "Erasing..."
                let mask = await Task.detached(priority: .userInitiated) {
                    PhotoEngine.mask(for: photo, selecting: true)
                }.value
                guard let mask else { return }
                try await imageEditor.erase(image: photo.image, selection: mask, apply: applyResult)
            }
        } catch PhotoEngine.Failure.writeFailed {
            presentation.notice = Notice(text: "Couldn't store this edit. Check your device storage and try again.")
        } catch ImageProviderError.dailyLimit {
            presentation.notice = .quota
        } catch ImageProviderError.network, ImageProviderError.timeout {
            presentation.notice = .connection
        } catch is CancellationError {
            return
        } catch {
            presentation.notice = .editError
        }
    }

    private func applyResult(_ image: UIImage) async throws {
        let frame = try await Task.detached(priority: .userInitiated) {
            try RenderedFrame(image)
        }.value
        try Task.checkCancellation()
        session.replace(image, frame: frame)
    }

    func save(_ preference: ExportFormat) {
        let format: ExportFormat = session.project.isEraser ? .jpg : preference
        if format == .ask {
            askingFormat = true
        } else {
            Task { await savePhoto(format) }
        }
    }

    private func savePhoto(_ format: ExportFormat) async {
        guard busy == nil else { return }
        busy = "Saving..."
        defer { busy = nil }
        guard await PhotoLibrary.authorize(.addOnly) else {
            presentation.notice = .write
            return
        }
        do {
            var photo = session.content
            if session.project.isEraser { photo.strokes = [] }
            let result = try await history.save(photo, project: session.project, format: format)
            session.markSaved(photo.revision)
            guard case .saved = result else {
                presentation.notice = Notice(text: "Saved to Photos, but couldn't add this edit to History.")
                return
            }
            toast = true
            toastTask?.cancel()
            toastTask = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(1.8)) } catch { return }
                self?.toast = false
            }
        } catch {
            presentation.notice = .saveError
        }
    }

    private func prepareShare() async {
        guard busy == nil else { return }
        busy = "Preparing..."
        defer { busy = nil }
        let photo = session.content
        do {
            share = try await Task.detached(priority: .userInitiated) {
                let data = try PhotoEngine.encode(photo, format: .png)
                let url = URL.temporaryDirectory.appendingPathComponent("Trust Tracker-\(UUID().uuidString).png")
                try data.write(to: url, options: .atomic)
                return SharedFile(url: url, removeAfterSharing: true)
            }.value
        } catch {
            presentation.notice = Notice(text: "Couldn't prepare this photo for sharing. Please try again.")
        }
    }
}
