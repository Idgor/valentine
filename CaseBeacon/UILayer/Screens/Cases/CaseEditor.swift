import SwiftUI

struct CaseEditor: View {
    var item: ImmigrationCase? = nil
    @Environment(CaseBoard.self) private var board
    @EnvironmentObject private var services: ServiceContainer
    @Environment(\.dismiss) private var dismiss
    @State private var receipt = ""
    @State private var name = ""
    @State private var form = ""
    @State private var priority = Priority.medium
    @State private var failure: CaseError?
    @State private var busy = false
    @State private var deleting = false
    @State private var initialized = false
    @State private var showWebsite = false

    @AccessibilityFocusState private var readingFailure: Bool
    @FocusState private var focus: Input?
    @State private var editedNumber = false

    private enum Input {
        case receipt, name
    }

    private var normalized: ReceiptNumber? { try? ReceiptNumber(receipt) }
    private var canonicalForm: String {
        form.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
    private var formError: String? {
        if form.isEmpty
            || canonicalForm.range(of: #"^[A-Z]{1,4}-[0-9]{1,5}[A-Z0-9-]*$"#, options: .regularExpression)
                != nil
        {
            return nil
        }
        return "Use the form number on your notice, such as I-765."
    }

    var body: some View {
        NavigationStack {
            Group {
                if let item {
                    editCase(item)
                } else {
                    addCase
                }
            }
            .disabled(busy)
            .modifier(VerificationSheet(inEditor: true))
            .sheet(isPresented: $showWebsite) {
                if let normalized { USCISBrowser(receipt: normalized) }
            }
            .onAppear {
                if item == nil { services.uscis.prepare() }
            }
            .onDisappear {
                if item == nil { services.uscis.discardPreview() }
            }
            .interactiveDismissDisabled(busy)
            .task(id: item?.id) {
                guard let item, !initialized else { return }
                initialized = true
                name = item.name
                form = item.manualForm ?? ""
                priority = item.priority
            }
            .onChange(of: receipt) { failure = nil }
            .confirmationDialog(
                "Delete this case and its history?", isPresented: $deleting, titleVisibility: .visible
            ) {
                Button("Delete case", role: .destructive) { Task { await save(remove: true) } }
            }
        }
    }

    private func editCase(_ item: ImmigrationCase) -> some View {
        BeaconPage {
            HStack(alignment: .firstTextBaseline) {
                Text("Edit case")
                    .font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain).foregroundStyle(Beacon.blue)
                    .frame(minHeight: 44)
            }
            Text(item.receipt.value).monospaced()
            BeaconField(title: "Case name (optional)", text: $name, hint: "Work permit")
            if item.current.status.form == nil {
                BeaconField(
                    title: "Form (optional)", text: $form, hint: "I-765", error: formError, code: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Priority").font(.headline)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { options }.fixedSize()
                    VStack(alignment: .leading) { options }
                }.frame(maxWidth: .infinity)
            }
            if let failure {
                Label(failure.message, systemImage: "exclamationmark.circle").font(.callout)
            }
            if case .duplicate(let id) = failure {
                Button("Open case") { open(id) }.buttonStyle(PrimaryAction())
            } else {
                Button {
                    Task { await save() }
                } label: {
                    if busy {
                        ProgressView().tint(.white).accessibilityLabel("Checking")
                    } else {
                        Text("Save")
                    }
                }
                .buttonStyle(PrimaryAction())
                .disabled(formError != nil)
            }
            VStack(spacing: 0) {
                Divider()
                Button(role: .destructive) {
                    deleting = true
                } label: {
                    Label("Delete case", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                }
            }.buttonStyle(.plain)

        }
        .toolbar(.hidden, for: .navigationBar)
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var addCase: some View {
        ScrollView {
            VStack(spacing: 0) {
                AddCaseHarbor(
                    highlight: focus == .receipt || normalized != nil,
                    enterNumber: { focus = .receipt }, cancel: { dismiss() })
                VStack(alignment: .leading, spacing: 38) {
                    receiptEntry
                    caseName
                    prioritySelection
                    VStack(spacing: 20) {
                        checkActions
                        NavigationLink {
                            NVCTimeframesView()
                        } label: {
                            VStack(spacing: 4) {
                                Text("View NVC timeframes").font(.headline).foregroundStyle(Beacon.blue)
                                Text("General wait times, not case status.")
                                    .font(.subheadline).foregroundStyle(Beacon.muted)
                            }
                            .multilineTextAlignment(.center)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 490, alignment: .leading)
                .padding(22)
            }
        }
        .background(.white)
        .foregroundStyle(Beacon.ink)
        .tint(Beacon.blue)
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: focus) { old, _ in
            if old == .receipt { editedNumber = true }
        }
    }

    private var placeholder: Color { Color(red: 96 / 255, green: 115 / 255, blue: 139 / 255) }
    private var rule: Color { Color(red: 209 / 255, green: 218 / 255, blue: 231 / 255) }

    private var receiptEntry: some View {
        let number = receipt.filter { !$0.isWhitespace && $0 != "-" }
        let validStart = number.prefix(3).allSatisfy { $0.isASCII && $0.isLetter }
        let validEnd = number.dropFirst(3).allSatisfy { ($0.isASCII && $0.isNumber) || $0 == "*" }
        let invalid =
            !validStart || !validEnd || number.count > 13
            || (!number.isEmpty && editedNumber && focus != .receipt && normalized == nil)
        let hint =
            number.isEmpty ? "3 letters, then 10 digits. Include any *." : "\(number.count) of 13 characters"
        let message = invalid ? CaseError.invalidReceipt.message : hint
        let layout =
            typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
        return VStack(alignment: .leading, spacing: 0) {
            layout {
                Text("Receipt number").font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
                if receipt.isEmpty {
                    PasteButton(payloadType: String.self) { receipt = $0.first ?? "" }
                        .labelStyle(.titleOnly)
                        .buttonStyle(.borderless)
                        .font(.headline)
                        .fixedSize()
                        .frame(minHeight: 44)
                } else {
                    Button {
                        receipt = ""
                        focus = .receipt
                    } label: {
                        Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(Beacon.muted)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear receipt number")
                }
            }
            TextField(
                "Receipt number", text: $receipt, prompt: Text("Enter number").foregroundColor(placeholder)
            )
            .font(receipt.isEmpty ? .title.weight(.medium) : .title.monospaced().weight(.medium))
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused($focus, equals: .receipt)
            .submitLabel(.next)
            .onSubmit { focus = .name }
            .accessibilityHint(message)
            .frame(minHeight: 48)
            numberRule(count: number.count, invalid: invalid)
            Text(message).font(.subheadline).monospacedDigit()
                .foregroundStyle(invalid ? Color(red: 0.68, green: 0.1, blue: 0.12) : Beacon.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
    }

    private func numberRule(count: Int, invalid: Bool) -> some View {
        GeometryReader { space in
            let notch = space.size.width * 3 / 13
            ZStack(alignment: .leading) {
                rule
                Rectangle()
                    .fill(invalid ? Color(uiColor: .systemRed) : Beacon.blue)
                    .frame(width: space.size.width * CGFloat(invalid ? 13 : min(count, 13)) / 13)
                    .animation(reduced ? nil : .easeOut(duration: 0.16), value: count)
                Color.white.frame(width: 4).offset(x: notch - 2)
            }
            .clipShape(Capsule())
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }

    private var caseName: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Case name").font(.subheadline.weight(.medium)).foregroundStyle(Beacon.muted)
                .accessibilityHidden(true)
            TextField(
                "Case name (optional)", text: $name, prompt: Text("Optional").foregroundColor(placeholder)
            )
            .font(.title3)
            .focused($focus, equals: .name)
            .submitLabel(.done)
            .onSubmit { focus = nil }
            .frame(minHeight: 44)
            Rectangle().fill(focus == .name ? Beacon.blue : rule).frame(height: 1)
        }
    }

    private var prioritySelection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Priority").font(.subheadline.weight(.medium)).foregroundStyle(Beacon.muted)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { priorityButtons }
                VStack(spacing: 0) { priorityButtons }
            }
        }
    }

    private var priorityButtons: some View {
        ForEach([Priority.high, .medium, .low], id: \.rawValue) { value in
            let selected = priority == value
            Button {
                priority = value
                focus = nil
            } label: {
                HStack(spacing: 7) {
                    Circle().fill(value == .medium ? Beacon.gold : value == .low ? Beacon.navy : Beacon.red)
                        .frame(width: 10, height: 10)
                    Text(String(describing: value).capitalized)
                        .font(.body.weight(selected ? .semibold : .regular))
                    if selected {
                        Image(systemName: "checkmark").font(.footnote.bold()).accessibilityHidden(true)
                    }
                }
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                .padding(.horizontal, 5)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(selected ? Beacon.navy : rule).frame(height: selected ? 3 : 1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    private var checkActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let failure {
                Text(failure.message).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityFocused($readingFailure)
                    .onAppear { readingFailure = true }
            }
            if case .duplicate(let id) = failure {
                Button("Open case") { open(id) }.buttonStyle(PrimaryAction())
            } else if busy {
                ProgressView("Checking with USCIS…")
                    .frame(maxWidth: .infinity, minHeight: 54)
            } else {
                Button("Check with USCIS") {
                    focus = nil
                    Task { await save() }
                }
                .buttonStyle(PrimaryAction())
                .disabled(normalized == nil)
            }
            if failure == .unavailable || failure == .verificationRequired
                || failure == .notFoundAtUSCIS || failure == .accessDenied
            {
                Button("Open USCIS") {
                    focus = nil
                    showWebsite = true
                }
                .disabled(normalized == nil)
                .frame(minHeight: 44).buttonStyle(.borderless)
            }
        }
    }

    private var options: some View {
        ForEach([Priority.high, .medium, .low], id: \.rawValue) { value in
            Button {
                priority = value
            } label: {
                HStack(spacing: 6) {
                    PriorityLabel(priority: value)
                    if priority == value { Image(systemName: "checkmark").font(.footnote.bold()) }
                }
                .padding(.horizontal, 9).frame(minHeight: 46)
                .background(
                    priority == value ? Beacon.paper : Color.clear, in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay {
                    if priority == value {
                        RoundedRectangle(cornerRadius: 14).stroke(Beacon.navy, lineWidth: 1.5)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityAddTraits(priority == value ? .isSelected : [])
        }
    }

    private func open(_ id: UUID) {
        dismiss()
        board.selection = id
    }

    private func save(remove: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if let item {
                if remove {
                    try await services.cases.delete(item.id)
                } else {
                    try await services.cases.edit(
                        item.id, name: title, priority: priority,
                        manualForm: form.isEmpty ? nil : canonicalForm)
                }
                await board.reload(services.cases)
                dismiss()
            } else {
                let added = try await services.cases.add(receipt: receipt, name: title, priority: priority)
                await board.reload(services.cases)
                open(added.id)
            }
        } catch {
            failure = error as? CaseError ?? .unavailable
        }
    }
}
