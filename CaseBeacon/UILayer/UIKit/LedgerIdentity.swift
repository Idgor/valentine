import SwiftUI

struct LedgerIdentity: View {
  let item: ImmigrationCase
  var showPriority = false

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 10) {
        tag
        name.fixedSize()
        Spacer(minLength: 0)
        priority
      }
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          tag
          Spacer()
          priority
        }
        name.padding(.leading, 20)
      }
    }
    .padding(.trailing, 20)
  }

  private var name: some View {
    Text(item.name.isEmpty ? item.receipt.value : item.name)
      .font(.headline).foregroundStyle(Beacon.ink)
      .fixedSize(horizontal: false, vertical: true)
  }

  @ViewBuilder private var priority: some View {
    if showPriority { PriorityLabel(priority: item.priority).foregroundStyle(Beacon.muted) }
  }

  private var tag: some View {
    Text(item.form ?? "USCIS")
      .font(.subheadline.bold())
      .foregroundStyle(.white)
      .padding(.leading, 16).padding(.trailing, 24).padding(.vertical, 7)
      .background(Beacon.navy, in: LedgerIndex())
  }
}

private struct LedgerIndex: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.move(to: .zero)
      path.addLine(to: CGPoint(x: rect.maxX - 12, y: 0))
      path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
      path.addLine(to: CGPoint(x: rect.maxX - 12, y: rect.maxY))
      path.addLine(to: CGPoint(x: 0, y: rect.maxY))
      path.closeSubpath()
    }
  }
}

struct LedgerBar<Content: View>: View {
  @ViewBuilder let content: () -> Content

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 12, content: content).fixedSize(horizontal: true, vertical: false)
      VStack(alignment: .leading, spacing: 4, content: content)
    }
    .font(.subheadline.weight(.semibold))
    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
  }
}
