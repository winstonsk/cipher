import SwiftUI

struct LockScreenView: View {
    @EnvironmentObject var vault: VaultManager
    @State private var isAuthenticating = false
    @State private var showDecoyOption = false
    @State private var tapCount = 0
    @State private var tapTimer: Timer?

    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                // Logo
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .frame(width: 100, height: 100)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 40, weight: .light))
                            .foregroundStyle(.white)
                    }
                    Text("Cipher")
                        .font(.system(size: 32, weight: .thin, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Your notes are encrypted")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.4))
                }

                Spacer()

                // Unlock button
                VStack(spacing: 16) {
                    if let err = vault.unlockError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.red.opacity(0.8))
                    }

                    Button {
                        Task { await unlock(decoy: false) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "faceid")
                                .font(.system(size: 20))
                            Text("Unlock")
                                .font(.headline)
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .disabled(isAuthenticating)
                    .padding(.horizontal, 40)

                    // Hidden decoy trigger — triple-tap the logo area
                    if showDecoyOption {
                        Button {
                            Task { await unlock(decoy: true) }
                        } label: {
                            Text("Open Decoy Vault")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.3))
                        }
                        .transition(.opacity)
                    }
                }
                .padding(.bottom, 60)
            }
        }
        .onAppear {
            // Auto-prompt biometrics on appear
            Task {
                try? await Task.sleep(nanoseconds: 400_000_000)
                await unlock(decoy: false)
            }
        }
        // Triple-tap anywhere to show decoy option
        .onTapGesture {
            tapCount += 1
            tapTimer?.invalidate()
            tapTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
                tapCount = 0
            }
            if tapCount >= 3 {
                tapCount = 0
                withAnimation { showDecoyOption.toggle() }
            }
        }
    }

    private func unlock(decoy: Bool) async {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        vault.unlockError = nil
        if decoy { await vault.unlockDecoy() }
        else { await vault.unlockReal() }
        isAuthenticating = false
    }
}
