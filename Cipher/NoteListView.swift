import SwiftUI

struct NoteListView: View {
    @EnvironmentObject var vault: VaultManager
    @EnvironmentObject var store: NoteStore
    @State private var searchText = ""
    @State private var showNewNote = false
    @State private var editingNote: Note?
    @State private var showWipeConfirm = false
    @State private var showSettings = false

    var isDecoy: Bool { vault.isDecoy }

    var filteredNotes: [Note] {
        let all = isDecoy ? store.decoyNotes : store.notes
        if searchText.isEmpty { return all }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.body.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if filteredNotes.isEmpty && searchText.isEmpty {
                    emptyState
                } else {
                    noteList
                }
            }
            .navigationTitle(isDecoy ? "Cipher ·" : "Cipher")
            .searchable(text: $searchText, prompt: "Search notes")
            .toolbar { toolbar }
            .sheet(isPresented: $showNewNote) {
                NoteEditorView(note: nil, isDecoy: isDecoy)
                    .environmentObject(vault)
                    .environmentObject(store)
            }
            .sheet(item: $editingNote) { note in
                NoteEditorView(note: note, isDecoy: isDecoy)
                    .environmentObject(vault)
                    .environmentObject(store)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(vault)
            }
            .alert("⚠️ Wipe all notes?", isPresented: $showWipeConfirm) {
                Button("Wipe Everything", role: .destructive) { vault.wipeAll() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently destroy all notes, photos, and encryption keys. This cannot be undone.")
            }
        }
        .onTapGesture { vault.resetAutoLockTimer() }
    }

    // MARK: - Note List

    private var noteList: some View {
        List {
            ForEach(filteredNotes) { note in
                NoteRowView(note: note)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        vault.resetAutoLockTimer()
                        editingNote = note
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            store.delete(note, isDecoy: isDecoy)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button {
                            var updated = note
                            updated.isPinned.toggle()
                            store.save(updated, isDecoy: isDecoy)
                        } label: {
                            Label(note.isPinned ? "Unpin" : "Pin",
                                  systemImage: note.isPinned ? "pin.slash" : "pin.fill")
                        }
                        .tint(.orange)
                    }
            }
        }
        .listStyle(.insetGrouped)
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button { showSettings = true } label: {
                Image(systemName: "gearshape")
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            HStack(spacing: 4) {
                Button { showWipeConfirm = true } label: {
                    Image(systemName: "flame")
                        .foregroundStyle(.red.opacity(0.7))
                }
                Button { showNewNote = true } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 18))
                }
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "note.text")
                .font(.system(size: 52))
                .foregroundStyle(.secondary.opacity(0.4))
            Text("No Notes")
                .font(.title3.bold())
                .foregroundStyle(.secondary)
            Text("Tap ✏️ to create your first encrypted note")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
            Spacer()
        }
    }
}

// MARK: - Note Row

struct NoteRowView: View {
    let note: Note

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if note.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
                Text(note.title.isEmpty ? "Untitled" : note.title)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                if note.hasPhoto {
                    Image(systemName: "photo")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text(note.preview)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(note.updatedAt.formatted(.relative(presentation: .named)))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}
