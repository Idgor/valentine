import SwiftUI

enum StudioTool: String, CaseIterable {
    case background = "BG Remover"
    case eraser = "Eraser"
}

struct StudioView: View {
    @Binding var tool: StudioTool
    @Binding var showingHistory: Bool
    let active: Bool
    let choose: () -> Void
    let open: (EditRecord) -> Void
    @EnvironmentObject private var history: HistoryStore

    var body: some View {
        if showingHistory {
            HistoryView(open: open) { showingHistory = false }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .firstLook(active && !history.entries.isEmpty ? .history : nil)
        } else {
            tools
        }
    }

    private var tools: some View {
        GeometryReader { geo in
            let recent = !history.entries.isEmpty
            let width = min(max(1, geo.size.width - 32), 540)
            let available = geo.size.height - (recent ? 420 : 276)
            let height = min(width * 1.14, max(222, available))
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header
                    selector
                    VStack(spacing: 19) {
                        PhotoDemo(scene: tool == .eraser ? .eraser : .cutout, interactive: true)
                            .id(tool)
                            .frame(height: height)
                            .firstLook(active ? (tool == .eraser ? .eraser : .remove) : nil, inline: true)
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

    private var header: some View {
        HStack {
            PageHeading(title: "Studio")
            Button {
                showingHistory = true
            } label: {
                Label("History", systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .padding(.top, 14)
        }
    }

    private var selector: some View {
        HStack(spacing: 4) {
            ForEach(StudioTool.allCases, id: \.self) { option in
                let selected = option == tool
                Button {
                    tool = option
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option == .eraser ? "eraser.fill" : "person.crop.square")
                        Text(option.rawValue)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? .white : Color.ink)
                    .frame(maxWidth: .infinity, minHeight: 45)
                    .padding(.horizontal, 8)
                    .background {
                        if selected { Capsule().fill(Color.rose) }
                    }
                    .contentShape(Rectangle())
                }
                .frame(maxWidth: .infinity)
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(.white, in: Capsule())
    }
}
