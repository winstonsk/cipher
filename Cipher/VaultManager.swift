import Foundation
import SwiftUI
import Combine

// MARK: - VaultManager
// Central state machine for the app. Handles lock/unlock, auto-lock, decoy mode.

@MainActor
final class VaultManager: ObservableObject {
    @Published var mode: VaultMode = .locked
    @Published var unlockError: String?
    @Published var autoLockSeconds: Int

    private var lockTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    // Settings keys
    private let autoLockKey = "cipher_auto_lock"
    private let decoyHintKey = "cipher_decoy_hint" // last 4 chars of decoy passcode (not stored)

    init() {
        autoLockSeconds = UserDefaults.standard.integer(forKey: "cipher_auto_lock")
        if autoLockSeconds == 0 { autoLockSeconds = 60 }
        observeBackground()
    }

    // MARK: - Unlock

    var isUnlocked: Bool { mode != .locked }
    var isDecoy: Bool { mode == .decoy }

    func unlockReal() async {
        let ok = await BiometricAuth.authenticate(reason: "Unlock your private notes")
        if ok {
            mode = .real
            NoteStore.shared.loadNotes(isDecoy: false)
            startAutoLock()
        } else {
            unlockError = "Authentication failed"
        }
    }

    func unlockDecoy() async {
        // Decoy mode uses biometrics too — same UX, different vault
        let ok = await BiometricAuth.authenticate(reason: "Unlock Cipher")
        if ok {
            mode = .decoy
            NoteStore.shared.loadNotes(isDecoy: true)
            startAutoLock()
        } else {
            unlockError = "Authentication failed"
        }
    }

    func lock() {
        mode = .locked
        lockTimer?.invalidate()
        // Clear in-memory data
        NoteStore.shared.notes = []
        NoteStore.shared.decoyNotes = []
    }

    // MARK: - Auto-lock

    func resetAutoLockTimer() {
        lockTimer?.invalidate()
        startAutoLock()
    }

    private func startAutoLock() {
        lockTimer?.invalidate()
        guard autoLockSeconds > 0 else { return }
        lockTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(autoLockSeconds),
                                         repeats: false) { [weak self] _ in
            Task { @MainActor in self?.lock() }
        }
    }

    private func observeBackground() {
        NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.lock() }
        }
    }

    // MARK: - Settings

    func setAutoLock(_ seconds: Int) {
        autoLockSeconds = seconds
        UserDefaults.standard.set(seconds, forKey: autoLockKey)
    }

    // MARK: - Emergency wipe

    func wipeAll() {
        lock()
        NoteStore.shared.wipeAll()
    }
}
