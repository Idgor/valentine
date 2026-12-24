import SwiftUI
import UIKit

struct CivicsRunner: View {
    @EnvironmentObject private var services: ServiceContainer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let session: CivicsSession
    @State private var seconds = CivicsSession.seconds
    @State private var confirmExit = false
    @State private var saveFailed = false
    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AccessibilityFocusState private var reading: Int?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legibilityWeight) private var weight
    @State private var measurements = CivicsMeasurements()

    var body: some View {
        NavigationStack {
            Group {
                if let result = session.result {
                    CivicsReport(
                        bank: session.bank, attempt: result,
                        retrySave: saveFailed ? { save(result) } : nil)
                } else if let card = session.current {
                    question(card)
                        .onChange(of: card.id) { _, id in
                            position.scrollTo(edge: .top)
                            reading = id
                        }
                        .task(id: scenePhase == .active ? card.id : 0) {
                            if scenePhase == .active { await countdown(for: card.id) }
                        }
                }
            }
            .navigationTitle(session.result == nil ? session.mode.title : "Results")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if session.result != nil && !saveFailed {
                        Button("Done") { dismiss() }
                    } else {
                        Button("Exit") { confirmExit = true }
                    }
                }
            }
            .confirmationDialog("Discard this attempt?", isPresented: $confirmExit, titleVisibility: .visible) {
                Button("Discard attempt", role: .destructive) { dismiss() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This attempt won't count toward your results.")
            }
        }
        .interactiveDismissDisabled()
    }

    private func question(_ card: CivicsSession.Card) -> some View {
        GeometryReader { bounds in
            let width = min(max(0, bounds.size.width - 40), 680)
            let slots = measurements.slots(for: session, width: width, size: typeSize, bold: weight == .bold)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    BeaconPanel {
                        progress
                        VStack(alignment: .leading, spacing: 8) {
                            Text(card.question.prompt).font(.title3.weight(.semibold))
                            if let ref = card.question.check {
                                Text(ref.instruction(checkedOn: slots.date)).font(.subheadline)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: slots.prompt, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($reading, equals: card.id)
                    }
                    .padding(.bottom, 12)
                    ForEach(card.choices.indices, id: \.self) { index in
                        answer(card, index: index, slots: slots)
                            .id("\(card.id).\(index)")
                        Divider()
                    }
                    Button {
                        respond(to: card.id, with: nil)
                    } label: {
                        HStack {
                            Text("Skip question")
                            Image(systemName: "forward.end")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Beacon.blue)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .id(card.id)
                }
                .frame(width: width)
                .padding(20)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollPosition($position)
        }
    }

    private var progress: some View {
        let number = session.responses.count + 1
        let total = session.cards.count
        return VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    counter(number, total: total).fixedSize()
                    Spacer(minLength: 6)
                    timer.fixedSize()
                }
                VStack(alignment: .leading, spacing: 6) {
                    counter(number, total: total)
                    timer
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            Capsule().fill(.white.opacity(0.25))
                .overlay(alignment: .leading) {
                    Capsule().fill(Beacon.gold)
                        .scaleEffect(x: CGFloat(number) / CGFloat(total), anchor: .leading)
                        .animation(reduced ? nil : .easeOut(duration: 0.2), value: number)
                }
                .frame(height: 4)
        }
        .font(.headline.monospacedDigit())
    }

    private func counter(_ number: Int, total: Int) -> some View {
        ZStack(alignment: .leading) {
            Text("Question \(total) of \(total)").hidden()
            Text("Question \(number) of \(total)")
        }
    }

    @ViewBuilder private var timer: some View {
        if session.mode == .exam {
            ZStack(alignment: .trailing) {
                Text("00s").hidden()
                Text("\(seconds)s")
                    .foregroundStyle(seconds <= 5 ? Beacon.gold : Color.white)
                    .accessibilityLabel(seconds == 1 ? "1 second left" : "\(seconds) seconds left")
            }
        }
    }

    private func answer(_ card: CivicsSession.Card, index: Int, slots: CivicsMeasurements.Slots) -> some View {
        let letter = ["A", "B", "C", "D"][index]
        let option = card.choices[index]
        return Button {
            respond(to: card.id, with: option)
        } label: {
            HStack(spacing: 14) {
                Text(letter).font(.headline.bold()).foregroundStyle(Beacon.blue)
                    .frame(width: slots.letter)
                Text(option)
                    .font(.body).foregroundStyle(Beacon.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: slots.answers[index], alignment: .leading)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(letter). \(option)")
    }

    private func respond(to id: Int, with choice: String?) {
        guard session.current?.id == id else { return }
        session.respond(to: id, with: choice, using: services.civics)
        seconds = CivicsSession.seconds
        if let result = session.result {
            confirmExit = false
            save(result)
        }
    }

    private func save(_ result: CivicsAttempt) {
        saveFailed = !services.civicsProgress.save(result)
    }

    private func countdown(for id: Int) async {
        guard session.mode == .exam, session.current?.id == id else { return }
        session.beginTimer()
        guard let deadline = session.deadline else { return }
        while !Task.isCancelled && session.current?.id == id {
            let remaining = deadline.timeIntervalSinceNow
            if remaining <= 0 {
                respond(to: id, with: nil)
                return
            }
            seconds = Int(remaining.rounded(.up))
            do {
                try await Task.sleep(for: .milliseconds(150))
            } catch {
                return
            }
        }
    }
}

@MainActor
private final class CivicsMeasurements {
    struct Slots {
        let date: String
        let letter: CGFloat
        var prompt: CGFloat = 0
        var answers = Array(repeating: CGFloat.zero, count: 4)
    }

    private struct Key: Equatable {
        let id: UUID
        let width: CGFloat
        let size: DynamicTypeSize
        let bold: Bool
    }

    private var cached: (key: Key, slots: Slots)?

    func slots(for session: CivicsSession, width: CGFloat, size: DynamicTypeSize, bold: Bool) -> Slots {
        let key = Key(id: session.id, width: width, size: size, bold: bold)
        if let cached, cached.key == key { return cached.slots }
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(size))
        func font(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
            let pointSize = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize
            return .systemFont(ofSize: pointSize, weight: weight)
        }
        func height(_ text: String, _ font: UIFont, _ width: CGFloat) -> CGFloat {
            let bounds = (text as NSString).boundingRect(
                with: CGSize(width: max(1, width - 6), height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil)
            return (bounds.height / font.lineHeight).rounded() * ceil(font.lineHeight)
        }
        let title = font(.title3, weight: bold ? .bold : .semibold)
        let note = font(.subheadline, weight: bold ? .semibold : .regular)
        let body = font(.body, weight: bold ? .semibold : .regular)
        var slots = Slots(date: session.bank.checkedDate, letter: max(28, ceil(body.pointSize)))
        let answerWidth = width - slots.letter - 14
        for card in session.cards {
            var prompt = height(card.question.prompt, title, width - 40)
            if let ref = card.question.check {
                prompt += 8 + height(ref.instruction(checkedOn: slots.date), note, width - 40)
            }
            slots.prompt = max(slots.prompt, prompt)
            for (index, choice) in card.choices.enumerated() {
                slots.answers[index] = max(slots.answers[index], height(choice, body, answerWidth))
            }
        }
        cached = (key, slots)
        return slots
    }
}
