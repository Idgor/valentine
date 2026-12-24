import SwiftUI

struct HistoryView: View {
    let open: (EditRecord) -> Void
    let close: () -> Void
    @EnvironmentObject private var history: HistoryStore

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                PageHeading(title: "History")
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                        .background(.white, in: Circle())
                }
                .accessibilityLabel("Back to Studio")
                .padding(.top, 14)
            }
            if history.entries.isEmpty {
                VStack(spacing: 18) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(Color.rose)
                        .frame(width: 94, height: 94)
                        .background(Color.panel, in: Circle())
                    Text("Your edits will appear here").foregroundStyle(Color.secondaryText)
                }
                .frame(maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3), spacing: 9) {
                        ForEach(history.entries) { record in
                            Thumbnail(record: record) { open(record) }
                                .contextMenu {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        history.confirmDeletion(record)
                                    }
                                }
                        }
                    }
                    .padding(.bottom, 18)
                }
            }
        }
        .padding(.horizontal, 20)
    }
}
