import SwiftUI

/// Settings → Memory: what the app remembers, and with whom it is shared.
struct MemoryView: View {
    let personal: Personal
    let policy: AppPolicy
    @State private var asking = false
    @State private var clearing = false
    @State private var editing: MemoryNote?
    @State private var loading = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var enabled: Binding<Bool> {
        Binding(get: { personal.memoryOn }, set: { on in
            if on { asking = true } else { Task { await personal.turnMemory(false) } }
        })
    }

    private func sharing(_ consent: Consent) -> Binding<Bool> {
        Binding(get: { personal.agreed(consent) }, set: { on in
            Task { await personal.change(PersonalChange(consents: PersonalChange.consents([consent], given: on))) }
        })
    }

    private func load() async {
        loading = true
        defer { loading = false }
        await personal.loadPreferences()
        await personal.loadMemories()
    }

    private var memoryDetails: String {
        if personal.memoryOn {
            return "Notes help continue conversations across chat and calls. Turning Memory off stops new notes and check-ins. Your chat stays."
        }
        if !policy.memory { return "New notes are paused. You can still manage existing notes." }
        return "Remember details from chat and calls. You choose which calls can use your notes."
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: enabled) { Label("Memory", systemImage: "brain.head.profile") }
                    .disabled(personal.preferences == nil || !(policy.memory || personal.memoryOn))
                    .accessibilityIdentifier("memory")
                if personal.memoryOn {
                    Toggle("Use in video calls", isOn: sharing(.video))
                        .disabled(!policy.memory && !personal.agreed(.video))
                    if policy.voice || personal.agreed(.voice) {
                        Toggle("Use in voice calls", isOn: sharing(.voice))
                            .disabled(!(policy.memory && policy.voice) && !personal.agreed(.voice))
                    }
                }
            } footer: { Text(memoryDetails) }
            .disabled(personal.working)
            if policy.checkIns || personal.checkInsOn {
                Section {
                    NavigationLink { CheckInsView(personal: personal, policy: policy) } label: {
                        LabeledContent {
                            Text(personal.checkInsOn ? "On" : "Off")
                        } label: { Label("Check-ins", systemImage: "bell") }
                    }
                    .accessibilityIdentifier("memoryCheckIns")
                } footer: {
                    Text(personal.memoryOn ? "Get a follow-up in chat the day after a plan." : "Turn on Memory to use check-ins.")
                }
            }
            Section("Notes") {
                if let notes = personal.memories {
                    if notes.isEmpty {
                        Label("No saved notes", systemImage: "note.text")
                            .foregroundStyle(Color.mutedInk).padding(.vertical, 8)
                    }
                    ForEach(notes) { note in
                        Button { editing = note } label: { MemoryRow(note: note) }
                            .accessibilityHint("Edit note")
                            .accessibilityIdentifier("editNote")
                            .swipeActions { Button("Delete", role: .destructive) { Task { await personal.forget(note) } } }
                    }
                } else if loading {
                    ProgressView("Loading notes…")
                } else {
                    Button("Try again") { Task { await load() } }
                }
            }
            .disabled(personal.working)
            if personal.memories?.isEmpty == false {
                Section {
                    Button("Delete all notes", role: .destructive) { clearing = true }
                        .disabled(personal.working).accessibilityIdentifier("deleteNotes")
                } footer: { Text("Earlier conversations won’t be used to recreate these notes.") }
            }
        }
        .scrollContentBackground(.hidden).background(Color.paper)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: personal.memoryOn)
        .navigationTitle("Memory").navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .alert("Turn on Memory?", isPresented: $asking) {
            Button("Agree & turn on") { Task { await personal.turnMemory(true) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text(PersonalDisclosure.memory) }
        .confirmationDialog("Delete all notes?", isPresented: $clearing, titleVisibility: .visible) {
            Button("Delete all notes", role: .destructive) { Task { await personal.forgetEverything() } }
        }
        .sheet(item: $editing) { MemoryEditor(personal: personal, note: $0) }
    }
}

extension MemoryNote {
    /// Shorten only boilerplate in generated notes. Keep the exact original for edits and API requests.
    var title: String {
        guard source != "user", let prefix = ["The user has a ", "The user has an "].first(where: { fact.hasPrefix($0) })
        else { return fact }
        var title = fact.dropFirst(prefix.count)
        guard let first = title.first, first.isLetter, !title.contains(". ") else { return fact }
        if title.last == "." { title = title.dropLast() }
        return first.uppercased() + title.dropFirst()
    }
}

struct MemoryRow: View {
    let note: MemoryNote
    private var origin: String {
        switch note.source {
        case "chat": "From the chat"
        case "voice": "From a voice call"
        case "video": "From a video call"
        default: "Edited by you"
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(note.title).foregroundStyle(Color.ink).multilineTextAlignment(.leading)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { details }
                VStack(alignment: .leading, spacing: 4) { details }
            }
            .font(.caption).foregroundStyle(Color.mutedInk)
        }.padding(.vertical, 3)
    }

    @ViewBuilder private var details: some View {
        if let date = note.date {
            Label(date.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                .foregroundStyle(Color.rust)
        }
        Text(origin)
    }
}

