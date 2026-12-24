import SwiftUI

/// A read-only example. Playback never creates a case, schedules a reminder or asks for permission.
struct GuideExample: View {
  let step: GuideStep
  @Environment(\.accessibilityReduceMotion) private var reduced
  @Environment(\.scenePhase) private var phase
  @State private var visible = false
  @State private var beat = 0
  @State private var replay = 0

  private var live: Bool { visible && phase == .active && !reduced }

  var body: some View {
    VStack(spacing: 0) {
      if !reduced {
        Button(action: replayScene) {
          Label("Replay", systemImage: "arrow.counterclockwise")
            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(Beacon.paper)
      }
      // Scale only the illustration. The full instructions and controls use Dynamic Type.
      Color.clear.aspectRatio(320.0 / 258.0, contentMode: .fit)
        .overlay {
          GeometryReader { proxy in
            GuideScene(step: step, beat: reduced ? 3 : beat)
              .frame(width: 320, height: 258)
              .dynamicTypeSize(.large)
              .scaleEffect(proxy.size.width / 320, anchor: .topLeading)
              .allowsHitTesting(false)
          }
        }
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture(perform: replayScene)
        .accessibilityHidden(true)
    }
    .background(Color.white)
    .clipShape(RoundedRectangle(cornerRadius: 20))
    .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Beacon.muted.opacity(0.22)) }
    .onScrollVisibilityChange(threshold: 0.15) { visible = $0 }
    .onDisappear { visible = false }
    .onChange(of: reduced) { if reduced { beat = 3 } }
    .task(id: Playback(live: live, replay: replay)) {
      guard live else { return }
      let pauses = step == .tabs ? [800, 1450, 1700] : [670, 1150, 1200]
      while beat < pauses.count {
        do {
          try await Task.sleep(for: .milliseconds(pauses[beat]))
        } catch {
          return
        }
        guard !Task.isCancelled else { return }
        withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.44)) { beat += 1 }
      }
    }
  }

  private func replayScene() {
    guard !reduced else { return }
    replay += 1
    withAnimation(.easeInOut(duration: 0.24)) { beat = 0 }
  }

  private struct Playback: Equatable {
    let live: Bool
    let replay: Int
  }
}

struct GuideScene: View {
  let step: GuideStep
  let beat: Int

