import PhotosUI
import SwiftUI
import UIKit

/// Beta: le foto della stanza vanno all'assistente che usi già, la sua risposta torna qui e diventa la stanza.
struct AIRoomView: View {
    let done: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picks: [PhotosPickerItem] = []
    @State private var photos: [UIImage] = []
    @State private var busy = false
    @State private var sharing = false
    @State private var sent = false
    @State private var plan: Recipe.Plan?
    @State private var problem: String?
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(L("Indietro"), systemImage: "chevron.left") { if plan != nil { plan = nil } else { dismiss() } }.labelStyle(.iconOnly).font(.title3.weight(.medium)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).buttonStyle(.plain)
                Spacer(); Text(L("Stanza dalle foto con l'IA")).font(.body.weight(.semibold)); Text("beta").font(.footnote.weight(.semibold)).foregroundStyle(Theme.ember); Spacer(); Color.clear.frame(width: 44, height: 44)
            }.padding(.horizontal, 16).padding(.vertical, 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    if let p = plan { check(p) } else { steps }
                    if let t = problem { Text(t).foregroundStyle(Color.orange).fixedSize(horizontal: false, vertical: true) }
                }.padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
            }
        }
        .background(Theme.back).animation(.sala, value: plan == nil)
        .onChange(of: picks) { _, n in load(n) }
        .sheet(isPresented: $sharing, onDismiss: { sent = true }) { ShareSheet(items: photos) }
    }
    @ViewBuilder private var steps: some View {
        step(1, L("Scegli da 2 a 8 foto"), L("Una da ogni angolo, con pavimento e soffitto. Una porta intera aiuta a capire le misure.")) {
            if !photos.isEmpty { ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(photos.indices, id: \.self) { i in Image(uiImage: photos[i]).resizable().scaledToFill().frame(width: 84, height: 84).clipShape(.rect(cornerRadius: Theme.small)) } } }.scrollIndicators(.hidden) }
            PhotosPicker(selection: $picks, maxSelectionCount: 8, matching: .images) { label(photos.isEmpty ? L("Scegli le foto") : L("Cambia"), "photo.on.rectangle", busy, main: photos.isEmpty) }.buttonStyle(.plain).disabled(busy)
        }
        step(2, L("Mandale alla tua IA"), L("Scegli Claude, ChatGPT o un'altra. Le istruzioni sono già copiate: incollale nella chat insieme alle foto e invia.")) {
            Button { UIPasteboard.general.string = Recipe.ask; sharing = true } label: { label(L("Copia istruzioni e condividi"), "square.and.arrow.up", false, main: !photos.isEmpty && !sent) }.buttonStyle(.plain).disabled(photos.isEmpty).opacity(photos.isEmpty ? 0.4 : 1)
        }
        step(3, L("Copia la risposta e torna qui"), L("Copia tutto il testo che ti ha scritto, poi incollalo.")) {
            PasteButton(payloadType: String.self) { t in let s = t.joined(separator: "\n"); DispatchQueue.main.async { take(s) } }.buttonBorderShape(.roundedRectangle(radius: 14)).tint(Theme.touch)
        }
        Text(L("Le foto vanno solo all'app che scegli tu, con le sue regole. Sala non le manda a nessuno.")).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
    }
    @ViewBuilder private func check(_ p: Recipe.Plan) -> some View {
        let z = p.size
        VStack(alignment: .leading, spacing: 8) {
            Text(L("Controlla le misure")).font(.title3.weight(.bold))
            Text(L("Sono stime. Misurane una col metro e scrivila: le altre si aggiustano da sole.")).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
        }
        VStack(spacing: 12) {
            field(L("Larghezza"), z.w) { plan = p.scaled($0 / z.w) }; field(L("Profondità"), z.d) { plan = p.scaled($0 / z.d) }; field(L("Altezza"), z.h) { plan = p.scaled($0 / z.h) }
        }
        let doors = p.room.openings.count, n = p.room.furniture.count
        Text(L("Trovati: \(n) mobili, \(doors) porte e finestre.")).foregroundStyle(Theme.soft)
        BigButton(title: L("Crea la stanza"), icon: "checkmark") { make(p) }
        Text(L("Poi puoi spostare, cambiare o togliere qualsiasi cosa.")).font(.footnote).foregroundStyle(Theme.soft)
    }
    private func field(_ t: String, _ v: Double, _ set: @escaping (Double) -> Void) -> some View { NumberRow(label: t, unit: "m", value: Binding(get: { v }, set: { set(min(20, max(1.5, $0))) }), range: 1.5...20) }
    private func step<C: View>(_ n: Int, _ t: String, _ d: String, @ViewBuilder _ c: () -> C) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(n)").font(.body.weight(.bold)).foregroundStyle(Theme.onInk).frame(width: 32, height: 32).background(Circle().fill(Theme.ink))
            VStack(alignment: .leading, spacing: 10) { VStack(alignment: .leading, spacing: 3) { Text(t).font(.body.weight(.semibold)); Text(d).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }; c() }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func label(_ t: String, _ icon: String, _ wait: Bool, main: Bool) -> some View {
        HStack(spacing: 9) { if wait { ProgressView() } else { Image(systemName: icon) }; Text(t).lineLimit(1).minimumScaleFactor(0.8) }.font(.body.weight(.semibold)).foregroundStyle(main ? Theme.onInk : Theme.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 50).key(main).contentShape(.rect)
    }
    private func load(_ n: [PhotosPickerItem]) {
        guard !n.isEmpty else { return }; busy = true; problem = nil; sent = false
        Task { @MainActor in
            var o: [UIImage] = []
            for i in n { if let d = try? await i.loadTransferable(type: Data.self), let raw = UIImage(data: d) {
                let k = min(1, 1600 / max(raw.size.width, raw.size.height)), s = CGSize(width: (raw.size.width * k).rounded(), height: (raw.size.height * k).rounded()), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
                o.append(UIGraphicsImageRenderer(size: s, format: f).image { _ in raw.draw(in: CGRect(origin: .zero, size: s)) })
            } }
            photos = o; busy = false; if o.isEmpty { problem = L("Non riesco ad aprire queste foto. Provane altre.") }
        }
    }
    private func take(_ t: String) { if let p = Recipe.read(t) { problem = nil; plan = p } else { problem = L("Non riesco a leggere questa risposta. Copiala tutta, dalla prima parentesi graffa all'ultima, o chiedi all'IA di riscriverla.") } }
    private func make(_ p: Recipe.Plan) {
        if store.photoNew { store.photoNew = false; store.newProject() }; store.edit { $0.adopt(p) }; store.selected = nil; store.panel = nil; store.mark("stanza"); if store.project.ask == 0 { store.ask(1) }; done()
    }
}
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ v: UIActivityViewController, context: Context) {}
}

