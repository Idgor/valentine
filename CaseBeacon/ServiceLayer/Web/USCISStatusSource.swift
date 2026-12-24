import Foundation
import Observation
import WebKit

enum CheckMode: Sendable {
    case manual, background
}

@MainActor @Observable
final class USCISStatusSource: CaseStatusSource {
    private let log = ServiceLog(category: "USCIS")
    private let manualTimeout: TimeInterval = 85
    private let session = WKWebsiteDataStore.nonPersistent()
    private var preview: USCISPage?
    private var active = Set<Bool>()
    private(set) var challenge: USCISPage?
    private(set) var manualEntry = false
    private(set) var awaitingVerification = false
    private var resumeRequested = false
    private var cancelled = false

    func prepare() {
        guard preview == nil, !active.contains(false) else { return }
        let page = USCISPage(Endpoint.caseStatus, store: session)
        page.load(timeout: manualTimeout)
        preview = page
    }

    func discardPreview() {
        preview?.view.stopLoading()
        preview = nil
    }

    func closeChallenge(cancel: Bool) {
        guard challenge != nil else { return }
        if cancel {
            cancelled = true
            challenge = nil
        } else {
            resumeRequested = true
        }
    }

    private func openPage(_ mode: CheckMode) -> USCISPage {
        if mode == .manual, let preview {
            self.preview = nil
            return preview
        }
        let store = mode == .background ? WKWebsiteDataStore.nonPersistent() : session
        let page = USCISPage(Endpoint.caseStatus, store: store)
        page.load(timeout: mode == .manual ? manualTimeout : 25)
        return page
    }

    func lookup(_ receipt: ReceiptNumber, mode: CheckMode) async throws -> OfficialStatus {
        let script = try AgencyScript.caseStatus.load()
        let background = mode == .background
        guard active.insert(background).inserted else { throw CaseError.inProgress }
        let page = openPage(mode)
        defer {
            active.remove(background)
            if mode == .manual {
                challenge = nil
                manualEntry = false
                cancelled = false
                resumeRequested = false
            }
            page.view.stopLoading()
        }
        log.event(background ? "Background page opened" : "Case page opened")
        let clock = ContinuousClock()
        var deadline = clock.now + .seconds(mode == .manual ? manualTimeout : 28)
        var sent = false
        var lastState: String?
        var lookingSince: ContinuousClock.Instant?
        while clock.now < deadline {
            try await Task.sleep(for: .milliseconds(400))
            if mode == .manual && cancelled { throw CaseError.verificationRequired }
            let revision = page.revision
            let input: [String: Any] = [
                "receipt": receipt.value, "submitted": sent, "send": true,
                "manual": mode == .manual && manualEntry,
            ]
            guard let info = try await page.read(script, arguments: input) else { continue }
            if mode == .manual && cancelled { throw CaseError.verificationRequired }
            let state = info["state"] as? String
            if state != lastState {
                logStage(state)
                lastState = state
            }
            switch state {
            case "blocked":
                log.failure("Access denied by USCIS")
                throw CaseError.accessDenied
            case "challenge":
                guard mode == .manual else { throw CaseError.verificationRequired }
                let pause = clock.now
                try await verify(page, revision: revision)
                deadline += pause.duration(to: clock.now)
                lookingSince = nil
            case "fieldMissing", "filled", "buttonMissing", "buttonDisabled", "buttonAmbiguous":
                if lookingSince == nil { lookingSince = clock.now }
                if let start = lookingSince, clock.now - start >= .seconds(12) {
                    guard challenge === page else {
                        log.failure("Status form not ready; leaving the saved case unchanged")
                        throw CaseError.unavailable
                    }
                    log.event("Offering manual submission on the open verification page")
                    manualEntry = true
                }
            case "absent": throw CaseError.notFoundAtUSCIS
            case "unavailable": throw CaseError.unavailable
            case "sent":
                sent = true
                if challenge === page { challenge = nil }
                log.event("Status requested")
            case "result":
                guard let title = info["title"] as? String, let text = info["body"] as? String,
                    !title.isEmpty, !text.isEmpty
                else { throw CaseError.unavailable }
                log.event("Official response received")
                return StatusReader.read(title: title, text: text)
            default: break
            }
        }
        if sent {
            log.failure("Timed out waiting for the USCIS result")
        } else {
            log.failure("Timed out without a confirmed automatic submission")
        }
        throw CaseError.unavailable
    }

    private func logStage(_ state: String?) {
        switch state {
        case "fieldMissing": log.event("Waiting for a receipt field")
        case "filled": log.event("Receipt field filled")
        case "buttonMissing": log.event("Waiting for the status button")
        case "buttonAmbiguous": log.event("Multiple status buttons found")
        case "buttonDisabled": log.event("Status form is not ready to submit")
        case "wait": log.event("Waiting for the status response")
        default: break
        }
    }

    private func verify(_ page: USCISPage, revision: Int) async throws {
        log.event("Waiting for manual verification")
        resumeRequested = false
        awaitingVerification = true
        defer { awaitingVerification = false }
        challenge = page
        while !cancelled && !resumeRequested && page.revision == revision {
            try await Task.sleep(for: .milliseconds(250))
        }
        if cancelled { throw CaseError.verificationRequired }
        log.event("Rechecking the USCIS page after verification")
    }
}
