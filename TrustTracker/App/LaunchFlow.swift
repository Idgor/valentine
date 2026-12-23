import SwiftUI

struct LaunchFlow: View {
    let archive: any EditRepository
    let imageEditor: any ImageEditing

    @StateObject private var presentation = Presentation()
    @AppStorage("finishedWelcome") private var completed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.canvasBase.ignoresSafeArea()
            content
                .disabled(presentation.notice != nil)
                .accessibilityHidden(presentation.notice != nil)
            if let notice = presentation.notice {
                NoticeView(notice: notice) { presentation.notice = nil }
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: reduceMotion ? 0.1 : 0.28), value: completed)
    }

    @ViewBuilder private var content: some View {
        if completed {
            WorkspaceView(archive: archive, imageEditor: imageEditor, presentation: presentation)
                .background(AppBackground())
        } else {
            WelcomeView { completed = true }
        }
    }
}
