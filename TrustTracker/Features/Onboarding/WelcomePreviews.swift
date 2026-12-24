import SwiftUI

#if DEBUG
    #Preview("Compact", traits: .fixedLayout(width: 375, height: 667)) {
        WelcomeView {}
    }

    #Preview("Large", traits: .fixedLayout(width: 440, height: 956)) {
        WelcomeView {}
    }

    #Preview("Unfolded", traits: .fixedLayout(width: 830, height: 640)) {
        WelcomeView {}
    }

    #Preview("Portrait", traits: .fixedLayout(width: 834, height: 1194)) {
        WelcomeView {}
    }

    #Preview("Wide", traits: .fixedLayout(width: 1194, height: 834)) {
        WelcomeView {}
    }
#endif
