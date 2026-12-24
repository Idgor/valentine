import SwiftUI

struct CivicsReport: View {
    let bank: CivicsBank
    let attempt: CivicsAttempt
    var retrySave: (() -> Void)? = nil
    @State private var onlyMisses = false

    private var visible: [CivicsResponse] {
        onlyMisses ? attempt.responses.filter { !$0.isCorrect } : attempt.responses
    }

    var body: some View {
        BeaconPage {
            if let retrySave {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Result not saved", systemImage: "exclamationmark.triangle").font(.headline)
                    Text("If you leave now, you'll lose this result.").font(.subheadline)
                    Button("Try saving again", action: retrySave)
                        .font(.headline).foregroundStyle(Beacon.blue).frame(minHeight: 44)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Beacon.gold.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
            }
            summary
            VStack(alignment: .leading, spacing: 6) {
                Text("What to practice next").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                Text(recommendation).foregroundStyle(Beacon.muted)
            }
            VStack(alignment: .leading, spacing: 0) {
                if attempt.mistakes > 0 {
                    CivicsTabs(
                        selection: $onlyMisses, first: (false, "All answers"),
                        second: (true, "Mistakes · \(attempt.mistakes)"))
                } else {
                    Text("Your answers").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 10)
                    Divider()
                }
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(visible) { response in
                        if let question = bank.question(response.id) {
                            CivicsAnswerReview(question: question, response: response)
                                .padding(.vertical, 18)
                            Divider()
                        }
                    }
                }
            }
            CivicsSources(bank: bank)
        }
        .foregroundStyle(Beacon.ink)
        .tint(Beacon.blue)
    }

    private var summary: some View {
        BeaconPanel {
            CivicsHeading(
                label: "\(attempt.version.name) · \(attempt.result)",
                title: "\(attempt.correct) of \(attempt.responses.count) correct")
            if attempt.mode == .exam {
                Text("To pass, get \(attempt.version.passMark) right before \(attempt.version.missLimit) mistakes.")
                    .font(.subheadline)
            }
            Divider().overlay(.white.opacity(0.3))
            Text(attempt.completed.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline)
        }
    }

    private var recommendation: String {
        if attempt.responses.contains(where: { $0.timedOut }) {
            return "Try untimed practice. Say each answer out loud before you look at the choices."
        }
        if attempt.mistakes > 0 {
            return "Go to Review mistakes on the civics screen. Each correct answer removes a question from the list."
        }
        return attempt.mode == .exam
            ? "Say the answers without looking at the choices. Check who holds office before your interview."
            : "Try a practice test. You'll have \(CivicsSession.seconds) seconds per question."
    }
}

private struct CivicsAnswerReview: View {
    let question: CivicsQuestion
    let response: CivicsResponse

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(response.isCorrect ? Beacon.blue : Beacon.red)
                    .accessibilityHidden(true)
                Text(status).foregroundStyle(Beacon.muted)
            }.font(.subheadline.bold())
            Text("\(question.id). \(question.prompt)").font(.headline).accessibilityAddTraits(.isHeader)
            if !response.isCorrect, let selected = response.selected {
                answer("Your answer", value: selected, color: Beacon.red)
            }
            answer("Practice answer", value: response.correct, color: Beacon.blue)
            if let ref = question.check {
                reference(ref)
            }
            if question.answers != [response.correct] {
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(question.answers, id: \.self) { answer in
                            Text(verbatim: answer)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                    .font(.subheadline)
                } label: {
                    Text("USCIS answers").font(.subheadline.bold()).foregroundStyle(Beacon.blue)
                        .frame(minHeight: 44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func answer(_ label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline.weight(.medium)).foregroundStyle(Beacon.muted)
            Text(verbatim: value)
        }
        .padding(.leading, 12)
        .overlay(alignment: .leading) { Capsule().fill(color).frame(width: 3) }
        .accessibilityElement(children: .combine)
    }

    private func reference(_ ref: CivicsReference) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            switch ref {
            case .updates:
                Text("Check the current answer before your interview.")
            case .tax:
                Text("Your tax deadline may differ.")
            default:
                Text("At the interview, give the answer for where you live, not the website.")
            }
            Link(destination: ref.url) {
                Label(ref.label, systemImage: "arrow.up.right")
                    .fontWeight(.semibold).foregroundStyle(Beacon.blue).frame(minHeight: 44)
            }
        }.font(.subheadline).foregroundStyle(Beacon.muted)
    }

    private var symbol: String {
        if response.timedOut { return "timer" }
        if response.skipped { return "forward.end" }
        return response.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    private var status: String {
        if response.timedOut { return "Time ran out" }
        if response.skipped { return "Skipped" }
        return response.isCorrect ? "Correct" : "Incorrect"
    }
}
