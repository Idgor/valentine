import Foundation
import Observation

@Observable
final class CaseBoard {
    private(set) var items: [ImmigrationCase] = []
    private(set) var loaded = false
    private(set) var failures: [UUID: CaseError] = [:]
    private(set) var checking: UUID?
    var error: String?
    var selection: UUID?
    var taskSelection: UUID?
    var editing: ImmigrationCase?
    var adding = false
    var learning = false

    func reload(_ service: CaseService) async {
        do {
            items = try await service.all()
            loaded = true
            if let selection, !items.contains(where: { $0.id == selection }) {
                self.selection = nil
            }
        } catch {
            self.error = CaseError.storage.message
        }
    }

    func check(_ id: UUID, using service: CaseService) async {
        guard checking == nil else { return }
        checking = id
        defer { checking = nil }
        failures[id] = nil
        if case .failed(let error) = await service.refresh(id, mode: .manual) {
            failures[id] = error
        }
        await reload(service)
    }

    func change(using service: CaseService, action: () async throws -> Void) async {
        do {
            try await action()
            await reload(service)
        } catch {
            self.error = (error as? CaseError ?? .storage).message
        }
    }
}

extension CaseError {
    var message: String {
        switch self {
        case .invalidReceipt: "Enter 3 letters and 10 digits. Keep any * on your notice."
        case .duplicate: "You already track this case."
        case .notFoundAtUSCIS: "USCIS couldn’t find this case. Check the receipt number."
        case .verificationRequired: "USCIS needs a security check. Try again to continue."
        case .accessDenied: "USCIS blocked this request. Try again later or open USCIS."
        case .offline: "You’re offline. Reconnect and try again."
        case .inProgress: "This case is already being checked."
        case .unavailable: "Can’t check this case here. Try the USCIS website."
        case .missingCase: "Case not found."
        case .missingTask: "Task not found."
        case .storage: "Can’t access saved cases. Try again."
        }
    }
}

extension ImmigrationCase {
    var displayName: String { name.isEmpty ? form ?? "USCIS case" : name }
    var reference: String {
        [name.isEmpty ? nil : form, receipt.value].compactMap { $0 }.joined(separator: "   /   ")
    }
}

extension DateComponents {
    var noticeDate: String? {
        guard year != nil, month != nil, day != nil else { return nil }
        var components = self
        components.timeZone = .current
        return Calendar(identifier: .gregorian).date(from: components)?.formatted(
            date: .abbreviated, time: .omitted)
    }
}
