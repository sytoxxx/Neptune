import SwiftUI
import Combine
import UniformTypeIdentifiers

struct LibraryState: Codable {
    var documents: [Document] = []; var folders: [Folder] = []; var pending: [Document] = []; var watch: [Document] = []; var removals: [String: Int64] = [:]; var settings = PrivacySettings(); var settingsPending = true
}
@MainActor final class Library: ObservableObject {
    @Published var state = LibraryState()
    @Published var error: String?
    @Published var busy = false
    @Published var status: [UUID: String] = [:]
    let storage: Storage?
    let connection = Connectivity()
    private var observer: AnyCancellable?
    private var retry: Timer?
    init() {
        storage = try? Storage()
        if let storage { state = storage.load(LibraryState.self,"library.json",fallback:LibraryState()) } else { error = "Local storage is unavailable." }
        observer = connection.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        connection.receivedInfo = { [weak self] info in self?.receive(info) }
        connection.finished = { [weak self] id, revision, error in
            guard let self, self.state.pending.contains(where: {$0.id == id && $0.revision == revision}) else { return }
            self.status[id] = error == nil ? "Awaiting Watch confirmation" : "Retrying transfer"
        }
        connection.activated = { [weak self] in self?.flush(); _ = self?.connection.info(["kind":"inventoryRequest"]) }
        connection.start()
        retry = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in Task { @MainActor in self?.flush() } }
    }
    func save() { do { try storage?.save(state,"library.json") } catch { self.error = error.localizedDescription } }
    func importFile(_ url: URL, folder: UUID?) async {
        guard let storage else { return }; busy = true; defer { busy = false }
        let ext = url.pathExtension.lowercased(); guard ["pdf","png","jpg","jpeg"].contains(ext) else { error = NeptuneError.invalid.localizedDescription; return }
        var d = Document(name:String(url.deletingPathExtension().lastPathComponent.prefix(200)),ext:ext,folder:folder,revision:1)
        do {
            let dest = storage.original(d), package = storage.package(d), input = url, document = d
            let result = try await Task.detached(priority:.userInitiated) {
                let accessed = input.startAccessingSecurityScopedResource(); defer { if accessed { input.stopAccessingSecurityScopedResource() } }
                let size = (try FileManager.default.attributesOfItem(atPath:input.path)[.size] as? NSNumber)?.int64Value ?? 0
                guard size > 0, size <= Archive.maxBytes else { throw NeptuneError.limit }
                do { try FileManager.default.copyItem(at:input,to:dest); try storage.protect(dest); let m = try Renderer.build(document:document,original:dest,output:package); try storage.protect(package); return m }
                catch { try? FileManager.default.removeItem(at:dest); try? FileManager.default.removeItem(at:package); throw error }
            }.value
            d.pages = result.pages.count; try? FileManager.default.removeItem(at: storage.package(d)); state.documents.append(d); save()
        } catch { self.error = error.localizedDescription }
    }
    func importPhoto(_ data: Data, folder: UUID?) async {
        guard let storage else { return }; let file = storage.url("Photo-\(UUID().uuidString.prefix(8)).jpg")
        do { guard let img = UIImage(data:data), let jpeg = img.jpegData(compressionQuality:0.98) else { throw NeptuneError.invalid }; try jpeg.write(to:file); defer { try? FileManager.default.removeItem(at:file) }; await importFile(file,folder:folder) } catch { self.error = error.localizedDescription }
    }
    func send(_ document: Document) async {
        guard !busy, let storage else { return }; busy = true; defer { busy = false }
        guard let index = state.documents.firstIndex(where: {$0.id == document.id}) else { return }
        var d = state.documents[index]; d.revision = max(d.revision + 1, Int64(Date().timeIntervalSince1970 * 1000)); let next = d
        do {
            let manifest = try await Task.detached(priority:.userInitiated) { let m = try Renderer.build(document:next,original:storage.original(next),output:storage.package(next)); try storage.protect(storage.package(next)); return m }.value
            d.pages = manifest.pages.count
            guard let i = state.documents.firstIndex(where: {$0.id == d.id}) else { return }
            state.documents[i] = d; state.pending.removeAll { $0.id == d.id }; state.pending.append(d); state.removals.removeValue(forKey:d.id.uuidString); status[d.id] = "Queued"; save(); flush()
        } catch { self.error = error.localizedDescription }
    }
    func flush() {
        guard connection.ready, let storage else { return }
        let keep = Set(state.pending.map {storage.package($0).lastPathComponent})
        if !busy, let files = try? FileManager.default.contentsOfDirectory(at: storage.root, includingPropertiesForKeys: nil) {
            for file in files where file.pathExtension == "neptune" && !keep.contains(file.lastPathComponent) {
                let raw = String(file.lastPathComponent.prefix(36)); if let id = UUID(uuidString:raw), !connection.outstandingIDs.contains(id) { try? FileManager.default.removeItem(at:file) }
            }
        }
        for d in state.pending { if connection.send(storage.package(d),document:d) { status[d.id] = "Transferring / awaiting confirmation" } }
        for (id,revision) in state.removals { _ = connection.info(["kind":"remove","id":id,"revision":NSNumber(value:revision)]) }
        if state.settingsPending, let data = try? JSONEncoder().encode(state.settings), connection.info(["kind":"settings","data":data]) { state.settingsPending = false; save() }
    }
    func receive(_ info: [String:Any]) {
        let kind = info["kind"] as? String
        if kind == "inventory", let data = info["data"] as? Data, let docs = try? JSONDecoder().decode([Document].self,from:data) { state.watch = docs; save(); return }
        guard let raw = info["id"] as? String, let id = UUID(uuidString:raw), let r = (info["revision"] as? NSNumber)?.int64Value else { return }
        if kind == "ack", let d = state.pending.first(where: {$0.id == id && $0.revision == r}) {
            state.pending.removeAll {$0.id == id}; if let storage, !connection.outstandingIDs.contains(id) { try? FileManager.default.removeItem(at: storage.package(d)) }; state.watch.removeAll {$0.id == id}; state.watch.append(d); status[id] = "On Watch"; save()
        } else if kind == "reject" { status[id] = "Watch rejected file; retrying" }
        else if kind == "removed", state.removals[raw] == r { state.removals.removeValue(forKey:raw); state.watch.removeAll {$0.id == id}; save() }
    }
    func rename(_ d: Document, _ name: String) { guard let i = state.documents.firstIndex(where:{$0.id == d.id}), !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }; state.documents[i].name = String(name.prefix(200)); save() }
    func move(_ d: Document, _ folder: UUID?) { if let i = state.documents.firstIndex(where:{$0.id == d.id}) { state.documents[i].folder = folder; save() } }
    func delete(_ d: Document) { state.documents.removeAll {$0.id == d.id}; if let storage { try? FileManager.default.removeItem(at:storage.original(d)) }; save() }
    func removeWatch(_ d: Document) { state.pending.removeAll {$0.id == d.id}; state.removals[d.id.uuidString] = max(d.revision+1,Int64(Date().timeIntervalSince1970*1000)); save(); flush() }
    func settingsChanged() { state.settingsPending = true; save(); flush() }
    func addFolder(_ name: String) { if !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { state.folders.append(Folder(name:String(name.prefix(100)))); save() } }
    func deleteFolder(_ folder: Folder) { state.folders.removeAll {$0.id == folder.id}; for i in state.documents.indices where state.documents[i].folder == folder.id { state.documents[i].folder = nil }; save() }
    func reorder(_ ids: [UUID]) { let positions = state.documents.indices.filter { ids.contains(state.documents[$0].id) }; let docs = ids.compactMap { id in state.documents.first {$0.id == id} }; for (i,d) in zip(positions,docs) { state.documents[i] = d }; save() }
}
