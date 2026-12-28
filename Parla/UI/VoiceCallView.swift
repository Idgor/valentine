import AVKit
import SwiftUI

/// ElevenLabs asks that everyone sees this right before they talk to the agent.
enum VoiceDisclosure {
    static let line = "You’re talking to an AI powered by ElevenLabs. Voice calls use a different voice from video calls."
    static let processing = "ElevenLabs and its AI providers process your voice, nickname and topic. ElevenLabs keeps a transcript of the call."
}

struct VoiceCallView: View {
    let call: VoiceSession
    let mira: Namespace.ID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            CallHeader(start: call.startedAt, end: call.expiresAt, warningSeconds: call.warningSeconds, voice: true)
            if let topic = call.topic {
                Text(topic.title).font(.subheadline.weight(.medium)).foregroundStyle(Color.paper.opacity(0.82))
                    .multilineTextAlignment(.center).lineLimit(2).padding(.horizontal, 24)
            }
            Spacer(minLength: 0)
            VoiceCallPortrait(mira: reduceMotion ? nil : mira,
                              speaking: call.phase == .live && call.speaking && !call.interrupted)
                .frame(maxWidth: 330, maxHeight: 330)
            Text(status).font(.headline).multilineTextAlignment(.center).frame(minHeight: 48)
                .padding(.horizontal, 22)
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: status)
                .accessibilityIdentifier("voiceStatus")
            Spacer(minLength: 0)
            Text(VoiceDisclosure.line)
                .font(.footnote).foregroundStyle(Color.paper.opacity(0.72))
                .multilineTextAlignment(.center).padding(.horizontal, 28)
            HStack(alignment: .top, spacing: 0) {
                if call.phase == .live {
                    control(call.muted ? "Unmute" : "Mute") {
                        Button(action: call.toggleMic) {
                            icon(call.muted ? "mic.slash.fill" : "mic.fill", selected: call.muted)
                        }
                        .disabled(call.changingMic)
                        .accessibilityLabel(call.muted ? "Unmute" : "Mute")
                    }
                    Spacer()
                    control("Audio") {
                        AudioRoutePicker().frame(width: 60, height: 60).background(.white.opacity(0.13), in: Circle())
                            .accessibilityLabel("Audio output")
                    }
                    Spacer()
                }
                control(call.phase == .live ? "End" : "Cancel") {
                    Button { call.finish() } label: { icon("phone.down.fill", fill: .red) }
                        .disabled(call.phase == .closing)
                        .accessibilityLabel(call.phase == .live ? "End" : "Cancel")
                        .accessibilityIdentifier("hangup")
                }
            }
            .buttonStyle(Press())
            .padding(.horizontal, 30).padding(.top, 10).padding(.bottom, 20)
            .frame(maxWidth: 415)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Color.paper)
        .background(Color.ink.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var status: String {
        switch call.phase {
        case .idle, .requesting: "Waiting for microphone…"
        case .preparing, .joining: "Connecting…"
        case .closing, .finished: "Ending call…"
        case .live where call.interrupted: "Paused by another app or call"
        case .live where call.muted: "You’re muted"
        case .live: call.speaking ? "Speaking" : "Listening"
        }
    }

    private func icon(_ name: String, selected: Bool = false, fill: Color? = nil) -> some View {
        Image(systemName: name)
            .font(.system(size: 21, weight: .medium))
            .frame(width: 60, height: 60)
            .foregroundStyle(selected ? Color.ink : Color.paper)
            .background(fill ?? (selected ? Color.paper : Color.white.opacity(0.13)), in: Circle())
    }

    private func control(_ label: String, @ViewBuilder button: () -> some View) -> some View {
        VStack(spacing: 9) {
            button()
            Text(label).font(.caption.weight(.medium)).lineLimit(1).accessibilityHidden(true)
        }
        .frame(width: 72)
    }
}

/// The portrait stays still. Only the rings respond to the agent's speaking state.
private struct VoiceCallPortrait: View {
    let mira: Namespace.ID?
    let speaking: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var animate: Bool { scenePhase == .active && !reduceMotion }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                Circle().fill(Color.vermilion.opacity(speaking ? 0.26 : 0.11))
                    .frame(width: side * 0.76).blur(radius: side * 0.085)
                Circle().stroke(Color.vermilion.opacity(0.52), lineWidth: 1)
                    .frame(width: side * 0.695)
                Circle().stroke(Color.vermilion.opacity(0.24), lineWidth: 0.8)
                    .frame(width: side * 0.78)
                waves
                    .frame(width: side, height: side)
                    .scaleEffect(speaking || !animate ? 1 : 0.94)
                    .opacity(speaking ? 1 : 0)
                Portrait().miraTransition(in: mira)
                    .frame(width: side * 0.65, height: side * 0.65)
                    .overlay(Circle().strokeBorder(Color.paper.opacity(0.4), lineWidth: 1))
            }
            .animation(animate ? .easeInOut(duration: speaking ? 0.24 : 0.42) : nil, value: speaking)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var waves: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !animate || !speaking)) { tick in
            let time = animate ? tick.date.timeIntervalSinceReferenceDate : 0
            Canvas { context, size in
                let side = min(size.width, size.height)
                context.translateBy(x: size.width / 2, y: size.height / 2)
                for i in 0..<11 {
                    let t = Double(i) / 10
                    let w = side * (0.46 - 0.03 * t + 0.024 * sin(time * 3.8 + t * 5))
                    let h = side * (0.365 + 0.012 * cos(time * 3 + t * 3))
                    var ring = context
                    ring.rotate(by: .radians(-0.7 + 2.15 * t + 0.18 * sin(time * 1.7 + t)))
                    ring.stroke(Path(ellipseIn: CGRect(x: -w, y: -h, width: 2 * w, height: 2 * h)),
                                with: .color(.vermilion.opacity(0.82 - 0.32 * t)), lineWidth: 1)
                }
            }
        }
    }
}

/// The system's own list: iPhone, speaker, Bluetooth, AirPlay.
private struct AudioRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = UIColor(Color.paper)
        view.activeTintColor = UIColor(Color.vermilion)
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
