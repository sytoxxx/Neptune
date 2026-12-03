import SwiftUI
import Combine
import UniformTypeIdentifiers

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
}

/// Fine-grained transfer state reported by the transfer pipeline.
enum TransferStatus: Equatable {
    case queued, transferring, awaitingConfirmation, retrying, rejected

    var label: String {
        switch self {
        case .queued: return "Queued"
        case .transferring: return "Sending"
        case .awaitingConfirmation: return "Confirming on Watch"
        case .retrying: return "Retrying"
        case .rejected: return "Watch rejected the file — retrying"
        }
    }
}

/// What the interface shows for one document's relationship to the Watch.
enum SyncPhase: Equatable {
    case local                      // only on iPhone
    case inFlight(TransferStatus, progress: Double)
    case onWatch(current: Bool)     // confirmed; `current` false when iPhone has a newer revision

    var isOnWatch: Bool { if case .onWatch = self { return true }; return false }
}

@MainActor final class Library: ObservableObject {
    @Published var state = LibraryState()
    @Published var error: String?
    @Published var busy = false
    @Published var busyMessage = "Preparing document…"
    @Published var status: [UUID: TransferStatus] = [:]
    /// When WatchConnectivity reported a revision delivered. Not re-sent while the ack is awaited.
    private var deliveredAt: [UUID: Date] = [:]
    /// Rejections per document since the last explicit send. Retrying stops at `maxRejections`.
    private var rejections: [UUID: Int] = [:]
    private static let ackTimeout: TimeInterval = 10 * 60
    private static let maxRejections = 3
    let storage: Storage?
    let connection = Connectivity()
    private var observer: AnyCancellable?
    private var retry: Timer?

