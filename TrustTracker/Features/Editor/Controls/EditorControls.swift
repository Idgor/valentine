import SwiftUI

enum EditorTool: String, CaseIterable {
    case background = "Background"
    case refine = "Refine"
    case upscale = "Upscale"
    case share = "Share"

    var symbol: String {
        switch self {
        case .background: "photo.stack"
        case .refine: "paintbrush.pointed"
        case .upscale: "sparkles"
        case .share: "square.and.arrow.up"
        }
    }
}

struct ToolPicker: View {
    let selection: EditorTool
    let highResolution: Bool
    let select: (EditorTool) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(EditorTool.allCases, id: \.self) { tool in
                let unavailable = tool == .upscale && highResolution
                Button {
                    select(tool)
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tool.symbol).font(.system(size: 21, weight: .medium))
                            .frame(height: 24)
                        Text(tool.rawValue).font(.system(size: 12, weight: .medium))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .contentShape(Rectangle())
                    .foregroundStyle(selection == tool ? Color.rose : .secondaryText)
                    .opacity(unavailable ? 0.45 : 1)
                }
                .buttonStyle(.plain)
                .disabled(unavailable)
                .accessibilityAddTraits(selection == tool ? .isSelected : [])
            }
        }
    }
}

struct BrushControl: View {
    @Binding var diameter: CGFloat
    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: "circle.fill").font(.system(size: 8))
            Slider(value: $diameter, in: 5...100, step: 1).tint(.rose)
                .accessibilityLabel("Brush size")
            Image(systemName: "circle.fill").font(.system(size: 20))
            Text("\(Int(diameter))").monospacedDigit().frame(minWidth: 32)
        }
        .font(.subheadline.weight(.medium))
    }
}

struct CompareButton: View {
    @Binding var active: Bool
    @GestureState private var held = false
    var body: some View {
        Label("Compare", systemImage: "rectangle.split.2x1")
            .font(.system(size: 14, weight: .semibold))
            .padding(.horizontal, 18)
            .frame(height: 39)
            .foregroundStyle(active ? Color.white : .ink)
            .background(active ? Color.rose : .control, in: Capsule())
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($held) { _, state, _ in state = true })
            .onChange(of: held) { _, value in active = value }
            .onDisappear { active = false }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { active.toggle() }
    }
}

struct HistoryButtons: View {
    @Binding var session: EditSession

    var body: some View {
        HStack(spacing: 1) {
            Button {
                session.undo()
            } label: {
                Image(systemName: "arrow.uturn.backward").frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .disabled(!session.canUndo).accessibilityLabel("Undo")
            Button {
                session.redo()
            } label: {
                Image(systemName: "arrow.uturn.forward").frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .disabled(!session.canRedo).accessibilityLabel("Redo")
        }
        .font(.system(size: 19, weight: .semibold))
        .buttonStyle(.plain)
    }
}
