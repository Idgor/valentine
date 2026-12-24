import AVKit
import StoreKit
import SwiftData
import SwiftUI

struct ResultView: View {
    let item: Capture
    let isNew: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @State private var layers: PhotoLayers?
    @State private var player: AVPlayer?
    @State private var compare = false
    @State private var confirmDelete = false
    @State private var exporting = false
    @State private var savingEdit = false
    @State private var saved = false
    @State private var failure: Error?
    @State private var share: SharedMedia?
    @State private var strength: Double

    init(item: Capture, isNew: Bool) {
        self.item = item
        self.isNew = isNew
        _strength = State(initialValue: item.strength)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ScopeButton(symbol: .close, label: "Close") { dismiss() }
                Spacer()
                Label {
                    Text(item.effect.name)
                } icon: {
                    item.effect.icon(size: 22)
                }
                .font(.scopeLabel(18))
                .foregroundStyle(item.effect.color)
                Spacer()
                ScopeButton(symbol: .trash, label: "Delete") { confirmDelete = true }
                    .confirmationDialog("Delete from History?", isPresented: $confirmDelete, titleVisibility: .visible)
                {
                    Button("Delete", role: .destructive, action: delete)
                } message: {
                    Text("Copies saved to Photos won’t be deleted.")
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 18)

            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black)
                .clipped()
                .overlay(alignment: .topTrailing) {
                    if layers != nil {
                        compareControl.padding(12)
                    }
                }
                .layoutPriority(-1)
            VStack(spacing: 15) {
                if !item.isVideo { adjustment }
                HStack(spacing: 12) {
                    Button {
                        export(save: true)
                    } label: {
                        Label(
                            saved ? "Saved to Photos" : "Save to Photos",
                            systemImage: saved ? "checkmark" : "arrow.down.to.line"
                        )
                        .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .buttonStyle(PrimaryButton())
                    Button {
                        export(save: false)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.title3.weight(.semibold))
                            .frame(width: 62, height: 54)
                            .foregroundStyle(.white)
                            .background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Share")
                    .buttonStyle(PressStyle())
                }
            }
            .disabled(layers == nil && player == nil)
            .frame(maxWidth: 590)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color.canvas.ignoresSafeArea())
        .disabled(exporting || savingEdit)
        .overlay {
            if exporting { ProcessingView(title: "Preparing export") }
        }
        .task { await load() }
        .onDisappear { player?.pause() }
        .sheet(item: $share) { media in
            ActivitySheet(file: media.url, temporary: media.temporary)
                .presentationDetents([.medium, .large])
        }
        .alert(
            "DuskScope",
            isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } }
            )
        ) {
            if (failure as? MediaError) == .photosDenied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure?.localizedDescription ?? "")
        }
    }

    @ViewBuilder private var preview: some View {
        if let player {
            VideoPlayer(player: player)
        } else if let layers {
            ZStack {
                Image(decorative: layers.original, scale: 1).resizable().scaledToFit()
                Image(decorative: layers.filtered, scale: 1).resizable().scaledToFit()
                    .opacity(compare ? 0 : strength)
            }
            .drawingGroup(colorMode: .linear)
            .accessibilityLabel(compare ? "Original photo" : "Edited photo")
        } else {
            ProgressView()
        }
    }

    private var compareControl: some View {
        ScopeButton(
            symbol: .compare, label: compare ? "Show effect" : "Show original",
            tint: compare ? .heatAccent : .white, feedback: .selection
        ) {
            compare.toggle()
        }
        .overlay(alignment: .trailing) {
            if compare {
                Text("Original").font(.caption.bold()).fixedSize()
                    .padding(8).background(.black.opacity(0.7), in: Capsule())
                    .offset(x: -56)
                    .allowsHitTesting(false)
            }
        }
    }

    private var adjustment: some View {
        VStack(spacing: 6) {
            HStack {
                Label("Intensity", systemImage: "slider.horizontal.3")
                Spacer()
                Text(strength, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit().foregroundStyle(Color.heatAccent)
            }
            .font(.subheadline.weight(.semibold))
            Slider(value: $strength) { editing in
                compare = false
                saved = false
                if !editing { storeEdit() }
            }
            .frame(minHeight: 44)
            .accessibilityLabel("Effect intensity")
        }
    }

    private func load() async {
        if item.isVideo {
            player = AVPlayer(url: item.source)
            player?.play()
            return
        }
        do {
            layers = try await MediaProcessor.shared.layers(source: item.source, effect: item.effect)
            if isNew {
                try await Task.sleep(for: .seconds(1.5))
                if !exporting, !savingEdit, share == nil, !confirmDelete, failure == nil,
                    ReviewMilestone.claimFirstPhoto()
                {
                    requestReview()
                }
            }
        } catch is CancellationError {
            return
        } catch {
            failure = error
        }
    }

    private func storeEdit() {
        guard item.strength != strength else { return }
        TapFeedback.selection.play()
        savingEdit = true
        Task {
            defer { savingEdit = false }
            do {
                let thumbnail = try await MediaProcessor.shared.photoThumbnail(
                    source: item.source, effect: item.effect, strength: strength
                )
                item.thumbnail = thumbnail
                item.strength = strength
                try context.save()
            } catch {
                context.rollback()
                strength = item.strength
                failure = error
            }
        }
    }

    private func export(save: Bool) {
        player?.pause()
        compare = false
        exporting = true
        Task {
            defer { exporting = false }
            do {
                let url: URL
                if item.isVideo {
                    url = item.source
                } else {
                    url = try await MediaProcessor.shared.exportPhoto(
                        source: item.source, effect: item.effect, strength: strength
                    )
                }
                if save {
                    defer { if !item.isVideo { try? FileManager.default.removeItem(at: url) } }
                    try await MediaAccess.save(url, video: item.isVideo)
                    saved = true
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } else {
                    share = SharedMedia(url: url, temporary: !item.isVideo)
                }
            } catch {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                failure = error
            }
        }
    }

    private func delete() {
        player?.pause()
        do {
            try item.delete(in: context)
            dismiss()
        } catch {
            failure = error
        }
    }
}

private struct SharedMedia: Identifiable {
    let url: URL
    let temporary: Bool
    var id: URL { url }
}

private struct ActivitySheet: UIViewControllerRepresentable {
    let file: URL
    let temporary: Bool

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        if temporary {
            sheet.completionWithItemsHandler = { _, _, _, _ in
                try? FileManager.default.removeItem(at: file)
            }
        }
        return sheet
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
