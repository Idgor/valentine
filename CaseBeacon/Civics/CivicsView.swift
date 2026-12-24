import SwiftUI

struct CivicsView: View {
    @EnvironmentObject private var services: ServiceContainer
    @AppStorage("Civics.selectedVersion") private var version = CivicsVersion.revised
    @State private var useFilingDate = false
    @State private var filedOn = Date.now
    @State private var length = 10
    @State private var session: CivicsSession?

    private var progress: CivicsProgress { services.civicsProgress }

    var body: some View {
        BeaconPage {
            versionPicker
            if let bank = progress.bank(version) {
                let stats = progress.stats(version)
                studyOptions(bank, stats: stats)
                if let stats {
                    progressLinks(bank, stats: stats)
                } else {
                    BeaconEmpty(
                        title: "Can't open practice history", symbol: "clock.badge.exclamationmark",
                        message: "You can practice, but your results may not save."
                    )
                    retry
                }
                CivicsSources(bank: bank)
            } else {
                BeaconEmpty(
                    title: "Can't open the \(version.name) questions", symbol: "book.closed",
                    message: "Try again or open the USCIS materials online."
                )
                VStack(spacing: 0) {
                    retry
                    Divider()
                    Link(destination: version.materials) {
                        BeaconRow(title: "USCIS study materials", symbol: "book", external: true)
                    }
                }
            }
        }
        .foregroundStyle(Beacon.ink)
        .tint(Beacon.blue)
        .navigationTitle("Civics test")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color(uiColor: .systemBackground), for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .onChange(of: version, initial: true) { _, selected in
            if length > selected.questionCount { length = selected.questionCount }
            progress.load(selected)
        }
        .fullScreenCover(item: $session) { run in
            CivicsRunner(session: run)
        }
    }

    private var retry: some View {
        Button {
            progress.load(version)
        } label: {
            BeaconRow(title: "Try again", symbol: "arrow.clockwise")
        }
    }

    private var versionPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Test version").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if useFilingDate {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text("N-400 filing date").fixedSize()
                        Spacer(minLength: 8)
                        filingDate.fixedSize()
                    }
                    VStack(alignment: .leading) {
                        Text("N-400 filing date")
                        filingDate
                    }
                }
                Text("\(version.name) test").font(.headline)
            } else {
                CivicsTabs(selection: $version, first: (.original, "2008"), second: (.revised, "2025"))
            }
            Text("\(version.filingRule) · \(version.questionCount) questions")
                .font(.subheadline).foregroundStyle(Beacon.muted)
            Toggle("Use my N-400 filing date", isOn: $useFilingDate)
                .frame(minHeight: 44)
                .onChange(of: useFilingDate) { _, enabled in
                    if enabled { version = services.civics.version(filedOn: filedOn) }
                }
        }
    }

    private var filingDate: some View {
        DatePicker("N-400 filing date", selection: $filedOn, in: ...Date.now, displayedComponents: .date)
            .labelsHidden()
            .environment(\.calendar, Calendar(identifier: .gregorian))
            .onChange(of: filedOn) { _, date in
                version = services.civics.version(filedOn: date)
            }
    }

    @ViewBuilder
    private func studyOptions(_ bank: CivicsBank, stats: CivicsStatistics?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            BeaconPanel {
                CivicsHeading(label: "\(version.name) practice test", title: "\(version.passMark) correct to pass")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Up to \(version.examLimit) questions · \(CivicsSession.seconds) seconds each")
                    Text("The test ends after \(version.passMark) correct answers or \(version.missLimit) mistakes.")
                }.font(.subheadline)
                Divider().overlay(.white.opacity(0.3))
                Button {
                    start(.exam, bank, stats)
                } label: {
                    action("Start practice test")
                }
                .buttonStyle(.plain)
            }
            Text("The USCIS test is oral. Here, choose 1 of 4 answers. Skips and timeouts count as mistakes.")
                .font(.footnote).foregroundStyle(Beacon.muted)
        }
        BeaconSection(title: "Untimed practice") {
            LedgerBar {
                Menu {
                    Picker("Questions", selection: $length) {
                        ForEach(Array(stride(from: 10, through: 100, by: 10)), id: \.self) { count in
                            Text(lengthTitle(count)).tag(count)
                        }
                        if version == .revised { Text(lengthTitle(128)).tag(128) }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(lengthTitle(length))
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }.frame(minHeight: 44)
                }
                .accessibilityLabel("Practice length")
                .accessibilityValue(lengthTitle(length))
                Button {
                    start(.practice, bank, stats)
                } label: {
                    Label("Start practice", systemImage: "play.fill").frame(minHeight: 44)
                }
            }
            .foregroundStyle(Beacon.blue)
            .padding(.vertical, 4)
            Divider()
        }
    }

    private func lengthTitle(_ count: Int) -> String {
        count == version.questionCount ? "All \(count) questions" : "\(count) questions"
    }

    private func action(_ title: String) -> some View {
        HStack {
            Text(title).multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            Image(systemName: "arrow.right")
        }
        .font(.headline)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func start(_ mode: CivicsMode, _ bank: CivicsBank, _ stats: CivicsStatistics?) {
        session = CivicsSession(bank: bank, mode: mode, length: length, mistakes: stats?.mistakes ?? [])
    }

    private func progressLinks(_ bank: CivicsBank, stats: CivicsStatistics) -> some View {
        BeaconSection(title: "Your \(bank.version.name) results") {
            if stats.mistakes.isEmpty {
                Text("Questions you miss will appear here.")
                    .font(.subheadline).foregroundStyle(Beacon.muted).padding(.vertical, 14)
            } else {
                Button {
                    start(.review, bank, stats)
                } label: {
                    BeaconRow(title: "Review mistakes · \(stats.mistakes.count)", symbol: "arrow.counterclockwise")
                }
            }
            Divider()
            NavigationLink {
                CivicsHistory(bank: bank)
            } label: {
                BeaconRow(title: "Statistics and history", symbol: "chart.bar")
            }
        }
    }
}