  var body: some View {
    Group {
      switch step {
      case .add: receipt
      case .check: checks
      case .history: timeline
      case .reminder: reminder
      case .tabs: tabs
      case .alerts: notification
      }
    }
    .font(.subheadline)
    .foregroundStyle(Beacon.ink)
    .padding(.horizontal, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var receipt: some View {
    VStack(spacing: 12) {
      HStack {
        Text("Cases").font(.title2.bold())
        Spacer()
        Label("Add a case", systemImage: "plus").guideLink().marked(beat == 0)
      }
      VStack(alignment: .leading, spacing: 9) {
        HStack {
          VStack(alignment: .leading, spacing: 5) {
            Text("RECEIPT NOTICE").font(.caption2.bold())
            VStack(alignment: .leading, spacing: 1) {
              Text("Receipt Number").font(.caption2)
              Text("IOE••••••••••").font(.footnote.monospaced().bold())
            }
            .padding(4).background(Beacon.paper, in: RoundedRectangle(cornerRadius: 4))
            .marked(beat == 1, inset: 1)
          }
          .foregroundStyle(Beacon.navy).padding(8)
          .background(.white, in: RoundedRectangle(cornerRadius: 6))
          Spacer()
          BeaconArt().frame(width: 102, height: 67)
        }
        Rectangle().stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
          .frame(height: 1).foregroundStyle(.white.opacity(0.5))
        HStack {
          Text("Receipt number").font(.footnote.weight(.medium))
          Spacer()
          if beat < 2 {
            Text("Paste").bold().marked(beat == 1)
          } else {
            Text("IOE••••••••••").monospaced().bold().marked(beat == 2)
              .transition(.offset(y: -15).combined(with: .opacity))
          }
        }
        .foregroundStyle(.white).frame(height: 25)
      }
      .padding(13).background(Beacon.navy, in: RoundedRectangle(cornerRadius: 16))
      demoAction("Check with USCIS", active: beat == 3)
    }
  }

  private var checks: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text("Cases").font(.title2.bold())
        Spacer()
        Label("Add a case", systemImage: "plus").guideLink()
      }
      HStack(spacing: 4) {
        Text("Newest first")
        Image(systemName: "chevron.down").font(.caption)
      }.guideLink()
      Divider()
      HStack {
        Text("I-765").bold().foregroundStyle(.white)
          .padding(.vertical, 6).padding(.horizontal, 12).padding(.trailing, 9)
          .background(Beacon.navy, in: GuideIndex())
          .padding(.leading, -16)
        Text("Work permit").font(.headline)
        Spacer()
        PriorityLabel(priority: .medium).foregroundStyle(Beacon.muted)
      }
      HStack {
        Text("Case Was Received").font(.headline)
        Spacer()
        Image(systemName: "chevron.right").guideLink().marked(beat == 0)
      }
      Text(beat == 2 ? "Checking…" : "Last checked May 4, 2026 at 9:38 AM")
        .font(.footnote).foregroundStyle(Beacon.muted).contentTransition(.opacity)
      Divider()
      HStack(spacing: 18) {
        Label("Cases", systemImage: "chevron.left")
        Spacer()
        Text("Check now").marked(beat == 1)
        Text("Edit")
      }
      .guideLink()
      .opacity(beat > 0 ? 1 : 0)
    }
  }

  private var timeline: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 9) {
        Text("USCIS ONLINE STATUS").font(.caption2.bold()).tracking(0.7)
        Text("Event date: Jun 16, 2026").marked(beat == 0)
        Text("Last checked Jun 18, 2026 at 9:38 AM").marked(beat == 1)
      }
      .font(.footnote).foregroundStyle(.white)
      .frame(maxWidth: .infinity, alignment: .leading).padding(14)
      .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 16))
      Text("Timeline").font(.title3.bold())
      HStack(alignment: .top, spacing: 10) {
        VStack(spacing: 0) {
          Circle().frame(width: 9, height: 9)
          Rectangle().frame(width: 2, height: 40).foregroundStyle(Beacon.muted.opacity(0.3))
          Circle().frame(width: 9, height: 9).foregroundStyle(Beacon.muted)
        }.foregroundStyle(Beacon.navy).padding(.top, 4)
        VStack(alignment: .leading, spacing: 6) {
          Text("Jun 16, 2026").font(.caption).foregroundStyle(Beacon.muted)
          Text("Request for Evidence Was Sent").bold()
          Text("May 4, 2026").font(.caption).foregroundStyle(Beacon.muted)
          HStack {
            Text("Case Was Received")
            Spacer()
            Image(systemName: "chevron.right").rotationEffect(.degrees(beat == 3 ? 90 : 0))
          }
          .guideLink().marked(beat >= 2)
          Text("On May 4, 2026, we received your Form I-765…")
            .font(.caption).opacity(beat == 3 ? 1 : 0).offset(y: beat == 3 ? 0 : -6)
        }
      }
    }
  }

  func demoAction(_ title: String, active: Bool) -> some View {
    Text(title).font(.subheadline.bold()).foregroundStyle(.white)
      .frame(maxWidth: .infinity, minHeight: 38)
      .background(Beacon.navy, in: RoundedRectangle(cornerRadius: 11))
      .marked(active, inset: 3, radius: 14)
  }
}

private struct GuideIndex: Shape {
  func path(in rect: CGRect) -> Path {
    Path { path in
      path.addLines([
        .zero, CGPoint(x: rect.width - 10, y: 0), CGPoint(x: rect.width, y: rect.midY),
        CGPoint(x: rect.width - 10, y: rect.height), CGPoint(x: 0, y: rect.height),
      ])
      path.closeSubpath()
    }
  }
}

extension View {
  fileprivate func guideLink() -> some View {
    font(.subheadline.weight(.semibold)).foregroundStyle(Beacon.blue)
  }

  func marked(_ active: Bool, inset: CGFloat = 5, radius: CGFloat = 8) -> some View {
    overlay {
      RoundedRectangle(cornerRadius: radius)
        .strokeBorder(Beacon.gold, lineWidth: 2.5).padding(-inset)
        .scaleEffect(active ? 1 : 0.96).opacity(active ? 1 : 0)
    }
  }
}
