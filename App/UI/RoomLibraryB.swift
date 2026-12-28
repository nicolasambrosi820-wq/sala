import SwiftUI

struct RoomLibraryB: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var target = ""
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        let rooms = store.roomActions
        NavigationStack {
            List {
                Section {
                    Button("Nuova stanza", systemImage: "plus") {
                        rooms.create()
                        dismiss()
                    }
                    ForEach(rooms.entries) { entry in
                        Button {
                            rooms.select(entry.id)
                            dismiss()
                        } label: {
                            HStack {
                                Label(entry.name, systemImage: entry.car ? "car" : "house")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if entry.id == rooms.currentID { Image(systemName: "checkmark") }
                            }
                        }
                        .accessibilityAddTraits(entry.id == rooms.currentID ? .isSelected : [])
                    }
                }
                Section {
                    Button("Rinomina", systemImage: "pencil") {
                        target = rooms.currentID
                        draft = store.name
                        editing = true
                    }
                    Button("Duplica senza acquisizioni", systemImage: "plus.square.on.square") {
                        rooms.duplicate()
                        dismiss()
                    }
                    Button("Elimina", systemImage: "trash", role: .destructive) {
                        target = rooms.currentID
                        deleting = true
                    }.disabled(!rooms.canDelete)
                } header: { Text(store.name) }
            }
            .navigationTitle("Le mie stanze")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() } } }
            .alert("Rinomina", isPresented: $editing) {
                TextField("Nome", text: $draft)
                Button("Salva") { rooms.rename(draft, for: target) }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Annulla", role: .cancel) {}
            }
            .alert("Eliminare il progetto “\(store.name)”?", isPresented: $deleting) {
                Button("Elimina", role: .destructive) {
                    guard target == rooms.currentID else { return }
                    rooms.deleteCurrent()
                }
                Button("Annulla", role: .cancel) {}
            }
        }
    }
}
