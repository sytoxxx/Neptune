import SwiftUI

@main struct NeptuneWatchApp: App {
    @StateObject private var library = WatchLibrary()

    var body: some Scene {
        WindowGroup {
            WatchHome()
                .environmentObject(library)
                .preferredColorScheme(.dark)
                .tint(NeptuneColor.ocean)
        }
    }
}

struct WatchHome: View {
    @EnvironmentObject var library: WatchLibrary
    @AppStorage("watchOnboarded") private var onboarded = false

    var body: some View {
        NavigationStack {
            Group {
                if !onboarded {
                    WatchOnboarding { onboarded = true }
                } else {
                    documentList
                }
            }
            .containerBackground(NeptuneColor.deep.gradient, for: .navigation)
        }
        .alert("Neptune", isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.error = nil } })) {
            Button("OK") { library.error = nil }
        } message: {
            Text(library.error ?? "")
        }
    }

    private var documentList: some View {
        List {
            if library.state.documents.isEmpty {
                VStack(spacing: Space.xs) {
                    NeptuneMark(size: 32)
                    Text("No documents").font(.headline)
                    Text("Send a document from Neptune on your iPhone.")
                        .font(.footnote)
                        .foregroundStyle(NeptuneColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                    .listRowBackground(Color.clear)
            } else {
                ForEach(library.state.documents) { d in
                    NavigationLink { DocumentViewer(document: d) } label: {
                        WatchDocumentRow(document: d, position: library.state.positions[d.id.uuidString])
                    }
                    .listRowBackground(RoundedRectangle(cornerRadius: Radius.md, style: .continuous).fill(NeptuneColor.surface))
                    .swipeActions {
                        Button(role: .destructive) { library.remove(d.id, revision: d.revision) } label: {
                            Label("Remove", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Neptune")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { WatchSettings() } label: {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(NeptuneColor.textPrimary)
                }
                .accessibilityLabel("Privacy settings")
            }
        }
    }
}

struct WatchDocumentRow: View {
    let document: Document
    let position: Position?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xxs + 2) {
            HStack(spacing: Space.xs) {
                Image(systemName: document.ext == "pdf" ? "doc.text.fill" : "photo.fill")
                    .font(.footnote)
                    .foregroundStyle(NeptuneColor.ocean)
                Text(document.name)
                    .font(.headline)
                    .foregroundStyle(NeptuneColor.textPrimary)
                    .lineLimit(2)
            }
            Text(detail)
                .font(.caption2)
                .foregroundStyle(NeptuneColor.textSecondary)
            if document.pages > 1, let position, position.page > 0 {
                ProgressView(value: Double(position.page + 1), total: Double(document.pages))
                    .tint(NeptuneColor.ocean)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Space.xxs)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        let pages = "\(document.pages) \(document.pages == 1 ? "page" : "pages")"
        if document.pages > 1, let position, position.page > 0 { return "Page \(position.page + 1) of \(document.pages)" }
        return pages
    }
}

struct WatchOnboarding: View {
    let finish: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: Space.sm) {
                NeptuneMark(size: 64)
                Text("Neptune")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
                Text("Your information. Within reach.")
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.oceanSoft)
                    .multilineTextAlignment(.center)
                Text("Send documents from Neptune on iPhone. They stay on your Watch for offline reading.")
                    .font(.caption2)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Continue", action: finish)
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Space.xxs)
            }
            .padding(.horizontal, Space.xxs)
        }
    }
}

struct WatchSettings: View {
    @EnvironmentObject var library: WatchLibrary

    var body: some View {
        Form {
            Section {
                Toggle("Shake", isOn: $library.state.settings.shake)
                Toggle("Turn away", isOn: $library.state.settings.rotation)
                Toggle("Wrist down", isOn: $library.state.settings.hideOnWristDown)
            } header: {
                Text("Hide document")
            }
            Section {
                VStack(alignment: .leading) {
                    Text("Sensitivity").font(.caption2).foregroundStyle(NeptuneColor.textSecondary)
                    Slider(value: $library.state.settings.sensitivity, in: 0...1, step: 0.1)
                        .accessibilityLabel("Gesture sensitivity")
                }
                Picker("Auto-hide", selection: $library.state.settings.inactivity) {
                    Text("Never").tag(0)
                    ForEach([10, 15, 30, 60, 120, 300], id: \.self) { Text($0 < 60 ? "\($0) s" : "\($0 / 60) min").tag($0) }
                }
                Toggle("Haptics", isOn: $library.state.settings.haptics)
            } footer: {
                Text("Settings from your iPhone replace these when they sync.")
            }
        }
        .navigationTitle("Privacy")
        .onChange(of: library.state.settings) { _, _ in library.save() }
    }
}
