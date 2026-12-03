import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var library: Library
    @EnvironmentObject var lock: AppLock
    @AppStorage("onboarded") private var onboarded = true
    @State private var lockToggle = false

    private var settings: Binding<PrivacySettings> { $library.state.settings }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: settings.shake) {
                    SettingLabel(title: "Shake to hide", detail: "Two quick wrist shakes hide the document.", systemImage: "hand.wave")
                }
                Toggle(isOn: settings.rotation) {
                    SettingLabel(title: "Turn away to hide", detail: "Rotating your wrist away hides it.", systemImage: "arrow.uturn.backward")
                }
                Toggle(isOn: settings.hideOnWristDown) {
                    SettingLabel(title: "Hide when wrist lowers", detail: "Hides when the display dims.", systemImage: "arrow.down.to.line")
                }
                VStack(alignment: .leading, spacing: Space.xs) {
                    HStack {
                        Text("Gesture sensitivity")
                        Spacer()
                        Text(sensitivityLabel)
                            .foregroundStyle(NeptuneColor.textSecondary)
                    }
                    Slider(value: settings.sensitivity, in: 0...1) {
                        Text("Gesture sensitivity")
                    } minimumValueLabel: {
                        Image(systemName: "tortoise").foregroundStyle(NeptuneColor.textTertiary)
                    } maximumValueLabel: {
                        Image(systemName: "hare").foregroundStyle(NeptuneColor.textTertiary)
                    }
                    .accessibilityValue(sensitivityLabel)
                }
                .disabled(!library.state.settings.shake && !library.state.settings.rotation)
                HStack(spacing: Space.xs) {
                    SettingLabel(title: "Auto-hide", detail: "Hide after a period without interaction.", systemImage: "timer")
                    Spacer(minLength: 0)
                    Picker("Auto-hide", selection: settings.inactivity) {
                        Text("Never").tag(0)
                        ForEach([10, 15, 30, 60, 120, 300], id: \.self) { seconds in
                            Text(seconds < 60 ? "\(seconds) s" : "\(seconds / 60) min").tag(seconds)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                Toggle(isOn: settings.haptics) {
                    SettingLabel(title: "Haptic confirmation", detail: "A tap on your wrist when a document hides.", systemImage: "waveform")
                }
            } header: {
                SectionHeader("Apple Watch privacy")
            } footer: {
                Text(library.state.settingsPending ? "Changes will sync when your Apple Watch connects." : "Synced to your Apple Watch. Motion detection runs only while a document is open.")
            }
            .listRowBackground(NeptuneColor.surface)

            Section {
                Toggle(isOn: $lockToggle) {
                    SettingLabel(title: "Lock with \(lock.biometryName)", detail: "Require authentication when you return to Neptune.", systemImage: lock.biometryIcon)
                }
                .onChange(of: lockToggle) { _, wantsLock in
                    guard wantsLock != lock.isEnabled else { return }
                    if wantsLock {
                        Task { if !(await lock.enable()) { lockToggle = false } }
                    } else {
                        lock.disable()
                    }
                }
                if let message = lock.message, !lock.isLocked {
                    Text(message).font(.footnote).foregroundStyle(NeptuneColor.warning)
                }
            } header: {
                SectionHeader("iPhone privacy")
            } footer: {
                Text("Neptune always hides your documents in the app switcher.")
            }
            .listRowBackground(NeptuneColor.surface)

            Section {
                LabeledContent("Documents", value: "\(library.state.documents.count)")
                LabeledContent("Space used", value: ByteCountFormatter.string(fromByteCount: library.storageBytes(), countStyle: .file))
                LabeledContent("Stored on Apple Watch", value: "\(library.state.watch.count)")
            } header: {
                SectionHeader("Storage")
            } footer: {
                Text("Documents are kept only on this iPhone and your Apple Watch. They're excluded from device backups and protected by iOS file encryption.")
            }
            .listRowBackground(NeptuneColor.surface)

            Section {
                HStack(spacing: Space.md) {
                    NeptuneMark(size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Neptune").font(.headline)
                        Text("Version \(version)").font(.caption).foregroundStyle(NeptuneColor.textSecondary)
                    }
                }
                .padding(.vertical, Space.xxs)
                Label("No account, servers or analytics", systemImage: "lock.shield")
                    .foregroundStyle(NeptuneColor.textSecondary)
                Button("Show Introduction") { onboarded = false }
            } header: {
                SectionHeader("About")
            }
            .listRowBackground(NeptuneColor.surface)
        }
        .scrollContentBackground(.hidden)
        .background { NeptuneBackground() }
        .navigationTitle("Settings")
        .onAppear { lockToggle = lock.isEnabled }
        .onChange(of: library.state.settings) { _, _ in library.settingsChanged() }
    }

    private var sensitivityLabel: String {
        switch library.state.settings.sensitivity {
        case ..<0.34: return "Low"
        case ..<0.67: return "Balanced"
        default: return "High"
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "1.0") (\(info?["CFBundleVersion"] as? String ?? "1"))"
    }
}

struct SectionHeader: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Eyebrow(text: text, color: NeptuneColor.textSecondary).textCase(nil) }
}

struct SettingLabel: View {
    let title: String
    let detail: String
    let systemImage: String

    var body: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NeptuneColor.ocean)
                .frame(width: 30, height: 30)
                .background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NeptuneColor.ocean.opacity(0.14)) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(NeptuneColor.textPrimary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(NeptuneColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
