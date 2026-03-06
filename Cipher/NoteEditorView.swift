import SwiftUI
import PhotosUI

struct NoteEditorView: View {
    @EnvironmentObject var vault: VaultManager
    @EnvironmentObject var store: NoteStore
    @Environment(\.dismiss) private var dismiss

    let existingNote: Note?
    let isDecoy: Bool

    @State private var title: String
    @State private var bodyText: String
    @State private var photo: UIImage?
    @State private var showPhotoPicker = false
    @State private var selectedItem: PhotosPickerItem?
    @State private var isSaving = false
    @State private var wordCount = 0
    @FocusState private var bodyFocused: Bool

    private var noteModel: Note

    init(note: Note?, isDecoy: Bool) {
        self.existingNote = note
        self.isDecoy = isDecoy
        let n = note ?? Note(isDecoy: isDecoy)
        self.noteModel = n
        _title = State(initialValue: n.title)
_bodyText = State(initialValue: n.body)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Title
                    TextField("Title", text: $title)
                        .font(.system(size: 24, weight: .semibold))
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 8)
                        .onChange(of: title) { _ in vault.resetAutoLockTimer() }

                    Divider().padding(.horizontal, 20)

                    // Body
                    TextEditor(text: $bodyText)
                        .font(.body)
                        .frame(minHeight: 300)
                        .padding(.horizontal, 16)
                        .focused($bodyFocused)
                        .scrollContentBackground(.hidden)
                        .onChange(of: bodyText) { newVal in
                            vault.resetAutoLockTimer()
                            wordCount = newVal.split(separator: " ").count
                        }

                    // Attached photo
                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity, maxHeight: 220)
                            .clipped()
                            .cornerRadius(12)
                            .padding(.horizontal, 20)
                            .padding(.top, 12)
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    self.photo = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(.white)
                                        .background(Color.black.opacity(0.4), in: Circle())
                                }
                                .padding(8)
                            }
                    }
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    Text("\(wordCount) words")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 12) {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            Image(systemName: "photo")
                                .font(.system(size: 16))
                        }
                        Button {
                            save()
                        } label: {
                            Text("Save")
                                .fontWeight(.semibold)
                        }
                        .disabled(isSaving)
                    }
                }
            }
            .onChange(of: selectedItem) { item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        photo = img
                    }
                }
            }
        }
        .onAppear {
            if existingNote != nil {
                photo = store.loadPhoto(for: noteModel)
                wordCount = bodyText.split(separator: " ").count
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                bodyFocused = existingNote == nil
            }
        }
    }

    private func save() {
        isSaving = true
        var updated = noteModel
        updated.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.body = bodyText
        updated.updatedAt = Date()
        updated.hasPhoto = photo != nil
        store.save(updated, isDecoy: isDecoy)
        if let photo { store.savePhoto(photo, for: updated) }
        dismiss()
    }
}
