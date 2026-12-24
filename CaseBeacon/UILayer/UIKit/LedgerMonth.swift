import SwiftUI

struct LedgerMonth: View {
  @Binding var day: Date
  let marked: Set<Date>
  private let calendar = Calendar(identifier: .gregorian)
  private let weekdays = ["S", "M", "T", "W", "T", "F", "S"]

  private var start: Date { calendar.dateInterval(of: .month, for: day)?.start ?? day }
  private var offset: Int { calendar.component(.weekday, from: start) - 1 }
  private var count: Int { calendar.range(of: .day, in: .month, for: start)?.count ?? 0 }

  var body: some View {
    VStack(spacing: 10) {
      ViewThatFits(in: .horizontal) {
        HStack {
          monthTitle.fixedSize()
          Spacer(minLength: 0)
          monthButton(-1)
          monthButton(1)
        }
        VStack(spacing: 6) {
          monthTitle.lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
          HStack {
            monthButton(-1)
            Spacer()
            monthButton(1)
          }
        }
      }.padding(.horizontal, 8)
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 7), spacing: 2
      ) {
        ForEach(weekdays.indices, id: \.self) { index in
          Text(weekdays[index]).font(.subheadline.weight(.medium))
            .padding(.bottom, 8).accessibilityHidden(true)
        }
        ForEach(0..<(offset + count), id: \.self) { index in
          if index < offset {
            Color.clear.frame(height: 44).accessibilityHidden(true)
          } else if let date = calendar.date(byAdding: .day, value: index - offset, to: start) {
            cell(date)
          }
        }
      }
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
    .foregroundStyle(.white)
    .padding(.horizontal, 10).padding(.vertical, 18)
    .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 20))
  }

  private var monthTitle: some View {
    Text(day.formatted(.dateTime.month(.wide).year())).font(.title2.bold())
      .accessibilityAddTraits(.isHeader)
  }

  private func monthButton(_ direction: Int) -> some View {
    Button {
      if let date = calendar.date(byAdding: .month, value: direction, to: day) { day = date }
    } label: {
      Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
        .font(.headline).frame(width: 44, height: 44).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(direction < 0 ? "Previous month" : "Next month")
  }

  private func cell(_ date: Date) -> some View {
    let selected = calendar.isDate(date, inSameDayAs: day)
    let today = calendar.isDateInToday(date)
    let hasEntry = marked.contains(calendar.startOfDay(for: date))
    return Button {
      day = date
    } label: {
      ZStack {
        Circle().fill(selected ? Color.white : Color.clear)
          .overlay { if today { Circle().stroke(.white, lineWidth: 1.5) } }
          .padding(2)
        Text(String(calendar.component(.day, from: date)))
          .font(.body.weight(.medium)).monospacedDigit().minimumScaleFactor(0.7)
          .foregroundStyle(selected ? Beacon.navy : Color.white)
        if hasEntry {
          Circle().fill(selected ? Beacon.blue : Beacon.gold).frame(width: 5, height: 5).offset(
            y: 14)
        }
      }
      .frame(maxWidth: .infinity).frame(height: 44).contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
    .accessibilityValue(hasEntry ? "Has a deadline or reminder" : "")
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
