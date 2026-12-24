import SwiftUI

struct CodeCard: View {
    let account: Account
    let remove: () -> Void

    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var current: DisplayCode?
    @State private var copied = false
    @State private var copyWhenReady: CodeWindow?
    @State private var firstTick = Date(timeIntervalSince1970: floor(Date.now.timeIntervalSince1970))
    @State private var failure: String?
    @State private var alert: String?
    @State private var retry = 0

    private struct DisplayCode {
        let window: CodeWindow
        let digits: String

        var grouped: String {
            let half = digits.count / 2
            return "\(digits.prefix(half)) \(digits.suffix(half))"
        }
    }

    var body: some View {
        TimelineView(.periodic(from: firstTick, by: 1)) { _ in
            let now = Date.now
            let settings = account.settings
            let window = settings.window(at: now)
            let value = current?.window == window ? current : nil
            Button {
                if let failure {
                    alert = failure
                    retry += 1
                } else if phase == .active {
                    let liveWindow = settings.window(at: .now)
                    if let value, value.window == liveWindow {
                        Clipboard.copy(value.digits, expires: liveWindow.expiration)
                        copied = true
                    } else {
                        copyWhenReady = liveWindow
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 18) {
                    identity.padding(.trailing, 36)
                    Rectangle().fill(Palette.line).frame(height: 1)
                    HStack(spacing: 10) {
                        if let value {
                            Text(value.grouped)
                                .font(.system(size: 33, weight: .semibold, design: .monospaced))
                                .tracking(-1)
                                .lineLimit(1)
                                .minimumScaleFactor(0.58)
                                .foregroundStyle(Palette.ink)
                                .accessibilityLabel(value.digits.map(String.init).joined(separator: " "))
                                .privacySensitive()
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 33, height: 33)
                                .foregroundStyle(copied ? Palette.success : Palette.accent)
                                .background(
                                    copied ? Palette.success.opacity(0.1) : Palette.tint, in: .rect(cornerRadius: 10)
                                )
                                .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: copied)
                                .accessibilityLabel(copied ? "Copied" : "Copy code")
                        } else if failure != nil {
                            Label("Key unavailable", systemImage: "exclamationmark.lock.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Palette.muted)
                        } else {
                            ProgressView()
                        }
                        Spacer(minLength: 0)
                        CountdownRing(seconds: window.remaining(at: now), period: settings.period)
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(failure == nil ? "Double tap to copy the current code" : "Double tap to retry")
            .overlay(alignment: .topTrailing) { options }
            .panel()
            .task(id: LoadKey(counter: window.counter, active: phase == .active, retry: retry)) {
                current = nil
                failure = nil
                copied = false
                guard phase == .active else {
                    copyWhenReady = nil
                    return
                }
                do {
                    let code = try await KeyVault.shared.code(
                        for: account.id, settings: settings, counter: window.counter)
                    guard !Task.isCancelled, window == settings.window(at: .now) else { return }
                    current = DisplayCode(window: window, digits: code)
                    if copyWhenReady == window {
                        Clipboard.copy(code, expires: window.expiration)
                        copied = true
                    }
                    copyWhenReady = nil
                } catch {
                    if !Task.isCancelled {
                        copyWhenReady = nil
                        failure = error.localizedDescription
                    }
                }
            }
        }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.6))
            if !Task.isCancelled { copied = false }
        }
        .notice($alert)
    }

    private struct LoadKey: Equatable {
        let counter: UInt64
        let active: Bool
        let retry: Int
    }

    private var identity: some View {
        HStack(spacing: 12) {
            ServiceMark(service: account.service)
            VStack(alignment: .leading, spacing: 3) {
                Text(account.service)
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Text(account.name)
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
                    .truncationMode(.middle)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private var options: some View {
        Menu {
            Button("Remove account", systemImage: "trash", role: .destructive, action: remove)
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .foregroundStyle(Palette.muted)
                .frame(width: 34, height: 32)
                .background(Palette.canvas, in: .rect(cornerRadius: 10))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .padding(16)
        .accessibilityLabel("Account options")
    }
}

struct CountdownRing: View {
    let seconds: Int
    let period: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(Palette.line, lineWidth: 3)
            Circle()
                .trim(from: 0, to: CGFloat(seconds) / CGFloat(period))
                .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion || seconds == period ? nil : .easeOut(duration: 0.25), value: seconds)
            Text("\(seconds)")
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .padding(4)
        }
        .frame(width: 37, height: 37)
        .foregroundStyle(seconds <= 5 ? .orange : Palette.accent)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(seconds == 1 ? "Refreshes in 1 second" : "Refreshes in \(seconds) seconds")
    }
}
