import SwiftUI

struct CivicsHistory: View {
    @EnvironmentObject private var services: ServiceContainer
    let bank: CivicsBank

    var body: some View {
        BeaconPage {
            if let stats = services.civicsProgress.stats(bank.version), !stats.history.isEmpty {
                summary(stats)
                frequentMistakes(stats)
                history(stats)
            } else {
                BeaconEmpty(
                    title: "No \(bank.version.name) results yet", symbol: "chart.bar",
                    message: "Finish a practice test or untimed practice to see your scores."
                )
            }
        }
        .foregroundStyle(Beacon.ink)
        .tint(Beacon.blue)
        .navigationTitle("Statistics and history")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func summary(_ stats: CivicsStatistics) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            BeaconPanel {
                CivicsHeading(label: "\(bank.version.name) civics test", title: streakTitle(stats.streak))
                Divider().overlay(.white.opacity(0.3))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 20) {
                        metric("Attempts", value: "\(stats.history.count)").fixedSize()
                        Spacer(minLength: 0)
                        metric("Average", value: percent(stats.average)).fixedSize()
                        Spacer(minLength: 0)
                        metric("Best", value: percent(stats.best)).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        metric("Attempts", value: "\(stats.history.count)")
                        metric("Average", value: percent(stats.average))
                        metric("Best", value: percent(stats.best))
                    }
                }
            }
            Text("Scores show the percentage you got right. The average includes tests, untimed practice and reviews.")
                .font(.footnote).foregroundStyle(Beacon.muted)
        }
    }

    private func streakTitle(_ days: Int) -> String {
        switch days {
        case 0: "No current streak"
        case 1: "1 day of practice"
        default: "\(days) days in a row"
        }
    }

    private func metric(_ name: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.subheadline)
            Text(value).font(.title2.bold().monospacedDigit())
        }.accessibilityElement(children: .combine)
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    @ViewBuilder
    private func frequentMistakes(_ stats: CivicsStatistics) -> some View {
        let ids = stats.frequent
        if !ids.isEmpty {
            VStack(spacing: 0) {
                Divider()
                DisclosureGroup {
                    ForEach(ids, id: \.self) { id in
                        if let question = bank.question(id) {
                            Divider()
                            VStack(alignment: .leading, spacing: 6) {
                                Text(question.prompt).font(.body.weight(.medium))
                                Text("Missed \(stats.missCounts[id, default: 0]) times")
                                    .font(.subheadline).foregroundStyle(Beacon.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 12)
                            .accessibilityElement(children: .combine)
                        }
                    }
                } label: {
                    Text("Questions missed more than once")
                        .font(.headline).frame(minHeight: 56)
                }
                Divider()
            }
        }
    }

    private func history(_ stats: CivicsStatistics) -> some View {
        BeaconSection(title: "Attempt history") {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(stats.history.reversed()) { attempt in
                    NavigationLink {
                        CivicsReport(bank: bank, attempt: attempt)
                            .navigationTitle("Results")
                            .navigationBarTitleDisplayMode(.inline)
                    } label: {
                        HStack(spacing: 12) {
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 12) {
                                    details(attempt).fixedSize()
                                    Spacer(minLength: 0)
                                    score(attempt).fixedSize()
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    details(attempt)
                                    score(attempt)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(Beacon.muted)
                        }
                        .multilineTextAlignment(.leading)
                        .padding(.vertical, 14)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .combine)
                    }
                    Divider()
                }
            }
        }
    }

    private func details(_ attempt: CivicsAttempt) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(attempt.result).font(.headline)
            Text(attempt.completed.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline).foregroundStyle(Beacon.muted)
        }
    }

    private func score(_ attempt: CivicsAttempt) -> some View {
        Text("\(attempt.correct)/\(attempt.responses.count)")
            .font(.headline.monospacedDigit()).foregroundStyle(Beacon.blue)
            .accessibilityLabel("\(attempt.correct) of \(attempt.responses.count) correct")
    }
}
