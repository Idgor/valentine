import SwiftUI

/// The artboard scales as a unit. All essential information is also in the page copy.
struct IntroIllustration: View {
  let page: OnboardingCase
  let selected: Bool
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var scene
  @State private var progress: CGFloat = 0
  @State private var visible = false

  var body: some View {
    Color.clear
      .aspectRatio(340.0 / 264.0, contentMode: .fit)
      .overlay {
        GeometryReader { bounds in
          let scale = min(bounds.size.width / 340, bounds.size.height / 264)
          IntroScene(page: page, progress: reduced ? 1 : progress)
            .frame(width: 340, height: 264)
            .scaleEffect(scale)
            .position(x: bounds.size.width / 2, y: bounds.size.height / 2)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(page.messageText)
      .onScrollVisibilityChange(threshold: 0.2) { visible = $0 }
      .onChange(of: selected && visible && scene == .active && !reduced, initial: true) { _, play in
        if play && progress == 0 {
          withAnimation(.linear(duration: 1.35)) { progress = 1 }
        } else if !play && (progress > 0 || reduced) {
          var transaction = Transaction(animation: nil)
          transaction.disablesAnimations = true
          withTransaction(transaction) { progress = 1 }
        }
      }
  }
}

private struct IntroScene: View, Animatable {
  let page: OnboardingCase
  var progress: CGFloat
  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  private func phase(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
    let unit = min(1, max(0, (progress - start) / (end - start)))
    return unit * unit * (3 - 2 * unit)
  }

  var body: some View {
    ZStack {
      Beacon.navy
      switch page {
      case .receipt: notice
      case .timeline: history
      case .reminders: planner
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
  }

  private var notice: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 11).fill(Beacon.muted)
        .frame(width: 250, height: 195)
        .rotationEffect(.degrees(-8)).position(x: 159, y: 154)
      VStack(alignment: .leading, spacing: 13) {
        Text("RECEIPT NOTICE")
          .font(.system(size: 13, weight: .bold)).tracking(1.4).foregroundStyle(Beacon.muted)
        VStack(alignment: .leading, spacing: 4) {
          Text("Receipt Number").font(.system(size: 14, weight: .medium))
          Text("IOE 0000000123").font(.system(size: 21, weight: .bold)).monospacedDigit()
        }
        .foregroundStyle(Beacon.ink)
        .padding(.horizontal, 11).padding(.vertical, 9)
        .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 7))
        .overlay {
          RoundedRectangle(cornerRadius: 7).trim(from: 0, to: phase(0.35, 0.94))
            .stroke(Beacon.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        ForEach(0..<3, id: \.self) { line in
          Capsule().fill(Beacon.muted.opacity(0.18))
            .frame(width: line == 2 ? 113 : 193, height: 6)
        }
      }
      .padding(22)
      .frame(width: 248, height: 216, alignment: .topLeading)
      .background(.white, in: RoundedRectangle(cornerRadius: 11))
      .position(x: 175, y: 144 + 44 * (1 - phase(0, 0.46)))
      Path { path in
        path.move(to: CGPoint(x: 0, y: 174))
        path.addLine(to: CGPoint(x: 170, y: 222))
        path.addLine(to: CGPoint(x: 340, y: 174))
        path.addLine(to: CGPoint(x: 340, y: 264))
        path.addLine(to: CGPoint(x: 0, y: 264))
        path.closeSubpath()
      }.fill(Beacon.blue)
      Path { path in
        path.move(to: CGPoint(x: 0, y: 264))
        path.addLine(to: CGPoint(x: 170, y: 205))
        path.addLine(to: CGPoint(x: 340, y: 264))
        path.closeSubpath()
      }.fill(Beacon.muted)
    }
  }

  private var history: some View {
    ZStack(alignment: .topLeading) {
      IntroHarbor(sweep: phase(0.05, 0.85))
      Text("CASE TIMELINE")
        .font(.system(size: 13, weight: .bold)).tracking(1.4)
        .offset(x: 25, y: 24)
      Path { path in
        path.move(to: CGPoint(x: 32, y: 73))
        path.addLine(to: CGPoint(x: 32, y: 137))
        path.addQuadCurve(to: CGPoint(x: 43, y: 148), control: CGPoint(x: 32, y: 148))
      }
      .trim(from: 0, to: phase(0.16, 0.74))
      .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
      Circle().stroke(.white, lineWidth: 2).frame(width: 10, height: 10).position(x: 32, y: 68)
      VStack(alignment: .leading, spacing: 5) {
        Text("Previously").font(.system(size: 14, weight: .medium))
        Text("Case received").font(.system(size: 18, weight: .semibold))
      }.offset(x: 53, y: 60)
      VStack(alignment: .leading, spacing: 6) {
        Text("Now").font(.system(size: 15, weight: .bold)).foregroundStyle(Beacon.gold)
        Text("Evidence\nrequested").font(.system(size: 27, weight: .bold)).fixedSize()
      }.offset(x: 53, y: 136 + 7 * (1 - phase(0.56, 0.94)))
    }.foregroundStyle(.white)
  }

  private var planner: some View {
    ZStack {
      RoundedRectangle(cornerRadius: 15).fill(Beacon.muted)
        .frame(width: 233, height: 170).rotationEffect(.degrees(6)).position(x: 184, y: 131)
      VStack(spacing: 0) {
        Text("JUNE").font(.system(size: 15, weight: .bold)).tracking(2)
          .frame(width: 218, height: 48).background(Beacon.blue).foregroundStyle(.white)
        HStack(spacing: 16) {
          ForEach(17...19, id: \.self) { number in
            Text(String(number)).font(.system(size: 24, weight: .semibold)).monospacedDigit()
              .foregroundStyle(Beacon.ink).frame(width: 45, height: 45)
              .overlay {
                if number == 18 {
                  Circle().trim(from: 0, to: phase(0.04, 0.55))
                    .stroke(Beacon.gold, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                }
              }
          }
        }.padding(.top, 12)
        Spacer()
      }
      .frame(width: 218, height: 162)
      .background(.white).clipShape(RoundedRectangle(cornerRadius: 14))
      .position(x: 158, y: 117)
      ForEach([96, 220], id: \.self) { x in
        Capsule().fill(Beacon.gold).frame(width: 10, height: 27).position(x: CGFloat(x), y: 36)
      }
      HStack(spacing: 13) {
        Image(systemName: "bell.fill").font(.system(size: 23)).foregroundStyle(Beacon.gold)
          .rotationEffect(.degrees(12 * sin(Double(phase(0.61, 1)) * 2 * .pi)), anchor: .top)
        VStack(alignment: .leading, spacing: 6) {
          Text("MY REMINDER   /   10:00 AM").font(.system(size: 12, weight: .bold)).foregroundStyle(
            Beacon.muted)
          Text("Find the notice").font(.system(size: 19, weight: .semibold)).foregroundStyle(
            Beacon.ink)
        }
      }
      .frame(width: 246, height: 76)
      .background(Beacon.paper, in: RoundedRectangle(cornerRadius: 15))
      .overlay { RoundedRectangle(cornerRadius: 15).stroke(Beacon.navy, lineWidth: 3) }
      .position(x: 187 + 32 * (1 - phase(0.32, 0.8)), y: 194)
    }
  }
}
