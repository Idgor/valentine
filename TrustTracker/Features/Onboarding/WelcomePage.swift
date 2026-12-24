enum WelcomePage: Int, CaseIterable {
    case profile, oneWay, studio, privacy

    var title: String {
        switch self {
        case .profile: "Welcome to\nTrust Tracker"
        case .oneWay: "See who doesn’t\nfollow back"
        case .studio: "A photo studio\nin your pocket"
        case .privacy: "Your data\nstays private"
        }
    }

    var lines: (String, String) {
        switch self {
        case .profile: ("Explore follower analytics with sample", "profiles in a couple of taps")
        case .oneWay: ("Compare the people you follow", "with the people who follow you")
        case .studio: ("Remove backgrounds, erase objects and", "upscale photos without leaving the app")
        case .privacy: ("Sign-in details stay in the Keychain and", "your lists never leave this iPhone")
        }
    }
}
