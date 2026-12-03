import SwiftUI
import PDFKit
import ImageIO

struct DocumentDetailView: View {
    @EnvironmentObject var library: Library
    @Environment(\.dismiss) private var dismiss
    let documentID: UUID

    @State private var renaming = false
    @State private var confirmingDelete = false
    @State private var text = ""

    private var document: Document? { library.state.documents.first { $0.id == documentID } }

    var body: some View {
        Group {
            if let document, let url = library.storage?.original(document) {
                content(document, url: url)
            } else {
                EmptyStateView(systemImage: "doc.questionmark", title: "Document unavailable",
                               message: "It may have been deleted from this iPhone.")
                    .frame(maxHeight: .infinity)
            }
        }
        .background { NeptuneColor.deep.ignoresSafeArea() }
    }

    private func content(_ document: Document, url: URL) -> some View {
        DocumentPreview(document: document, url: url)
            .ignoresSafeArea(edges: .bottom)
            .safeAreaInset(edge: .bottom) { sendBar(document) }
            .navigationTitle(document.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Rename", systemImage: "pencil") { text = document.name; renaming = true }
                        Menu("Move to", systemImage: "folder") {
                            Button("Library") { library.move(document, nil) }
                            ForEach(library.state.folders) { f in Button(f.name) { library.move(document, f.id) } }
                        }
                        if library.phase(for: document).isOnWatch {
                            Button("Remove from Apple Watch", systemImage: "applewatch.slash") { library.removeWatch(document) }
                        }
                        Divider()
                        Button("Delete from iPhone", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("More actions")
                }
            }
            .alert("Rename document", isPresented: $renaming) {
                TextField("Name", text: $text)
                Button("Save") { library.rename(document, text) }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog("Delete “\(document.name)” from this iPhone?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { library.delete(document); dismiss() }
            } message: {
                Text("A copy already on your Apple Watch stays there until you remove it.")
            }
    }

    private func sendBar(_ document: Document) -> some View {
        let phase = library.phase(for: document)
        return HStack(spacing: Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(for: phase))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                Text(subtitle(for: phase))
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: Space.xs)
            if case .inFlight(.rejected, _) = phase {
                Button("Retry") { library.retryTransfer(document) }
                    .accessibilityLabel("Retry transfer to Apple Watch")
            } else if case .inFlight(_, let progress) = phase {
                ProgressRing(progress: progress).frame(width: 28, height: 28)
            } else {
                Button {
                    Task { await library.send(document) }
                } label: {
                    Label(phase.isOnWatch ? "Resend" : "Send", systemImage: "applewatch")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, Space.md)
                        .padding(.vertical, Space.xs + 2)
                        .background { Capsule().fill(NeptuneColor.ocean) }
                }
                .disabled(library.busy || library.connection.link == .unsupported)
                .accessibilityHint("Prepares this document and sends it to your Apple Watch")
            }
        }
        .padding(.leading, Space.md + 2)
        .padding(.trailing, Space.sm)
        .padding(.vertical, Space.sm)
        .neptuneGlass(cornerRadius: Radius.xl)
        .padding(.horizontal, Space.md)
        .padding(.bottom, Space.xs)
        .accessibilityElement(children: .contain)
    }

    private func title(for phase: SyncPhase) -> String {
        switch phase {
        case .local: return "Only on iPhone"
        case .inFlight(let status, _): return status.label
        case .onWatch(let current): return current ? "On Apple Watch" : "Older version on Watch"
        }
    }

    private func subtitle(for phase: SyncPhase) -> String {
        switch phase {
        case .local:
            return library.connection.ready ? "Send it to read offline on your wrist." : linkHint
        case .inFlight:
            return "watchOS delivers files in the background. Keep your Watch nearby."
        case .onWatch(let current):
            return current ? "Available offline on your Watch." : "Resend to update the Watch copy."
        }
    }

    private var linkHint: String {
        switch library.connection.link {
        case .notPaired: return "No Apple Watch is paired with this iPhone."
        case .appNotInstalled: return "Install Neptune on your Apple Watch first."
        case .unsupported: return "Apple Watch isn't supported on this device."
        default: return "Will send when your Apple Watch connects."
        }
    }
}

/// PDFKit for PDFs; a zoomable image view for photos.
struct DocumentPreview: View {
    let document: Document
    let url: URL

    var body: some View {
        if document.ext == "pdf" {
            PDFPreview(url: url)
        } else {
            ImageDocumentPreview(url: url)
        }
    }
}

private struct ImageDocumentPreview: View {
    let url: URL

    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                ZoomableImage(image: image)
            } else if failed {
                EmptyStateView(systemImage: "exclamationmark.triangle", title: "Can't open this image",
                               message: "The file may be damaged. Try importing another copy.")
            } else {
                ProgressView("Opening image")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: url) {
            image = nil
            failed = false
            let thumbnail = await Task.detached(priority: .userInitiated) { [url] in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, [
                    kCGImageSourceShouldCache: false
                ] as CFDictionary) else { return nil as CGImage? }
                return CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: 3072
                ] as CFDictionary)
            }.value
            guard !Task.isCancelled else { return }
            if let thumbnail { image = UIImage(cgImage: thumbnail) }
            else { failed = true }
        }
    }
}

struct PDFPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageBreakMargins = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        view.backgroundColor = UIColor(NeptuneColor.deep)
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url { uiView.document = PDFDocument(url: url) }
    }
}

/// Image preview with pinch-to-zoom backed by UIScrollView.
struct ZoomableImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.backgroundColor = UIColor(NeptuneColor.deep)
        scroll.maximumZoomScale = 6
        scroll.minimumZoomScale = 1
        scroll.delegate = context.coordinator
        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = "Document image"
        scroll.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            imageView.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
        ])
        context.coordinator.imageView = imageView
        return scroll
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        context.coordinator.imageView?.image = image
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    }
}
