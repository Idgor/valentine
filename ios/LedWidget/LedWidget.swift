import AppIntents
import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
  let date = Date()
  let state: WidgetState
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(state: WidgetState()) }
  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(Entry(state: .current))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    completion(Timeline(entries: [Entry(state: .current)], policy: .never))
  }
}

struct ControllerView: View {
  let state: WidgetState
  let colors = [0xFF10_0DFC, 0xFFCE_29B5, 0xFFF2_1238, 0xFFF0_8C11, 0xFFF9_D537, 0xFF26_F011]
  let devices = URL(string: "ledcontroller://openDevicesScreen")!
  var body: some View {
    VStack(spacing: 12) {
      if let lamp = state.lamp {
        HStack {
          Link(destination: devices) {
            Label(
              state.error ?? lamp.name, systemImage: lamp.power ? "lightbulb.fill" : "lightbulb"
            ).font(.headline).lineLimit(1)
          }
          Spacer()
          Button(intent: LightIntent(lamp, "power")) {
            Image(systemName: "power").font(.headline).padding(8).background(
              lamp.power ? Color.indigo : Color.gray.opacity(0.4), in: Circle())
          }
        }
        HStack {
          ForEach(colors, id: \.self) { rgb in
            Button(intent: LightIntent(lamp, "color", rgb)) {
              Circle().fill(
                Color(
                  red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
              )
              .frame(width: 30, height: 30).padding(3).overlay(
                Circle().stroke(.white.opacity(rgb == lamp.color ? 1 : 0), lineWidth: 2)
              )
              .frame(maxWidth: .infinity)
            }.accessibilityLabel("Light color \(colors.firstIndex(of: rgb)! + 1)")
          }
        }.disabled(!lamp.power).opacity(lamp.power ? 1 : 0.35)
        HStack {
          ForEach([25, 50, 75, 100], id: \.self) { level in
            Button(intent: LightIntent(lamp, "brightness", level)) {
              Text("\(level)%").font(.caption.bold()).frame(maxWidth: .infinity).padding(
                .vertical, 7
              )
              .background(
                Int((lamp.brightness * 100).rounded()) == level
                  ? Color.indigo : Color.white.opacity(0.12), in: Capsule())
            }
          }
        }.disabled(!lamp.power).opacity(lamp.power ? 1 : 0.35)
      } else {
        Image(systemName: "lightbulb.led").font(.title)
        Link("Choose device", destination: devices).font(.headline)
      }
    }.buttonStyle(.plain).foregroundStyle(.white)
      .containerBackground(Color(red: 0.08, green: 0.09, blue: 0.14), for: .widget)
  }
}

@main struct LedWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "LedWidget", provider: Provider()) { entry in
      ControllerView(state: entry.state)
    }.configurationDisplayName("LED Remote")
      .description("Control power, color and brightness for your selected light.")
      .supportedFamilies([.systemMedium])
  }
}
