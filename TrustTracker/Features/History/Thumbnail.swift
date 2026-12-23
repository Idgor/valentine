import SwiftUI

struct Thumbnail: View {
    @EnvironmentObject private var history: HistoryStore
    let record: EditRecord
    let action: () -> Void
    @State private var image: UIImage?

    var body: some View {
        Button(action: action) {
            Checkerboard(tile: 8)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let image { Image(uiImage: image).resizable().scaledToFill() }
                }
                .clipShape(RoundedRectangle(cornerRadius: 15))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Photo edited \(record.date.formatted())")
        .task(id: record.id) {
            image = await history.thumbnail(record)
        }
    }
}
