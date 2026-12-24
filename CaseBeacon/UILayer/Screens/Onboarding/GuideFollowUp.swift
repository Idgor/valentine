import SwiftUI

extension GuideScene {
  var reminder: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Tasks").font(.title2.bold())
        Spacer()
        Text("Add task").foregroundStyle(Beacon.blue)
      }
      HStack(spacing: 10) {
        Image(systemName: "circle").font(.title3).foregroundStyle(Beacon.blue)
        HStack {
          Text("Find the evidence request").bold()
          Spacer()
          Image(systemName: "chevron.down").font(.caption.bold())
            .foregroundStyle(Beacon.blue).rotationEffect(.degrees(beat == 0 ? 0 : -180))
        }
        .marked(beat == 0)
      }
      VStack(spacing: 8) {
        HStack {
          Text("USCIS deadline")
          Spacer()
          Text("Not listed")
        }
        Divider()
        HStack {
          Text("My reminder")
          Spacer()
          Text("Add").bold().foregroundStyle(Beacon.blue)
          Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Beacon.blue)
            .rotationEffect(.degrees(beat < 2 ? 0 : -90))
        }
        .marked(beat == 1)
        HStack {
          ForEach(["Jun 19, 2026", "9:00 AM"], id: \.self) { value in
            Text(value).fontWeight(.medium).padding(.horizontal, 10).padding(.vertical, 5)
              .background(.white, in: RoundedRectangle(cornerRadius: 6))
          }
        }
        .marked(beat == 2, inset: 3).opacity(beat >= 2 ? 1 : 0)
        demoAction("Save reminder", active: beat == 3).opacity(beat >= 2 ? 1 : 0)
      }
      .font(.footnote).foregroundStyle(Beacon.muted)
      .padding(12).background(Beacon.paper, in: RoundedRectangle(cornerRadius: 14))
      .padding(.leading, 28)
      .opacity(beat == 0 ? 0 : 1).offset(y: beat == 0 ? -14 : 0)
    }
  }

  private var selectedTab: BeaconTab {
    switch beat {
    case 0, 1: .tools
    case 2: .calendar
    default: .assistant
    }
  }

  var tabs: some View {
    VStack(spacing: 0) {
      tabPreview
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .id(selectedTab)
        .transition(.offset(x: 12).combined(with: .opacity))
      BeaconNavigation(selection: .constant(selectedTab))
        .padding(.horizontal, -12)
    }
  }

  @ViewBuilder private var tabPreview: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(selectedTab.rawValue).font(.title2.bold())
      switch selectedTab {
      case .tools:
        Text("Processing & visas").font(.headline)
        Divider()
        HStack {
          Label("Processing times", systemImage: "clock")
          Spacer()
          Image(systemName: "chevron.right")
        }
        HStack {
          Label("NVC timeframes", systemImage: "hourglass")
          Spacer()
          Image(systemName: "chevron.right")
        }
        .marked(beat == 1)
      case .calendar:
        HStack {
          Text("Friday, June 19").font(.headline)
          Spacer()
          Text("All dates").foregroundStyle(Beacon.blue)
        }
        Divider()
        Text("MY REMINDER   /   9:00 AM").font(.caption.bold()).foregroundStyle(Beacon.muted)
        HStack {
          Text("Find the evidence request").bold()
          Spacer()
          Image(systemName: "chevron.right")
        }.marked(true)
      default:
        VStack(alignment: .leading, spacing: 6) {
          Text("Latest USCIS status").font(.caption)
          Text("Request for Evidence Was Sent").bold()
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
        .padding(12).background(Beacon.navy, in: RoundedRectangle(cornerRadius: 12))
        HStack {
          ForEach(["Latest change", "Documents", "Next step"], id: \.self) { topic in
            Text(topic).font(.caption.weight(.medium)).padding(8)
              .background(Beacon.paper, in: Capsule()).marked(
                topic == "Next step", inset: 2, radius: 20)
          }
        }
      }
    }
  }

  var notification: some View {
    VStack(spacing: 16) {
      HStack(spacing: 12) {
        Image(systemName: "bell.badge.fill").font(.title2)
          .foregroundStyle(Beacon.red, Beacon.navy)
          .rotationEffect(.degrees(beat == 1 ? -9 : 0), anchor: .top)
        Text("Case status changed").bold()
        Spacer(minLength: 0)
      }
      .padding(12).background(Beacon.paper, in: RoundedRectangle(cornerRadius: 15))
      .marked(beat == 1, inset: 3, radius: 18)
      .offset(y: beat == 0 ? -10 : 0)
      VStack(alignment: .leading, spacing: 9) {
        Text("Work permit").font(.title3.bold())
        VStack(alignment: .leading, spacing: 8) {
          Text("USCIS ONLINE STATUS").font(.caption2.bold()).tracking(0.7)
          Text("Previously: Case Was Received").font(.footnote)
          Text("Request for Evidence Was Sent").bold().marked(beat == 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .foregroundStyle(.white).background(Beacon.navy, in: RoundedRectangle(cornerRadius: 16))
      }
      .offset(y: beat < 2 ? 16 : 0).opacity(beat < 2 ? 0 : 1)
    }
  }
}
