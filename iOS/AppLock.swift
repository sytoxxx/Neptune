import SwiftUI
import LocalAuthentication

/// Optional iPhone app lock using Face ID, Touch ID or the device passcode
/// (`.deviceOwnerAuthentication`). Locks when the app goes to the background.
@MainActor final class AppLock: ObservableObject {
    @Published private(set) var isLocked: Bool
    @Published private(set) var message: String?
    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.key) }
    }
    private var authenticating = false
    private static let key = "appLockEnabled"

    init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.key)
        isEnabled = enabled
        isLocked = enabled
    }

    /// Whether this device can authenticate the owner at all (requires a passcode).
    var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    var biometryIcon: String {
        switch biometryName {
        case "Face ID": return "faceid"
        case "Touch ID": return "touchid"
        case "Optic ID": return "opticid"
        default: return "lock.open"
        }
    }

    private var prompted = false
    private var lockGeneration = 0

    func lockIfEnabled() {
        lockGeneration += 1
        prompted = false
        if isEnabled { isLocked = true }
    }

    func unlockAutomatically() async {
        guard !prompted, !authenticating else { return }
        prompted = true
        await unlock()
    }

    /// Turns the lock on only after the owner authenticates once, so it can't lock them out.
    func enable() async -> Bool {
        guard isAvailable else {
            message = "Set a device passcode in iOS Settings to use App Lock."
            return false
        }
        if await authenticate(reason: "Turn on App Lock for Neptune") {
            isEnabled = true
            return true
        }
        return false
    }

    func disable() { isEnabled = false; isLocked = false }

    func unlock() async {
        guard isLocked else { return }
        let generation = lockGeneration
        if await authenticate(reason: "Unlock your Neptune documents"), generation == lockGeneration {
            isLocked = false
            message = nil
        }
    }

    private func authenticate(reason: String) async -> Bool {
        guard !authenticating else { return false }
        authenticating = true; defer { authenticating = false }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            message = error?.localizedDescription ?? "Authentication is unavailable."
            return false
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            if let laError = error as? LAError, laError.code == .userCancel || laError.code == .appCancel || laError.code == .systemCancel {
                message = nil
            } else {
                message = error.localizedDescription
            }
            return false
        }
    }
}
