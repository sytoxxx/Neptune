import SwiftUI
import Combine
import UniformTypeIdentifiers
import ImageIO

/// Fine-grained transfer state reported by the transfer pipeline.
enum TransferStatus: Equatable {
    case queued, transferring, awaitingConfirmation, retrying, rejected

    var label: String {
        switch self {
        case .queued: return "Queued"
        case .transferring: return "Sending"
        case .awaitingConfirmation: return "Confirming on Watch"
        case .retrying: return "Retrying"
        case .rejected: return "Transfer stopped — tap Retry"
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
    @Published private var activeOperations = 0
    var busy: Bool { activeOperations > 0 }
    @Published var busyMessage = "Preparing document…"
    @Published var status: [UUID: TransferStatus] = [:]
    let storage: Storage?
    let connection = Connectivity()
    private var observer: AnyCancellable?
    private var retry: Timer?

    init() {
        do {
            let local = try Storage()
            let loaded = try local.load(LibraryState.self, "library.json", fallback: LibraryState())
            local.removeAbandonedWork()
            storage = local
            state = loaded.state
            if loaded.recovered { error = "Neptune restored the last available library backup. Recent changes may be missing." }
        } catch {
            storage = nil
            self.error = error.localizedDescription
            return
        }
        observer = connection.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        connection.receivedInfo = { [weak self] info in self?.receive(info) }
        connection.finished = { [weak self] id, revision, error in
            guard let self, self.state.pending.contains(where: { $0.id == id && $0.revision == revision }) else { return }
            var attempt = self.state.transfers?[id] ?? TransferAttempt()
            attempt.awaitUntil = error == nil ? Date().addingTimeInterval(600) : nil
            self.state.recordAttempt(attempt, for: id)
            self.status[id] = error == nil ? .awaitingConfirmation : .retrying
            self.save()
        }
        connection.settingsFailed = { [weak self] in
            self?.state.settingsPending = true
            self?.save()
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

    /// Publish metadata before cancelling a queued operation or deleting its backing files.
    private func commit(_ updated: LibraryState) -> Bool {
        guard let storage else { return false }
        do {
            try storage.save(updated, "library.json")
            state = updated
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    // MARK: Import

    func importFile(_ url: URL, folder: UUID?) async {
        let name = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension.lowercased()
        guard ["pdf", "png", "jpg", "jpeg"].contains(ext) else { error = NeptuneError.invalid.localizedDescription; return }
        await importDocument(name: name, ext: ext, folder: folder) { destination in
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true, let size = values.fileSize, size > 0 else { throw NeptuneError.invalid }
            guard size <= Archive.maxBytes else { throw NeptuneError.limit }
            try FileManager.default.copyItem(at: url, to: destination)
        }
    }

    func importPhoto(_ data: Data, folder: UUID?) async {
        guard data.count <= Archive.maxBytes else { error = NeptuneError.limit.localizedDescription; return }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let identifier = CGImageSourceGetType(source),
              let type = UTType(identifier as String),
              [.jpeg, .png, .heic, .heif].contains(type),
              let ext = type.preferredFilenameExtension else {
            error = NeptuneError.invalid.localizedDescription
            return
        }
        await importDocument(name: "Photo-\(UUID().uuidString.prefix(8))", ext: ext, folder: folder) { destination in
            try data.write(to: destination, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    private func importDocument(name: String, ext: String, folder: UUID?,
                                copy: @escaping @Sendable (URL) throws -> Void) async {
        guard let storage else { return }
        busyMessage = "Preparing \(name)…"
        activeOperations += 1
        defer { activeOperations -= 1 }
        var document = Document(name: String(name.prefix(200)), ext: ext, folder: folder, revision: 1, importedAt: Date())
        let candidate = document
        let destination = storage.original(candidate)
        let package = storage.package(candidate)
        defer { try? FileManager.default.removeItem(at: package) }
        do {
            let manifest = try await Task.detached(priority: .userInitiated) {
                try copy(destination)
                try storage.protect(destination)
                let size = try destination.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= Archive.maxBytes else { throw NeptuneError.limit }
                return try Renderer.build(document: candidate, original: destination, output: package)
            }.value
            document.pages = manifest.pages.count
            if !state.folders.contains(where: { $0.id == folder }) { document.folder = nil }
            var updated = state
            updated.documents.append(document)
            if !commit(updated) { try? FileManager.default.removeItem(at: destination) }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            self.error = error.localizedDescription
        }
    }

    // MARK: Transfer

    /// Renders a new revision and queues it for the Watch. Delivery is confirmed only by the
    /// Watch's "ack" message, never by the local send call.
    func send(_ document: Document) async {
        guard !busy, let storage else { return }
        busyMessage = "Preparing for Apple Watch…"
        activeOperations += 1; defer { activeOperations -= 1 }
        guard let index = state.documents.firstIndex(where: { $0.id == document.id }) else { return }
        var d = state.documents[index]
        d.revision = max(d.revision, state.removals[d.id.uuidString] ?? 0) + 1
        d.revision = max(d.revision, Int64(Date().timeIntervalSince1970 * 1000))
        let removalAtStart = state.removals[d.id.uuidString]
        let next = d
        do {
            let manifest = try await Task.detached(priority: .userInitiated) {
                let m = try Renderer.build(document: next, original: storage.original(next), output: storage.package(next))
                try storage.protect(storage.package(next))
                return m
            }.value
            d.pages = manifest.pages.count
            guard let i = state.documents.firstIndex(where: { $0.id == d.id }), state.removals[d.id.uuidString] == removalAtStart else {
                try? FileManager.default.removeItem(at: storage.package(d))
                return
            }
            d.folder = state.documents[i].folder
            d.name = state.documents[i].name
            var updated = state
            updated.documents[i] = d
            let previous = updated.cancelPending(d.id)
            updated.pending.append(d)
            updated.removals.removeValue(forKey: d.id.uuidString)
            guard commit(updated) else {
                try? FileManager.default.removeItem(at: storage.package(d))
                return
            }
            if let previous { connection.cancel(previous) }
            status[d.id] = .queued
            flush()
        } catch {
            try? FileManager.default.removeItem(at: storage.package(next))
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
            if connection.isOutstanding(d) { status[d.id] = .transferring; continue }
            var attempt = state.transfers?[d.id] ?? TransferAttempt()
            switch attempt.decision(at: Date()) {
            case .wait: status[d.id] = .awaitingConfirmation; continue
            case .stopped: status[d.id] = .rejected; continue
            case .submit: break
            }
            guard FileManager.default.fileExists(atPath: storage.package(d).path) else {
                state.pending.removeAll { $0.id == d.id }
                status.removeValue(forKey: d.id)
                error = "“\(d.name)” must be sent again."
                save()
                continue
            }
            let previous = attempt
            attempt.submitted(at: Date())
            state.recordAttempt(attempt, for: d.id)
            do { try storage.save(state, "library.json") }
            catch {
                state.recordAttempt(previous, for: d.id)
                self.error = error.localizedDescription
                continue
            }
            if connection.send(storage.package(d), document: d) {
                status[d.id] = .transferring
            } else {
                state.recordAttempt(previous, for: d.id)
                save()
            }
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
            var updated = state
            _ = updated.cancelPending(id)
            updated.watch.removeAll { $0.id == id }
            updated.watch.append(d)
            guard commit(updated) else { return }
            if let storage, !connection.outstandingIDs.contains(id) { try? FileManager.default.removeItem(at: storage.package(d)) }
            status.removeValue(forKey: id)
        } else if kind == "reject", state.pendingRevision(id, r) {
            var attempt = state.transfers?[id] ?? TransferAttempt()
            attempt.awaitUntil = nil
            state.recordAttempt(attempt, for: id)
            status[id] = attempt.decision(at: Date()) == .stopped ? .rejected : .retrying
            save()
        } else if kind == "removed", state.removals[raw] == r {
            state.removals.removeValue(forKey: raw)
            state.watch.removeAll { $0.id == id }
            save()
        }
    }

    func retryTransfer(_ d: Document) {
        guard state.pendingRevision(d.id, d.revision) else { return }
        state.transfers?.removeValue(forKey: d.id)
        status[d.id] = .queued
        save()
        flush()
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
        var updated = state
        updated.documents.removeAll { $0.id == d.id }
        let pending = updated.cancelPending(d.id)
        guard commit(updated) else { return }
        if let pending { connection.cancel(pending) }
        status.removeValue(forKey: d.id)
        if let storage {
            do {
                try storage.checkpoint(updated, "library.json")
                try FileManager.default.removeItem(at: storage.original(d))
            } catch { self.error = error.localizedDescription }
        }
    }

    func cancelTransfer(_ d: Document) {
        var updated = state
        guard let pending = updated.cancelPending(d.id), commit(updated) else { return }
        connection.cancel(pending)
        status.removeValue(forKey: d.id)
        // Once the OS has delivered a package, cancel cannot retract it. Inventory
        // reports whether a copy arrived.
        _ = connection.info(["kind": "inventoryRequest"])
    }

    func removeWatch(_ d: Document) {
        var updated = state
        let pending = updated.cancelPending(d.id)
        updated.removals[d.id.uuidString] = max(d.revision, pending?.revision ?? 0, Int64(Date().timeIntervalSince1970 * 1000))
        guard commit(updated) else { return }
        if let pending { connection.cancel(pending) }
        status.removeValue(forKey: d.id)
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
