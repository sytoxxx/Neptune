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
        storage=try? Storage(); if let storage {state=storage.load(WatchState.self,"watch.json",fallback:WatchState())} else {error="Storage unavailable"}
        connection.receivedFile={ [weak self] url,meta in guard let self else {try? FileManager.default.removeItem(at:url);return}; self.receive(url,meta) }
        connection.receivedInfo={ [weak self] info in self?.receiveInfo(info) }
        connection.activated={ [weak self] in self?.inventory() }; connection.start()
    }
    func save() { do {try storage?.save(state,"watch.json")} catch {self.error=error.localizedDescription} }
    func inventory() {if let data=try? JSONEncoder().encode(state.documents) {_ = connection.info(["kind":"inventory","data":data])} }
    func reply(_ kind:String,_ id:String,_ revision:Int64) {_ = connection.info(["kind":kind,"id":id,"revision":NSNumber(value:revision)])}
    func receive(_ input:URL,_ meta:[String:Any]) {
        guard let storage, let raw=meta["id"] as? String,let id=UUID(uuidString:raw),let revision=(meta["revision"] as? NSNumber)?.int64Value else {try? FileManager.default.removeItem(at:input);return}
        if (state.tombstones[raw] ?? 0) >= revision {try? FileManager.default.removeItem(at:input);reply("reject",raw,revision);return}
        if let d=state.documents.first(where:{$0.id == id}),d.revision >= revision {try? FileManager.default.removeItem(at:input);reply("ack",raw,revision);return}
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
                guard (state.tombstones[raw] ?? 0) < revision else {throw NeptuneError.transfer}
                if let current=state.documents.first(where:{$0.id == id}),current.revision >= revision {try? FileManager.default.removeItem(at:staged);reply("ack",raw,revision);return}
                let dest=storage.directory(id),fm=FileManager.default
                if fm.fileExists(atPath:dest.path) {_ = try fm.replaceItemAt(dest,withItemAt:staged)} else {try fm.moveItem(at:staged,to:dest)}
                state.documents.removeAll {$0.id == id};state.documents.append(m.document);try storage.save(state,"watch.json");reply("ack",raw,revision);inventory()
            } catch {try? FileManager.default.removeItem(at:staged);self.error=error.localizedDescription;reply("reject",raw,revision)}
        }
    }
    func receiveInfo(_ info:[String:Any]) {
        switch info["kind"] as? String {
        case "inventoryRequest":inventory()
        case "settings":if let data=info["data"] as? Data,let s=try? JSONDecoder().decode(PrivacySettings.self,from:data),s.valid {state.settings=s;save()}
        case "remove":if let raw=info["id"] as? String,let id=UUID(uuidString:raw),let r=(info["revision"] as? NSNumber)?.int64Value {remove(id,revision:r);reply("removed",raw,r);inventory()}
        default:break
        }
    }
    func remove(_ id:UUID,revision:Int64) {
        let raw=id.uuidString; state.tombstones[raw]=max(state.tombstones[raw] ?? 0,revision)
        if let d=state.documents.first(where:{$0.id == id}),d.revision <= revision {if let storage {try? FileManager.default.removeItem(at:storage.directory(id))};state.documents.removeAll {$0.id==id};state.positions.removeValue(forKey:raw)};save();inventory()
    }
    func manifest(_ id:UUID)->Manifest? {guard let storage else{return nil};return try? JSONDecoder().decode(Manifest.self,from:Data(contentsOf:storage.directory(id).appendingPathComponent("manifest.json")))}
    func remember(_ id:UUID,_ position:Position) {state.positions[id.uuidString]=position;save()}
}
