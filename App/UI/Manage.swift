import SwiftUI
import UniformTypeIdentifiers

/// L'immagine da mandare si prepara prima, mentre leggi la pagina: quando tocchi, il foglio di condivisione si apre subito.
struct ShareImage: View {
    @Environment(Store.self) private var store
    @State private var url: URL?
    @State private var of: String?
    @State private var small: Image?
    @State private var failed = false
    @State private var again = 0
    /// Pulsante largo nella pagina del voto, riga negli elenchi.
    var wide = false
    var body: some View {
        Group {
            if let url, let small { ShareLink(item: url, preview: SharePreview(store.name, image: small)) { face(L("Condividi un'immagine"), false) } }
            else if failed { Button { again += 1 } label: { face(L("L'immagine non è pronta, riprova"), false) } }
            else { face(L("Preparo l'immagine"), true) }
        }
        .buttonStyle(.plain).task(id: "\(again) \(store.current) \(store.score?.total ?? 0) \(store.best?.id ?? "")") { await make() }
    }
    private func make() async {
        // L'immagine di prima resta pronta mentre si rifà; se è di un'altra stanza sparisce subito.
        if of != store.current { url = nil }; failed = false; try? await Task.sleep(for: .milliseconds(350))
        // Lo scatto della stanza è pesante: si fa una volta sola, a conti finiti.
        for _ in 0..<20 { if Task.isCancelled { return }; if !store.busy, store.fixes != nil { break }; try? await Task.sleep(for: .milliseconds(250)) }
        for _ in 0..<8 {
            if Task.isCancelled { return }
            if let i = Postcard.draw(store) {
                let to = URL.temporaryDirectory.appending(path: "Sala.png"), ok = await Task.detached(priority: .userInitiated) { () -> Bool in guard let d = i.pngData() else { return false }; return (try? d.write(to: to, options: .atomic)) != nil }.value
                if Task.isCancelled { return }; if ok { small = Image(uiImage: i); url = to; of = store.current; return }
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        if !Task.isCancelled { failed = true }
    }
    @ViewBuilder private func face(_ t: String, _ wait: Bool) -> some View {
        let row = HStack(spacing: wide ? 8 : 13) { if wait { ProgressView().frame(width: wide ? nil : 28) } else { Image(systemName: "square.and.arrow.up").frame(width: wide ? nil : 28) }; Text(t); if !wide { Spacer(minLength: 0) } }
        if wide { row.font(.body.weight(.semibold)).foregroundStyle(wait ? Theme.soft : Theme.ink).frame(maxWidth: .infinity, minHeight: 54).key(false) } else { row.foregroundStyle(wait ? Theme.soft : Theme.ink).contentShape(.rect) }
    }
}
/// Tutto quello che si fa a un progetto intero, in un posto solo.
struct ManagePage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    @State private var title = ""
    @State private var mine = ""
    @State private var importing = false
    @State private var deleting = false
    var body: some View {
        PanelForm {
            Section { TextField(L("Nome"), text: $title).submitLabel(.done).onSubmit { save() } } header: { Text(L("Nome del progetto")) }
            Section {
                if store.project.car == nil { ShareImage(); NavigationLink { ClipPage() } label: { row(L("Video da condividere"), "film") }; ReportButton() }
                ShareLink(item: ProjectFile(), preview: SharePreview(store.name)) { row(L("Condividi il progetto"), "shippingbox") }.buttonStyle(.plain)
                Button { save(); store.duplicate() } label: { row(L("Duplica"), "plus.square.on.square") }.buttonStyle(.plain)
            }
            Section { Button { importing = true } label: { HStack { row(L("Apri un file"), "folder"); if importing || store.opening { ProgressView() } } }.buttonStyle(.plain).disabled(importing || store.opening) } footer: { Text(L("Un progetto di Sala che ti hanno mandato.")).font(.footnote).foregroundStyle(Theme.soft) }
            if store.entries.count > 1 { Section { Button(L("Elimina questo progetto"), role: .destructive) { deleting = true } } }
        }
        .onAppear { title = store.name; mine = store.current }.onDisappear { save() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.sala, .json]) { r in if case .success(let u) = r { store.receive(u) } }
        .alert(L("Eliminare \(store.name)?"), isPresented: $deleting) { Button(L("Annulla"), role: .cancel) {}; Button(L("Elimina"), role: .destructive) { withAnimation { store.deleteCurrent() } } } message: { Text(L("Non si può recuperare.")) }
    }
    /// Il nome va al progetto della pagina, non a quello che si apre dopo.
    private func save() { if store.current == mine, title != store.name { store.rename(title) } }
    private func row(_ t: String, _ icon: String) -> some View { HStack(spacing: 13) { Image(systemName: icon).frame(width: 28); Text(t); Spacer(minLength: 0) }.foregroundStyle(Theme.ink).contentShape(.rect) }
}
/// Le scelte che valgono per tutta l'app.
struct SettingsPage: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var wiping = false
    var body: some View {
        PanelForm {
            Section { Toggle(L("Modo esperto"), isOn: Binding(get: { store.expert }, set: { v in withAnimation { store.expert = v } })) } footer: { Text(L("Aggiunge i numeri, la curva completa, l'equalizzatore e i pannelli.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { Picker(L("Misure"), selection: Binding(get: { store.feet }, set: { store.feet = $0 })) { Text(L("Metri")).tag(false); Text(L("Piedi e pollici")).tag(true) } }
            Section { Button { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } } label: { LabeledContent(L("Lingua")) { HStack(spacing: 6) { Text(Lingua.italian ? "Italiano" : "English"); Image(systemName: "arrow.up.right").font(.footnote.weight(.semibold)) } }.contentShape(.rect) }.buttonStyle(.plain) } footer: { Text(L("Si cambia nelle Impostazioni del telefono, alla voce Sala.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { Toggle(L("Grafica nuova"), isOn: Binding(get: { store.nuova }, set: { v in withAnimation { store.nuova = v } })) } footer: { Text(L("Spegnila per tornare a quella di prima. Per ora è solo su iPhone.")).font(.footnote).foregroundStyle(Theme.soft) }
            FolderSection()
            Section { Button(L("Azzera l'app"), role: .destructive) { wiping = true } } footer: { Text(L("Cancella stanze, auto, misure e preferiti.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .alert(L("Azzerare Sala?"), isPresented: $wiping) { Button(L("Annulla"), role: .cancel) {}; Button(L("Azzera tutto"), role: .destructive) { store.wipe() } } message: { Text(L("Cancella tutte le stanze, le auto, le misure e i preferiti e riparte dall'inizio. Non si può recuperare: se una stanza ti serve, prima condividila.")) }
    }
}
