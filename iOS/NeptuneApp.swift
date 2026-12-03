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
        // App Lock covers content while locked and the scene is active.
        .overlay {
            if lock.isLocked && phase == .active { LockScreen() }
        }
        // Content is never visible in the app switcher snapshot.
        .overlay {
            if phase != .active { PrivacyShield() }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase == .background { lock.lockIfEnabled() }
            if newPhase == .active { library.refreshWatch() }
        }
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
        .task { await lock.unlock() }
    }
}
