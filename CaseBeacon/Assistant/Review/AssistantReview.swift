import SwiftUI

struct AssistantReview: View {
    let submission: AssistantSubmission
    @Environment(CaseBoard.self) private var board
    let send: () -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage("assistantConsent") private var consent = false
    @AppStorage("assistantEnabled") private var enabled = true

    private var request: AssistantQuestion { submission.request }

    var body: some View {
        NavigationStack {
            BeaconPage {
                BeaconPanel {
                    Label("Share with AI?", systemImage: "lock.shield").font(.title3.bold())
                    Text(
                        "Review the details below. If you agree, the app sends them to the backend AI service."
                    )
                    Text(
                        "You can decline and keep tracking your case. Turn off sharing in Settings at any time."
                    )
                    .font(.subheadline)
                }
                Text(
                    "The app saves your chat on this device. It keeps failed requests, including document text, so you can retry."
                )
                .font(.footnote).foregroundStyle(Beacon.muted)
                section("Your question", request.question)
                if let status = request.currentStatus { section("Current status", status) }
                if let history = request.history {
                    section("Earlier statuses", history.joined(separator: "\n\n"))
                }
                if let tasks = request.tasks { section("Tasks", tasks.joined(separator: "\n\n")) }
                if let comparison = request.comparison { section("Visa comparison", comparison) }
                if let previous = request.previousExchange { section("Last exchange", previous) }
                if let document = request.document { section("Document text", document) }
            }
            .navigationTitle("Review request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if submission.isCurrent(on: board), enabled {
                        Button(consent ? "Send to AI" : "Allow and send") {
                            consent = true
                            send()
                            dismiss()
                        }
                        .buttonStyle(PrimaryAction())
                    } else {
                        Text("The case changed. Close this request and check the latest status.")
                    }
                    if !consent {
                        Button("Don’t share") { dismiss() }.frame(minHeight: 44)
                    }
                }
                .frame(maxWidth: 680)
                .padding(.horizontal, 20).padding(.vertical, 10)
                .frame(maxWidth: .infinity).background(.bar)
            }
        }
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(verbatim: text).font(.subheadline).textSelection(.enabled)
        }
    }
}