/// Tutto quello che c'è da fare per avere consigli giusti, con le spunte.
struct TodoPage: View {
    let close: () -> Void
    @Environment(Store.self) private var store
    var body: some View {
        let l = store.todo, n = l.filter(\.done).count
        PanelForm {
            Section { ForEach(l) { t in
                Button { go(t.id) } label: {
                    HStack(spacing: 13) {
                        Image(systemName: t.done ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(t.done ? Theme.good : Theme.soft)
                        VStack(alignment: .leading, spacing: 1) { Text(t.title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(t.say).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                        Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                    }.contentShape(.rect).padding(.vertical, 3)
                }.buttonStyle(.plain).accessibilityElement(children: .combine)
            } } header: { Text(L("\(n) di \(l.count) fatte")) }
            Section { Text(L("Più cose spunti, più i consigli sono i tuoi. Sala calcola i bassi tra 20 e 200 Hz: nella stanza vera qualcosa può cambiare, per questo la misura conta più di tutto.")).font(.subheadline).foregroundStyle(Theme.soft) }
            Section { Button(L("Rifai la configurazione"), systemImage: "arrow.counterclockwise") { close(); store.ask(0) } } footer: { Text(L("Ripassa stanza, casse, sub, ampli e posizioni una alla volta. Quello che hai scelto resta.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func go(_ id: String) {
        switch id {
        case "stanza": store.panel = .room
        case "casse": store.panel = .pickSpeaker
        case "sub": store.panel = .sub
        case "ampli": store.panel = .pickAmp
        case "posto": close(); withAnimation(.sala) { store.go(.room); store.arranging = true; store.top = true }
        case "materiali": close(); if store.project.queries.isEmpty { store.edit { $0.forget() } }; store.ask(5)
        case "limiti": close(); store.ask(6)
        case "misura": store.panel = .measure
        default: close(); store.mark("consigli"); store.go(.better)
        }
    }
}
extension Store {
    struct Todo: Identifiable { var id: String, title: String, say: String, done: Bool }
    var todo: [Todo] {
        let p = project, b = p.room.bounds; func d(_ k: String) -> Bool { p.done.contains(k) }
        return [
            Todo(id: "stanza", title: L("Misure della stanza"), say: Units.turn("\(num(b.x1 - b.x0, 2)) × \(num(b.y1 - b.y0, 2)) m"), done: d("stanza")),
            Todo(id: "casse", title: L("Le tue casse"), say: d("casse") ? p.speaker.label : L("Da scegliere"), done: d("casse")),
            Todo(id: "sub", title: L("Subwoofer"), say: p.subs.isEmpty ? (d("sub") ? L("Nessuno") : L("Ce l'hai o no?")) : p.subModel?.label ?? L("Costruito da te"), done: d("sub")),
            Todo(id: "ampli", title: L("Amplificatore"), say: p.amp.model?.label ?? (p.speaker.active ? L("Dentro le casse") : L("Da scegliere")), done: p.amp.model != nil || p.speaker.active),
            Todo(id: "posto", title: L("Casse e mobili al loro posto"), say: L("Trascinali dove sono davvero"), done: d("posto")),
            Todo(id: "materiali", title: L("Come sono fatte le tue cose"), say: L("Muri, tappeto, divano, tende"), done: p.queries.isEmpty),
            Todo(id: "limiti", title: L("Quanto vuoi cambiare"), say: d("limiti") ? (p.reach == 0 ? L("Sposto solo quello che ho") : p.reach == 1 ? L("Anche qualche pannello") : L("Tutto, basta che suoni meglio")) : L("Così propongo solo mosse che faresti"), done: d("limiti")),
            Todo(id: "consigli", title: L("Fai la prima mossa"), say: L("Quella che conta di più, nella pagina Suono"), done: d("consigli")),
            Todo(id: "misura", title: L("Misura la stanza"), say: L("Col microfono, così i consigli sono i tuoi"), done: !takes.isEmpty),
        ]
    }
}
