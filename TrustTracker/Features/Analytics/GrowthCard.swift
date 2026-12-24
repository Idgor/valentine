import Charts
import SwiftUI

struct GrowthCard: View {
    let feed: AudienceFeed

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(AudienceMetric.growth.rawValue).font(.system(size: 16, weight: .semibold))
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
            }
            HStack(spacing: 10) {
                Text(feed.growth, format: .number.sign(strategy: .always()))
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.rose)
                Image(systemName: feed.growth >= 0 ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis")
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.rose)
                    .frame(width: 34, height: 27)
                    .background(Color.control, in: Capsule())
            }
            chart
                .frame(height: 115)
                .padding(.vertical, 7)
                .padding(.horizontal, 7)
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { tick in
                    let index = tick * (feed.days.count - 1) / 6
                    let date = feed.days[index].date
                    if tick > 0 { Spacer(minLength: 1) }
                    if tick == 0 || !sameMonth(date, feed.days[index - 1].date) {
                        Text(date, format: .dateTime.month(.abbreviated).day())
                    } else {
                        Text(date, format: .dateTime.day())
                    }
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(Color.tabLabel)
            .lineLimit(1)
            .padding(.horizontal, 3)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Growth: \(feed.growth). \(feed.period.title)")
        .accessibilityHint("See new and lost followers")
    }

    private func sameMonth(_ first: Date, _ second: Date) -> Bool {
        Calendar.current.isDate(first, equalTo: second, toGranularity: .month)
    }

    private var chart: some View {
        Chart(feed.days, id: \.date) { item in
            let x = PlottableValue.value("Day", item.date)
            let y = PlottableValue.value("Growth", item.net)
            AreaMark(x: x, y: y)
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.rose.opacity(0.07))
            LineMark(x: x, y: y)
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .foregroundStyle(Color.rose)
            if item.date == feed.days.last?.date {
                PointMark(x: x, y: y)
                    .symbol {
                        Circle().fill(Color.rose)
                            .frame(width: 10, height: 10)
                            .padding(2).background(.white, in: Circle())
                            .shadow(color: .rose.opacity(0.26), radius: 3)
                    }
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(Color.black.opacity(0.07))
            }
        }
    }
}
