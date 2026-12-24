import PhotosUI
import SwiftUI

struct WorkspaceView: View {
    @ObservedObject private var presentation: Presentation
    @EnvironmentObject private var account: AccountStore
    @Environment(\.accessibilityReduceMotion) private var reduced
    @StateObject private var model: WorkspaceViewModel
    @StateObject private var chat = ChatViewModel()
    @State private var tab = SectionTab.analytics
    @State private var studio = StudioTool.background
    @State private var showingHistory = false
    @State private var keyboardOverlap: CGFloat = 0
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
        .fullScreenCover(isPresented: $account.showConnect) {
            ConnectView()
        }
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
        TabView(selection: $tab) {
            AnalyticsView().tag(SectionTab.analytics)
            StudioView(
                tool: $studio, showingHistory: $showingHistory, active: activeTab == .studio,
                choose: { model.choose(erasing: studio == .eraser) }, open: model.open
            ).tag(SectionTab.studio)
            ChatView(model: chat, active: tab == .chat).tag(SectionTab.chat)
            SettingsView(presentation: presentation).tag(SectionTab.settings)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .transaction(value: tab) { $0.disablesAnimations = true }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: max(0, FloatingTabBar.height - keyboardOverlap))
        }
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                FloatingTabBar(selection: $tab)
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.keyboardWillChangeFrameNotification)) {
            note in
            let frame = note.userInfo?[UIApplication.keyboardFrameEndUserInfoKey] as? CGRect
            let duration = note.userInfo?[UIApplication.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
            let screen = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen
            let overlap = frame.map { max(0, (screen?.bounds.height ?? 0) - $0.minY) } ?? 0
            withAnimation(.easeOut(duration: duration)) { keyboardOverlap = overlap }
        }
        .foregroundStyle(.black)
        .background(Color.workspace.ignoresSafeArea())
    }
}
