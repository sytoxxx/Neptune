import Foundation

/// A submission is counted before handing the package to WatchConnectivity. A missing
/// callback (including process termination) expires after the same grace period as delivery.
struct TransferAttempt: Codable, Equatable {
    var count = 0
    var awaitUntil: Date?

    enum Decision: Equatable { case submit, wait, stopped }

    func decision(at now: Date) -> Decision {
        if let awaitUntil, awaitUntil > now { return .wait }
        return count >= 3 ? .stopped : .submit
    }

    mutating func submitted(at now: Date) {
        count += 1
        awaitUntil = now.addingTimeInterval(600)
    }
}

/// Everything the iPhone persists in `library.json`.
struct LibraryState: Codable {
    var documents: [Document] = []
    var folders: [Folder] = []
    /// Documents whose current revision has been queued but not yet acknowledged by the Watch.
    var pending: [Document] = []
    /// The Watch's last reported inventory (confirmed copies).
    var watch: [Document] = []
    /// Removal requests not yet confirmed by the Watch: document id → removal revision.
    var removals: [String: Int64] = [:]
    var settings = PrivacySettings()
    var settingsPending = true
    var transfers: [UUID: TransferAttempt]?

    func pendingRevision(_ id: UUID, _ revision: Int64) -> Bool {
        pending.contains { $0.id == id && $0.revision == revision }
    }

    mutating func cancelPending(_ id: UUID) -> Document? {
        guard let document = pending.first(where: { $0.id == id }) else { return nil }
        pending.removeAll { $0.id == id }
        transfers?.removeValue(forKey: id)
        return document
    }

    mutating func recordAttempt(_ attempt: TransferAttempt, for id: UUID) {
        if transfers == nil { transfers = [:] }
        transfers?[id] = attempt
    }
}

enum WatchRevisionDecision {
    case reject, duplicate, install

    static func evaluate(incoming: Int64, tombstone: Int64?, current: Int64?) -> Self {
        guard incoming > (tombstone ?? 0), incoming >= (current ?? 0) else { return .reject }
        return incoming == current ? .duplicate : .install
    }
}
