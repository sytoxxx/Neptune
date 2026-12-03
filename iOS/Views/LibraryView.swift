import SwiftUI
import PhotosUI
import QuickLookThumbnailing
import UniformTypeIdentifiers

enum LibrarySort: String, CaseIterable, Identifiable {
    case manual = "Manual", name = "Name", recent = "Recently Added"
    var id: String { rawValue }
}

/// The library root (folder == nil) and folder contents share this screen.
struct DocumentsView: View {
    @EnvironmentObject var library: Library
    let folder: Folder?

    @AppStorage("librarySort") private var sort: LibrarySort = .manual
    @State private var search = ""
    @State private var importing = false
    @State private var pickingPhoto = false
    @State private var photo: PhotosPickerItem?
    @State private var renaming: Document?
    @State private var renamingFolder: Folder?
    @State private var deleting: Document?
    @State private var addingFolder = false
    @State private var text = ""

    private let columns = [GridItem(.flexible(), spacing: Space.md), GridItem(.flexible(), spacing: Space.md)]

    private var documents: [Document] {
        let base: [Document]
        if search.isEmpty {
            base = library.documents(in: folder?.id)
        } else {
            // Search spans the whole library, not only the current folder.
            base = library.state.documents.filter { $0.name.localizedCaseInsensitiveContains(search) }
        }
        switch sort {
        case .manual: return base
        case .name: return base.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .recent: return base.sorted { ($0.importedAt ?? .distantPast) > ($1.importedAt ?? .distantPast) }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                if folder == nil && search.isEmpty { header }
                if folder == nil && search.isEmpty && !library.state.folders.isEmpty { folderStrip }
                documentsSection
            }
            .padding(.horizontal, Space.md)
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { NeptuneBackground() }
        .navigationTitle(folder?.name ?? "Library")
        .searchable(text: $search, prompt: "Search documents")
        .toolbar { toolbar }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .png, .jpeg], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): Task { for url in urls { await library.importFile(url, folder: folder?.id) } }
            case .failure(let e):
                let error = e as NSError
                if error.domain != NSCocoaErrorDomain || error.code != NSUserCancelledError { library.error = e.localizedDescription }
            }
        }
        .photosPicker(isPresented: $pickingPhoto, selection: $photo, matching: .images,
                      preferredItemEncoding: .current)
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                defer { photo = nil }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        library.error = "Photos could not open this image. Try choosing it again or importing an image from Files."
                        return
                    }
                    await library.importPhoto(data, folder: folder?.id)
                } catch { library.error = error.localizedDescription }
            }
        }
        .confirmationDialog("Delete from iPhone?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { document in
            Button("Delete from iPhone", role: .destructive) { library.delete(document) }
        } message: { document in
            Text("Delete “\(document.name)” from this iPhone? The Apple Watch copy is kept.")
        }
        .alert("Rename document", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $text)
            Button("Save") { if let d = renaming { library.rename(d, text) }; renaming = nil }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert("Rename folder", isPresented: Binding(get: { renamingFolder != nil }, set: { if !$0 { renamingFolder = nil } })) {
            TextField("Name", text: $text)
            Button("Save") { if let f = renamingFolder { library.renameFolder(f, text) }; renamingFolder = nil }
            Button("Cancel", role: .cancel) { renamingFolder = nil }
        }
        .alert("New folder", isPresented: $addingFolder) {
            TextField("Name", text: $text)
            Button("Create") { library.addFolder(text) }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: Sections

    private var header: some View {
        let onWatch = library.state.documents.filter { library.phase(for: $0).isOnWatch }.count
        return VStack(alignment: .leading, spacing: Space.xs) {
            Eyebrow(text: "Your information. Within reach.")
            HStack(spacing: Space.md) {
                StatTile(value: library.state.documents.count, label: "Documents", systemImage: "doc.on.doc")
                StatTile(value: onWatch, label: "On Watch", systemImage: "applewatch")
                StatTile(value: library.state.folders.count, label: "Folders", systemImage: "folder")
            }
        }
        .padding(.top, Space.xs)
    }

    private var folderStrip: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Eyebrow(text: "Folders", color: NeptuneColor.textSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.sm) {
                    ForEach(library.state.folders) { f in
                        NavigationLink { DocumentsView(folder: f) } label: {
                            FolderTile(folder: f, count: library.count(in: f))
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Rename", systemImage: "pencil") { text = f.name; renamingFolder = f }
                            Button("Delete Folder", systemImage: "trash", role: .destructive) { library.deleteFolder(f) }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollClipDisabled()
        }
    }

    @ViewBuilder private var documentsSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            if !documents.isEmpty {
                HStack {
                    Eyebrow(text: search.isEmpty ? "Documents" : "Results", color: NeptuneColor.textSecondary)
                    Spacer()
                    Text("\(documents.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(NeptuneColor.textTertiary)
                }
            }
            if documents.isEmpty {
                emptyState
            } else {
                LazyVGrid(columns: columns, spacing: Space.md) {
                    ForEach(documents) { d in
                        NavigationLink { DocumentDetailView(documentID: d.id) } label: {
                            DocumentCard(document: d, phase: library.phase(for: d), url: library.storage?.original(d))
                        }
                        .buttonStyle(CardButtonStyle())
                        .contextMenu { menu(for: d) }
                        .draggable(d.id.uuidString)
                        .dropDestination(for: String.self) { items, _ in
                            guard sort == .manual, search.isEmpty, let raw = items.first, let id = UUID(uuidString: raw) else { return false }
                            library.move(id, before: d.id, in: folder?.id)
                            return true
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var emptyState: some View {
        if !search.isEmpty {
            EmptyStateView(systemImage: "magnifyingglass", title: "No results", message: "No documents match “\(search)”.")
        } else {
            EmptyStateView(systemImage: folder == nil ? nil : "folder",
                           title: folder == nil ? "Your library is empty" : "This folder is empty",
                           message: "Import a PDF or image. Neptune prepares it for your Apple Watch and keeps it on your devices.") {
                Menu {
                    importMenuItems
                } label: {
                    Label("Import Document", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, Space.lg)
                        .padding(.vertical, Space.sm + 2)
                        .background { Capsule().fill(NeptuneColor.ocean) }
                }
            }
            .padding(.top, Space.xl)
        }
    }

    // MARK: Menus

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Picker("Sort", selection: $sort) {
                    ForEach(LibrarySort.allCases) { Text($0.rawValue).tag($0) }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
            }
            .accessibilityLabel("Sort documents")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu { importMenuItems } label: { Image(systemName: "plus") }
                .accessibilityLabel("Add")
                .disabled(library.busy)
        }
    }

    @ViewBuilder private var importMenuItems: some View {
        Button("Import from Files", systemImage: "folder") { importing = true }
        Button("Import Photo", systemImage: "photo") { pickingPhoto = true }
        if folder == nil {
            Divider()
            Button("New Folder", systemImage: "folder.badge.plus") { text = ""; addingFolder = true }
        }
    }

    @ViewBuilder private func menu(for d: Document) -> some View {
        Button("Send to Apple Watch", systemImage: "applewatch") { Task { await library.send(d) } }
            .disabled(library.busy)
        Button("Rename", systemImage: "pencil") { text = d.name; renaming = d }
        Menu("Move to", systemImage: "folder") {
            Button("Library") { library.move(d, nil) }
            ForEach(library.state.folders) { f in Button(f.name) { library.move(d, f.id) } }
        }
        Divider()
        Button("Delete from iPhone", systemImage: "trash", role: .destructive) { deleting = d }
    }
}

// MARK: - Components

struct StatTile: View {
    let value: Int
    let label: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(NeptuneColor.oceanSoft)
                .frame(height: 20, alignment: .leading)  // symbols differ in height; keep tiles equal
            Text("\(value)")
                .font(.title2.weight(.semibold).monospacedDigit())
                .foregroundStyle(NeptuneColor.textPrimary)
                .contentTransition(.numericText())
            Text(label)
                .font(.caption)
                .foregroundStyle(NeptuneColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.sm + 2)
        .neptuneSurface(radius: Radius.md)
        .accessibilityElement(children: .combine)
    }
}

struct FolderTile: View {
    let folder: Folder
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Image(systemName: "folder.fill")
                .font(.title3)
                .foregroundStyle(NeptuneColor.ocean)
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                    .lineLimit(1)
                Text(count == 1 ? "1 document" : "\(count) documents")
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
            }
        }
        .frame(width: 140, alignment: .leading)
        .padding(Space.sm + 2)
        .neptuneSurface(radius: Radius.md)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the folder")
    }
}