private struct MemoryEditor: View {
    let personal: Personal
    let note: MemoryNote
    @State private var fact: String
    @State private var dated: Bool
    @State private var date: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    init(personal: Personal, note: MemoryNote) {
        self.personal = personal
        self.note = note
        _fact = State(initialValue: note.title)
        _dated = State(initialValue: note.date != nil)
        _date = State(initialValue: note.date ?? Date())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Note", text: $fact, axis: .vertical).lineLimit(2...6).accessibilityIdentifier("noteText")
                        .onChange(of: fact) { _, text in if text.count > 200 { fact = String(text.prefix(200)) } }
                } footer: { Text("Write in English. Your changes replace the original note.") }
                Section {
                    Toggle("Has a date", isOn: $dated)
                    if dated { DatePicker("Date", selection: $date, displayedComponents: .date) }
                }
                Button("Delete note", role: .destructive) {
                    Task { await personal.forget(note); dismiss() }
                }
                .disabled(personal.working)
            }
            .scrollContentBackground(.hidden).background(Color.paper)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: dated)
            .navigationTitle("Edit note").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            let text = fact.trimmingCharacters(in: .whitespacesAndNewlines)
                            _ = await personal.edit(note, fact: text == note.title ? note.fact : text,
                                                    date: dated ? date : nil)
                            dismiss()  // a conflict is explained on the list, with the latest version
                        }
                    }
                    .disabled(personal.working || fact.trimmingCharacters(in: .whitespacesAndNewlines).count < 3)
                    .accessibilityIdentifier("saveNote")
                }
            }
        }
        .tint(Color.rust)
    }
}

/// Settings → Check-ins.
struct CheckInsView: View {
    let personal: Personal
    let policy: AppPolicy
    @State private var asking = false
    @State private var blocked = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    private var canStart: Bool {
        policy.checkIns && personal.memoryOn && personal.agreed(.chat)
    }

    private var explanation: String {
        if !policy.checkIns { return "Check-ins are paused." }
        if !personal.memoryOn { return "Turn on Memory first so your plans can be remembered." }
        if !personal.agreed(.chat) { return "Open Chat and agree to messaging before enabling check-ins." }
        return PersonalDisclosure.checkIns
    }

    private var enabled: Binding<Bool> {
        Binding(get: { personal.checkInsOn }, set: { on in
            if on { asking = true } else {
                Task {
                    if await personal.turnCheckIns(false), personal.isLive { await personal.unregisterPush() }
                }
            }
        })
    }

    private func time(_ path: WritableKeyPath<PersonalChange, Int?>, _ minutes: Int) -> Binding<Date> {
        Binding(get: { Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date() },
                set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            var change = PersonalChange()
            change[keyPath: path] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            Task { [change] in await personal.change(change) }
        })
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: enabled) { Label("Check-ins", systemImage: "bell") }
                    .disabled(personal.working || !(personal.checkInsOn || canStart))
                    .accessibilityIdentifier("checkIns")
            } footer: { Text(explanation) }
            if personal.checkInsOn, let preferences = personal.preferences {
                Section {
                    Picker("At most", selection: Binding(get: { min(2, max(1, preferences.checkInsPerWeek)) }, set: { count in
                        Task { await personal.change(PersonalChange(checkInsPerWeek: count)) }
                    })) {
                        Text("Once a week").tag(1)
                        Text("Twice a week").tag(2)
                    }
                    DatePicker("Quiet from", selection: time(\.quietStart, preferences.quietStart), displayedComponents: .hourAndMinute)
                    DatePicker("Quiet until", selection: time(\.quietEnd, preferences.quietEnd), displayedComponents: .hourAndMinute)
                    LabeledContent("Time zone", value: preferences.timezone.replacingOccurrences(of: "_", with: " "))
                } header: { Text("Schedule") }
                .disabled(personal.working || !canStart)
                if personal.isLive && blocked {
                    Section {
                        Button {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        } label: {
                            Label("Open notification settings", systemImage: "bell.slash")
                        }
                    } footer: { Text("Notifications are off. Check-ins will still appear in your chat.") }
                }
            }
        }
        .scrollContentBackground(.hidden).background(Color.paper)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: personal.checkInsOn)
        .navigationTitle("Check-ins").navigationBarTitleDisplayMode(.inline)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await personal.loadPreferences()
            guard personal.isLive, personal.checkInsOn else { return }
            blocked = !(await Push.shared.allowed())
            if !blocked { await Push.shared.refresh() }
        }
        .alert("Turn on check-ins?", isPresented: $asking) {
            Button("Agree & turn on") {
                Task {
                    guard canStart, await personal.turnCheckIns(true), personal.checkInsOn, personal.isLive else { return }
                    blocked = !(await Push.shared.ask())
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text(PersonalDisclosure.checkIns) }
    }
}

extension View {
    /// Once per presentation: on the chat, on the settings and on the memory opened from the chat.
    func personalNotice(_ personal: Personal, active: Bool = true) -> some View {
        alert(personal.problem?.title ?? "", isPresented: Binding(get: { active && personal.problem != nil },
                                                                  set: { if !$0 { personal.problem = nil } }),
              presenting: personal.problem) { _ in Button("OK") {} } message: { Text($0.message) }
    }
}
