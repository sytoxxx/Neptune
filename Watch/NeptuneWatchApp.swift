import SwiftUI
import ImageIO

@main struct NeptuneWatchApp:App {
    @StateObject private var library=WatchLibrary()
    var body:some Scene {WindowGroup {WatchHome().environmentObject(library).preferredColorScheme(.dark)}}
}
struct WatchHome:View {
    @EnvironmentObject var library:WatchLibrary
    @AppStorage("watchOnboarded") private var onboarded=false
    var body:some View {
        NavigationStack {
            if !onboarded {VStack(spacing:8){Image(systemName:"globe.americas.fill").font(.largeTitle).foregroundStyle(NeptuneTheme.blue);Text("Neptune").font(.title2.bold());Text("Send documents from your iPhone. Read offline.").font(.caption).multilineTextAlignment(.center);Button("Continue"){onboarded=true}}.padding()}
            else {List {if library.state.documents.isEmpty {VStack(spacing:8){Image(systemName:"applewatch").foregroundStyle(NeptuneTheme.blue).font(.title);Text("No documents").font(.headline);Text("Send a file from Neptune on iPhone.").font(.caption).foregroundStyle(.secondary)}};ForEach(library.state.documents){d in NavigationLink {DocumentViewer(document:d)} label:{VStack(alignment:.leading){Text(d.name).font(.headline).lineLimit(2);Text("\(d.pages) page(s)").font(.caption2).foregroundStyle(.secondary)}}.swipeActions {Button(role:.destructive){library.remove(d.id,revision:d.revision)} label:{Image(systemName:"trash")}}};NavigationLink("Privacy settings"){WatchSettings()}}.navigationTitle("Neptune")}
        }.tint(NeptuneTheme.blue).alert("Neptune",isPresented:Binding(get:{library.error != nil},set:{if !$0 {library.error=nil}})){Button("OK"){library.error=nil}} message:{Text(library.error ?? "")}
    }
}
struct WatchSettings:View {
    @EnvironmentObject var library:WatchLibrary
    var body:some View {Form {Toggle("Shake",isOn:$library.state.settings.shake);Toggle("Rotate away",isOn:$library.state.settings.rotation);Toggle("Wrist down",isOn:$library.state.settings.hideOnWristDown);Toggle("Haptics",isOn:$library.state.settings.haptics);Slider(value:$library.state.settings.sensitivity,in:0...1);Picker("Auto-hide",selection:$library.state.settings.inactivity){Text("Off").tag(0);ForEach([10,15,30,60,120,300],id:\.self){Text("\($0)s").tag($0)}}}.navigationTitle("Privacy").onChange(of:library.state.settings){_,_ in library.save()}}
}
struct DocumentViewer:View {
    @EnvironmentObject var library:WatchLibrary
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.dismiss) private var dismiss
    @StateObject private var privacy=PrivacyController()
    let document:Document
    @State private var manifest:Manifest?
    @State private var position=Position()
    @State private var drag=CGSize.zero
    @State private var controls=true
    @State private var adjustments=false
    @AppStorage("viewerBrightness") private var brightness=0.0
    @AppStorage("viewerContrast") private var contrast=1.0
    var body:some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if privacy.hidden || dimmed || phase != .active {clock}
                else if let manifest,manifest.pages.indices.contains(position.page),let storage=library.storage {
                    let page=manifest.pages[position.page]
                    let fit=min(geo.size.width/CGFloat(page.width),geo.size.height/CGFloat(page.height))
                    let scale=fit*CGFloat(position.zoom)
                    let offset=clamped(CGSize(width:CGFloat(position.x)+drag.width,height:CGFloat(position.y)+drag.height),page:page,scale:scale,viewport:geo.size)
                    TilePage(page:page,index:position.page,directory:storage.directory(document.id),scale:scale,offset:offset,viewport:geo.size).id(position.page).brightness(brightness).contrast(contrast)
                        .contentShape(Rectangle()).gesture(DragGesture().onChanged{value in drag=value.translation;privacy.touch()}.onEnded{value in let p=clamped(CGSize(width:CGFloat(position.x)+value.translation.width,height:CGFloat(position.y)+value.translation.height),page:page,scale:scale,viewport:geo.size);position.x=Double(p.width);position.y=Double(p.height);drag = .zero;persist()})
                        .onTapGesture(count:2){position.zoom=position.zoom>1.5 ? 1:3;position.x=0;position.y=0;privacy.touch();persist()}
                        .onTapGesture {withAnimation(.easeInOut(duration:0.18)){controls.toggle()};privacy.touch()}
                        .focusable().digitalCrownRotation($position.zoom,from:1,through:8,by:0.1,sensitivity:.low,isContinuous:false,isHapticFeedbackEnabled:false)
                    if controls {VStack {HStack{Button {persist();dismiss()} label:{Image(systemName:"chevron.left")};Spacer();Button {privacy.hide()} label:{Image(systemName:"lock.fill")};Button {adjustments=true;privacy.touch()} label:{Image(systemName:"slider.horizontal.3")}};Spacer();HStack{Button {changePage(-1)} label:{Image(systemName:"chevron.left")}.disabled(position.page==0);Spacer();Text("\(position.page+1)/\(manifest.pages.count)").font(.caption2.monospacedDigit());Spacer();Button {changePage(1)} label:{Image(systemName:"chevron.right")}.disabled(position.page+1>=manifest.pages.count)}}.buttonStyle(.bordered).padding(4)}
                } else {Text("Document unavailable").font(.caption)}
            }.clipped()
        }.navigationBarBackButtonHidden(true).toolbar(.hidden)
        .onAppear {manifest=library.manifest(document.id);position=library.state.positions[document.id.uuidString] ?? Position();if let manifest,!manifest.pages.indices.contains(position.page){position=Position()};position.zoom=min(8,max(1,position.zoom));privacy.start(library.state.settings)}
        .onDisappear {persist();privacy.stop()}
        .onChange(of:position.zoom){_,_ in privacy.touch();persist()}
        .onChange(of:dimmed){_,value in if value && library.state.settings.hideOnWristDown {persist();privacy.hide()}}
        .onChange(of:phase){_,value in if value != .active {persist();privacy.hide()} }
        .onChange(of:privacy.hidden){_,hidden in if hidden {adjustments=false;persist()} }
        .onChange(of:library.state.documents){_,docs in if !docs.contains(where:{$0.id==document.id && $0.revision==document.revision}){dismiss()} }
        .sheet(isPresented:$adjustments){Form {Text("Image adjustments").font(.headline);Text("Brightness").font(.caption);Slider(value:$brightness,in:-0.5...0.3);Text("Contrast").font(.caption);Slider(value:$contrast,in:0.7...1.8);Button("Done"){adjustments=false;privacy.touch()}}}
    }
    var clock:some View {VStack(spacing:9){TimelineView(.periodic(from:.now,by:60)){context in Text(context.date,style:.time).font(.system(size:36,weight:.light,design:.rounded)).monospacedDigit()};Text("NEPTUNE · PRIVATE").font(.system(size:9,weight:.medium,design:.monospaced)).foregroundStyle(NeptuneTheme.blue);if phase == .active && !dimmed {Button("Resume document"){privacy.restore(library.state.settings)}.font(.caption2).buttonStyle(.bordered);Button("Library"){dismiss()}.font(.caption2).buttonStyle(.plain)}}.frame(maxWidth:.infinity,maxHeight:.infinity).background(.black)}
    func persist(){if library.state.documents.contains(where:{$0.id==document.id}) {library.remember(document.id,position)}}
    func changePage(_ step:Int){guard let manifest,manifest.pages.indices.contains(position.page+step) else{return};position=Position(page:position.page+step);privacy.touch();persist()}
    func clamped(_ offset:CGSize,page:Page,scale:CGFloat,viewport:CGSize)->CGSize {let x=max(0,(CGFloat(page.width)*scale-viewport.width)/2),y=max(0,(CGFloat(page.height)*scale-viewport.height)/2);return CGSize(width:min(x,max(-x,offset.width)),height:min(y,max(-y,offset.height)))}
}
struct TilePage:View {
    let page:Page;let index:Int;let directory:URL;let scale:CGFloat;let offset:CGSize;let viewport:CGSize
    var body:some View {
        let origin=CGPoint(x:(viewport.width-CGFloat(page.width)*scale)/2+offset.width,y:(viewport.height-CGFloat(page.height)*scale)/2+offset.height)
        ZStack(alignment:.topLeading) {
            ForEach(0..<(page.rows*page.columns),id:\.self){i in
                let row=i/page.columns,col=i%page.columns
                let rect=CGRect(x:origin.x+CGFloat(col*Page.tile)*scale,y:origin.y+CGFloat(row*Page.tile)*scale,width:CGFloat(min(Page.tile,page.width-col*Page.tile))*scale,height:CGFloat(min(Page.tile,page.height-row*Page.tile))*scale)
                if rect.intersects(CGRect(origin:.zero,size:viewport)) {TileImage(url:directory.appendingPathComponent(page.tileName(index,row,col))).frame(width:rect.width,height:rect.height).position(x:rect.midX,y:rect.midY)}
            }
        }.frame(width:viewport.width,height:viewport.height).clipped()
    }
}
struct TileImage:View {
    let url:URL
    @State private var image:CGImage?
    var body:some View {Group {if let image {Image(decorative:image,scale:1).resizable()} else {Color.white.overlay(ProgressView())}}.task(id:url){image=nil;let file=url;image=await Task.detached(priority:.userInitiated){guard let src=CGImageSourceCreateWithURL(file as CFURL,nil) else{return nil as CGImage?};return CGImageSourceCreateImageAtIndex(src,0,nil)}.value}}
}
