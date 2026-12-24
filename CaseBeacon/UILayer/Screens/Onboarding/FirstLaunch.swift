import SwiftUI

struct FirstLaunch: View {
  let add: () -> Void
  let skip: () -> Void
  @State private var step = OnboardingCase.receipt
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var textSize
  @AccessibilityFocusState private var reading: OnboardingCase?

  var body: some View {
    VStack(spacing: 0) {
      navigation
      TabView(selection: $step) {
        ForEach(OnboardingCase.allCases, id: \.self) { page in
          slide(page).tag(page)
        }
      }
      .tabViewStyle(.page(indexDisplayMode: .never))
      .onChange(of: step) { reading = step }
      actions
    }
    .background(Color.white)
    .tint(Beacon.blue)
  }

  private var navigation: some View {
    HStack(spacing: 12) {
      Button {
        if let previous = OnboardingCase(rawValue: step.rawValue - 1) { move(to: previous) }
      } label: {
        Image(systemName: "chevron.left").font(.headline)
          .frame(width: 44, height: 44).contentShape(Rectangle())
      }
      .accessibilityLabel("Back")
      .disabled(step == .receipt)
      .opacity(step == .receipt ? 0 : 1)
      .accessibilityHidden(step == .receipt)
      Spacer(minLength: 0)
      HStack(spacing: 6) {
        ForEach(OnboardingCase.allCases, id: \.self) { page in
          Capsule().fill(page == step ? Beacon.navy : Beacon.muted.opacity(0.22))
            .frame(width: page == step ? 36 : 14, height: 5)
        }
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Step \(step.rawValue + 1) of \(OnboardingCase.allCases.count)")
      Spacer(minLength: 0)
      Button("Skip", action: skip).font(.body.weight(.semibold))
        .frame(minWidth: 44, minHeight: 44)
    }
    .padding(.horizontal, 20).padding(.vertical, 4)
    .frame(maxWidth: 1080)
  }

  private func slide(_ page: OnboardingCase) -> some View {
    GeometryReader { bounds in
      let wide = bounds.size.width >= 720 && !textSize.isAccessibilitySize
      let margin: CGFloat = wide ? 36 : 20
      let layout =
        wide
        ? AnyLayout(HStackLayout(alignment: .center, spacing: 44))
        : AnyLayout(VStackLayout(alignment: .leading, spacing: 24))
      ScrollView {
        layout {
          IntroIllustration(page: page, selected: step == page)
            .frame(maxWidth: wide ? min(510, bounds.size.width * 0.44) : 490)
          VStack(alignment: .leading, spacing: 16) {
            Text(page.title)
              .font(.largeTitle.bold()).foregroundStyle(Beacon.ink)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityAddTraits(.isHeader)
              .accessibilityFocused($reading, equals: page)
            Text(page.subtitle)
              .font(.body).lineSpacing(3).foregroundStyle(Beacon.ink)
              .fixedSize(horizontal: false, vertical: true)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: wide ? 1010 : 490)
        .padding(.horizontal, margin).padding(.vertical, 16)
        .frame(maxWidth: .infinity, minHeight: bounds.size.height)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  private var actions: some View {
    VStack(spacing: 6) {
      Button("Continue") {
        if let next = OnboardingCase(rawValue: step.rawValue + 1) {
          move(to: next)
        } else {
          skip()
        }
      }
      .buttonStyle(PrimaryAction())
      Button(action: add) {
        Text("Add a case").font(.headline)
          .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
      }
    }
    .frame(maxWidth: 490)
    .padding(.horizontal, 20)
    .padding(.vertical, 8)
    .fixedSize(horizontal: false, vertical: true)
  }

  private func move(to page: OnboardingCase) {
    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) { step = page }
  }
}
