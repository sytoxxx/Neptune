import SwiftUI

@main struct NeptuneApp: App {
    @StateObject private var library = Library()
    @StateObject private var lock = AppLock()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(lock)
                .preferredColorScheme(.dark)
                .tint(NeptuneColor.ocean)
        }
    }
}

enum AppTab: Hashable { case library, watch, settings }

struct RootView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var lock: AppLock
    @AppStorage("onboarded") private var onboarded = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: AppTab = .library

    var body: some View {
        Group {
            if lock.isLocked {
                LockScreen()
            } else if library.storage == nil {
                ContentUnavailableView("Library unavailable", systemImage: "externaldrive.badge.exclamationmark",
                                       description: Text(library.error ?? "Close and reopen Neptune to retry recovery."))
            } else {
                libraryTabs
            }
        }
        .background { SnapshotCover() }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background { lock.lockIfEnabled() }
            if newPhase == .active { library.refreshWatch() }
        }
    }

    private var libraryTabs: some View {
        TabView(selection: $tab) {
            NavigationStack { DocumentsView(folder: nil) }
                .tabItem { Label("Library", systemImage: "square.stack.3d.up") }
                .tag(AppTab.library)
            NavigationStack { WatchSyncView() }
                .tabItem { Label("Watch", systemImage: "applewatch") }
                .tag(AppTab.watch)
                .badge(library.state.pending.count)
            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .overlay(alignment: .bottom) {
            if library.busy {
                BusyBar(message: library.busyMessage)
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(NeptuneMotion.adaptive(reduceMotion), value: library.busy)
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { if !$0 { onboarded = true } })) {
            OnboardingView { onboarded = true }
        }
        .alert("Something went wrong", isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.error = nil } })) {
            Button("OK") { library.error = nil }
        } message: {
            Text(library.error ?? "")
        }
    }
}

/// Floating status while a document is validated and rendered.
struct BusyBar: View {
    let message: String

    var body: some View {
        HStack(spacing: Space.sm) {
            ProgressView().tint(NeptuneColor.oceanSoft)
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NeptuneColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, Space.md + 2)
        .padding(.vertical, Space.sm)
        .neptuneGlassCapsule()
        .padding(.horizontal, Space.lg)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// Root background: OLED black with a faint navy atmosphere at the top edge.
struct NeptuneBackground: View {
    var body: some View {
        ZStack(alignment: .top) {
            NeptuneColor.abyss
            RadialGradient(colors: [Color(hex: 0x0D1B3D).opacity(0.75), .clear],
                           center: .top, startRadius: 0, endRadius: 460)
                .frame(height: 520)
        }
        .ignoresSafeArea()
    }
}

/// Shown whenever the scene is not active, so documents never appear in the app switcher.
struct PrivacyShield: View {
    var body: some View {
        ZStack {
            NeptuneColor.abyss.ignoresSafeArea()
            VStack(spacing: Space.md) {
                NeptuneMark(size: 72)
                Text("Neptune")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(NeptuneColor.textPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Neptune content hidden")
    }
}

struct LockScreen: View {
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject var lock: AppLock

    var body: some View {
        ZStack {
            NeptuneBackground()
            VStack(spacing: Space.lg) {
                Spacer()
                NeptuneMark(size: 96)
                VStack(spacing: Space.xs) {
                    Text("Neptune is locked")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(NeptuneColor.textPrimary)
                    Text("Unlock to view your documents.")
                        .font(.subheadline)
                        .foregroundStyle(NeptuneColor.textSecondary)
                }
                if let message = lock.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(NeptuneColor.warning)
                        .multilineTextAlignment(.center)
                }
                Spacer()
                Button {
                    Task { await lock.unlock() }
                } label: {
                    Label("Unlock", systemImage: lock.biometryIcon)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, Space.lg)
                .padding(.bottom, Space.xl)
            }
        }
        .onChange(of: phase, initial: true) { _, phase in
            if phase == .active { Task { await lock.unlockAutomatically() } }
        }
    }
}

// A scene-local window also covers app-owned sheets, alerts and document pickers.
private struct SnapshotCover: UIViewRepresentable {
    func makeUIView(context: Context) -> CoverAnchor { CoverAnchor() }
    func updateUIView(_ uiView: CoverAnchor, context: Context) {}

    final class CoverAnchor: UIView {
        private var cover: UIWindow?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            cover?.isHidden = true
            cover = nil
            guard let scene = window?.windowScene else { return }
            let shield = UIWindow(windowScene: scene)
            shield.windowLevel = .alert + 1
            shield.rootViewController = UIHostingController(rootView: PrivacyShield().preferredColorScheme(.dark))
            shield.isHidden = scene.activationState == .foregroundActive
            cover = shield
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(hideContent), name: UIScene.willDeactivateNotification, object: scene)
            center.addObserver(self, selector: #selector(showContent), name: UIScene.didActivateNotification, object: scene)
        }

        @objc private func hideContent() { cover?.isHidden = false }
        @objc private func showContent() { cover?.isHidden = true }
    }
}
