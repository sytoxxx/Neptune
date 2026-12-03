import SwiftUI
import ImageIO

/// Tiled document reader. Only tiles intersecting the viewport are decoded, so memory stays
/// bounded regardless of page count. Digital Crown zooms (1–8×), drag pans, double-tap toggles
/// 3× zoom, single tap shows or hides the controls.
struct DocumentViewer: View {
    @EnvironmentObject var library: WatchLibrary
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var privacy = PrivacyController()
    let document: Document

    @State private var manifest: Manifest?
    @State private var position = Position()
    @GestureState private var drag = CGSize.zero
    @State private var pendingSave: Task<Void, Never>?
    @State private var controls = true
    @State private var adjustments = false
    @AppStorage("viewerBrightness") private var brightness = 0.0
    @AppStorage("viewerContrast") private var contrast = 1.0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                NeptuneColor.abyss
                // The document is never drawn while hidden, dimmed (Always On) or inactive.
                if privacy.hidden || dimmed || phase != .active {
                    PrivacyClock(canResume: phase == .active && !dimmed,
                                 resume: { privacy.restore(library.state.settings) },
                                 close: { dismiss() })
                } else if let manifest, manifest.pages.indices.contains(position.page), let storage = library.storage {
                    page(manifest: manifest, directory: library.directory(for: document) ?? storage.directory(document.id), viewport: geo.size)
                    if controls { controlsOverlay(pageCount: manifest.pages.count) }
                } else {
                    EmptyStateView(systemImage: "exclamationmark.triangle", title: "Unavailable",
                                   message: "Send this document again from your iPhone.")
                }
            }
            .clipped()
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden)
        .onAppear {
            manifest = library.manifest(document.id)
            position = library.state.positions[document.id.uuidString] ?? Position()
            if let manifest, !manifest.pages.indices.contains(position.page) { position = Position() }
            position.zoom = min(8, max(1, position.zoom))
            privacy.start(library.state.settings)
        }
        .onDisappear { persist(); privacy.stop() }
        .onChange(of: position.zoom) { _, _ in
            privacy.touch()
            pendingSave?.cancel()
            pendingSave = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                persist()
            }
        }
        .onChange(of: dimmed) { _, value in if value && library.state.settings.hideOnWristDown { persist(); privacy.hide() } }
        .onChange(of: phase) { _, value in if value != .active { persist(); privacy.hide() } }
        .onChange(of: privacy.hidden) { _, hidden in if hidden { adjustments = false; persist() } }
        .onChange(of: library.state.documents) { _, docs in
            if !docs.contains(where: { $0.id == document.id && $0.revision == document.revision }) { dismiss() }
        }
        .sheet(isPresented: $adjustments) { adjustmentsSheet }
    }

    // MARK: Page

    private func page(manifest: Manifest, directory: URL, viewport: CGSize) -> some View {
        let page = manifest.pages[position.page]
        let fit = min(viewport.width / CGFloat(page.width), viewport.height / CGFloat(page.height))
        let scale = fit * CGFloat(position.zoom)
        let offset = clamped(CGSize(width: CGFloat(position.x) + drag.width, height: CGFloat(position.y) + drag.height),
                             page: page, scale: scale, viewport: viewport)
        return TilePage(page: page, index: position.page, directory: directory, scale: scale, offset: offset, viewport: viewport)
            .id(position.page)
            .brightness(brightness)
            .contrast(contrast)
            .contentShape(Rectangle())
            .gesture(DragGesture()
                .updating($drag) { value, offset, _ in offset = value.translation }
                .onChanged { _ in privacy.touch() }
                .onEnded { value in
                    let p = clamped(CGSize(width: CGFloat(position.x) + value.translation.width,
                                           height: CGFloat(position.y) + value.translation.height),
                                    page: page, scale: scale, viewport: viewport)
                    position.x = Double(p.width); position.y = Double(p.height)
                    persist()
                })
            .onTapGesture(count: 2) {
                toggleZoom()
            }
            .onTapGesture {
                withAnimation(NeptuneMotion.adaptive(reduceMotion, NeptuneMotion.quick)) { controls.toggle() }
                privacy.touch()
            }
            .focusable()
            .digitalCrownRotation($position.zoom, from: 1, through: 8, by: 0.1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
            .accessibilityElement()
            .accessibilityLabel("\(document.name), page \(position.page + 1) of \(manifest.pages.count)")
            .accessibilityHint("Turn the Digital Crown to zoom.")
            .accessibilityAction(named: position.zoom > 1.5 ? "Zoom out" : "Zoom in") { toggleZoom() }
            .accessibilityAction(named: "Next page") { changePage(1) }
            .accessibilityAction(named: "Previous page") { changePage(-1) }
    }

    // MARK: Controls

    private func controlsOverlay(pageCount: Int) -> some View {
        VStack {
            HStack {
                ViewerButton(systemImage: "chevron.backward", label: "Close document") { persist(); dismiss() }
                Spacer()
                ViewerButton(systemImage: "eye.slash.fill", label: "Hide document") { privacy.hide() }
                ViewerButton(systemImage: "circle.lefthalf.filled", label: "Brightness and contrast") { adjustments = true; privacy.touch() }
            }
            Spacer()
            if pageCount > 1 {
                HStack(spacing: Space.xs) {
                    ViewerButton(systemImage: "chevron.left", label: "Previous page") { changePage(-1) }
                        .disabled(position.page == 0)
                        .opacity(position.page == 0 ? 0.4 : 1)
                    Spacer(minLength: 0)
                    Text("\(position.page + 1) / \(pageCount)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(NeptuneColor.textPrimary)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, Space.xs)
                        .padding(.vertical, Space.xxs + 1)
                        .neptuneGlassCapsule(tint: NeptuneColor.viewerControl)
                        .accessibilityLabel("Page \(position.page + 1) of \(pageCount)")
                    Spacer(minLength: 0)
                    ViewerButton(systemImage: "chevron.right", label: "Next page") { changePage(1) }
                        .disabled(position.page + 1 >= pageCount)
                        .opacity(position.page + 1 >= pageCount ? 0.4 : 1)
                }
            }
        }
        .padding(.horizontal, Space.xs)
        .padding(.vertical, Space.sm)
        .transition(.opacity)
    }

    private var adjustmentsSheet: some View {
        Form {
            Section {
                VStack(alignment: .leading) {
                    Label("Brightness", systemImage: "sun.max").font(.caption2)
                    Slider(value: $brightness, in: -0.5...0.3).accessibilityLabel("Brightness")
                }
                VStack(alignment: .leading) {
                    Label("Contrast", systemImage: "circle.righthalf.filled").font(.caption2)
                    Slider(value: $contrast, in: 0.7...1.8).accessibilityLabel("Contrast")
                }
                Button("Reset") { brightness = 0; contrast = 1 }
                Button("Done") { adjustments = false }
            } footer: {
                Text("Adjusts the page image, not the display.")
            }
        }
        .navigationTitle("Adjust")
        .onChange(of: brightness) { _, _ in privacy.touch() }
        .onChange(of: contrast) { _, _ in privacy.touch() }
        .onDisappear { privacy.touch() }
    }

    // MARK: Helpers

    private func toggleZoom() {
        withAnimation(NeptuneMotion.adaptive(reduceMotion)) {
            position.zoom = position.zoom > 1.5 ? 1 : 3
            position.x = 0
            position.y = 0
        }
        privacy.touch()
        persist()
    }

    private func persist() {
        pendingSave?.cancel()
        pendingSave = nil
        if library.state.documents.contains(where: { $0.id == document.id && $0.revision == document.revision }) { library.remember(document.id, position) }
    }

    private func changePage(_ step: Int) {
        guard let manifest, manifest.pages.indices.contains(position.page + step) else { return }
        position = Position(page: position.page + step)
        privacy.touch(); persist()
    }

    private func clamped(_ offset: CGSize, page: Page, scale: CGFloat, viewport: CGSize) -> CGSize {
        let x = max(0, (CGFloat(page.width) * scale - viewport.width) / 2)
        let y = max(0, (CGFloat(page.height) * scale - viewport.height) / 2)
        return CGSize(width: min(x, max(-x, offset.width)), height: min(y, max(-y, offset.height)))
    }
}

/// Round glass control used on top of the page.
struct ViewerButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(NeptuneFont.watchControl)
                .foregroundStyle(NeptuneColor.textPrimary)
                .frame(width: Space.xl, height: Space.xl)
                .neptuneGlassCapsule(tint: NeptuneColor.viewerControl, interactive: true)
                .frame(width: Space.touchTarget, height: Space.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// What the viewer shows instead of the document while privacy is engaged.
struct PrivacyClock: View {
    let canResume: Bool
    let resume: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: Space.xs) {
            NeptuneMark(size: 28)
            TimelineView(.everyMinute) { context in
                Text(context.date, style: .time)
                    .font(NeptuneFont.display(38))
                    .foregroundStyle(NeptuneColor.textPrimary)
            }
            Eyebrow(text: "Hidden")
            if canResume {
                Button("Show Document", action: resume)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Space.xxs)
                Button("Library", action: close)
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Space.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NeptuneColor.abyss)
    }
}

