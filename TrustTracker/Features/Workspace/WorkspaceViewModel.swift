import Combine
import PhotosUI
import SwiftUI

@MainActor
final class WorkspaceViewModel: ObservableObject {
    @Published private(set) var project: ProjectPhoto?
    @Published private(set) var preview: UIImage?
    @Published private(set) var isLoading = false
    @Published var wantsPicker = false
    @Published var selection: PhotosPickerItem?

    let history: HistoryStore
    private let presentation: Presentation
    private var erasing = false

    init(archive: any EditRepository, presentation: Presentation) {
        self.history = HistoryStore(repository: archive, presentation: presentation)
        self.presentation = presentation
    }

    func closeProject() {
        project = nil
    }

    func choose(erasing: Bool) {
        guard !isLoading else { return }
        self.erasing = erasing
        Task {
            if await PhotoLibrary.authorize(.readWrite) {
                wantsPicker = true
            } else {
                presentation.notice = .photos
            }
        }
    }

    func open(_ record: EditRecord) {
        guard !isLoading else { return }
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                project = try await history.open(record)
            } catch {
                presentation.notice = Notice(text: "Couldn't open this photo.")
            }
        }
    }

    func importPhoto(_ item: PhotosPickerItem) {
        guard !isLoading else { return }
        isLoading = true
        Task {
            defer {
                isLoading = false
                preview = nil
                selection = nil
            }
            do {
                project = try await load(item)
            } catch PhotoEngine.Failure.noSubject {
                presentation.notice = .noSubject
            } catch is CancellationError {
                return
            } catch {
                presentation.notice = Notice(text: "Couldn't open this photo. Please try again.")
            }
        }
    }

    private func load(_ item: PhotosPickerItem) async throws -> ProjectPhoto {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw PhotoEngine.Failure.invalidPhoto
        }
        let image = try await Task.detached(priority: .userInitiated) {
            try PhotoEngine.decode(data)
        }.value
        preview = image
        if erasing {
            return ProjectPhoto(original: image, content: Composition(image: image), isEraser: true)
        }
        let matte = try await Task.detached(priority: .userInitiated) {
            try PhotoEngine.foreground(of: image)
        }.value
        return ProjectPhoto(original: image, content: Composition(image: image, matte: matte))
    }
}
