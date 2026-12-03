import SwiftUI
import Combine
import ImageIO

struct WatchState: Codable { var documents:[Document]=[]; var tombstones:[String:Int64]=[:]; var settings=PrivacySettings(); var positions:[String:Position]=[:] }
@MainActor final class WatchLibrary: ObservableObject {
    @Published var state=WatchState()
    @Published var error:String?
    let storage:Storage?
    let connection=Connectivity()
    init() {
        do {
            let local = try Storage()
            let loaded = try local.load(WatchState.self, "watch.json", fallback: WatchState())
            local.removeAbandonedWork()
            storage = local
            state = loaded.state
            if loaded.recovered { error = "Neptune restored the last available library backup. Recent changes may be missing." }
        } catch {
            storage = nil
            self.error = error.localizedDescription
            return
        }
        connection.receivedFile={ [weak self] url,meta in guard let self else {try? FileManager.default.removeItem(at:url);return}; self.receive(url,meta) }
        connection.receivedInfo={ [weak self] info in self?.receiveInfo(info) }
        connection.activated={ [weak self] in self?.inventory() }; connection.start()
    }
    func save() { do {try storage?.save(state,"watch.json")} catch {self.error=error.localizedDescription} }
    func inventory() {if let data=try? JSONEncoder().encode(state.documents) {_ = connection.info(["kind":"inventory","data":data])} }
    func reply(_ kind:String,_ id:String,_ revision:Int64) {_ = connection.info(["kind":kind,"id":id,"revision":NSNumber(value:revision)])}
    func receive(_ input:URL,_ meta:[String:Any]) {
        guard let storage, let raw=meta["id"] as? String,let id=UUID(uuidString:raw),let revision=(meta["revision"] as? NSNumber)?.int64Value else {try? FileManager.default.removeItem(at:input);return}
        if let response = responseToExisting(id, revision: revision) {
            try? FileManager.default.removeItem(at: input)
            reply(response, raw, revision)
            return
        }
        let staged=storage.url("stage-\(UUID().uuidString)")
        Task {
            do {
                let m=try await Task.detached(priority:.utility) {
                    defer {try? FileManager.default.removeItem(at:input)}
                    let m=try Archive.unpack(input,to:staged)
                    guard m.document.id==id,m.document.revision==revision else {throw NeptuneError.invalid}
                    for p in m.pages.enumerated() {for row in 0..<p.element.rows {for col in 0..<p.element.columns {
                        let url=staged.appendingPathComponent(p.element.tileName(p.offset,row,col))
                        guard let source=CGImageSourceCreateWithURL(url as CFURL,nil),let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],(props[kCGImagePropertyPixelWidth] as? Int)==min(Page.tile,p.element.width-col*Page.tile),(props[kCGImagePropertyPixelHeight] as? Int)==min(Page.tile,p.element.height-row*Page.tile) else {throw NeptuneError.invalid}
                        try storage.protect(url)
                    }}}
                    try storage.protect(staged.appendingPathComponent("manifest.json")); try storage.protect(staged); return m
                }.value
                if let response = responseToExisting(id, revision: revision) {
                    try? FileManager.default.removeItem(at: staged)
                    reply(response, raw, revision)
                    return
                }
                // Each revision has its own immutable tile set. A crash before metadata
                // commits can leave an orphan, but the prior document stays readable.
                let dest = storage.url("\(id.uuidString)-\(revision).tiles")
                let fm = FileManager.default
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.moveItem(at: staged, to: dest)
                let previous = state.documents.first { $0.id == id }.flatMap { directory(for: $0) }
                var updated = state
                updated.documents.removeAll { $0.id == id }
                updated.documents.append(m.document)
                try storage.save(updated, "watch.json")
                state = updated
                // Retain the former revision for recovery from the single metadata backup.
                if let siblings = try? fm.contentsOfDirectory(at: storage.root, includingPropertiesForKeys: nil) {
                    for url in siblings where url.lastPathComponent.hasPrefix(id.uuidString + "-") && url.pathExtension == "tiles"
                        && url.path != dest.path && url.path != previous?.path {
                        try? fm.removeItem(at: url)
                    }
                    if previous?.path != storage.directory(id).path { try? fm.removeItem(at: storage.directory(id)) }
                }
                reply("ack", raw, revision)
                inventory()
            } catch {try? FileManager.default.removeItem(at:staged);self.error=error.localizedDescription;reply("reject",raw,revision)}
        }
    }
    func receiveInfo(_ info:[String:Any]) {
        switch info["kind"] as? String {
        case "inventoryRequest":inventory()
        case "settings":if let data=info["data"] as? Data,let s=try? JSONDecoder().decode(PrivacySettings.self,from:data),s.valid {state.settings=s;save()}
        case "remove":if let raw=info["id"] as? String,let id=UUID(uuidString:raw),let r=(info["revision"] as? NSNumber)?.int64Value {if remove(id,revision:r) { reply("removed",raw,r) }}
        default:break
        }
    }
    private func responseToExisting(_ id: UUID, revision: Int64) -> String? {
        let current = state.documents.first { $0.id == id }
        switch WatchRevisionDecision.evaluate(incoming: revision, tombstone: state.tombstones[id.uuidString], current: current?.revision) {
        case .reject: return "reject"
        case .duplicate:
            if manifest(id) != nil { return "ack" }
            return nil
        case .install: return nil
        }
    }

    @discardableResult func remove(_ id: UUID, revision: Int64) -> Bool {
        guard let storage, revision > 0 else { return false }
        let raw = id.uuidString
        var updated = state
        updated.tombstones[raw] = max(updated.tombstones[raw] ?? 0, revision)
        if let current = updated.documents.first(where: { $0.id == id }), current.revision <= revision {
            updated.documents.removeAll { $0.id == id }
            updated.positions.removeValue(forKey: raw)
        }
        do {
            try storage.save(updated, "watch.json")
            state = updated
            try storage.checkpoint(updated, "watch.json")
            let files = try FileManager.default.contentsOfDirectory(at: storage.root, includingPropertiesForKeys: nil)
            for url in files {
                let name = url.lastPathComponent
                let legacy = name == raw && updated.documents.first(where: { $0.id == id }) == nil
                let prefix = raw + "-"
                let storedRevision = name.hasPrefix(prefix) && url.pathExtension == "tiles"
                    ? Int64(url.deletingPathExtension().lastPathComponent.dropFirst(prefix.count)) : nil
                if legacy || storedRevision.map({ $0 <= revision }) == true {
                    try FileManager.default.removeItem(at: url)
                }
            }
            inventory()
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func directory(for document: Document) -> URL? {
        guard let storage else { return nil }
        let revision = storage.url("\(document.id.uuidString)-\(document.revision).tiles")
        if FileManager.default.fileExists(atPath: revision.path) { return revision }
        return storage.directory(document.id)
    }

    func manifest(_ id: UUID) -> Manifest? {
        guard let document = state.documents.first(where: { $0.id == id }), let directory = directory(for: document),
              let data = try? Data(contentsOf: directory.appendingPathComponent("manifest.json")),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: data),
              manifest.valid, manifest.document.id == id, manifest.document.revision == document.revision else { return nil }
        return manifest
    }
    func remember(_ id: UUID, _ position: Position) {
        guard state.positions[id.uuidString] != position else { return }
        state.positions[id.uuidString] = position
        save()
    }
}
