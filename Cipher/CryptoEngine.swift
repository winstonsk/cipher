import Foundation
import CryptoKit
import LocalAuthentication

// MARK: - CryptoEngine
// Handles AES-GCM encryption of all note data using a key stored in Keychain.
// Key is protected by biometry (Face ID / Touch ID).

final class CryptoEngine {
    static let shared = CryptoEngine()

    private let keychainService = "com.ginnypix.cipher"
    private let realKeyAccount  = "cipher_real_key"
    private let decoyKeyAccount = "cipher_decoy_key"

    private init() {}

    // MARK: - Key management

    /// Get or create an encryption key for the given vault
    func key(for account: String) throws -> SymmetricKey {
        if let existing = try? loadKey(account: account) { return existing }
        let newKey = SymmetricKey(size: .bits256)
        try saveKey(newKey, account: account)
        return newKey
    }

    var realKey: SymmetricKey? {
        try? key(for: realKeyAccount)
    }

    var decoyKey: SymmetricKey? {
        try? key(for: decoyKeyAccount)
    }

    private func saveKey(_ key: SymmetricKey, account: String) throws {
        let data = key.withUnsafeBytes { Data($0) }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw CipherError.keychainSave(status)
        }
    }

    private func loadKey(account: String) throws -> SymmetricKey {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw CipherError.keychainLoad(status)
        }
        return SymmetricKey(data: data)
    }

    // MARK: - Encrypt / Decrypt

    func encrypt(_ text: String, key: SymmetricKey) throws -> Data {
        guard let data = text.data(using: .utf8) else { throw CipherError.encoding }
        let sealed = try AES.GCM.seal(data, using: key)
        guard let combined = sealed.combined else { throw CipherError.sealFailed }
        return combined
    }

    func decrypt(_ data: Data, key: SymmetricKey) throws -> String {
        let box = try AES.GCM.SealedBox(combined: data)
        let plain = try AES.GCM.open(box, using: key)
        guard let text = String(data: plain, encoding: .utf8) else { throw CipherError.decoding }
        return text
    }

    func encryptData(_ raw: Data, key: SymmetricKey) throws -> Data {
        let sealed = try AES.GCM.seal(raw, using: key)
        guard let combined = sealed.combined else { throw CipherError.sealFailed }
        return combined
    }

    func decryptData(_ data: Data, key: SymmetricKey) throws -> Data {
        let box = try AES.GCM.SealedBox(combined: data)
        return try AES.GCM.open(box, using: key)
    }

    // MARK: - Secure key deletion (wipe)

    func deleteAllKeys() {
        for account in [realKeyAccount, decoyKeyAccount] {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: keychainService,
                kSecAttrAccount as String: account
            ]
            SecItemDelete(query as CFDictionary)
        }
    }
}

// MARK: - Biometric Auth

final class BiometricAuth {
    static func authenticate(reason: String) async -> Bool {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        do {
            return try await ctx.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            )
        } catch {
            return false
        }
    }

    static var isAvailable: Bool {
        let ctx = LAContext()
        var err: NSError?
        return ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err)
    }
}

// MARK: - Errors

enum CipherError: Error, LocalizedError {
    case keychainSave(OSStatus)
    case keychainLoad(OSStatus)
    case encoding
    case decoding
    case sealFailed

    var errorDescription: String? {
        switch self {
        case .keychainSave(let s): return "Keychain save failed (\(s))"
        case .keychainLoad(let s): return "Keychain load failed (\(s))"
        case .encoding: return "Text encoding failed"
        case .decoding: return "Decryption failed"
        case .sealFailed: return "Encryption seal failed"
        }
    }
}
