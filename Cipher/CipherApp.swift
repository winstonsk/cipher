import SwiftUI

@main
struct CipherApp: App {
    @StateObject private var vault = VaultManager()
    @StateObject private var store = NoteStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(vault)
                .environmentObject(store)
                .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in
                    Task { @MainActor in
                        vault.wipeAll()
                    }
                }
        }
    }
}

// MARK: - Root View (lock / unlock)

struct RootView: View {
    @EnvironmentObject var vault: VaultManager

    var body: some View {
        ZStack {
            if vault.isUnlocked {
                NoteListView()
                    .transition(.opacity)
            } else {
                LockScreenView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: vault.isUnlocked)
    }
}

// MARK: - Shake detection

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
        super.motionEnded(motion, with: event)
    }
}

extension Notification.Name {
    static let deviceDidShake = Notification.Name("cipher.deviceDidShake")
}
