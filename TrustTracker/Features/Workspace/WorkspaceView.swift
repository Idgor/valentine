import PhotosUI
import SwiftUI

struct WorkspaceView: View {
    @ObservedObject private var presentation: Presentation
    @Environment(\.accessibilityReduceMotion) private var reduced
    @StateObject private var model: WorkspaceViewModel
    @State private var tab = SectionTab.remove
    private let imageEditor: any ImageEditing

    init(archive: any EditRepository, imageEditor: any ImageEditing, presentation: Presentation) {
        self.presentation = presentation
        self.imageEditor = imageEditor
        _model = StateObject(wrappedValue: WorkspaceViewModel(archive: archive, presentation: presentation))
    }

    private var activeTab: SectionTab? {
        guard !model.isLoading, !model.wantsPicker, presentation.notice == nil else { return nil }
        return tab
    }

    var body: some View {
        ZStack {
            if let project = model.project {
                EditorView(
                    project: project, imageEditor: imageEditor, history: model.history,
                    presentation: presentation, close: model.closeProject
                )
                .id(project.id)
                .transition(.opacity)
            } else {
                tabs.disabled(model.isLoading)
            }
            if model.isLoading {
                if let image = model.preview {
                    ScanView(image: image)
                } else {
                    Spinner()
                }
            }
        }
        .environmentObject(model.history)
        .animation(.easeOut(duration: reduced ? 0.1 : 0.22), value: model.project?.id)
        .photosPicker(
            isPresented: $model.wantsPicker, selection: $model.selection,
            matching: .images, preferredItemEncoding: .current
        )
        .onChange(of: model.selection) { _, item in
            if let item { model.importPhoto(item) }
        }
        .task { await model.history.load() }
    }

    private var tabs: some View {
        VStack(spacing: 0) {
            TabView(selection: $tab) {
                PhotosView(
                    erasing: false, active: activeTab == .remove,
                    choose: { model.choose(erasing: false) }, open: model.open
                )
                .tag(SectionTab.remove)
                PhotosView(
                    erasing: true, active: activeTab == .eraser,
                    choose: { model.choose(erasing: true) }, open: model.open
                )
                .tag(SectionTab.eraser)
                HistoryView(open: model.open)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .firstLook(activeTab == .history ? .history : nil)
                    .tag(SectionTab.history)
                SettingsView(presentation: presentation).tag(SectionTab.settings)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .transaction(value: tab) { $0.disablesAnimations = true }
            FloatingTabBar(selection: $tab)
        }
        .frame(maxWidth: 640)
    }
}
