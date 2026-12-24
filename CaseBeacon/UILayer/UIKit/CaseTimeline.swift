import SwiftUI

struct CaseTimeline: View {
    let item: ImmigrationCase
    private let stages: [CaseStage] = [.received, .reviewing, .decision]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Timeline").font(.title2.bold())
            if let active = stages.firstIndex(of: item.current.status.stage) {
                let layout =
                    typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    ForEach(stages.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 6) {
                            Capsule().fill(index <= active ? Beacon.navy : Beacon.paper).frame(height: 5)
                            Text(stages[index].rawValue.capitalized)
                                .font(.subheadline.weight(index == active ? .bold : .regular))
                                .foregroundStyle(index == active ? Beacon.navy : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(index == active ? .isSelected : [])
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach([item.current] + item.previous.reversed()) { event in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Circle().fill(event.id == item.current.id ? Beacon.navy : Beacon.muted).frame(
                                width: 10, height: 10)
                            if event.id != (item.previous.first ?? item.current).id {
                                Rectangle().fill(Beacon.muted.opacity(0.25)).frame(width: 2)
                            }
                        }.padding(.top, 5)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(
                                event.status.eventDate?.noticeDate
                                    ?? "First seen \(event.observedAt.formatted(date: .abbreviated, time: .omitted))"
                            )
                            .font(.caption).foregroundStyle(Beacon.muted)
                            if event.id == item.current.id {
                                Text(event.status.title).font(.headline)
                            } else {
                                DisclosureGroup(event.status.title) {
                                    Text(event.status.text).textSelection(.enabled).padding(.top, 6)
                                }
                            }
                        }.padding(.bottom, 16)
                    }.fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
