import Foundation
import WatchConnectivity
import Combine

final class Connectivity: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var ready = false
    @Published private(set) var progress: [UUID: Double] = [:]
    @Published private(set) var outstandingIDs = Set<UUID>()
    var receivedFile: ((URL, [String: Any]) -> Void)?
    var receivedInfo: (([String: Any]) -> Void)?
    var finished: ((UUID, Int64, Error?) -> Void)?
    var activated: (() -> Void)?
    private var timer: Timer?
    private let session = WCSession.default
    func start() {
        guard WCSession.isSupported() else { return }
        session.delegate = self; session.activate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: true) { [weak self] _ in self?.refresh() }
    }
    private func refresh() {
        guard session.activationState == .activated else { ready = false; return }
        #if os(iOS)
        ready = session.isPaired && session.isWatchAppInstalled
        #else
        ready = true
        #endif
        var p: [UUID: Double] = [:]
        for t in session.outstandingFileTransfers {
            if let s = t.file.metadata?["id"] as? String, let id = UUID(uuidString: s) { p[id] = t.progress.fractionCompleted }
        }
        if progress != p { progress = p }; outstandingIDs = Set(p.keys)
    }
    @discardableResult func send(_ file: URL, document: Document) -> Bool {
        refresh(); guard ready else { return false }
        if session.outstandingFileTransfers.contains(where: { ($0.file.metadata?["id"] as? String) == document.id.uuidString && ($0.file.metadata?["revision"] as? NSNumber)?.int64Value == document.revision }) { return true }
        session.transferFile(file, metadata: ["id": document.id.uuidString, "revision": NSNumber(value: document.revision)]); refresh(); return true
    }
    @discardableResult func info(_ info: [String: Any]) -> Bool {
        guard session.activationState == .activated else { return false }; session.transferUserInfo(info); return true
    }
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) { DispatchQueue.main.async { self.refresh(); self.activated?() } }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) { DispatchQueue.main.async { self.ready = false } }
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionWatchStateDidChange(_ session: WCSession) { DispatchQueue.main.async { self.refresh(); self.activated?() } }
    #endif
    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let metadata = file.metadata ?? [:]
        do { try FileManager.default.moveItem(at: file.fileURL, to: temp); if let storage = try? Storage() { try storage.protect(temp) }; DispatchQueue.main.async { self.receivedFile?(temp, metadata); if self.receivedFile == nil { try? FileManager.default.removeItem(at: temp) } } }
        catch { try? FileManager.default.removeItem(at:temp); DispatchQueue.main.async { self.receivedInfo?(["kind":"receiveError", "id": metadata["id"] ?? "", "revision":metadata["revision"] ?? 0]); _ = self.info(["kind":"reject", "id": metadata["id"] ?? "", "revision":metadata["revision"] ?? 0]) } }
    }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { DispatchQueue.main.async { self.receivedInfo?(userInfo) } }
    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard let s = fileTransfer.file.metadata?["id"] as? String, let id = UUID(uuidString: s), let r = fileTransfer.file.metadata?["revision"] as? NSNumber else { return }
        DispatchQueue.main.async { self.refresh(); self.finished?(id, r.int64Value, error) }
    }
}
