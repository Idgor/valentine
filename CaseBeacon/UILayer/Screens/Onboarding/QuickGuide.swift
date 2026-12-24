import SwiftUI
import UIKit

struct QuickGuide: View {
  let enableAlerts: () async -> Bool
  let finish: () -> Void

  private enum Choice {
    case idle, requesting, failed, finished
  }

  @EnvironmentObject private var alerts: CaseAlerts
  @Environment(\.openURL) private var openURL
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduced
  @AccessibilityFocusState private var readingTitle: Bool
  @State private var step = GuideStep.add
  @State private var choice = Choice.idle

  var body: some View {
    VStack(spacing: 0) {
      navigation
      GeometryReader { bounds in
        let wide = bounds.size.width >= 720 && !typeSize.isAccessibilitySize
        let compact = bounds.size.height < 650
        let layout =
          wide
          ? AnyLayout(HStackLayout(alignment: .center, spacing: 44))
          : AnyLayout(VStackLayout(alignment: .leading, spacing: compact ? 16 : 26))
        ScrollView {
          layout {
            GuideExample(step: step)
              .frame(maxWidth: wide ? min(490, bounds.size.width * 0.44) : 460)
            VStack(alignment: .leading, spacing: compact ? 12 : 18) {
              Text(title)
                .font(compact ? .title.bold() : .largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($readingTitle)
              explanation.font(.body).lineSpacing(3)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .frame(maxWidth: wide ? 1020 : 460)
          .padding(.horizontal, wide ? 32 : 20)
          .padding(.vertical, compact ? 12 : 22)
          .frame(maxWidth: .infinity, minHeight: bounds.size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
        .id(step)
        .transition(.opacity)
      }
      actions
        .frame(maxWidth: 490)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity)
    .background(Color.white)
    .foregroundStyle(Beacon.ink)
    .tint(Beacon.blue)
    .disabled(choice == .requesting || choice == .finished)
    .interactiveDismissDisabled(choice == .requesting)
    .accessibilityAction(.escape) { complete() }
    .onChange(of: title) { readingTitle = true }
    .task(id: choice) {
      guard choice == .requesting else { return }
      let granted = await enableAlerts()
      guard !Task.isCancelled, choice == .requesting else { return }
      choice = granted || alerts.denied ? .idle : .failed
      if granted { complete() }
    }
  }

  private var navigation: some View {
    HStack(spacing: 8) {
      Button {
        move(-1)
      } label: {
        Image(systemName: "chevron.left").font(.headline)
          .frame(width: 44, height: 44).contentShape(Rectangle())
      }
      .accessibilityLabel("Back")
      .disabled(step == .add)
      .opacity(step == .add ? 0 : 1)
      .accessibilityHidden(step == .add)
      Spacer(minLength: 0)
      VStack(spacing: 6) {
        Text("Guide \(step.rawValue + 1) of \(GuideStep.allCases.count)")
          .font(.subheadline.weight(.semibold)).monospacedDigit()
        HStack(spacing: 4) {
          ForEach(GuideStep.allCases, id: \.self) { page in
            Capsule().fill(page.rawValue <= step.rawValue ? Beacon.navy : Beacon.muted.opacity(0.2))
              .frame(maxWidth: 20, minHeight: 4, maxHeight: 4)
          }
        }
      }
      .accessibilityElement(children: .combine)
      Spacer(minLength: 0)
      Button("Skip", action: complete)
        .font(.body.weight(.semibold)).frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel("Skip guide")
        .disabled(step == .alerts)
        .opacity(step == .alerts ? 0 : 1)
        .accessibilityHidden(step == .alerts)
    }
    .padding(.horizontal, 16).padding(.vertical, 6)
    .frame(maxWidth: 1084)
  }

  private var title: String {
    guard step == .alerts else { return step.title }
    if alerts.enabled { return "Case status alerts are on" }
    if alerts.denied { return "Notifications are off" }
    if choice == .failed { return "Could not turn on alerts" }
    return step.title
  }

  private var explanation: Text {
    guard step == .alerts else { return step.instructions }
    if alerts.denied {
      return Text(
        "You can still check cases manually. Allow notifications in iOS Settings, then turn on **Case status alerts** in the app's **Settings**."
      )
    }
    if choice == .failed && !alerts.enabled {
      return Text(
        "You can still check cases manually. Try again here or turn on **Case status alerts** in **Settings** later."
      )
    }
    return step.instructions
  }

  @ViewBuilder private var actions: some View {
    if step != .alerts {
      Button("Next") { move(1) }.buttonStyle(PrimaryAction())
    } else if choice == .requesting {
      ProgressView("Turning on alerts…").frame(maxWidth: .infinity, minHeight: 54)
    } else if alerts.enabled {
      Button("Done", action: complete).buttonStyle(PrimaryAction())
    } else if alerts.denied {
      VStack(spacing: 6) {
        Button("Done", action: complete).buttonStyle(PrimaryAction())
        Button {
          if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        } label: {
          Label("Notification settings", systemImage: "arrow.up.right")
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
      }
    } else {
      VStack(spacing: 6) {
        Button {
          guard step == .alerts, choice != .requesting, choice != .finished else { return }
          choice = .requesting
        } label: {
          Text(choice == .failed ? "Try again" : "Turn on status alerts")
            .multilineTextAlignment(.center).padding(10)
        }
        .buttonStyle(PrimaryAction())
        Button(action: complete) {
          Text("Not now").font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
        }
      }
    }
  }

  private func move(_ offset: Int) {
    guard let target = GuideStep(rawValue: step.rawValue + offset) else { return }
    readingTitle = false
    withAnimation(reduced ? nil : .easeInOut(duration: 0.22)) { step = target }
  }

  private func complete() {
    guard choice != .requesting, choice != .finished else { return }
    choice = .finished
    finish()
  }
}

// All copy is independent of the live case list, including when opened again from Settings.
enum GuideStep: Int, CaseIterable {
  case add, check, history, reminder, tabs, alerts

  var title: String {
    switch self {
    case .add: "How to add a case"
    case .check: "Check a case"
    case .history: "See what changed"
    case .reminder: "Set a task reminder"
    case .tabs: "Explore the other tabs"
    case .alerts: "Get status alerts?"
    }
  }

  var instructions: Text {
    switch self {
    case .add:
      Text(
        "In **Cases**, tap **Add a case**. Enter your USCIS receipt number, not an NVC case number. Tap **Check with USCIS** to verify and save the case."
      )
    case .check:
      Text(
        "Open a case and tap **Check now**. If USCIS asks you to verify, follow the steps on the screen."
      )
    case .history:
      Text(
        "**Event date** is the date USCIS reports, if available. **Last checked** shows the last successful check. In **Timeline**, tap an older status to read the full update."
      )
    case .reminder:
      Text(
        "In **Tasks**, tap the title of an unfinished task, then **My reminder**. Pick a future date and time. Tap **Save reminder**. This won't change a USCIS deadline."
      )
    case .tabs:
      Text(
        "In **Tools**, **NVC timeframes** shows general wait times, not case status. **Calendar** lists reminders and deadlines. The optional AI **Assistant** answers questions about a selected case."
      )
    case .alerts:
      Text(
        "Get an alert when a check finds a new status. Tap it to open the case. You can still check manually or turn off **Case status alerts** in **Settings**."
      )
    }
  }
}
