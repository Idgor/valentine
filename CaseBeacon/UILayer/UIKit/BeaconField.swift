import SwiftUI

struct BeaconField: View {
    let title: String
    @Binding var text: String
    var hint = ""
    var error: String?
    var success: String?
    var code = false
    var paste = false
    var dark = false
    @FocusState private var focused: Bool
    @State private var touched = false

    private var issue: String? { touched || !text.isEmpty ? error : nil }
    private var border: Color {
        if issue != nil { return dark ? Beacon.gold : Color(uiColor: .systemRed) }
        if focused { return dark ? .white : Beacon.blue }
        return dark ? .white.opacity(0.45) : Beacon.muted.opacity(0.3)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                TextField(
                    title, text: $text,
                    prompt: Text(hint).foregroundColor(dark ? .white.opacity(0.75) : .secondary)
                )
                .textInputAutocapitalization(code ? .characters : .sentences)
                .autocorrectionDisabled(code)
                .keyboardType(code ? .asciiCapable : .default)
                .font(code ? .body.monospaced().weight(.medium) : .body)
                .focused($focused)
                .accessibilityHint(issue ?? success ?? hint)
                if !text.isEmpty && focused {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear \(title)")
                } else if paste && text.isEmpty {
                    PasteButton(payloadType: String.self) { text = $0.first ?? "" }
                        .labelStyle(.titleOnly)
                        .buttonBorderShape(.roundedRectangle(radius: 0))
                        .buttonStyle(.borderless)
                        .tint(dark ? .white : Beacon.blue)
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .frame(minHeight: 54)
            .background(dark ? Color.white.opacity(0.08) : Beacon.paper, in: RoundedRectangle(cornerRadius: 13))
            .overlay {
                RoundedRectangle(cornerRadius: 13).stroke(border, lineWidth: focused || issue != nil ? 2 : 1)
            }
            if let issue {
                Label(issue, systemImage: "exclamationmark.circle").font(.footnote)
                    .foregroundStyle(dark ? Beacon.gold : Color(red: 0.68, green: 0.1, blue: 0.12))
            } else if let success {
                Label(success, systemImage: "checkmark.circle").font(.footnote)
            }
        }
        .foregroundStyle(dark ? .white : Beacon.ink)
        .onChange(of: focused) { if !focused { touched = true } }
    }
}
