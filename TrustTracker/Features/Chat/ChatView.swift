import SwiftUI

struct ChatView: View {
    @ObservedObject var model: ChatViewModel
    let active: Bool
    @FocusState private var editing: Bool
    @State private var confirmingClear = false

    var body: some View {
        VStack(spacing: 0) {
            heading
            if model.exchanges.isEmpty && !model.isSending {
                ChatWelcome { question in
                    guard active else { return }
                    model.draft = question
                    editing = true
                }
            } else {
                conversation
            }
            composer
        }
        .foregroundStyle(Color.ink)
        .onChange(of: active) { _, selected in
            if !selected {
                editing = false
                model.needsConsent = false
                confirmingClear = false
            }
        }
        .onDisappear { editing = false }
        .alert("Allow AI chat?", isPresented: $model.needsConsent) {
            Button("Allow & Send") {
                if active { model.allowAndSend() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(model.consentMessage)
        }
        .alert("Clear chat?", isPresented: $confirmingClear) {
            Button("Clear Chat", role: .destructive) {
                editing = false
                model.clear()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the conversation and draft from this device. You’ll be asked again before sending.")
        }
    }

    private var heading: some View {
        Text("Chat")
            .font(.system(size: 32, weight: .bold))
            .tracking(-0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 18)
            .padding(.bottom, 4)
            .overlay(alignment: .bottomTrailing) {
                if model.canClear {
                    Button {
                        confirmingClear = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(Color.secondaryText)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear chat")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
    }

    private var conversation: some View {
        ScrollViewReader { reader in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    ForEach(model.exchanges) { exchange in
                        questionBubble(exchange.question)
                        answerBubble(exchange.answer).id(exchange.id.uuidString)
                    }
                    if let pending = model.pendingQuestion {
                        questionBubble(pending)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                Color.clear.frame(height: 1).id("bottom")
            }
            .scrollDismissesKeyboard(.interactively)
            .onTapGesture { editing = false }
            .onChange(of: model.pendingQuestion, initial: true) { _, pending in
                if pending == nil, let last = model.exchanges.last {
                    reader.scrollTo(last.id.uuidString, anchor: .top)
                } else {
                    reader.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: editing) { _, focused in
                if focused { reader.scrollTo("bottom", anchor: .bottom) }
            }
        }
        .privacySensitive()
    }

    private func questionBubble(_ question: String) -> some View {
        Text(verbatim: question)
            .textSelection(.enabled)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                Color.rose,
                in: UnevenRoundedRectangle(
                    cornerRadii: .init(
                        topLeading: 21, bottomLeading: 21, bottomTrailing: 6, topTrailing: 21))
            )
            .padding(.leading, 36)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func answerBubble(_ answer: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "sparkles")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.rose, in: Circle())
                .accessibilityLabel("AI assistant")
            Text(verbatim: answer)
                .textSelection(.enabled)
                .lineSpacing(3)
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .background(
                    Color.panel,
                    in: UnevenRoundedRectangle(
                        cornerRadii: .init(
                            topLeading: 6, bottomLeading: 21, bottomTrailing: 21, topTrailing: 21)))
        }
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var composer: some View {
        VStack(spacing: 9) {
            if let message = model.lengthWarning ?? model.errorMessage {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(Color.rose)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
            }
            HStack(alignment: .bottom, spacing: 8) {
                if model.isSending {
                    HStack(spacing: 10) {
                        ProgressView().tint(.rose)
                        Text("Getting a reply…").foregroundStyle(Color.secondaryText)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                } else {
                    TextField("Ask about the app…", text: $model.draft, axis: .vertical)
                        .textFieldStyle(.plain)
                        .focused($editing)
                        .lineLimit(1...4)
                        .padding(.vertical, 11)
                        .frame(minHeight: 44)
                        .privacySensitive()
                        .tint(Color.rose)
                }
                sendButton
            }
            .padding(.leading, 18)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 28))
            .overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.rose.opacity(editing ? 0.36 : 0.10)))
            .shadow(color: Color.ink.opacity(0.07), radius: 12, y: 4)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    private var sendButton: some View {
        Button {
            if model.isSending {
                model.cancel()
            } else {
                send()
            }
        } label: {
            Image(systemName: model.isSending ? "stop.fill" : "arrow.up")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.rose, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!model.isSending && !model.canSend)
        .opacity(model.isSending || model.canSend ? 1 : 0.5)
        .accessibilityLabel(model.isSending ? "Stop reply" : "Send message")
    }

    private func send() {
        guard active, model.canSend else { return }
        editing = false
        model.send()
    }
}
