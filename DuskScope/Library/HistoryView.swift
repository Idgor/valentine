import SwiftUI
import SwiftData

struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Capture.createdAt, order: .reverse) private var items: [Capture]
    @State private var selected: Capture?
    @State private var toDelete: Capture?
    @State private var deleteFailed = false
    let openEffects: () -> Void

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView {
                    Label("No captures yet", systemImage: "photo.stack")
                } description: {
                    Text("Your edited photos and videos will appear here automatically.")
                } actions: {
                    Button(action: openEffects) {
                        Text("Explore effects").padding(.horizontal, 14).foregroundStyle(Color.heatAccent)
                    }
                    .buttonStyle(PressStyle())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 138, maximum: 255), spacing: 12)], spacing: 12) {
                        ForEach(items) { item in
                            cell(item)
                        }
                    }
                    .padding(18)
                }
                .scrollIndicators(.hidden)
            }
        }
        .fullScreenCover(item: $selected) { item in
            ResultView(item: item, isNew: false)
        }
        .confirmationDialog(
            "Delete from History?",
            isPresented: Binding(
                get: { toDelete != nil }, set: { if !$0 { toDelete = nil } }
            ), titleVisibility: .visible, presenting: toDelete
        ) { item in
            Button("Delete", role: .destructive) {
                do { try item.delete(in: context) } catch { deleteFailed = true }
            }
        } message: { _ in
            Text("Copies saved to Photos won’t be deleted.")
        }
        .alert("Couldn’t delete this capture", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func cell(_ item: Capture) -> some View {
        Button {
            selected = item
        } label: {
            Rectangle()
                .fill(Color.surface)
                .aspectRatio(0.84, contentMode: .fit)
                .overlay {
                    if let uiImage = UIImage(data: item.thumbnail) {
                        Image(uiImage: uiImage).resizable().scaledToFill()
                    }
                }
                .overlay {
                    LinearGradient(colors: [.clear, .black.opacity(0.84)], startPoint: .center, endPoint: .bottom)
                }
                .overlay(alignment: .topTrailing) {
                    if item.isVideo {
                        Image(systemName: "play.fill").font(.caption)
                            .padding(10).background(.ultraThinMaterial, in: Circle()).padding(10)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.effect.name).font(.headline)
                        Text(item.createdAt, format: .dateTime.month().day().hour().minute())
                            .font(.caption).foregroundStyle(.white.opacity(0.8))
                    }
                    .padding(14)
                }
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { toDelete = item }
        }
    }
}
