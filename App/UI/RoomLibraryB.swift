import SwiftUI
import UniformTypeIdentifiers

struct RoomLibraryB: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var target = ""
    @State private var editing = false
    @State private var deleting = false

    @State private var drafts: [RoomDraftC] = []
    @Binding var afterDismiss: (() -> Void)?
    @State private var errorText = ""
    @State private var recover = false
    @State private var limits = RoomLimitsC()
    @State private var choosing = false
    @State private var restoring = false
    @State private var busy = false
    @State private var receipt = ""

    @MainActor private func transfer(_ folder: URL) async {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() }; busy = false }
        do {
            if restoring {
                let id = UUID().uuidString
                let bytes = try await Task.detached(priority:.utility) {
                    try RoomArchiveC.stage(folder,id:id)
                }.value
                do { try store.openCopyC(bytes,id:id) }
                catch {
                    if let dir = try? RoomArchiveC.measurements(id) { try? FileManager.default.removeItem(at:dir) }
                    if let prefs = try? RoomFilesC.limitsURL(id) { try? FileManager.default.removeItem(at:prefs) }
                    throw error
                }
                dismiss()
            } else {
                let bytes = try store.projectBytesC()
                let id = store.current
                let result = try await Task.detached(priority:.utility) {
                    try RoomArchiveC.export(id,bytes:bytes,to:folder)
                }.value
                receipt = result.lastPathComponent
            }
        } catch { errorText = error.localizedDescription }
    }

    var body: some View {
        let rooms = store.roomActions
        NavigationStack {
            List {
                Section {
                    Button("Nuova stanza", systemImage: "plus") {
                        afterDismiss = { rooms.create(RoomDraftC()) }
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
                    NavigationLink("Vincoli della stanza") {
                        Form { LimitsFormC(value:$limits,sub:!store.project.subs.isEmpty) }
                            .navigationTitle("Vincoli")
                            .toolbar {
                                Button("Salva") {
                                    do { try store.updateLimitsC(limits); dismiss() }
                                    catch { errorText = error.localizedDescription }
                                }
                            }
                    }
                    Button("Recupera versione originale") { recover = true }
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
                Section {
                    Button("Esporta in una cartella") { restoring = false; choosing = true }
                    Button("Ripristina come nuova stanza") { restoring = true; choosing = true }
                    if busy { ProgressView() }
                    if !receipt.isEmpty { Label(receipt,systemImage:"checkmark.circle") }
                } header: { Text("Stanza e registrazioni") }
                  footer: { Text("Scegli una cartella privata. Per ripristinare, seleziona la cartella Sala creata durante l’esportazione.") }
                if !drafts.isEmpty {
                    Section("Bozze") {
                        ForEach(drafts) { item in
                            Button(item.name.isEmpty ? String(localized:"Senza nome") : item.name) {
                                afterDismiss = { rooms.create(item) }
                                dismiss()
                            }.swipeActions {
                                Button("Elimina",role:.destructive) {
                                    do { try RoomFilesC.remove(item); drafts.removeAll { $0.id == item.id } }
                                    catch { errorText = error.localizedDescription }
                                }
                            }
                        }
                    }
                }
            }
            .disabled(busy)
            .interactiveDismissDisabled(busy)
            .fileImporter(isPresented:$choosing, allowedContentTypes:[.folder]) { result in
                switch result {
                case .success(let folder):
                    busy = true
                    receipt = ""
                    Task { await transfer(folder) }
                case .failure(let error): errorText = error.localizedDescription
                }
            }
            .task {
                do { drafts = try RoomFilesC.drafts() } catch { errorText = error.localizedDescription }
                limits = RoomFilesC.limits(rooms.currentID) ?? RoomLimitsC()
            }
            .confirmationDialog("Aprire una copia della prima versione salvata? Le registrazioni restano nel progetto originale.",isPresented:$recover,titleVisibility:.visible) {
                Button("Apri copia") {
                    do { try store.recoverC(); dismiss() } catch { errorText = error.localizedDescription }
                }
            }
            .alert("Operazione non riuscita",isPresented:Binding(get:{ !errorText.isEmpty },set:{ if !$0 { errorText = "" } })) {
                Button("OK") { errorText = "" }
            } message: { Text(errorText) }
            .navigationTitle("Le mie stanze")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { dismiss() }.disabled(busy) } }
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
