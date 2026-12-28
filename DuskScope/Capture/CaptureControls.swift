import SwiftUI

enum CaptureMode: String, CaseIterable {
    case photo = "Photo"
    case video = "Video"
}

struct CaptureControls: View {
    @Binding var mode: CaptureMode
    let recording: Bool
    let ready: Bool
    let compact: Bool
    let shutter: () -> Void
    let pick: () -> Void
    let flip: () -> Void

    var body: some View {
        VStack(spacing: compact ? 0 : 10) {
            HStack(spacing: 0) {
                ForEach(CaptureMode.allCases, id: \.self) { option in
                    Button {
                        mode = option
                    } label: {
                        Text(option.rawValue.uppercased())
                            .font(.scopeLabel(13)).tracking(1.2)
                            .frame(width: 96, height: 44)
                            .foregroundStyle(option == mode ? Color.heatAccent : .muted)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle(feedback: option == mode ? .none : .selection))
                    .accessibilityAddTraits(option == mode ? .isSelected : [])
                }
            }
            .disabled(recording)
            HStack {
                ScopeButton(symbol: .upload, label: "Choose from Photos", action: pick)
                    .disabled(recording)
                    .opacity(recording ? 0.3 : 1)
                Spacer()
                let diameter: CGFloat = compact ? 58 : 76
                Button(action: shutter) {
                    ZStack {
                        Circle().strokeBorder(LinearGradient.thermalSpectrum, lineWidth: 4)
                        RoundedRectangle(cornerRadius: recording ? 7 : diameter / 2)
                            .fill(mode == .photo ? .white : .red)
                            .padding(recording ? diameter * 0.28 : 8)
                    }
                    .frame(width: diameter, height: diameter)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(mode == .photo ? "Take photo" : recording ? "Stop recording" : "Start recording")
                .buttonStyle(PressStyle(feedback: recording ? .none : .shutter))
                .disabled(!ready && !recording)
                .opacity(ready || recording ? 1 : 0.4)
                Spacer()
                ScopeButton(symbol: .flip, label: "Flip camera", action: flip)
                    .disabled(!ready || recording)
                    .opacity(ready && !recording ? 1 : 0.3)
            }
            .padding(.horizontal, 22)
        }
    }
}

struct ProcessingView: View {
    let title: String
    var cancel: (() -> Void)?

    var body: some View {
        ZStack {
            Color.black.opacity(0.68).ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView().controlSize(.large).tint(.heatAccent)
                Text(title).font(.headline)
                if let cancel {
                    Button(role: .cancel, action: cancel) {
                        Text("Cancel").padding(.horizontal, 16).foregroundStyle(Color.heatAccent)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
        .accessibilityAddTraits(.isModal)
    }
}
