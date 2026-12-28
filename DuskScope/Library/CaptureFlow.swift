import PhotosUI
import SwiftData
import SwiftUI

@MainActor
@Observable
final class CaptureFlow {
    enum Source {
        case camera(MediaTransfer)
        case library(PhotosPickerItem)

        func load() async throws -> MediaTransfer {
            switch self {
            case .camera(let file):
                return file
            case .library(let picked):
                guard let imported = try await picked.loadTransferable(type: MediaTransfer.self) else {
                    throw picked.supportedContentTypes.contains(where: { $0.conforms(to: .movie) })
                        ? MediaError.video : MediaError.photo
                }
                return imported
            }
        }
    }

    var result: Capture?
    var errorMessage: String?
    private(set) var processing: String?
    private var operation: Task<Void, Never>?

    func process(_ source: Source, effect: Effect, context: ModelContext) {
        guard operation == nil else { return }
        processing = "Loading media"
        operation = Task {
            defer {
                processing = nil
                operation = nil
            }
            do {
                let transfer = try await source.load()
                processing = "Applying \(effect.name)"
                result = try await Capture.create(
                    from: transfer.url, video: transfer.isVideo, effect: effect, context: context)
            } catch {
                if !Task.isCancelled { errorMessage = error.localizedDescription }
            }
        }
    }

    func cancel() {
        operation?.cancel()
    }
}

extension View {
    func capturePresentation(_ flow: CaptureFlow, onDismiss: (() -> Void)? = nil) -> some View {
        modifier(CapturePresentation(flow: flow, onDismiss: onDismiss))
    }
}

private struct CapturePresentation: ViewModifier {
    @Bindable var flow: CaptureFlow
    let onDismiss: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .disabled(flow.processing != nil)
            .overlay {
                if let title = flow.processing { ProcessingView(title: title, cancel: flow.cancel) }
            }
            .fullScreenCover(item: $flow.result, onDismiss: onDismiss) { capture in
                ResultView(item: capture, isNew: true)
            }
            .alert(
                "DuskScope",
                isPresented: Binding(
                    get: { flow.errorMessage != nil }, set: { if !$0 { flow.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(flow.errorMessage ?? "")
            }
    }
}
