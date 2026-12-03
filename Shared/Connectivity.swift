import Foundation
import WatchConnectivity
import Combine

/// Why the counterpart device is or is not reachable. Drives the iPhone "Apple Watch" screen.
enum LinkState: Equatable {
    case unsupported        // WatchConnectivity unavailable (e.g. iPad)
    case activating         // session not yet activated
    case notPaired          // iPhone has no paired Apple Watch
    case appNotInstalled    // paired, but Neptune is not installed on the Watch
    case ready              // files can be queued
}

@MainActor final class Connectivity: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var ready = false
    @Published private(set) var link: LinkState = .activating
    @Published private(set) var progress: [UUID: Double] = [:]
    @Published private(set) var outstandingIDs = Set<UUID>()
    var receivedFile: ((URL, [String: Any]) -> Void)?
    var receivedInfo: (([String: Any]) -> Void)?
    var finished: ((UUID, Int64, Error?) -> Void)?
    var settingsFailed: (() -> Void)?
    var activated: (() -> Void)?
    private var timer: Timer?
    private let session = WCSession.default
    func start() {
        guard WCSession.isSupported() else { link = .unsupported; return }
        session.delegate = self; session.activate()
        #if os(iOS)
        // Only the iPhone sends files, so only it polls transfer progress. The Watch refreshes on
        // delegate callbacks instead, which keeps it from waking every 0.75 s.
        timer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in Task { @MainActor in self?.refresh() } }
        #endif
    }
    private func refresh() {
        guard session.activationState == .activated else { ready = false; if link != .activating { link = .activating }; return }
        #if os(iOS)
        let next: LinkState = !session.isPaired ? .notPaired : (!session.isWatchAppInstalled ? .appNotInstalled : .ready)
        #else
        let next: LinkState = .ready
        #endif
        if link != next { link = next }
        let isReady = next == .ready
        if ready != isReady { ready = isReady }
        var p: [UUID: Double] = [:]
        for t in session.outstandingFileTransfers {
            if let s = t.file.metadata?["id"] as? String, let id = UUID(uuidString: s) { p[id] = t.progress.fractionCompleted }
        }
        if progress != p { progress = p }
        let ids = Set(p.keys); if outstandingIDs != ids { outstandingIDs = ids }
    }
    func isOutstanding(_ document: Document) -> Bool {
        session.outstandingFileTransfers.contains {
            ($0.file.metadata?["id"] as? String) == document.id.uuidString &&
            ($0.file.metadata?["revision"] as? NSNumber)?.int64Value == document.revision
        }
    }
    @discardableResult func send(_ file: URL, document: Document) -> Bool {
        refresh(); guard ready else { return false }
        if isOutstanding(document) { return true }
        session.transferFile(file, metadata: ["id": document.id.uuidString, "revision": NSNumber(value: document.revision)]); refresh(); return true
    }
    /// Cancels the queued transfer of exactly this revision, if one is still outstanding.
    func cancel(_ document: Document) {
        for t in session.outstandingFileTransfers where (t.file.metadata?["id"] as? String) == document.id.uuidString && (t.file.metadata?["revision"] as? NSNumber)?.int64Value == document.revision { t.cancel() }
        refresh()
    }
    /// True when an identical user-info message is still queued, so callers don't stack duplicates.
    func hasOutstandingInfo(kind: String, id: String, revision: Int64) -> Bool {
        session.outstandingUserInfoTransfers.contains { t in
            (t.userInfo["kind"] as? String) == kind && (t.userInfo["id"] as? String) == id && (t.userInfo["revision"] as? NSNumber)?.int64Value == revision
        }
    }
    @discardableResult func info(_ info: [String: Any]) -> Bool {
        guard session.activationState == .activated else { return false }; session.transferUserInfo(info); return true
    }
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { DispatchQueue.main.async { self.refresh(); self.activated?() } }
    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) { DispatchQueue.main.async { self.ready = false; self.link = .activating } }
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { DispatchQueue.main.async { self.refresh(); self.activated?() } }
    #endif
    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let metadata = file.metadata ?? [:]
        do { try FileManager.default.moveItem(at: file.fileURL, to: temp); if let storage = try? Storage() { try storage.protect(temp) }; DispatchQueue.main.async { self.receivedFile?(temp, metadata); if self.receivedFile == nil { try? FileManager.default.removeItem(at: temp) } } }
        catch { try? FileManager.default.removeItem(at:temp); DispatchQueue.main.async { self.receivedInfo?(["kind":"receiveError", "id": metadata["id"] ?? "", "revision":metadata["revision"] ?? 0]); _ = self.info(["kind":"reject", "id": metadata["id"] ?? "", "revision":metadata["revision"] ?? 0]) } }
    }
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { DispatchQueue.main.async { self.receivedInfo?(userInfo) } }
    nonisolated func session(_ session: WCSession, didFinish userInfoTransfer: WCSessionUserInfoTransfer, error: Error?) {
        guard error != nil, userInfoTransfer.userInfo["kind"] as? String == "settings" else { return }
        DispatchQueue.main.async { self.settingsFailed?() }
    }
    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard let s = fileTransfer.file.metadata?["id"] as? String, let id = UUID(uuidString: s), let r = fileTransfer.file.metadata?["revision"] as? NSNumber else { return }
        DispatchQueue.main.async { self.refresh(); self.finished?(id, r.int64Value, error) }
    }
}
