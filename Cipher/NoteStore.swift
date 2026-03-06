import Foundation
import UIKit

// MARK: - NoteStore
// Persists encrypted notes to disk. Each note is a separate JSON file,
// encrypted with AES-GCM. Photos stored as separate encrypted blobs.

@MainActor
final class NoteStore: ObservableObject {
    static let shared = NoteStore()

    @Published var notes: [Note] = []         // real vault notes
    @Published var decoyNotes: [Note] = []    // decoy vault notes

    private let fm = FileManager.default
    private var notesDir: URL { documentDir(named: "notes") }
    private var decoyDir: URL { documentDir(named: "decoy") }
    private var photosDir: URL { documentDir(named: "photos") }

    private init() {
        [notesDir, decoyDir, photosDir].forEach {
            try? fm.createDirectory(at: $0, withIntermediateDirectories: true)
            excludeFromBackup(url: $0)
        }
    }

    // MARK: - Load

    func loadNotes(isDecoy: Bool) {
        let dir = isDecoy ? decoyDir : notesDir
        guard let key = isDecoy ? CryptoEngine.shared.decoyKey : CryptoEngine.shared.realKey else { return }
        let urls = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let loaded: [Note] = urls.compactMap { url in
            guard let enc = try? Data(contentsOf: url),
                  let dec = try? CryptoEngine.shared.decryptData(enc, key: key),
                  let note = try? JSONDecoder().decode(Note.self, from: dec) else { return nil }
            return note
        }.sorted { $0.updatedAt > $1.updatedAt }
        if isDecoy { decoyNotes = loaded } else { notes = loaded }
    }

    // MARK: - Save / Delete

    func save(_ note: Note, isDecoy: Bool) {
        let dir = isDecoy ? decoyDir : notesDir
        guard let key = isDecoy ? CryptoEngine.shared.decoyKey : CryptoEngine.shared.realKey,
              let data = try? JSONEncoder().encode(note),
              let enc = try? CryptoEngine.shared.encryptData(data, key: key) else { return }
        let url = dir.appendingPathComponent("\(note.id.uuidString).enc")
        try? enc.write(to: url, options: .atomic)
        if isDecoy {
            if let idx = decoyNotes.firstIndex(where: { $0.id == note.id }) {
                decoyNotes[idx] = note
            } else {
                decoyNotes.insert(note, at: 0)
            }
            decoyNotes.sort { $0.isPinned && !$1.isPinned || (!$0.isPinned == !$1.isPinned && $0.updatedAt > $1.updatedAt) }
        } else {
            if let idx = notes.firstIndex(where: { $0.id == note.id }) {
                notes[idx] = note
            } else {
                notes.insert(note, at: 0)
            }
            notes.sort { $0.isPinned && !$1.isPinned || (!$0.isPinned == !$1.isPinned && $0.updatedAt > $1.updatedAt) }
        }
    }

    func delete(_ note: Note, isDecoy: Bool) {
        let dir = isDecoy ? decoyDir : notesDir
        let url = dir.appendingPathComponent("\(note.id.uuidString).enc")
        secureDelete(url: url)
        // Also delete associated photo
        let photoURL = photosDir.appendingPathComponent("\(note.id.uuidString).photo")
        if fm.fileExists(atPath: photoURL.path) { secureDelete(url: photoURL) }
        if isDecoy { decoyNotes.removeAll { $0.id == note.id } }
        else { notes.removeAll { $0.id == note.id } }
    }

    // MARK: - Photos

    func savePhoto(_ image: UIImage, for note: Note) {
        guard let key = CryptoEngine.shared.realKey,
              let jpeg = image.jpegData(compressionQuality: 0.8),
              let enc = try? CryptoEngine.shared.encryptData(jpeg, key: key) else { return }
        let url = photosDir.appendingPathComponent("\(note.id.uuidString).photo")
        try? enc.write(to: url, options: .atomic)
    }

    func loadPhoto(for note: Note) -> UIImage? {
        guard let key = CryptoEngine.shared.realKey else { return nil }
        let url = photosDir.appendingPathComponent("\(note.id.uuidString).photo")
        guard let enc = try? Data(contentsOf: url),
              let data = try? CryptoEngine.shared.decryptData(enc, key: key) else { return nil }
        return UIImage(data: data)
    }

    // MARK: - Wipe

    func wipeAll() {
        for dir in [notesDir, decoyDir, photosDir] {
            secureDeleteDirectory(url: dir)
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            excludeFromBackup(url: dir)
        }
        CryptoEngine.shared.deleteAllKeys()
        notes = []
        decoyNotes = []
    }

    func wipeReal() {
        secureDeleteDirectory(url: notesDir)
        secureDeleteDirectory(url: photosDir)
        try? fm.createDirectory(at: notesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)
        notes = []
    }

    // MARK: - Helpers

    private func documentDir(named name: String) -> URL {
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("cipher_\(name)")
    }

    private func excludeFromBackup(url: URL) {
        var u = url
        var rv = URLResourceValues()
        rv.isExcludedFromBackup = true
        try? u.setResourceValues(rv)
    }

    private func secureDelete(url: URL) {
        guard fm.fileExists(atPath: url.path) else { return }
        if let size = try? fm.attributesOfItem(atPath: url.path)[.size] as? Int,
           size > 0,
           let handle = try? FileHandle(forWritingTo: url) {
            let zeros = Data(repeating: 0, count: min(size, 512 * 1024))
            var w = 0
            while w < size { handle.write(zeros); w += zeros.count }
            try? handle.synchronize()
            handle.closeFile()
        }
        try? fm.removeItem(at: url)
    }

    private func secureDeleteDirectory(url: URL) {
        let contents = (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
        contents.forEach { secureDelete(url: $0) }
        try? fm.removeItem(at: url)
    }
}
