import Foundation

nonisolated enum Preparation {
    static let reviewed = "Dec 23, 2026"
    private typealias Guide = (title: String, body: String)
    private static let forms: [String: Guide] = [
        "I-130": ("Keep proof of your relationship", "Keep copies of your civil records and relationship evidence. After approval, check the notice for consular processing or next steps in the U.S."),
        "I-765": ("Check your eligibility category", "Compare your category with your filing. When your work permit arrives, check your name, category and validity dates."),
        "N-400": ("Prepare for naturalization", "Use your filing date to pick the civics test. Review your answers before the interview. If USCIS schedules the oath, follow the ceremony notice."),
        "I-131": ("Check your travel document", "Confirm which document you requested. Review its travel conditions and validity before planning a trip. A receipt alone does not authorize travel."),
        "I-90": ("Check your proof of status", "Read the receipt for any extension and which documents to show together. Check the details on your replacement Green Card when it arrives."),
        "I-751": ("Organize your supporting records", "Review the evidence for your filing basis. Check your receipt for the terms of any extension of conditional status."),
        "I-129": ("Check the worker classification", "Compare the employer and worker category with the petition. Read the approval notice for validity dates and any conditions."),
        "I-129F": ("Organize relationship evidence", "Keep records of your relationship. If the case goes to a consulate, use its instructions to prepare for the interview."),
        "I-140": ("Check the employment category", "Check the classification and priority date on your notice. Review the visa bulletin and the next steps in your approval notice."),
        "I-539": ("Review your status records", "Keep your I-94 and current status documents. Check the classification and dates on the decision and any attached I-94."),
        "I-360": ("Check your filing basis", "Find your category in the form instructions. Check the evidence list and any special instructions for that category."),
        "I-600": ("Organize the adoption records", "Keep the relevant adoption or custody records. Review the next instructions from USCIS and the U.S. consulate."),
        "I-864": ("Review the sponsor’s commitment", "Check the financial evidence for your household and read the sponsor’s obligations before signing."),
        "I-526": ("Organize investment records", "Keep evidence of the standalone investment and records showing where the funds came from and how they moved."),
        "I-526E": ("Check regional center records", "Match the project and regional center details to your petition. Keep investment, transfer and source-of-funds records."),
        "I-907": ("Match the underlying filing", "Check the receipt number and eligibility of the related filing. Premium processing concerns a USCIS action, not guaranteed approval."),
        "N-600": ("Organize proof of citizenship", "Review the evidence for your citizenship claim. Follow USCIS instructions for receiving your certificate and check the details."),
        "N-565": ("Check the replacement request", "Review the evidence for your reason for replacement. Check the name and other details on the new certificate."),
        "I-589": ("Organize supporting evidence", "Keep your statement and supporting records together. If you get an interview notice, review its instructions about documents and interpreters.")
    ]

    static func refresh(_ item: inout ImmigrationCase) {
        let saved = item.tasks
        var planned: [CaseTask] = []
        func add(_ key: String, _ guide: Guide) {
            if let existing = saved.first(where: { $0.guideKey == key }) {
                planned.append(existing)
            } else {
                planned.append(CaseTask(id: UUID(), title: guide.title, officialDeadline: nil, guideKey: key, instruction: guide.body))
            }
        }
        if let meaning = CaseMeaning.classify(item.current.status.title), let action = meaning.action {
            add("event." + item.current.id.uuidString, (action, meaning.explanation))
        }
        add("receipt", ("Save your receipt notice", "Keep the original and a copy. Check your name, form and receipt number."))
        add("contact", ("Check your contact details", "Review the mailing address on your filing. If it changed, check the USCIS address update instructions."))
        if let form = item.form, let guidance = forms[form] { add(form, guidance) }
        add("records", ("Gather your records", "Keep a copy of your filing and supporting documents. Send additional records only as instructed."))
        add("visit", ("Review any appointment notice", "If you receive an appointment notice, check the time, address and list of items to bring."))
        add("alerts", ("Choose how to get updates", "Turn on case alerts in Settings or check the case manually."))
        item.tasks = planned + saved.filter { task in
            (task.guideKey == nil || task.completed || task.reminder != nil) && !planned.contains { $0.id == task.id }
        }
    }
}
