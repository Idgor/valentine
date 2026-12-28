import LiveKit
import SwiftUI

struct ConversationView: View {
    let call: CallSession
    let mira: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var firstFrame = false

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height < 670
            VStack(spacing: compact ? 6 : 14) {
                CallHeader(start: call.startedAt, end: call.expiresAt, warningSeconds: call.warningSeconds,
                           voice: false, compact: compact)
                if let topic = call.topic {
                    Text(topic.title).font(.subheadline.weight(.medium)).foregroundStyle(Color.paper.opacity(0.82))
                }
                Spacer(minLength: 0)
                ZStack {
                    if let video = call.remoteVideo {
                        // Let the renderer run at full opacity. A later stall should not replay the entrance.
                        SwiftUIVideoView(video, layoutMode: .fit, mirrorMode: .off, isRendering: Binding(
                            get: { firstFrame }, set: { if $0 { firstFrame = true } }
                        ))
                            .accessibilityLabel("Mira’s live video")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if !firstFrame || call.remoteVideo == nil {
                        VoicePortrait(calling: true, mira: reduceMotion ? nil : mira)
                            .frame(maxWidth: min(390, geo.size.width - 34), maxHeight: .infinity)
                            .frame(maxWidth: .infinity).background(Color.ink)
                            .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.26), value: firstFrame)
                Spacer(minLength: 0)
                HStack(spacing: 14) {
                    if let status {
                        HStack(spacing: 10) {
                            if call.phase != .live || call.recovering {
                                ProgressView().tint(Color.paper)
                            }
                            Text(status)
                        }
                        .frame(maxWidth: .infinity)
                    } else if call.showCaptions {
                        Text(call.caption)
                            .font(.body.weight(.medium))
                            .lineLimit(compact ? 2 : 3)
                            .truncationMode(.head)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    } else {
                        Spacer()
                    }
                    if let camera = call.localVideo {
                        SwiftUIVideoView(camera, layoutMode: .fill, mirrorMode: .mirror)
                            .frame(width: compact ? 52 : 76, height: compact ? 65 : 95)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .accessibilityLabel("Your camera preview")
                    }
                }
                .frame(height: compact ? 68 : 100)
                .padding(.horizontal, 22)
                CallControls(call: call)
                    .padding(.top, compact ? 4 : 10)
                    .padding(.bottom, compact ? 12 : 26)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(Color.paper)
        .background(Color.ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var status: String? {
        switch call.phase {
        case .idle, .requesting: "Waiting for microphone…"
        case .preparing: "Getting Mira ready…"
        case .joining: "Connecting…"
        case .closing, .finished: "Ending call…"
        case .live where call.recovering: "Reconnecting…"
        case .live where call.remoteVideo == nil || !firstFrame: "Waiting for video…"
        case .live: nil
        }
    }
}

private struct CallControls: View {
    let call: CallSession
    var body: some View {
        HStack(spacing: 0) {
            if call.phase == .live {
                control(call.muted ? "mic.slash.fill" : "mic.fill", call.muted ? "Unmute" : "Mute",
                        selected: call.muted, action: call.toggleMic)
                    .disabled(call.changingMic)
                Spacer()
                if call.cameraAllowed {
                    control(call.localVideo == nil ? "video.slash.fill" : "video.fill",
                            call.localVideo == nil ? "Camera on" : "Camera off",
                            selected: call.localVideo != nil, action: call.toggleCamera)
                        .disabled(call.changingCamera)
                    Spacer()
                }
                if call.captionsAllowed {
                    control("captions.bubble.fill", "Captions", selected: call.showCaptions) {
                        call.showCaptions.toggle()
                    }
                    .accessibilityValue(call.showCaptions ? "On" : "Off")
                    Spacer()
                }
            }
            control("phone.down.fill", call.phase == .live ? "End" : "Cancel", hangup: true) {
                call.finish()
            }
            .disabled(call.phase == .closing)
        }
        .buttonStyle(Press())
        .padding(.horizontal, 22)
        .frame(maxWidth: 415)
    }

    private func control(_ icon: String, _ label: String, selected: Bool = false,
                         hangup: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .medium))
                    .frame(width: 60, height: 60)
                    .foregroundStyle(selected ? Color.ink : Color.paper)
                    .background(hangup ? Color.red : (selected ? .paper : .white.opacity(0.13)), in: Circle())
                Text(label).font(.caption.weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(width: 72)
        }
        .accessibilityLabel(label)
        .accessibilityIdentifier(hangup ? "hangup" : label)
    }
}

/// Both call types have the same header, timer, and final countdown.
struct CallHeader: View {
    let start: Date?
    let end: Date?
    let warningSeconds: Int
    let voice: Bool
    var compact = false