struct CivicsHeading: View {
    let label: String
    let title: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                heading.frame(minWidth: 194, maxWidth: .infinity, alignment: .leading)
                BeaconArt().frame(width: 105, height: 69)
            }
            heading
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label.uppercased()).font(.caption.bold()).tracking(0.7)
            Text(title).font(.title2.bold())
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct CivicsTabs<Value: Equatable>: View {
    @Binding var selection: Value
    let first: (Value, String)
    let second: (Value, String)
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        HStack(spacing: 0) {
            tab(first)
            tab(second)
        }
        .overlay(alignment: .bottom) {
            Divider().overlay {
                GeometryReader { bounds in
                    Capsule().fill(Beacon.blue)
                        .frame(width: bounds.size.width / 2, height: 3)
                        .offset(x: selection == first.0 ? 0 : bounds.size.width / 2, y: -2)
                        .animation(reduced ? nil : .easeInOut(duration: 0.2), value: selection)
                }
            }
        }
    }

    private func tab(_ option: (Value, String)) -> some View {
        let selected = selection == option.0
        return Button {
            selection = option.0
        } label: {
            Text(option.1)
                .font(.headline)
                .foregroundStyle(selected ? Beacon.navy : Beacon.muted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct CivicsSources: View {
    let bank: CivicsBank

    var body: some View {
        BeaconSection(title: "USCIS study materials") {
            Link(destination: bank.version.materials) {
                BeaconRow(
                    title: bank.version == .original ? "2008 practice test" : "2025 test and study guide",
                    symbol: "book", external: true)
            }
            Divider()
            Link(destination: bank.source) {
                BeaconRow(
                    title: "All \(bank.version.questionCount) questions and answers · PDF", symbol: "doc.text",
                    external: true)
            }
            Divider()
            Link(destination: CivicsReference.updates.url) {
                BeaconRow(title: CivicsReference.updates.label, symbol: "arrow.clockwise", external: true)
            }
            Text("Last checked \(bank.checkedDate). Check who holds office before your interview.")
                .font(.footnote).foregroundStyle(Beacon.muted).padding(.top, 6)
        }
    }
}
