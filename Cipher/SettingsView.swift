import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var vault: VaultManager
    @Environment(\.dismiss) private var dismiss
    @State private var showWipeConfirm = false
    @State private var showDecoyInfo = false

    private let lockOptions = [
        (label: "30 seconds", value: 30),
        (label: "1 minute",   value: 60),
        (label: "5 minutes",  value: 300),
        (label: "Never",      value: 0)
    ]

    var body: some View {
        NavigationStack {
            List {
                // Security
                Section("Security") {
                    Picker("Auto-lock", selection: Binding(
                        get: { vault.autoLockSeconds },
                        set: { vault.setAutoLock($0) }
                    )) {
                        ForEach(lockOptions, id: \.value) { opt in
                            Text(opt.label).tag(opt.value)
                        }
                    }
                }

                // Decoy mode
                Section {
                    Button {
                        showDecoyInfo = true
                    } label: {
                        HStack {
                            Label("Decoy Vault", systemImage: "theatermask.and.paintbrush")
                            Spacer()
                            Image(systemName: "info.circle")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("Decoy Mode")
                } footer: {
                    Text("Triple-tap the lock screen to access your decoy vault. Keep fake notes there as a decoy.")
                }

                // Privacy
                Section("Privacy") {
                    HStack {
                        Label("iCloud Backup", systemImage: "icloud")
                        Spacer()
                        Text("Disabled").foregroundStyle(.green)
                    }
                    HStack {
                        Label("Encryption", systemImage: "lock.shield")
                        Spacer()
                        Text("AES-256-GCM").foregroundStyle(.secondary)
                    }
                    HStack {
                        Label("Key Storage", systemImage: "key")
                        Spacer()
                        Text("Secure Enclave").foregroundStyle(.secondary)
                    }
                }

                // Danger zone
                Section {
                    Button(role: .destructive) {
                        showWipeConfirm = true
                    } label: {
                        Label("Wipe All Notes & Keys", systemImage: "flame.fill")
                    }
                } header: {
                    Text("Danger Zone")
                } footer: {
                    Text("Permanently destroys all notes, photos, and encryption keys. Shake the phone anywhere to trigger emergency wipe.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("⚠️ Wipe Everything?", isPresented: $showWipeConfirm) {
                Button("Wipe", role: .destructive) { vault.wipeAll() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("All notes, photos, and encryption keys will be permanently destroyed. This cannot be undone.")
            }
            .sheet(isPresented: $showDecoyInfo) {
                DecoyInfoView()
            }
        }
    }
}

// MARK: - Decoy Info

struct DecoyInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("What is Decoy Mode?")
                            .font(.headline)
                        Text("Decoy mode lets you maintain a second, separate vault of fake notes. If someone forces you to unlock the app, you can show them the decoy vault instead of your real notes.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
                Section("How to use") {
                    Label("Triple-tap the lock screen to see decoy option", systemImage: "hand.tap")
                    Label("Add convincing fake notes to the decoy vault", systemImage: "note.text")
                    Label("Both vaults use the same Face ID — they look identical", systemImage: "faceid")
                    Label("Your real notes remain hidden and encrypted", systemImage: "lock.shield")
                }
            }
            .navigationTitle("Decoy Mode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