    var body: some View {
        HStack(spacing: 9) {
            Text("Mira").font(.custom("Georgia-Italic", fixedSize: 33)).tracking(-1.5)
            Text("AI").font(.caption.bold()).padding(.horizontal, 7).padding(.vertical, 3)
                .overlay(Capsule().stroke(.secondary))
            Spacer(minLength: 2)
            if let start {
                TimelineView(.periodic(from: start, by: 1)) { context in
                    let left = end?.timeIntervalSince(context.date) ?? .infinity
                    let warn = warningSeconds > 0 && left <= Double(warningSeconds)
                    let time = warn ? "\(max(0, Int(ceil(left))))s left" : clockString(max(0, Int(context.date.timeIntervalSince(start))))
                    Label(time, systemImage: voice ? "phone.fill" : "video.fill")
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(warn ? Color.vermilion : Color.paper)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Color.paper.opacity(0.09), in: Capsule())
                        .accessibilityLabel((voice ? "Voice call, " : "Video call, ") + time)
                }
                .layoutPriority(1).accessibilityIdentifier(voice ? "voiceTimer" : "videoTimer")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, compact ? 4 : 14)
    }
}

/// A call can only start after the affirmative action and dismissal of this sheet.
struct CallConsentSheet: View {
    let voice: Bool
    let policy: AppPolicy
    let agree: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: voice ? "phone.fill" : "video.fill")
                    .font(.title2).foregroundStyle(Color.rust)
                    .frame(width: 50, height: 50)
                    .background(Color.vermilion.opacity(0.10), in: Circle())
                    .accessibilityHidden(true)
                Text(voice ? "Before your first voice call" : "Before your first call")
                    .font(.custom("Georgia-Italic", size: 33, relativeTo: .title)).tracking(-1.1)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 14) {
                    Text(voice ? VoiceDisclosure.line : "Mira is AI. Nuance Labs processes your voice, nickname and any video you share.")
                    Text(voice ? VoiceDisclosure.processing : "Calls may be recorded and transcribed by Nuance. Calls use Nuance credits.")
                    Text("By continuing, you confirm you’re 18 or older and agree to this processing.")
                }
                .font(.body).foregroundStyle(Color.mutedInk).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 22) {
                    Link("Privacy", destination: policy.privacyURL ?? AppConfig.privacyURL)
                    Link("Terms of Use", destination: policy.termsURL ?? AppConfig.termsURL)
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.rust).frame(minHeight: 44)
                ActionButton(title: "Agree & call", symbol: voice ? "phone.fill" : "video.fill", action: agree)
                Button("Cancel") { dismiss() }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.top, -8)
            }
            .padding(.horizontal, 26).padding(.top, 26).padding(.bottom, 12)
            .frame(maxWidth: 520, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color.ink)
        .presentationBackground(Color.paper)
        .presentationDragIndicator(.visible)
        .presentationDetents(typeSize >= .xLarge ? [.large] : [.height(voice ? 586 : 550), .large])
        .preferredColorScheme(.light)
    }
}
