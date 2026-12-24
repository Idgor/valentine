import Foundation

nonisolated enum CaseMeaning: String {
    case received, review, biometrics, evidence, interview, approved, denied, production, mailed, closed

    static func classify(_ title: String) -> Self? {
        let label = title.lowercased()
        if label.contains("response to") && label.contains("evidence") && label.contains("received") { return .review }
        if label.contains("cancel") || label.contains("descheduled") || label.contains("reopened") { return nil }
        if label.contains("denied") || label.contains("denial notice") { return .denied }
        if label.contains("was approved") || label.contains("approval case decision rendered") { return .approved }
        if label.contains("case closed") || label.contains("case was closed") { return .closed }
        if label.contains("request for") && label.contains("evidence") && (label.contains("sent") || label.contains("mailed")) { return .evidence }
        if label.contains("interview") && label.contains("scheduled") && !label.contains("ready") { return .interview }
        if label.contains("biometric") && label.contains("scheduled") { return .biometrics }
        if label.contains("card") || label.contains("document") {
            if label.contains("being produced") || label.contains("was produced") { return .production }
            if label.contains("was mailed") || label.contains("picked up by") { return .mailed }
        }
        if label.contains("reviewed") || label.contains("actively reviewing") || label.contains("fingerprints were taken") || label.contains("being processed") { return .review }
        if label.contains("case was received") || label.contains("application was received") || label == "case received" { return .received }
        return nil
    }

    var stage: CaseStage {
        switch self {
        case .received: .received
        case .review, .evidence, .biometrics, .interview: .reviewing
        case .approved, .denied, .production, .mailed, .closed: .decision
        }
    }

    var explanation: String {
        switch self {
        case .received: "USCIS received your filing. Keep the receipt notice and check it for errors while you wait for the next update."
        case .review: "USCIS is reviewing your case. Follow any instructions in your notices. The next update may be a request or a decision."
        case .biometrics: "USCIS scheduled biometrics. Check the appointment notice for the time, location and what to bring. USCIS can then continue its review."
        case .evidence: "USCIS asked for evidence. Find the request and check what to send, where to send it and when it is due. USCIS will review your response."
        case .interview: "USCIS scheduled your interview. Check the notice for who needs to attend and which documents to bring. A decision may come later."
        case .approved: "USCIS approved this filing. Read the approval notice for the next step. A petition approval alone does not grant permanent residence."
        case .denied: "USCIS denied this filing. Read the decision for the reasons and any options or deadlines. Consider getting legal help promptly."
        case .production: "USCIS is preparing your document. Check your mailing address and watch for a shipping update."
        case .mailed: "USCIS sent your document. Look for tracking information and check the document when it arrives."
        case .closed: "USCIS closed the case. Read the notice for the reason and any next steps. Closure alone does not mean approval."
        }
    }

    var action: String? {
        switch self {
        case .received, .review: nil
        case .biometrics: "Check your biometrics appointment"
        case .evidence: "Find the evidence request"
        case .interview: "Prepare for your interview"
        case .approved, .denied, .closed: "Read the decision notice"
        case .production: "Check your mailing address"
        case .mailed: "Track your document"
        }
    }
}
