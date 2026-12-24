import SwiftUI

struct CaseAssistantView: View {
    @FocusState.Binding var typing: Bool
    @State private var inputFrame = CGRect.zero
    @EnvironmentObject private var services: ServiceContainer
    @Environment(CaseBoard.self) private var board
    @AppStorage("assistantEnabled") private var enabled = true
    @AppStorage("assistantConsent") private var consent = false
    @State private var selection: UUID?
    @State private var confirmingClear = false

    private var assistant: CaseAssistantService { services.assistant }
    private var selected: ImmigrationCase? {
        return board.items.first(where: { $0.id == selection })
    }

    var body: some View {
        NavigationStack {
            Group {
                if !enabled {
                    BeaconPage {
                        BeaconEmpty(
                            title: "Assistant is off", symbol: "bubble.left",
                            message: "You can track cases without sharing data with AI."
                        )
                        Button("Turn on Assistant") { enabled = true }.buttonStyle(PrimaryAction())
                    }
                } else if !assistant.loaded {
                    if let issue = assistant.storageError {
                        BeaconPage {
                            BeaconEmpty(
                                title: "Chat unavailable", symbol: "exclamationmark.bubble", message: issue)
                            Button("Try again") { assistant.sync(with: board) }
                                .buttonStyle(PrimaryAction())
                        }
                    } else {
                        ProgressView("Opening chat…")
                    }
                } else {
                    AssistantChat(
                        item: selected, assistant: assistant, selection: $selection,
                        typing: $typing, inputFrame: $inputFrame
                    )
                    .onDisappear { typing = false }
                }
            }
            .navigationTitle("Assistant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if enabled, !board.items.isEmpty {
                    ToolbarItem(placement: .principal) {
                        Menu {
                            Button("General chat") { selection = nil }
                            ForEach(board.items) { option in
                                Button(caseLabel(option)) { selection = option.id }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(selected.map(caseLabel) ?? "General chat").lineLimit(1).truncationMode(
                                    .middle)
                                Image(systemName: "chevron.down").font(.caption)
                            }
                        }
                        .disabled(assistant.activeID != nil)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if enabled {
                            Button("Turn off Assistant", systemImage: "power") { enabled = false }
                        }
                        Button("Clear chat history", systemImage: "trash", role: .destructive) {
                            confirmingClear = true
                        }
                        .disabled(!assistant.loaded)
                    } label: {
                        Label("Chat options", systemImage: "ellipsis.circle")
                    }
                    .confirmationDialog(
                        "Clear chat history?", isPresented: $confirmingClear, titleVisibility: .visible
                    ) {
                        if enabled {
                            Button("Clear this chat", role: .destructive) {
                                assistant.clear(caseID: selected?.id)
                            }
                        }
                        Button("Clear all chats", role: .destructive) {
                            assistant.clear(caseID: nil, all: true)
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text(
                            "This deletes messages and saved requests from this device. Your tasks and reminders stay."
                        )
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                if assistant.loaded, let issue = assistant.storageError {
                    Label(issue, systemImage: "exclamationmark.triangle")
                        .font(.footnote).padding().background(Beacon.paper)
                }
            }
            .onChange(of: board.loaded ? board.items.map(\.id) : nil, initial: true) {
                if selection != nil && selected == nil { selection = nil }
                assistant.sync(with: board)
            }
            .onChange(of: enabled, initial: true) {
                if !enabled {
                    consent = false
                    assistant.stop()
                }
            }
            .onChange(of: consent) { if !consent { assistant.stop() } }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            SpatialTapGesture(coordinateSpace: .global).onEnded { tap in
                if !inputFrame.contains(tap.location) { typing = false }
            },
            isEnabled: typing
        )
    }

    private func caseLabel(_ item: ImmigrationCase) -> String {
        "\(item.displayName) · \(item.receipt.value.suffix(4))"
    }
}
