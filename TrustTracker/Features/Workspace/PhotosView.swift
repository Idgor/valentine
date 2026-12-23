import SwiftUI

struct PhotosView: View {
    let erasing: Bool
    let active: Bool
    let choose: () -> Void
    let open: (EditRecord) -> Void
    @EnvironmentObject private var history: HistoryStore

    var body: some View {
        GeometryReader { geo in
            let recent = !erasing && !history.entries.isEmpty
            let width = min(geo.size.width - 40, 540)
            let available = geo.size.height - geo.safeAreaInsets.bottom - (recent ? 346 : 200)
            let height = min(width * 1.19, max(214, available))
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    PageHeading(title: erasing ? "Object Eraser" : "Remove Background")
                    VStack(spacing: 19) {
                        PhotoDemo(scene: erasing ? .eraser : .cutout, interactive: true)
                            .frame(height: height)
                            .firstLook(active ? (erasing ? .eraser : .remove) : nil, inline: true)
                            .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
                        MainAction(
                            title: "Choose Photo", icon: "photo.badge.plus", action: choose
                        )
                        .padding(.horizontal, 6)
                        .accessibilityHint("Choose a photo to edit")
                    }
                    .padding(11)
                    .padding(.bottom, 7)
                    .background(Color.panel, in: RoundedRectangle(cornerRadius: 31, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 31).stroke(Color.rose.opacity(0.08)))
                    .shadow(color: .ink.opacity(0.065), radius: 14, y: 6)
                    if recent {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Recent").font(.system(size: 21, weight: .bold))
                            ScrollView(.horizontal, showsIndicators: false) {
                                LazyHStack(spacing: 10) {
                                    ForEach(history.entries.prefix(6)) { record in
                                        Thumbnail(record: record) { open(record) }
                                            .frame(width: 82, height: 82)
                                    }
                                }
                            }
                        }
                        .padding(.top, 5)
                    }
                }
                .frame(width: width)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
