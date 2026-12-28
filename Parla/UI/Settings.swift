import SwiftUI

struct PreferencesView: View {
    @Binding var settings: Preferences
    @State private var name = ""
    var body: some View {
        Form {
            Section {
                TextField("Nickname (optional)", text: $name)
                    .textInputAutocapitalization(.words).autocorrectionDisabled().keyboardType(.asciiCapable)
                    .onChange(of: name) { _, value in
                        name = String(value.prefix(24))
                        settings.nickname = Preferences.cleanName(name)
                    }
                    .accessibilityIdentifier("nickname")
            } header: { Text("Mira can call you…") }
            footer: { Text("Use English letters, spaces, apostrophes and hyphens. Your nickname is shared with the provider of each call.") }
            Section {
                Picker("Topics first", selection: $settings.interest) {
                    ForEach(Interest.allCases) { Text($0.title).tag($0) }
                }
                Picker("Tone", selection: $settings.tone) {
                    ForEach(Preferences.Tone.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                Picker("Replies", selection: $settings.length) {
                    ForEach(Preferences.Length.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
            } header: { Text("Conversation") }
            Section {
                Picker("Expression", selection: $settings.movement) {
                    Text("Subtle").tag(0)
                    Text("Natural").tag(1)
                    Text("Lively").tag(2)
                }.pickerStyle(.segmented)
            } header: { Text("Facial expression") }
            footer: { Text("Changes how much Mira moves on your next video call.") }
        }
        .onAppear { name = settings.nickname }
        .scrollContentBackground(.hidden).background(Color.paper)
        .navigationTitle("Personalize Mira").navigationBarTitleDisplayMode(.inline)
    }
}

struct SettingsView: View {
    @Bindable var profile: Profile
    let minutes: Minutes
    var personal: Personal? = nil
    let replay: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var about = false
    @State private var plus = false
    @State private var deleting = false
    @AppStorage("parla.homePreview") private var homePreview = false

    /// Also with the server's switches off, while there is something to look at, withdraw or delete.
    private var showsPersonal: Bool {
        minutes.policy.chat || minutes.policy.memory || personal?.preferences?.consents.isEmpty == false
    }

    private var reviewURL: URL {
        minutes.policy.appStoreURL?.appending(queryItems: [URLQueryItem(name: "action", value: "write-review")])
            ?? AppConfig.reviewURL
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { plus = true } label: {
                        HStack {
                            ParlaMark()
                            VStack(alignment: .leading, spacing: 3) {
                                Text(minutes.balance.plan == nil ? "Plans & minutes" : "Nuance AI Pro")
                                    .font(.headline).foregroundStyle(Color.ink)
                                if let plan = minutes.balance.plan {
                                    Text(plan.item.periodAllowance).font(.subheadline).foregroundStyle(Color.mutedInk)
                                }
                                Text(minutes.user?.settling != nil ? "Updating balance…" : minutes.balanceDetail)
                                    .font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(Color.rust)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(Color.mutedInk)
                        }.padding(.vertical, 7)
                    }
                    .accessibilityIdentifier("openStore")
                    Button("Restore purchases") { Task { await minutes.restore() } }.disabled(minutes.busy)
                        .accessibilityIdentifier("restore")
                }
                if let personal, showsPersonal {
                    personalSection(personal)
                }
                Section {
                    if minutes.policy.personalization {
                        NavigationLink {
                            PreferencesView(settings: $profile.preferences)
                        } label: { Label("Personalize Mira", systemImage: "slider.horizontal.3") }
                    }
                    if minutes.policy.captions {
                        Toggle(isOn: $profile.preferences.captions) { Label("Start with captions", systemImage: "captions.bubble") }
                    }
                    if minutes.policy.camera {
                        Toggle(isOn: $profile.preferences.camera) { Label("Start with camera", systemImage: "video") }
                            #if targetEnvironment(simulator)
                            .disabled(true)
                            #endif
                    }
                } header: {
                    if minutes.policy.personalization || minutes.policy.camera || minutes.policy.captions { Text("Calls") }
                } footer: {
                    if minutes.policy.camera {
                        #if !targetEnvironment(simulator)
                        Text("When enabled, your front camera turns on for each video call after you allow access.")
                        #endif
                    }
                }
                Section {
                    if minutes.policy.introduction {
                        Button { replay() } label: { Label("Replay introduction", systemImage: "play.rectangle") }
                            .accessibilityIdentifier("replayIntro")
                    }
                    NavigationLink { FAQ(policy: minutes.policy) } label: { Label("Frequently asked questions", systemImage: "questionmark.circle") }
                    Button { about = true } label: { Label("About calls & safety", systemImage: "info.circle") }
                }
                Section {
                    Link(destination: reviewURL) {
                        Label("Rate Nuance", systemImage: "star")
                    }
                    Link(destination: minutes.policy.supportURL ?? URL(string: "mailto:davidtuinov007@gmail.com")!) {
                        Label("Contact us", systemImage: "envelope")
                    }
                    ShareLink(item: minutes.policy.appStoreURL ?? AppConfig.appStoreURL) {
                        Label("Share Nuance", systemImage: "square.and.arrow.up")
                    }
                    Link(destination: minutes.policy.privacyURL ?? AppConfig.privacyURL) { Label("Privacy policy", systemImage: "hand.raised") }
                    Link(destination: minutes.policy.termsURL ?? AppConfig.termsURL) { Label("Terms of use", systemImage: "doc.text") }
                }
                if let personal, showsPersonal {
                    Section {
                        Button(role: .destructive) { deleting = true } label: {
                            Label("Delete chat & memory", systemImage: "trash")
                        }
                        .disabled(personal.working).accessibilityIdentifier("deleteAll")
                    } header: { Text("Your data") }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .scrollContentBackground(.hidden).background(Color.paper)
        }
        .tint(Color.rust)
        .sheet(isPresented: $about) { AboutCall(policy: minutes.policy) }
        .sheet(isPresented: $plus) { Plus(minutes: minutes) }
        .storeNotice(minutes, enabled: !plus)
        .task { await personal?.loadPreferences() }
        .confirmationDialog("Delete your chat and all notes?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete chat & memory", role: .destructive) { Task { await personal?.deleteAll() } }
        } message: { Text("This can’t be undone. Your minutes stay.") }
        .modifier(PersonalNotice(personal: personal))
    }

    private func personalSection(_ personal: Personal) -> some View {
        Section {
            if minutes.policy.memory || personal.preferences?.consents[Consent.memory.rawValue] != nil {
                NavigationLink { MemoryView(personal: personal, policy: minutes.policy) } label: {
                    LabeledContent {
                        if personal.preferences != nil { Text(personal.memoryOn ? "On" : "Off") }
                    } label: { Label("Memory", systemImage: "brain.head.profile") }
                }.accessibilityIdentifier("openMemory")
            }
            if minutes.policy.checkIns || personal.checkInsOn {
                NavigationLink { CheckInsView(personal: personal, policy: minutes.policy) } label: {
                    LabeledContent {
                        if personal.preferences != nil { Text(personal.checkInsOn ? "On" : "Off") }
                    } label: { Label("Check-ins", systemImage: "bell") }
                }.accessibilityIdentifier("openCheckIns")
            }
            if minutes.policy.chat {
                Toggle(isOn: $homePreview) {
                    Label("Message previews on Home", systemImage: "text.bubble")
                }
                .accessibilityIdentifier("homePreview")
            }
        } header: { Text("Chat & memory") }
    }
}

private struct PersonalNotice: ViewModifier {
    let personal: Personal?
    func body(content: Content) -> some View {
        if let personal { content.personalNotice(personal) } else { content }
    }
}

private struct FAQ: View {
    let policy: AppPolicy
    private var voice: [(String, String)] {
        guard policy.voice else { return [] }
        return [("What is a voice call?", VoiceDisclosure.line + " It uses the same minutes as a video call and never uses your camera. It continues when you lock your phone or switch apps, until you end it or reach the time limit.")]
    }
    private var recording: String {
        policy.voice ? "Nuance Labs may record and transcribe video calls. ElevenLabs keeps a transcript of voice calls."
            : "Nuance Labs may record and transcribe calls."
    }
    var items: [(String, String)] { [
        ("Is Mira a real person?", "Mira is an AI from Nuance Labs. Her introduction is prerecorded. Once you call, her replies and video are generated live."),
        ("What do I say?", (policy.topics.isEmpty ? "" : "Choose a topic and Mira will make the first move. ") + "You can interrupt her, change the subject or just say hello. Calls are in English."),
        ("Can Mira see me?", policy.camera ? "Only while you share your camera. You can always see Mira, even with your own camera off." : "Camera sharing is off. You can still see Mira."),
        ("How do minutes work?", policy.timeDescription),
        ("Can I buy extra minutes?", policy.purchasesEnabled && policy.catalog.contains(where: { $0.pass == nil })
            ? "Tap the balance to see the available packs. " + (policy.packNote ?? "")
            : "Extra minutes aren’t available right now."),
        ("Does Mira remember me?", remembering + " This app saves preferences on your device. " + recording),
    ] }
    private var remembering: String {
        let chat = "Your chat keeps its messages and a short card for each call, without what was said, until you delete it."
        if policy.memory {
            return "Only if you turn on Memory in Settings. Then our server keeps short notes from your chat and calls, and your next chat or call can pick them up. You can see, correct or delete them at any time. Without it, each call starts fresh."
                + (policy.chat ? " " + chat : "")
        }
        return "Each call starts fresh. " + (policy.chat ? chat : "There is no call history.")
    }
    private var personal: [(String, String)] {
        (policy.chat ? [("What is the chat?", "Chat is a text conversation with AI. Reading and sending messages use no call minutes. Opening chat never starts a call.")] : [])
        + (policy.checkIns ? [("What are check-ins?", PersonalDisclosure.checkIns + " They are off until you turn them on.")] : [])
    }
    var body: some View {
        List {
            ForEach(items + voice + personal, id: \.0) { item in
                DisclosureGroup(item.0) { Text(item.1).font(.callout).foregroundStyle(Color.mutedInk).padding(.vertical, 8) }
            }
        }
        .scrollContentBackground(.hidden).background(Color.paper)
        .navigationTitle("Questions")
    }
}