    init() {
        storage = try? Storage()
        if let storage {
            state = storage.load(LibraryState.self, "library.json", fallback: LibraryState())
        } else {
            error = "Local storage is unavailable."
        }
        observer = connection.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        connection.receivedInfo = { [weak self] info in self?.receive(info) }
        connection.finished = { [weak self] id, revision, error in
            guard let self, self.state.pending.contains(where: { $0.id == id && $0.revision == revision }) else { return }
            if error == nil { self.deliveredAt[id] = Date(); self.status[id] = .awaitingConfirmation }
            else { self.deliveredAt.removeValue(forKey: id); self.status[id] = .retrying }
        }
        connection.activated = { [weak self] in
            self?.flush()
            _ = self?.connection.info(["kind": "inventoryRequest"])
        }
        connection.start()
        retry = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.flush() }
        }
    }

    // MARK: Queries

    func documents(in folder: UUID?) -> [Document] { state.documents.filter { $0.folder == folder } }

    func count(in folder: Folder) -> Int { state.documents.filter { $0.folder == folder.id }.count }

    func phase(for document: Document) -> SyncPhase {
        if state.pending.contains(where: { $0.id == document.id }) {
            let progress = connection.progress[document.id] ?? 0
            return .inFlight(status[document.id] ?? (progress > 0 ? .transferring : .queued), progress: progress)
        }
        if let copy = state.watch.first(where: { $0.id == document.id }) {
            return .onWatch(current: copy.revision >= document.revision)
        }
        return .local
    }

    /// Bytes used by originals and pending packages on this iPhone.
    func storageBytes() -> Int64 {
        guard let storage, let files = try? FileManager.default.contentsOfDirectory(at: storage.root, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        return files.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    func save() {
        do { try storage?.save(state, "library.json") } catch { self.error = error.localizedDescription }
    }

    // MARK: Import

    func importFile(_ url: URL, folder: UUID?) async {
        guard let storage else { return }
        busyMessage = "Preparing \(url.deletingPathExtension().lastPathComponent)…"
        busy = true; defer { busy = false }
        let ext = url.pathExtension.lowercased()
        guard ["pdf", "png", "jpg", "jpeg"].contains(ext) else { error = NeptuneError.invalid.localizedDescription; return }
        var d = Document(name: String(url.deletingPathExtension().lastPathComponent.prefix(200)), ext: ext, folder: folder, revision: 1, importedAt: Date())
        do {
            let dest = storage.original(d), package = storage.package(d), input = url, document = d
            // Copy, validate and render off the main actor; the render proves the file is readable.
            let result = try await Task.detached(priority: .userInitiated) {
                let accessed = input.startAccessingSecurityScopedResource()
                defer { if accessed { input.stopAccessingSecurityScopedResource() } }
                let size = (try FileManager.default.attributesOfItem(atPath: input.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 0, size <= Archive.maxBytes else { throw NeptuneError.limit }
                do {
                    try FileManager.default.copyItem(at: input, to: dest)
                    try storage.protect(dest)
                    let m = try Renderer.build(document: document, original: dest, output: package)
                    try storage.protect(package)
                    return m
                } catch {
                    try? FileManager.default.removeItem(at: dest)
                    try? FileManager.default.removeItem(at: package)
                    throw error
                }
            }.value
            d.pages = result.pages.count
            try? FileManager.default.removeItem(at: storage.package(d))
            state.documents.append(d)
            save()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func importPhoto(_ data: Data, folder: UUID?) async {
        guard let storage else { return }
        let file = storage.url("Photo-\(UUID().uuidString.prefix(8)).jpg")
        do {
            guard let img = UIImage(data: data), let jpeg = img.jpegData(compressionQuality: 0.98) else { throw NeptuneError.invalid }
            try jpeg.write(to: file)
            defer { try? FileManager.default.removeItem(at: file) }
            await importFile(file, folder: folder)
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: Transfer

    /// Renders a new revision and queues it for the Watch. Delivery is confirmed only by the
    /// Watch's "ack" message, never by the local send call.
    func send(_ document: Document) async {
        guard !busy, let storage else { return }
        busyMessage = "Preparing for Apple Watch…"
        busy = true; defer { busy = false }
        guard let index = state.documents.firstIndex(where: { $0.id == document.id }) else { return }
        var d = state.documents[index]
        d.revision = max(d.revision + 1, Int64(Date().timeIntervalSince1970 * 1000))
        let next = d
        do {
            let manifest = try await Task.detached(priority: .userInitiated) {
                let m = try Renderer.build(document: next, original: storage.original(next), output: storage.package(next))
                try storage.protect(storage.package(next))
                return m
            }.value
            d.pages = manifest.pages.count
            guard let i = state.documents.firstIndex(where: { $0.id == d.id }) else { return }
            state.documents[i] = d
            state.pending.removeAll { $0.id == d.id }
            state.pending.append(d)
            state.removals.removeValue(forKey: d.id.uuidString)
            status[d.id] = .queued
            deliveredAt.removeValue(forKey: d.id)
            rejections.removeValue(forKey: d.id)
            save()
            flush()
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Re-queues everything unconfirmed. Safe to call repeatedly.
    func flush() {
        guard connection.ready, let storage else { return }
        let keep = Set(state.pending.map { storage.package($0).lastPathComponent })
        if !busy, let files = try? FileManager.default.contentsOfDirectory(at: storage.root, includingPropertiesForKeys: nil) {
            // Skip packages written in the last 10 minutes: one may belong to a render that has not
            // reached `pending` yet (an import and a send can overlap).
            let recent = Date().addingTimeInterval(-600)
            for file in files where file.pathExtension == "neptune" && !keep.contains(file.lastPathComponent) {
                let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
                guard modified < recent else { continue }
                let raw = String(file.lastPathComponent.prefix(36))
                if let id = UUID(uuidString: raw), !connection.outstandingIDs.contains(id) { try? FileManager.default.removeItem(at: file) }
            }
        }
        for d in state.pending {
            // Delivered and waiting for the Watch to ack: don't queue the same package again.
            if let at = deliveredAt[d.id], Date().timeIntervalSince(at) < Self.ackTimeout { continue }
            // The Watch keeps refusing this revision (storage full, stale, corrupt): stop until the user resends.
            if rejections[d.id, default: 0] >= Self.maxRejections { status[d.id] = .rejected; continue }
            guard FileManager.default.fileExists(atPath: storage.package(d).path) else {
                state.pending.removeAll { $0.id == d.id }
                status.removeValue(forKey: d.id)
                error = "“\(d.name)” must be sent again."
                save()
                continue
            }
            if connection.send(storage.package(d), document: d), status[d.id] == nil || status[d.id] == .queued { status[d.id] = .transferring }
        }
        for (id, revision) in state.removals where !connection.hasOutstandingInfo(kind: "remove", id: id, revision: revision) {
            _ = connection.info(["kind": "remove", "id": id, "revision": NSNumber(value: revision)])
        }
        if state.settingsPending, let data = try? JSONEncoder().encode(state.settings), connection.info(["kind": "settings", "data": data]) {
            state.settingsPending = false
            save()
        }
    }

    func receive(_ info: [String: Any]) {
        let kind = info["kind"] as? String
        if kind == "inventory", let data = info["data"] as? Data, let docs = try? JSONDecoder().decode([Document].self, from: data) {
            state.watch = docs
            save()
            return
        }
        guard let raw = info["id"] as? String, let id = UUID(uuidString: raw), let r = (info["revision"] as? NSNumber)?.int64Value else { return }
        if kind == "ack", let d = state.pending.first(where: { $0.id == id && $0.revision == r }) {
            state.pending.removeAll { $0.id == id }
            if let storage, !connection.outstandingIDs.contains(id) { try? FileManager.default.removeItem(at: storage.package(d)) }
            state.watch.removeAll { $0.id == id }
            state.watch.append(d)
            status.removeValue(forKey: id)
            save()
        } else if kind == "reject" {
            deliveredAt.removeValue(forKey: id)
            rejections[id, default: 0] += 1
            status[id] = .rejected
        } else if kind == "removed", state.removals[raw] == r {
            state.removals.removeValue(forKey: raw)
            state.watch.removeAll { $0.id == id }
            save()
        }
    }

    func refreshWatch() {
        flush()
        _ = connection.info(["kind": "inventoryRequest"])
    }

    // MARK: Library edits

    func rename(_ d: Document, _ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = state.documents.firstIndex(where: { $0.id == d.id }), !trimmed.isEmpty else { return }
        state.documents[i].name = String(trimmed.prefix(200))
        save()
    }

    func move(_ d: Document, _ folder: UUID?) {
        if let i = state.documents.firstIndex(where: { $0.id == d.id }) { state.documents[i].folder = folder; save() }
    }

    /// Deletes the iPhone copy only. The Watch copy is independent; remove it from the Watch screen.
    func delete(_ d: Document) {
        state.documents.removeAll { $0.id == d.id }
        // A pending send of a deleted document must not be delivered afterwards.
        if let p = state.pending.first(where: { $0.id == d.id }) {
            state.pending.removeAll { $0.id == d.id }
            connection.cancel(p)
            if let storage { try? FileManager.default.removeItem(at: storage.package(p)) }
        }
        status.removeValue(forKey: d.id)
        if let storage { try? FileManager.default.removeItem(at: storage.original(d)) }
        save()
    }

    func removeWatch(_ d: Document) {
        if let p = state.pending.first(where: { $0.id == d.id }) { connection.cancel(p) }
        state.pending.removeAll { $0.id == d.id }
        status.removeValue(forKey: d.id)
        state.removals[d.id.uuidString] = max(d.revision + 1, Int64(Date().timeIntervalSince1970 * 1000))
        save()
        flush()
    }

    func settingsChanged() { state.settingsPending = true; save(); flush() }

    func addFolder(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state.folders.append(Folder(name: String(trimmed.prefix(100))))
        save()
    }

    func renameFolder(_ folder: Folder, _ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = state.folders.firstIndex(where: { $0.id == folder.id }), !trimmed.isEmpty else { return }
        state.folders[i].name = String(trimmed.prefix(100))
        save()
    }

    func deleteFolder(_ folder: Folder) {
        state.folders.removeAll { $0.id == folder.id }
        for i in state.documents.indices where state.documents[i].folder == folder.id { state.documents[i].folder = nil }
        save()
    }

    func reorder(_ ids: [UUID]) {
        let positions = state.documents.indices.filter { ids.contains(state.documents[$0].id) }
        let docs = ids.compactMap { id in state.documents.first { $0.id == id } }
        for (i, d) in zip(positions, docs) { state.documents[i] = d }
        save()
    }

    /// Moves `dragged` to the position of `target` within the same folder (manual order).
    func move(_ dragged: UUID, before target: UUID, in folder: UUID?) {
        var ids = documents(in: folder).map(\.id)
        guard dragged != target, let from = ids.firstIndex(of: dragged), let to = ids.firstIndex(of: target) else { return }
        ids.remove(at: from)
        ids.insert(dragged, at: to)
        reorder(ids)
    }
}
