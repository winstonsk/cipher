import Foundation
import UIKit

// MARK: - Note

struct Note: Identifiable, Codable {
    let id: UUID
    var title: String
    var body: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var hasPhoto: Bool
    var isDecoy: Bool   // belongs to decoy vault

    init(title: String = "", body: String = "", isDecoy: Bool = false) {
        self.id = UUID()
        self.title = title
        self.body = body
        self.createdAt = Date()
        self.updatedAt = Date()
        self.isPinned = false
        self.hasPhoto = false
        self.isDecoy = isDecoy
    }

    var preview: String {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return "No content" }
        return String(text.prefix(80))
    }

    var wordCount: Int {
        body.split(separator: " ").count
    }
}

// MARK: - Vault Mode

enum VaultMode {
    case locked
    case real
    case decoy
}
