import SwiftUI

struct EditorView: View {
    @ObservedObject private var presentation: Presentation
    @AppStorage(ExportFormat.key) private var format = ExportFormat.ask
    @StateObject private var model: EditorViewModel
    @State private var brush = BrushStroke.Mode.erase
    @State private var comparing = false
    @State private var size: CGFloat = 35
    private let close: () -> Void

    init(
        project: ProjectPhoto, imageEditor: any ImageEditing, history: HistoryStore,
        presentation: Presentation, close: @escaping () -> Void
    ) {
        _model = StateObject(
            wrappedValue: EditorViewModel(
                project: project, imageEditor: imageEditor, history: history, presentation: presentation))
        self.presentation = presentation
        self.close = close
    }

    private var session: EditSession { model.session }

    private var erasing: Bool { session.project.isEraser }
    private var activeBrush: BrushStroke.Mode? {
        if erasing { return .select }
        return model.tool == .refine ? brush : nil
    }

    private var guide: FeatureGuide? {
        guard !comparing, !model.askingFormat, model.busy == nil, model.share == nil,
            presentation.notice == nil
        else { return nil }
        if erasing { return .eraseSelection }
        switch model.tool {
        case .background: return .background
        case .refine: return .refine
        case .upscale: return .upscale
        case .share: return nil
        }
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                topBar
                PhotoCanvas(
                    original: session.project.original, photo: session.content, comparing: comparing,
                    brush: activeBrush, diameter: size, commit: { model.session.paint($0) }
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .firstLook(guide)
                if erasing {
                    eraseBar
                } else {
                    CompareButton(active: $comparing).padding(.vertical, 9)
                    panel
                }
            }
            .disabled(model.busy != nil || model.askingFormat)
            .accessibilityHidden(model.askingFormat)
            if model.askingFormat {
                ExportMenu(transparent: session.content.background == .transparent) { choice in
                    model.askingFormat = false
                    if let choice { model.save(choice) }
                }
            }
            if let busy = model.busy { Spinner(label: busy) }
            if model.toast {
                Label("Saved to Photos", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .padding(.horizontal, 20).padding(.vertical, 14)
                    .background(Color.control, in: Capsule())
                    .shadow(radius: 10)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: model.toast)
        .onChange(of: session.canUpscale) { _, available in
            if !available && model.tool == .upscale { model.tool = .background }
        }
        .sheet(item: $model.share) { item in
            ActivitySheet(item: item) { _ in model.share = nil }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                model.requestClose(close)
            } label: {
                Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Back")
            Spacer()
            if !erasing {
                HistoryButtons(session: $model.session)
            } else {
                Text("Object Eraser").font(.headline)
            }
            Spacer()
            Button {
                model.save(format)
            } label: {
                Text("Save").font(.system(size: 16, weight: .bold))
                    .frame(width: 78, height: 38)
                    .foregroundStyle(.white)
                    .background(LinearGradient.action, in: Capsule())
                    .contentShape(Rectangle())
            }
            .disabled(erasing && !session.content.strokes.isEmpty)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 17).padding(.leading, 6)
        .padding(.vertical, 8)
    }

    private var panel: some View {
        VStack(spacing: 9) {
            switch model.tool {
            case .background:
                BackgroundPanel(selected: session.content.background) { model.session.set($0) }
            case .refine:
                VStack(spacing: 16) {
                    HStack(spacing: 12) {
                        brushButton("Erase", icon: "eraser.fill", mode: .erase)
                        brushButton("Restore", icon: "paintbrush.pointed.fill", mode: .restore)
                    }
                    BrushControl(diameter: $size)
                }
                .padding(.horizontal, 23).frame(height: 130)
            case .upscale:
                VStack(spacing: 8) {
                    Text("Upscale").font(.headline)
                    Text("Up to \(PhotoEngine.maxSide) px on the longer side")
                        .font(.caption).foregroundStyle(Color.secondaryText)
                    HStack(spacing: 14) {
                        ForEach([2, 4], id: \.self) { factor in
                            MainAction(title: "\(factor)x", height: 49) { model.request(.upscale(factor)) }
                        }
                    }
                }
                .padding(.horizontal, 23).frame(height: 125)
            case .share:
                EmptyView()
            }
            if !session.canUpscale {
                Text("Already high resolution").font(.caption).foregroundStyle(Color.secondaryText)
            }
            Divider().opacity(0.35)
            ToolPicker(selection: model.tool, highResolution: !session.canUpscale, select: model.select)
        }
        .padding(.top, 9)
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .background(Color.panel.ignoresSafeArea(edges: .bottom))
    }

    private var eraseBar: some View {
        VStack(spacing: 9) {
            Text(session.content.strokes.isEmpty ? "Brush over or circle an object" : "Tap Erase to fill the selection")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.secondaryText)
            BrushControl(diameter: $size)
            HStack(spacing: 10) {
                HistoryButtons(session: $model.session)
                Spacer(minLength: 0)
                CompareButton(active: $comparing)
            }
            MainAction(title: "Erase", icon: "eraser.fill", height: 52) { model.request(.erase) }
                .disabled(session.content.strokes.isEmpty)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 20)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background(Color.panel.ignoresSafeArea(edges: .bottom))
    }

    private func brushButton(_ title: String, icon: String, mode: BrushStroke.Mode) -> some View {
        Button {
            brush = mode
        } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 47)
                .foregroundStyle(brush == mode ? Color.white : .ink)
                .background(brush == mode ? Color.rose : .control, in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(brush == mode ? .isSelected : [])
    }
}
