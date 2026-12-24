import SwiftData
import SwiftUI

enum AddMethod: Hashable {
    case scan
    case manual
}

struct AddAccountView: View {
    private enum Field { case service, name, key, period }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var method: AddMethod
    @State private var draft = AuthenticatorSetup()
    @State private var scanned = false
    @State private var showOptions = false
    @State private var saving = false
    @State private var errorMessage: String?
    @State private var period = "30"
    @FocusState private var focused: Field?

    init(method: AddMethod) {
        _method = State(initialValue: method)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if !scanned {
                    OptionStrip(
                        options: [AddMethod.scan, .manual], selection: $method,
                        symbol: { $0 == .scan ? "qrcode.viewfinder" : "keyboard" }
                    ) {
                        $0 == .scan ? "Scan QR code" : "Manual"
                    }
                }
                if method == .scan && !scanned {
                    QRScanner { setup in
                        draft = setup
                        period = String(setup.settings.period)
                        scanned = true
                    }
                } else {
                    accountForm
                }
            }
            .padding(20)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
            .disabled(saving)
        }
        .scrollDismissesKeyboard(.interactively)
        .sensoryFeedback(.success, trigger: scanned) { _, scanned in scanned }
        .sensoryFeedback(.error, trigger: errorMessage) { _, message in message != nil }
        .detailPage(scanned ? "Review account" : "Add account", backDisabled: saving)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
        .notice($errorMessage, title: "Unable to add account")
    }

    private var accountForm: some View {
        VStack(alignment: .leading, spacing: 18) {
            if scanned {
                HStack {
                    Label("Scanned", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Palette.success)
                    Spacer()
                    Button("Rescan") {
                        Haptics.tap()
                        draft = AuthenticatorSetup()
                        scanned = false
                        period = "30"
                    }
                }
                .font(.subheadline.weight(.semibold))
            }
            field(.service, "Service", symbol: "globe") {
                TextField("e.g. GitHub", text: $draft.service)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.next)
                    .onSubmit { focused = .name }
            }
            field(.name, "Account name", symbol: "person") {
                TextField("Email or nickname", text: $draft.name)
                    .textInputAutocapitalization(.never)
                    .submitLabel(scanned ? .done : .next)
                    .onSubmit { focused = scanned ? nil : .key }
            }
            if scanned {
                Label(summary, systemImage: "clock").font(.subheadline).foregroundStyle(Palette.muted)
            } else {
                field(.key, "Setup key", symbol: "key") {
                    SecureField("Base32 key", text: $draft.setupKey)
                        .keyboardType(.asciiCapable)
                        .textInputAutocapitalization(.never)
                        .textContentType(.oneTimeCode)
                }
                options
            }
            PrivacyNote(text: "Keep your recovery codes safe.")
            Button(action: save) {
                if saving {
                    ProgressView().tint(.white)
                } else {
                    Label("Save account", systemImage: "checkmark")
                }
            }
            .buttonStyle(BlueButtonStyle())
            .disabled(!draft.isComplete || saving)
        }
        .autocorrectionDisabled()
    }

    private func field(_ id: Field, _ label: String, symbol: String, @ViewBuilder content: () -> some View) -> some View
    {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.subheadline.weight(.semibold))
            HStack(spacing: 11) {
                Image(systemName: symbol).frame(width: 21).foregroundStyle(
                    focused == id ? Palette.accent : Palette.muted)
                content().focused($focused, equals: id).accessibilityLabel(label)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 54)
            .panel(radius: 13)
            .overlay {
                RoundedRectangle(cornerRadius: 13).strokeBorder(focused == id ? Palette.accent : .clear, lineWidth: 1.5)
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = id }
        }
    }

    private var summary: String {
        "\(draft.settings.algorithm.rawValue) · \(draft.settings.digits) digits · \(period)s"
    }

    private var options: some View {
        VStack(spacing: 16) {
            Button {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.22)) { showOptions.toggle() }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Advanced settings").font(.subheadline.weight(.semibold))
                        Text(summary).font(.footnote).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.footnote.bold()).foregroundStyle(Palette.accent)
                        .rotationEffect(.degrees(showOptions ? 180 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: showOptions)
            if showOptions {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Algorithm")
                    OptionStrip(options: HashAlgorithm.allCases, selection: $draft.settings.algorithm) { $0.rawValue }
                    Text("Digits").padding(.top, 4)
                    OptionStrip(options: [6, 8], selection: $draft.settings.digits) { String($0) }
                    HStack {
                        Text("Period (seconds)")
                        Spacer()
                        TextField("30", text: $period)
                            .accessibilityLabel("Period in seconds")
                            .multilineTextAlignment(.center)
                            .keyboardType(.numberPad)
                            .frame(width: 80, height: 44)
                            .background(Palette.canvas, in: .rect(cornerRadius: 10))
                            .focused($focused, equals: .period)
                    }
                }
                .font(.subheadline.weight(.medium))
                .transition(.opacity)
            }
        }
        .padding(15)
        .panel(radius: 14)
    }

    private func save() {
        guard !saving else { return }
        guard let seconds = Int(period), (1...3600).contains(seconds) else {
            errorMessage = SetupError.invalidSettings.localizedDescription
            return
        }
        draft.settings.period = seconds
        focused = nil
        saving = true
        Task {
            defer { saving = false }
            do {
                try await AccountStore.add(draft, in: context)
                Haptics.success()
                draft = AuthenticatorSetup()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
