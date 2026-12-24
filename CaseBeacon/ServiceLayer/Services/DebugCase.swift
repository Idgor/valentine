#if DEBUG
    import Foundation

    nonisolated enum DebugCase {
        static func make(source: URL, now: Date = Date()) throws -> ImmigrationCase {
            let calendar = Calendar(identifier: .gregorian)
            func event(_ daysAgo: Int, _ title: String, _ text: String) -> CaseEvent {
                let day = calendar.date(byAdding: .day, value: -daysAgo, to: now) ?? now
                let status = OfficialStatus(
                    title: title, text: text,
                    eventDate: calendar.dateComponents([.year, .month, .day], from: day),
                    form: "N-400", source: source, stage: CaseMeaning.classify(title)?.stage ?? .unknown
                )
                return CaseEvent(id: UUID(), status: status, observedAt: day)
            }

            let received = event(60, "Case Was Received", "We received your application for naturalization.")
            let review = event(35, "Case Is Being Actively Reviewed", "Your application is under review.")
            let interview = event(
                2, "Interview Was Scheduled",
                "Check the interview notice for the time, location and what to bring."
            )
            var item = ImmigrationCase(
                id: UUID(), receipt: try ReceiptNumber("DBG0000000000"), addedAt: received.observedAt,
                name: "Test case · Naturalization", priority: .medium, current: interview,
                previous: [received, review], checkedAt: now
            )
            Preparation.refresh(&item)
            for index in item.tasks.indices where item.tasks[index].guideKey == "receipt" {
                item.tasks[index].completed = true
            }
            return item
        }
    }
#endif
