import SwiftUI
import PhotosUI
import PDFKit
import UniformTypeIdentifiers

@main struct NeptuneApp: App {
    @StateObject private var library = Library()
    var body: some Scene { WindowGroup { Home().environmentObject(library).preferredColorScheme(.dark) } }
}
struct Home: View {
    @EnvironmentObject var library: Library
    @AppStorage("onboarded") private var onboarded = false
    @Environment(\.scenePhase) private var phase
    var body: some View {
        TabView {
            NavigationStack { DocumentsView(folder:nil) }.tabItem { Label("Library",systemImage:"square.stack") }
            NavigationStack { WatchManager() }.tabItem { Label("Watch",systemImage:"applewatch") }
            NavigationStack { SettingsView() }.tabItem { Label("Settings",systemImage:"gearshape") }
        }.tint(NeptuneTheme.blue)
        .overlay { if phase != .active { NeptuneTheme.navy.ignoresSafeArea().overlay(Image(systemName:"lock.fill").font(.largeTitle)) } }
        .sheet(isPresented:Binding(get:{!onboarded},set:{if !$0 {onboarded = true}})) {
            VStack(spacing:24) { Spacer(); Image(systemName:"globe.americas.fill").font(.system(size:86)).foregroundStyle(NeptuneTheme.blue,NeptuneTheme.purple); Text("Neptune").font(.largeTitle.bold()); Text("Your information. Within reach.").font(.title3); Text("Import documents, send them to your paired Apple Watch and read them offline. Your files stay on your devices.").multilineTextAlignment(.center).foregroundStyle(.secondary); Spacer(); Button("Get started") { onboarded = true }.buttonStyle(.borderedProminent).tint(NeptuneTheme.blue) }.padding(32).presentationBackground(NeptuneTheme.navy)
        }.alert("Neptune",isPresented:Binding(get:{library.error != nil},set:{if !$0 {library.error=nil}})) { Button("OK") {library.error=nil} } message:{Text(library.error ?? "")}
    }
}
struct DocumentsView: View {
    @EnvironmentObject var library: Library
    let folder: Folder?
    @State private var importing = false
    @State private var photo: PhotosPickerItem?
    @State private var preview: Document?
    @State private var rename: Document?
    @State private var addingFolder = false
    @State private var text = ""
    var documents: [Document] { library.state.documents.filter {$0.folder == folder?.id} }
    var body: some View {
        List {
            if folder == nil {
                Section { VStack(alignment:.leading,spacing:8) { Text("NEPTUNE / LIBRARY").font(.caption.monospaced()).foregroundStyle(NeptuneTheme.blue); Text("Your information.\nWithin reach.").font(.title.bold()); Label("Local storage · No account",systemImage:"lock.shield").font(.caption).foregroundStyle(.secondary) }.padding(.vertical,12).listRowBackground(NeptuneTheme.navy) }
                if !library.state.folders.isEmpty { Section("Folders") { ForEach(library.state.folders) { f in NavigationLink { DocumentsView(folder:f) } label:{Label(f.name,systemImage:"folder.fill")}.swipeActions { Button(role:.destructive) {library.deleteFolder(f)} label:{Label("Delete",systemImage:"trash")} } } } }
            }
            Section("Documents") {
                if documents.isEmpty { ContentUnavailableView("No documents",systemImage:"doc.badge.plus",description:Text("Import a PDF or image to get started.")) }
                ForEach(documents) { d in
                    Button {preview=d} label:{ HStack { Image(systemName:d.ext == "pdf" ? "doc.richtext":"photo").font(.title2).foregroundStyle(NeptuneTheme.blue); VStack(alignment:.leading) { Text(d.name).font(.headline); Text("\(d.ext.uppercased()) · \(d.pages) page(s)").font(.caption).foregroundStyle(.secondary) }; Spacer(); if library.state.watch.contains(where:{$0.id == d.id}) {Image(systemName:"applewatch").foregroundStyle(NeptuneTheme.blue)} } }.buttonStyle(.plain)
                    .contextMenu { Button("Send to Watch",systemImage:"applewatch") {Task {await library.send(d)}}.disabled(library.busy); Button("Rename",systemImage:"pencil") {text=d.name;rename=d}; Menu("Move to folder") { Button("Library") {library.move(d,nil)}; ForEach(library.state.folders) { f in Button(f.name) {library.move(d,f.id)} } }; Button("Delete from iPhone",systemImage:"trash",role:.destructive){library.delete(d)} }
                    .swipeActions { Button {Task {await library.send(d)}} label:{Label("Send",systemImage:"applewatch")}.tint(NeptuneTheme.blue) }
                }.onMove { from,to in var ids=documents.map(\.id); ids.move(fromOffsets:from,toOffset:to); library.reorder(ids) }
            }
            if library.busy { HStack {ProgressView();Text("Processing document…")} }
        }.scrollContentBackground(.hidden).background(Color.black).navigationTitle(folder?.name ?? "Neptune")
        .toolbar { ToolbarItem(placement:.topBarLeading) {EditButton()}; ToolbarItem(placement:.topBarTrailing) {Menu {Button("Import files",systemImage:"doc") {importing=true}; PhotosPicker(selection:$photo,matching:.images) {Label("Import photo",systemImage:"photo")}; if folder == nil {Button("New folder",systemImage:"folder.badge.plus") {text="";addingFolder=true}} } label:{Image(systemName:"plus.circle.fill").font(.title2)}.disabled(library.busy)} }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.pdf,.png,.jpeg],allowsMultipleSelection:true) {result in switch result {case .success(let urls):Task {for url in urls {await library.importFile(url,folder:folder?.id)}};case .failure(let e):library.error=e.localizedDescription} }
        .onChange(of:photo) {_,item in guard let item else{return};Task {do {if let data=try await item.loadTransferable(type:Data.self) {await library.importPhoto(data,folder:folder?.id)}} catch {library.error=error.localizedDescription};photo=nil} }
        .sheet(item:$preview) {d in NavigationStack {if let url=library.storage?.original(d) {PreviewView(document:d,url:url).navigationTitle(d.name).navigationBarTitleDisplayMode(.inline).toolbar {ToolbarItem(placement:.topBarLeading){Button("Done"){preview=nil}};ToolbarItem(placement:.topBarTrailing){Button("Send",systemImage:"applewatch"){Task{await library.send(d)}}.disabled(library.busy)}}}} }
        .alert("Rename document",isPresented:Binding(get:{rename != nil},set:{if !$0 {rename=nil}})) {TextField("Name",text:$text);Button("Save"){if let d=rename {library.rename(d,text)};rename=nil};Button("Cancel",role:.cancel){rename=nil}}
        .alert("New folder",isPresented:$addingFolder){TextField("Name",text:$text);Button("Create"){library.addFolder(text)};Button("Cancel",role:.cancel){}}
    }
}
struct PreviewView: View {
    let document: Document; let url: URL
    var body: some View { if document.ext == "pdf" {PDFPreview(url:url)} else if let img=UIImage(contentsOfFile:url.path) {ScrollView([.horizontal,.vertical]){Image(uiImage:img).resizable().scaledToFit().containerRelativeFrame(.horizontal)}} else {ContentUnavailableView("Cannot open image",systemImage:"exclamationmark.triangle")} }
}
struct PDFPreview: UIViewRepresentable {
    let url: URL
    func makeUIView(context:Context)->PDFView {let v=PDFView();v.autoScales=true;v.document=PDFDocument(url:url);return v}
    func updateUIView(_ uiView:PDFView,context:Context){}
}
struct WatchManager: View {
    @EnvironmentObject var library: Library
    var body: some View {List { Section {Label(library.connection.ready ? "Watch connected":"Waiting for paired Watch",systemImage:"applewatch").foregroundStyle(library.connection.ready ? NeptuneTheme.blue:Color.secondary); Button("Refresh & retry") {library.flush(); _ = library.connection.info(["kind":"inventoryRequest"])} }; Section("Transfers") {if library.state.pending.isEmpty {Text("No pending transfers").foregroundStyle(.secondary)}; ForEach(library.state.pending) {d in VStack(alignment:.leading){Text(d.name);ProgressView(value:library.connection.progress[d.id] ?? 0);Text(library.status[d.id] ?? "Queued").font(.caption)}.swipeActions {Button("Cancel",role:.destructive){library.removeWatch(d)}}} };Section("Stored on Watch") {if library.state.watch.isEmpty {Text("No confirmed documents").foregroundStyle(.secondary)};ForEach(library.state.watch){d in HStack {Text(d.name);Spacer();Text("\(d.pages) p.").foregroundStyle(.secondary)}.swipeActions {Button("Remove",role:.destructive){library.removeWatch(d)}}} } }.navigationTitle("Apple Watch") }
}
struct SettingsView: View {
    @EnvironmentObject var library: Library
    var body: some View {Form {Section("Privacy gestures") {Toggle("Wrist shake",isOn:$library.state.settings.shake);Toggle("Rotate away",isOn:$library.state.settings.rotation);Toggle("Hide when wrist lowers",isOn:$library.state.settings.hideOnWristDown);Slider(value:$library.state.settings.sensitivity,in:0...1){Text("Sensitivity")};Text("Sensitivity: \(Int(library.state.settings.sensitivity*100))%").font(.caption);Toggle("Haptic feedback",isOn:$library.state.settings.haptics);Picker("Auto-hide",selection:$library.state.settings.inactivity){Text("Off").tag(0);ForEach([10,15,30,60,120,300],id:\.self){Text("\($0) seconds").tag($0)}}};Section("Privacy & storage"){Label("No account or servers",systemImage:"lock.shield");Text("The privacy clock appears inside Neptune only. watchOS controls background execution and the system display.").font(.footnote).foregroundStyle(.secondary)} }.navigationTitle("Settings").onChange(of:library.state.settings){_,_ in library.settingsChanged()} }
}