struct TilePage: View {
    @Environment(\.displayScale) private var displayScale
    let page: Page
    let index: Int
    let directory: URL
    let scale: CGFloat
    let offset: CGSize
    let viewport: CGSize

    var body: some View {
        let origin = CGPoint(x: (viewport.width - CGFloat(page.width) * scale) / 2 + offset.width,
                             y: (viewport.height - CGFloat(page.height) * scale) / 2 + offset.height)
        ZStack(alignment: .topLeading) {
            ForEach(0..<(page.rows * page.columns), id: \.self) { i in
                let row = i / page.columns, col = i % page.columns
                let rect = CGRect(x: origin.x + CGFloat(col * Page.tile) * scale,
                                  y: origin.y + CGFloat(row * Page.tile) * scale,
                                  width: CGFloat(min(Page.tile, page.width - col * Page.tile)) * scale,
                                  height: CGFloat(min(Page.tile, page.height - row * Page.tile)) * scale)
                if rect.intersects(CGRect(origin: .zero, size: viewport)) {
                    TileImage(request: TileRequest(url: directory.appendingPathComponent(page.tileName(index, row, col)),
                                                  displayPixels: max(rect.width, rect.height) * displayScale))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
        .frame(width: viewport.width, height: viewport.height)
        .clipped()
    }
}

private struct TileImage: View {
    let request: TileRequest
    @State private var image: CGImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable()
            } else if failed {
                Image(systemName: "exclamationmark.triangle")
                    .accessibilityLabel("Unreadable tile")
            } else {
                NeptuneColor.paperLoading
            }
        }
        .task(id: request) {
            let decoded = await TileCache.shared.image(for: request)
            guard !Task.isCancelled else { return }
            image = decoded
            failed = decoded == nil
        }
    }
}
