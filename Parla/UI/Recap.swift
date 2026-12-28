import SwiftUI

struct Recap {
    let duration: Int
    let topic: Topic?
    let friendly: Bool
    var voice = false
    var reachedLimit = false
}

struct RecapView: View {
    let recap: Recap
    let minutes: Minutes
    let home: () -> Void
    /// Repeat this topic in the same mode. Root checks the balance before dialing.
    let again: (_ voice: Bool) -> Void
    let plus: () -> Void
    /// Nil: the server has no chat.
    var chat: (() -> Void)? = nil
    @State private var rating: Bool?
    @AppStorage("parla.lastRating") private var lastRating = 0

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 670 || typeSize >= .xxLarge
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        Wordmark()
                        Spacer()
                        RoundButton(icon: "xmark", label: "Back home", action: home).accessibilityIdentifier("home")
                    }
                    .padding(.horizontal, 22).padding(.top, compact ? 2 : 12)
                    Spacer(minLength: 10)
                    // The video goodbye is specific to Mira's video voice.
                    if recap.friendly && !recap.voice {
                        MiraClip(clip: .bye, width: min(geo.size.width * 0.6, geo.size.height * (compact ? 0.24 : 0.30)))
                    } else {
                        ZStack {
                            SoundLines().frame(height: compact ? 76 : 114)
                            Image(systemName: recap.voice ? "phone.down.fill" : "video.slash.fill")
                                .font(.system(size: 29, weight: .medium))
                                .foregroundStyle(Color.paper)
                                .frame(width: 80, height: 80)
                                .background(Color.ink, in: Circle())
                                .padding(8).background(Color.paper, in: Circle())
                        }
                        .accessibilityHidden(true)
                    }
                    Text(recap.reachedLimit ? "Time’s up" : "Call ended")
                        .font(.custom("Georgia-Italic", fixedSize: compact ? 39 : 48)).tracking(-1.6)
                        .padding(.top, compact ? 9 : 18)
                        .accessibilityAddTraits(.isHeader)
                    summary.padding(.top, compact ? 6 : 11)
                    Spacer(minLength: 8)
                    if minutes.policy.ratings { feedback }
                    Spacer(minLength: 15)
                    actions
                        .padding(.horizontal, 24).frame(maxWidth: 455)
                        .padding(.bottom, compact ? 16 : 26)
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var summary: some View {
        VStack(spacing: 1) {
            HStack(spacing: 8) {
                Image(systemName: recap.voice ? "phone.fill" : "video.fill").font(.footnote)
                    .accessibilityLabel(recap.voice ? "Voice call" : "Video call")
                Text(recap.topic?.title ?? (recap.voice ? "Voice Call" : "Video Call"))
                    .multilineTextAlignment(.center)
                Text("·  " + clockString(recap.duration)).monospacedDigit().fixedSize()
            }
            .font(.body.weight(.medium))
            Button(action: plus) {
                HStack(spacing: 6) {
                    Text(minutes.user?.settling != nil ? "Updating your balance…" : minutes.available + " left")
                        .monospacedDigit()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                        .accessibilityHidden(true)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.rust).frame(minHeight: 44)
            }
            .buttonStyle(Press())
            .accessibilityHint("View your balance")
            .accessibilityIdentifier("recapPlus")
        }
        .padding(.horizontal, 24)
    }

    private var feedback: some View {
        HStack(spacing: 12) {
            Text(rating == nil ? "How was your call?" : "Thanks for rating!")
                .font(.subheadline.weight(.medium))
            ForEach([false, true], id: \.self) { liked in
                Button {
                    rating = liked
                    lastRating = liked ? 1 : -1
                } label: {
                    Image(systemName: liked ? "hand.thumbsup" : "hand.thumbsdown")
                        .font(.body.weight(.medium))
                        .frame(width: 46, height: 46)
                        .foregroundStyle(rating == liked ? Color.paper : Color.ink)
                        .background(rating == liked ? Color.ink : Color.wash, in: Circle())
                }
                .buttonStyle(Press())
                .accessibilityLabel(liked ? "Good call" : "Poor call")
                .accessibilityAddTraits(rating == liked ? .isSelected : [])
            }
        }
        .padding(.horizontal, 24)
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if let chat {
                ActionButton(title: "Continue in Chat", symbol: "bubble.left.fill", action: chat)
                    .accessibilityIdentifier("continueInChat")
            }
            if minutes.needsTopUp(voice: recap.voice) {
                ActionButton(title: minutes.emptyAction, symbol: "plus", prominent: chat == nil, action: plus)
                    .accessibilityIdentifier("recapTopUp")
            } else if canRepeat {
                ActionButton(title: "Call again", symbol: recap.voice ? "phone.fill" : "video.fill",
                             prominent: chat == nil) { again(recap.voice) }
                    .accessibilityIdentifier(recap.voice ? "againVoice" : "againVideo")
            }
        }
    }

    private var canRepeat: Bool {
        guard minutes.user?.settling == nil, minutes.policy.callsEnabled, minutes.remaining > 0 else { return false }
        return !recap.voice || minutes.policy.voiceLimit(balance: minutes.remaining) != nil
    }
}