struct DocumentCard: View {
    let document: Document
    let phase: SyncPhase
    let url: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Color.clear
                .aspectRatio(3 / 4, contentMode: .fit)
                .overlay { DocumentThumbnail(url: url, isPDF: document.ext == "pdf") }
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                .overlay(alignment: .topTrailing) { SyncBadge(phase: phase).padding(Space.xs) }
            VStack(alignment: .leading, spacing: 3) {
                Text(document.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                Text(meta)
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, Space.xxs)
        }
        .padding(Space.xs + 2)
        .neptuneSurface(radius: Radius.lg)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(document.name), \(meta), \(phaseDescription)")
    }

    private var meta: String {
        let kind = document.ext == "pdf" ? "PDF" : "Image"
        if document.ext == "pdf" { return "\(kind) · \(document.pages) \(document.pages == 1 ? "page" : "pages")" }
        return kind
    }

    private var phaseDescription: String {
        switch phase {
        case .local: return "on iPhone only"
        case .inFlight(let s, _): return s.label
        case .onWatch(let current): return current ? "on Apple Watch" : "older version on Apple Watch"
        }
    }
}

/// Small corner badge showing a document's Watch state on its card.
struct SyncBadge: View {
    let phase: SyncPhase

    var body: some View {
        switch phase {
        case .local:
            EmptyView()
        case .inFlight(_, let progress):
            ProgressRing(progress: progress, lineWidth: 2.5)
                .frame(width: 16, height: 16)
                .padding(6)
                .neptuneGlassCapsule()
        case .onWatch(let current):
            Image(systemName: current ? "applewatch" : "applewatch.radiowaves.left.and.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(current ? NeptuneColor.success : NeptuneColor.warning)
                .padding(6)
                .neptuneGlassCapsule()
        }
    }
}

/// Page-one thumbnail generated by Quick Look, cached in memory.
struct DocumentThumbnail: View {
    let url: URL?
    let isPDF: Bool
    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            NeptuneColor.surfaceRaised
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .transition(.opacity)
            } else {
                Image(systemName: isPDF ? "doc.text" : "photo")
                    .font(.title)
                    .foregroundStyle(NeptuneColor.textTertiary)
            }
        }
        .task(id: url) {
            guard let url else { return }
            image = await ThumbnailCache.shared.thumbnail(for: url, scale: displayScale)
        }
    }
}

@MainActor final class ThumbnailCache {
    static let shared = ThumbnailCache()
    private let cache = NSCache<NSURL, UIImage>()

    func thumbnail(for url: URL, scale: CGFloat) async -> UIImage? {
        if let hit = cache.object(forKey: url as NSURL) { return hit }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 240, height: 320), scale: scale, representationTypes: .thumbnail)
        guard let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else { return nil }
        cache.setObject(rep.uiImage, forKey: url as NSURL)
        return rep.uiImage
    }

    func invalidate(_ url: URL) { cache.removeObject(forKey: url as NSURL) }
}

/// Subtle press feedback for cards.
struct CardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(NeptuneMotion.adaptive(reduceMotion, NeptuneMotion.quick), value: configuration.isPressed)
    }
}
