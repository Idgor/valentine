import SwiftUI

struct PasswordOptions: Equatable {
    enum Group: String, CaseIterable {
        case uppercase = "Uppercase letters"
        case lowercase = "Lowercase letters"
        case numbers = "Numbers"
        case symbols = "Symbols"

        var characters: String {
            switch self {
            case .uppercase: "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
            case .lowercase: "abcdefghijklmnopqrstuvwxyz"
            case .numbers: "0123456789"
            case .symbols: "!@#$%^&*()-_=+[]{}:;,./?~"
            }
        }
    }

    var length = 20
    var groups = Set(Group.allCases)

    func generate() -> String {
        let sets = groups.map { Array($0.characters) }
        let alphabet = sets.flatMap { $0 }
        guard !alphabet.isEmpty else { return "" }
        var random = SystemRandomNumberGenerator()
        var password = sets.compactMap { $0.randomElement(using: &random) }
        while password.count < length {
            password.append(alphabet.randomElement(using: &random)!)
        }
        password.shuffle(using: &random)
        return String(password)
    }
}

struct PasswordGeneratorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var options = PasswordOptions()
    @State private var password = PasswordOptions().generate()
    @State private var copied = false
    @State private var refreshCount = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                output
                controls
                Button {
                    Clipboard.copy(password, expires: .now.addingTimeInterval(60))
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy password", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: copied)
                }
                .buttonStyle(BlueButtonStyle())
                PrivacyNote(text: "Passwords aren’t saved. The copy on your clipboard expires in one minute.")
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .detailPage("Password generator")
        .onChange(of: options) { regenerate() }
        .sensoryFeedback(.selection, trigger: options.groups)
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.6))
            if !Task.isCancelled { copied = false }
        }
    }

    private var output: some View {
        VStack(spacing: 14) {
            HStack {
                Label("New password", systemImage: "key.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    Haptics.tap()
                    refreshCount += 1
                    regenerate()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.headline)
                        .rotationEffect(.degrees(reduceMotion ? 0 : Double(refreshCount) * 360))
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: refreshCount)
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.16), in: .rect(cornerRadius: 13))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Generate another password")
            }
            Text(verbatim: password)
                .font(.system(.title3, design: .monospaced, weight: .semibold))
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 55, alignment: .leading)
                .privacySensitive()
        }
        .padding(18)
        .foregroundStyle(.white)
        .background { Linework() }
        .clipShape(.rect(cornerRadius: 20))
    }

    private var controls: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Length").font(.headline)
                Spacer()
                Text("\(options.length)")
                    .font(.system(.headline, design: .monospaced))
                    .contentTransition(reduceMotion ? .identity : .numericText(value: Double(options.length)))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.15), value: options.length)
                    .foregroundStyle(Palette.accent)
                    .frame(minWidth: 44, minHeight: 32)
                    .background(Palette.tint, in: .rect(cornerRadius: 9))
            }
            LengthControl(length: $options.length)
                .padding(.bottom, 6)
            ForEach(PasswordOptions.Group.allCases, id: \.self) { group in
                Rectangle().fill(Palette.line).frame(height: 1)
                let enabled = options.groups.contains(group)
                Button {
                    if enabled {
                        if options.groups.count > 1 { options.groups.remove(group) }
                    } else {
                        options.groups.insert(group)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Text(String(group.characters.prefix(3)))
                            .font(.system(.caption, design: .monospaced, weight: .semibold))
                            .foregroundStyle(Palette.muted)
                            .frame(minWidth: 38, minHeight: 28)
                            .background(Palette.canvas, in: .rect(cornerRadius: 7))
                            .accessibilityHidden(true)
                        Text(group.rawValue).font(.subheadline.weight(.medium))
                        Spacer()
                        RoundedRectangle(cornerRadius: 7)
                            .fill(enabled ? Palette.blue : Palette.canvas)
                            .frame(width: 24, height: 24)
                            .overlay {
                                if enabled {
                                    Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                        .transition(.opacity.combined(with: .scale(scale: 0.7)))
                                } else {
                                    RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.line, lineWidth: 1.5)
                                }
                            }
                            .animation(reduceMotion ? nil : .smooth(duration: 0.16), value: enabled)
                    }
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(enabled ? "Included" : "Excluded")
                .disabled(enabled && options.groups.count == 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 5)
        .panel()
    }

    private func regenerate() {
        password = options.generate()
        copied = false
    }
}

private struct LengthControl: View {
    @Binding var length: Int
    private let range = 8...64

    var body: some View {
        GeometryReader { proxy in
            let span = max(1, proxy.size.width - 26)
            let steps = range.upperBound - range.lowerBound
            let position = span * CGFloat(length - range.lowerBound) / CGFloat(steps)
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.line).frame(height: 6)
                Capsule().fill(Palette.accent).frame(width: position + 13, height: 6)
                Circle().fill(Palette.blue)
                    .frame(width: 26, height: 26)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 4) }
                    .shadow(color: .black.opacity(0.17), radius: 4, y: 1)
                    .offset(x: position)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { gesture in
                    let fraction = max(0, min(1, (gesture.location.x - 13) / span))
                    length = range.lowerBound + Int((fraction * CGFloat(steps)).rounded())
                })
        }
        .frame(height: 44)
        .sensoryFeedback(.selection, trigger: length) { old, new in old / 8 != new / 8 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Password length")
        .accessibilityValue(String(length))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: length = min(range.upperBound, length + 1)
            case .decrement: length = max(range.lowerBound, length - 1)
            @unknown default: break
            }
        }
    }
}
