enum OnboardingCase: Int, CaseIterable {
  case receipt
  case timeline
  case reminders

  var title: String {
    switch self {
    case .receipt: "Track your\nUSCIS cases"
    case .timeline: "See what changed"
    case .reminders: "Set reminders"
    }
  }

  var subtitle: String {
    switch self {
    case .receipt: "Use the receipt number at the top of your USCIS notice."
    case .timeline: "Compare updates from the USCIS website."
    case .reminders: "Choose when to get a reminder for each task."
    }
  }

  var messageText: String {
    switch self {
    case .receipt: "The receipt number is highlighted near the top of the notice."
    case .timeline: "Timeline: USCIS received an application, then requested more evidence."
    case .reminders: "Reminder to find the notice on June 18 at 10 AM."
    }
  }
}
