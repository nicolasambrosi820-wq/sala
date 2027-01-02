import SwiftUI

// La disposizione di tutta l'app, in tre regole:
// 1. in alto il nome e un tasto solo; 2. in basso una cosa da fare, con un pulsante pieno; 3. tutto il resto dietro "Altro", sempre nello stesso posto.

extension Store {
    /// Apre una pagina da "Altro": da lì si torna indietro invece di ricominciare.
    func open(_ p: Panel) { back = panel; panel = p }
    var moving: Bool { project.plan.contains { !$0.done } }
}
/// Il tondo accanto al pulsante pieno: indietro a sinistra, altro a destra.
struct RoundKey: View {
    var icon: String, name: String
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var side = 48.0
    var body: some View {
        Button(action: action) { Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: min(side, 64), height: min(side, 64)).background(Theme.ink.opacity(0.07), in: .circle).contentShape(.circle) }.buttonStyle(.plain).accessibilityLabel(Text(name))
    }
}
/// La riga di comandi di ogni scheda.
struct Actions: View {
    @Environment(Store.self) private var store
    var title: String, icon: String? = nil, busy = false, more = true, back: (() -> Void)? = nil, trash: (() -> Void)? = nil
    let action: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            if let back { RoundKey(icon: "chevron.left", name: L("Indietro"), action: back) }
            BigButton(title: title, icon: icon, busy: busy) { withAnimation { action() } }
            if let trash { RoundKey(icon: "trash", name: L("Togli"), action: trash) }
            if more { RoundKey(icon: "ellipsis", name: L("Altro")) { store.back = nil; store.panel = .more } }
        }
    }
}
/// Una scelta grande, con quello che c'è adesso.
struct Tile: View {
    @Environment(\.dynamicTypeSize) private var type
    var title: String, value: String, icon: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: icon).font(.title3).foregroundStyle(Theme.blue).frame(height: 28, alignment: .leading).padding(.bottom, 4)
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(type.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.8)
                Text(value).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(14).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect(cornerRadius: Theme.mid))
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}
/// Il contenuto di una scheda, con gli stessi margini ovunque.
struct Card<C: View, F: View>: View {
    @Environment(\.cardRoom) private var room
    @ViewBuilder var content: () -> C
    /// I pulsanti: stanno sotto il testo che scorre, così si vedono sempre anche a caratteri grandi.
    @ViewBuilder var foot: () -> F
    var body: some View { VStack(alignment: .leading, spacing: 14) { Fitted(limit: room - 96) { VStack(alignment: .leading, spacing: 14) { content() }.frame(maxWidth: .infinity, alignment: .leading) }; foot() }.padding(.horizontal, Theme.rim).padding(.top, 4).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading).transition(.swap) }
}

// MARK: Suono
struct SoundCard: View {
    @Environment(Store.self) private var store
    @Environment(\.dynamicTypeSize) private var type
    var body: some View {
        let p = store.project
        Group {
            if p.car != nil { CarBest() }
            else if p.plan.contains(where: { !$0.done }) { doing(p.plan) }
            else { now }
        }.transition(.swap)
    }
    private var stuck: String? { store.stuck }
    /// Quanto suona bene, cosa fare, un pulsante.
    @ViewBuilder private var now: some View {
        if let c = store.curve {
            let q = store.best, ready = store.fixes != nil, s = store.sound(c), bad = q?.id == "assetto" || store.project.wrong == .covered ? store.project.wrong : nil, steps = q.map { $0.project.steps(from: store.project) } ?? []
            Card {
                HStack(spacing: 14) {
                    if let v = store.score { Button { store.back = nil; store.panel = .score } label: { if Theme.nuova { Text("\(v.total)").font(.system(size: 52, weight: .bold)).tracking(-2).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink).fixedSize().contentShape(.rect) } else { Ring(value: v.total).contentShape(.circle) } }.buttonStyle(.plain).accessibilityHint(Text(L("Il voto"))) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bad?.title ?? (store.expert ? s.title : (store.score?.total ?? 0) >= 90 ? L("Suona molto bene") : s.plain)).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.8)
                        if let g = store.gained { Text(g).font(.subheadline.weight(.medium)).foregroundStyle(Theme.good).lineLimit(2) }
                        else if store.sample { Button { store.panel = .pickSpeaker } label: { Text(L("Casse d'esempio. Scegli le tue")).font(.subheadline.weight(.medium)).foregroundStyle(Theme.nuova ? Theme.soft : Theme.blue).lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 28).contentShape(.rect) }.buttonStyle(.plain) }
                        else { Text(bad?.say ?? (store.expert ? s.meaning : store.cause(q, s))).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(type.isAccessibilitySize ? 5 : 2) }
                    }
                    Spacer(minLength: 0)
                }
                if let q, !steps.isEmpty { Todos(steps: steps, note: store.climb(q), skip: q.id == "dsp" ? { withAnimation { store.cannot(q) } } : nil).transition(.swap) }
                else {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(!ready ? L("Cerco la mossa migliore") : q.map(store.move) ?? (store.refused ? L("Hai scartato le mosse che contano di più") : stuck == nil ? L("Non c'è niente da spostare") : L("Spostare non basta"))).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(4)
                        if !ready { TimelineView(.periodic(from: .now, by: 0.3)) { _ in Text(store.tried > 0 ? L("Posizioni provate: \(store.tried)") : L("Comincio a provare")).monospacedDigit().contentTransition(.numericText()) }.font(.subheadline).foregroundStyle(Theme.soft) }
                        else if let g = q.flatMap(store.climb) { Text(g).font(.subheadline).foregroundStyle(Theme.soft) }
                        else if q == nil, !store.refused, let t = stuck { Text(t).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(type.isAccessibilitySize ? 8 : 4) }
                        else if let t = store.spot { Text(t).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(3) }
                    }.fixedSize(horizontal: false, vertical: true).transition(.swap)
                }
            } foot: {
                if let q { Actions(title: q.buy ? L("Provalo nella stanza") : L("Fatto"), icon: q.buy ? nil : "checkmark") { store.finish(q) }.transition(.swap) }
                else if !ready { Actions(title: L("Un attimo"), busy: true) {}.transition(.swap) }
                else if store.refused { Actions(title: L("Rivedi le mosse")) { store.reconsider() } }
                else if store.measured == nil { Actions(title: L("Misura la stanza"), icon: "mic.fill") { store.back = nil; store.panel = .measure } }
                else { Actions(title: L("Prova altri posti per le casse"), busy: store.placing) { store.bestPlace() } }
            }.sensoryFeedback(.success, trigger: store.gained) { _, n in n != nil }
        } else { VStack(spacing: Theme.gap) { ProgressView(); Text(L("Calcolo come suonano i bassi dove ti siedi.")).font(.subheadline).foregroundStyle(Theme.soft).multilineTextAlignment(.center) }.frame(maxWidth: .infinity, minHeight: 150).padding(Theme.rim) }
    }
    /// Una mossa già disegnata nella stanza, da copiare in quella vera.
    private func doing(_ l: [Step]) -> some View {
        Card { Text(L("Fai così")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Todos(steps: l, note: nil) } foot: { Actions(title: L("Fatto"), icon: "checkmark") { store.finish() } }
    }
}
/// Tutto quello che c'è da fare, in una lista sola: cosa, quanti centimetri, e i numeri da mettere sulle manopole.
struct Todos: View {
    let steps: [Step]
    var note: String?, skip: (() -> Void)? = nil
    @Environment(Store.self) private var store
    @ScaledMetric(relativeTo: .body) private var side = 26.0
    /// Una mossa aperta per volta: delle altre si legge il titolo, così la stanza resta grande.
    @State private var chosen: String?
    private var shown: String? { steps.contains { $0.id == chosen } ? chosen : steps.first?.id }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: steps.count > 1 ? 4 : 14) { ForEach(steps) { s in if s.id == shown { row(s).padding(.vertical, steps.count > 1 ? 4 : 0) } else { brief(s) } } }.frame(maxWidth: .infinity, alignment: .leading)
            if let note { Text(note).font(.subheadline).foregroundStyle(Theme.soft) }
            if let skip { Button(action: skip) { Text(L("Non ho un equalizzatore")).font(.subheadline.weight(.medium)).foregroundStyle(Theme.blue).frame(minHeight: 36).contentShape(.rect) }.buttonStyle(.plain) }
        }
    }
    private func brief(_ s: Step) -> some View {
        Button { withAnimation(.sala) { chosen = s.id } } label: {
            HStack(spacing: 12) { Image(systemName: icon(s)).font(.body.weight(.medium)).foregroundStyle(Theme.blue).frame(width: side); Text(s.what).font(.body.weight(.medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading); Spacer(minLength: 0); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft) }.frame(minHeight: 44).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityHint(Text(L("Mostra come si fa")))
    }
    private func icon(_ s: Step) -> String { s.id.hasPrefix("cass") || s.id == "altezza" ? "hifispeaker" : s.id.hasPrefix("sub") ? "dot.square" : s.id == "posto" ? "sofa" : s.id == "regola" ? "dial.medium" : s.id == "eq" ? "slider.vertical.3" : "square.grid.2x2" }
    /// Quanto conta essere precisi col metro.
    private func room(_ s: Step) -> String? { guard let c = store.slack[s.id.hasPrefix("cassa") ? "casse" : s.id] else { return nil }; return c < 5 ? L("Sii preciso: qui contano anche 5 cm") : L("Puoi sbagliare di \(c) cm") }
    private func row(_ s: Step) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon(s)).font(.body.weight(.medium)).foregroundStyle(Theme.blue).frame(width: side, height: side * 0.85)
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 1) { Text(s.what).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(s.knobs == nil ? s.how : s.id == "eq" ? s.how : L("Dietro al sub. Se manca, saltala.")).font(.subheadline).foregroundStyle(Theme.soft); if let t = room(s) { Text(t).font(.footnote).foregroundStyle(Theme.soft) } }.fixedSize(horizontal: false, vertical: true)
                if let k = s.knobs {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) { ForEach(k.indices, id: \.self) { n in knob(k[n], both: s.id == "eq" || Lingua.italian) } }
                    if s.id == "eq" { ShareLink(item: k.map { "\($0.name)  \($0.value)  \($0.mark)" }.joined(separator: "\n")) { Label(L("Copia o manda i filtri"), systemImage: "square.and.arrow.up").font(.subheadline.weight(.medium)).foregroundStyle(Theme.blue).frame(minHeight: 32) }.buttonStyle(.plain) }
                }
            }
        }.accessibilityElement(children: s.id == "eq" ? .contain : .combine)
    }
    private func knob(_ k: Knob, both: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) { HStack(alignment: .firstTextBaseline, spacing: 4) { Text(k.name).font(.footnote); if both, k.mark != k.name { Text(k.mark).font(.footnote) } }.foregroundStyle(Theme.soft); Text(k.value).font(.body.weight(.bold)).monospacedDigit().foregroundStyle(Theme.ink) }
            .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).padding(.vertical, 7).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.small))
    }
}
extension Store {
    /// Nessuna mossa aiuta ma un difetto resta: si dice quale e cosa fare. Vuoto se va davvero bene.
    var stuck: String? { guard let s = score, s.total < 90, let l = s.faults.first(where: { !["profondi", "casse"].contains($0.part.id) }), l.points >= 3 else { return nil }; return l.part.say + (l.part.say.hasSuffix(".") ? " " : ". ") + (l.part.id == "regolari" ? L("Aiutano trappole grandi negli angoli.") : l.part.todo) }
    /// Le casse sono ancora quelle di partenza: il risultato c'è, ma non è il tuo.
    var sample: Bool { project.sample119 }
    func sound(_ c: Curve) -> Sound { var s = Sound(c.sum); if project.speaker.form == "f", project.subs.isEmpty { s.enough = 45 }; return s }
    /// La mossa in una frase.
    func move(_ q: Project.Fix) -> String { let m = q.id == "insieme" ? project.moves(to: q.project) : [], t = m.count > 1 ? m[0].0 : q.act.isEmpty ? q.name : q.act; return t.hasSuffix(".") ? String(t.dropLast()) : t }
    func climb(_ q: Project.Fix) -> String? { let a = score?.total ?? 0, b = Score(q).total; return b > a ? (q.buy ? L("Da comprare. ") : "") + L("Voto da \(a) a \(b)") + (b - a <= 2 ? L(". È un ritocco: prova e ascolta") : "") : q.buy ? L("Da comprare. ") : nil }
    /// Quanti passi, quanto tempo e quanto è sicuro.
    func effort(_ q: Project.Fix) -> String {
        let s = q.project.steps(from: project), a = score, b = Score(q); return (s.isEmpty ? "" : s.size + ". ") + (b.total > (a?.total ?? 0) ? L("Voto da \(a?.total ?? 0) a \(b.total), \(Project.Fix.sure(b.exact - (a?.exact ?? 0))).") : "")
    }
    /// Il motivo in parole normali, per chi non ne sa niente.
    func why(_ id: String) -> String? {
        switch id {
        case "insieme": L("Casse, sub e divano si influenzano a vicenda. Li ho provati insieme nella tua stanza: questa è la combinazione che suona meglio.")
        case "assetto": L("Tu e le due casse dovete formare un triangolo. Solo così la voce di chi canta sta in mezzo, come se fosse lì davanti.")
        case "posto": L("Nell'angolo i muri spingono sempre le stesse note: suonano più forti, durano di più e coprono le altre. Spostando il sub quelle note si calmano.")
        case "siediti": L("In ogni stanza ci sono punti dove una nota si raddoppia e altri dove sparisce. Spostarti di poco basta per uscirne, senza comprare niente.")
        case "casse": L("Il suono rimbalza sul muro dietro le casse e torna in ritardo: alcune note si cancellano. La distanza dal muro decide quali.")
        case "altezza": L("Gli alti escono dal tweeter come un fascio stretto. Se punta alle ginocchia o sopra la testa, piatti e voci arrivano spenti. All'altezza delle orecchie tornano chiari.")
        case "trappole": L("Assorbono le note basse che restano a girare negli angoli, così finiscono quando finisce la musica.")
        case "sub2", "due": L("Due sub in punti diversi si correggono a vicenda: dove uno crea un buco, l'altro lo riempie.")
        case "dsp": L("Un filtro abbassa solo le note troppo forti. Non riempie i buchi, ma toglie il rimbombo.")
        default: nil
        }
    }
    /// Le due distanze dai lati non sono uguali quando il divano è fuori centro: detto qui, se no sembra un errore.
    func uneven(_ q: Project.Fix) -> String {
        guard ["insieme", "assetto", "casse"].contains(q.id), let o = q.project.offAxis else { return "" }
        return " " + (o > 0 ? L("Le distanze dai lati sono diverse perché ti siedi \(o) cm più a destra del centro della stanza: le casse stanno alla stessa distanza da te, e questo conta di più.") : L("Le distanze dai lati sono diverse perché ti siedi \(-o) cm più a sinistra del centro della stanza: le casse stanno alla stessa distanza da te, e questo conta di più."))
    }
    /// La causa se si vede, altrimenti cosa senti. Una frase sola.
    func cause(_ q: Project.Fix?, _ s: Sound) -> String {
        let p = project
        if q?.id == "posto", let b = p.subs.first { let d = p.room.poly.indices.map { Sim.segment(b.x, b.y, p.room.poly[$0], p.room.poly[p.room.next($0)]) }.sorted(); if d.count > 1, d[1] < 0.75 { return L("Il sub è troppo vicino all'angolo.") }; return L("Il sub non è nel punto giusto.") }
        if q?.id == "siediti" { return L("Sei seduto in un punto sfortunato della stanza.") }; if q?.id == "altezza" { return p.lift < 0 ? L("Gli alti puntano sotto le tue orecchie.") : L("Gli alti passano sopra la tua testa.") }; if q?.id == "casse" { return L("Le casse non sono alla distanza giusta dal muro.") }
        if (score?.total ?? 0) >= 90 { return s.dip != nil ? L("Resta un piccolo buco nei bassi.") : s.peak != nil ? L("Resta una nota un po' forte.") : L("Le note basse arrivano tutte più o meno allo stesso volume.") }
        return s.meaning.components(separatedBy: ". ").first.map { $0.hasSuffix(".") ? $0 : $0 + "." } ?? ""
    }
}

// MARK: Stanza
/// Le quattro cose di cui è fatta una stanza, ognuna con la sua pagina, e un pulsante per metterle a posto.
struct RoomCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, r = p.room, b = r.bounds, w = r.openings.filter { $0.kind == .finestra }.count, d = r.openings.count - w
        Card {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Tile(title: L("Misure"), value: Units.area(b.x1 - b.x0, b.y1 - b.y0), icon: "ruler") { go(.room) }
                    Tile(title: L("Porte e finestre"), value: r.openings.isEmpty ? L("Nessuna") : [d == 0 ? nil : d == 1 ? L("1 porta") : L("\(d) porte"), w == 0 ? nil : w == 1 ? L("1 finestra") : L("\(w) finestre")].compactMap { $0 }.joined(separator: ", "), icon: "door.left.hand.closed") { go(.doors) }
                }
                HStack(spacing: 10) {
                    Tile(title: L("Mobili"), value: r.furniture.isEmpty ? L("Nessuno") : L("\(r.furniture.count) nella stanza"), icon: "sofa") { go(.things) }
                    Tile(title: L("Impianto"), value: p.speaker.label, icon: "hifispeaker") { go(.gear) }
                }
            }.fixedSize(horizontal: false, vertical: true)
        } foot: {
            Actions(title: L("Sposta le cose"), icon: "hand.draw", more: false) { store.selected = nil; store.arranging = true; store.top = true }
        }
    }
    private func go(_ p: Panel) { store.back = nil; store.panel = p }
}
/// Mobili: si tocca e compare nella stanza, pronto da trascinare.
struct ThingsPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    private static let first: [FurnitureKind] = [.divano, .mobileTV, .tv, .tappeto, .libreria, .tavolo, .armadio, .lettoDoppio, .poltrona]
    @State private var all = false
    var body: some View {
        let r = store.project.room, list = all ? Self.first + FurnitureKind.allCases.filter { !Self.first.contains($0) } : Self.first
        PanelForm {
            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                    ForEach(list) { k in Button { add(k) } label: { VStack(spacing: 6) { Image(systemName: k.icon).font(.title3).foregroundStyle(Theme.blue).frame(height: 30); Text(k.name).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity, minHeight: 82).padding(.horizontal, 4).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect) }.buttonStyle(.plain) }
                }.padding(.vertical, 6)
                if !all { Button(L("Tutti i mobili")) { withAnimation { all = true } } }
            } header: { Text(L("Tocca per aggiungere")) }
            if !r.furniture.isEmpty {
                Section {
                    ForEach(r.furniture) { f in NavigationLink { FurniturePage(id: f.id) } label: { LabeledContent { Text(Units.area(f.w, f.d)) } label: { Label(f.kind.name, systemImage: f.kind.icon) } } }.onDelete { s in store.selected = nil; store.edit { $0.room.furniture.remove(atOffsets: s) } }
                } header: { Text(L("Nella stanza")) } footer: { Text(L("I mobili grandi cambiano i bassi: armadio, libreria, pianoforte, mobile TV. Per gli strumenti è una stima.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
            let mine = store.saved.filter { $0.role == .mobile }
            if !mine.isEmpty { Section(L("I tuoi preferiti")) { ForEach(mine) { f in Button { withAnimation { store.place(f) }; close() } label: { Label(f.name, systemImage: f.furniture?.kind.icon ?? "star").contentShape(.rect) }.buttonStyle(.plain) }.onDelete { s in s.map { mine[$0] }.forEach(store.unkeep) } } }
        }
    }
    private func add(_ k: FurnitureKind) { let id = UUID(); close(); store.arranging = true; store.top = true; store.edit { $0.add(k, id: id) }; withAnimation { store.selected = .furniture(id) } }
}
/// La riga di un oggetto scelto mentre sposti: nome, distanza e tre comandi con scritto cosa fanno.
struct Tools: View {
    struct Tool: Identifiable { var id: String, icon: String; var act: () -> Void }
    var seat: Item? = nil
    let list: [Tool]
    var body: some View {
        HStack(spacing: 8) {
            if let seat { SeatMenu(item: seat) { Tools.face(L("Appoggia"), "square.stack.3d.down.right") } }
            ForEach(list) { t in Button(action: t.act) { Tools.face(t.id, t.icon) }.buttonStyle(.plain) }
        }
    }
    private static func face(_ t: String, _ icon: String) -> some View { VStack(spacing: 4) { Image(systemName: icon).font(.body.weight(.medium)).frame(height: 22); Text(t).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 56).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect) }
}
struct MoreRow: View {
    var title: String, detail = "", icon: String
    let action: () -> Void
    var body: some View { Button(action: action) { HStack { IconRow(title: title, detail: detail, icon: icon); Spacer(minLength: 6); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft) }.contentShape(.rect) }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton) }
}

// MARK: La cassa toccata
struct ItemCard: View {
    let item: Item
    @Environment(Store.self) private var store
    private var sub: Bool { if case .sub = item { true } else { false } }
    var body: some View { if store.nuova { nuova } else { prima } }
    private var prima: some View {
        let p = store.project
        return Card {
            VStack(alignment: .leading, spacing: 4) {
                Text(name(p)).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                if item == .amp { Text(p.ampSay).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } else { HStack(spacing: 6) {
                    Text(store.wall(item)).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(2).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); key("minus", -0.05)
                    Text(Units.long(store.gap(item))).font(.body.weight(.semibold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink).frame(width: 74); key("plus", 0.05)
                } }
            }
            if case .speaker = item, let t = p.steep > 9 ? L("Tweeter \(num(abs(p.lift) * 100, 0)) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie") : p.airNeed.back - p.airAround.back > 0.06 ? L("Meglio almeno \(Int((p.airNeed.back * 20).rounded()) * 5) cm: più profondità e voci più pulite.") : nil { Text(t).font(.subheadline).foregroundStyle(Theme.near).fixedSize(horizontal: false, vertical: true) }
        } foot: {
            Actions(title: L("Cambia modello"), trash: gone) { store.back = nil; store.panel = model }
        }
    }
    /// La scheda nuova: il nome, cosa puoi farci, le distanze col metro e un pulsante.
    private var nuova: some View {
        let p = store.project, l = p.reach(item), near = l.indices.min { l[$0].1 < l[$1].1 }
        return Card {
            VStack(alignment: .leading, spacing: 2) {
                Text(name(p)).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                Text(item == .amp ? p.ampSay : which(p)).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 4)
            HStack(alignment: .top, spacing: 0) {
                if case .speaker = item { tool(L("Cambia"), "arrow.left.arrow.right") { open(model) } }
                SeatMenu(item: item) { face(L("Appoggia"), "square.stack.3d.down.right") }
                if let g = page { tool(L("Regola"), "slider.horizontal.3") { open(g) } }
                if let s = sheet { tool(L("Scheda"), "doc.text") { open(s) } }
                if let gone { tool(L("Togli"), "trash", gone) }
            }
            if item != .amp, !l.isEmpty {
                Plaque {
                    ForEach(l.indices, id: \.self) { k in
                        HStack(spacing: 6) {
                            Text(l[k].0.from.capitalizedFirst).font(.body).foregroundStyle(Theme.soft).lineLimit(2).minimumScaleFactor(0.8); Spacer(minLength: 4)
                            if k == near { key("minus", -0.05) }
                            Text(Units.long(l[k].1)).font(.body.weight(.semibold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink).frame(minWidth: 70, alignment: k == near ? .center : .trailing)
                            if k == near { key("plus", 0.05) }
                        }.frame(minHeight: 56).overlay(alignment: .bottom) { if k != l.indices.last { Theme.line.frame(height: 1) } }
                    }
                }
            }
            if let t = warning(p) { Text(t).font(.subheadline).foregroundStyle(Theme.near).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
            else if let t = store.spot { Text(t).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        } foot: {
            if case .speaker = item { BigButton(title: L("Trova il posto migliore"), busy: store.placing) { store.bestPlace() } } else { BigButton(title: L("Cambia modello")) { open(model) } }
        }
    }
    private func open(_ p: Panel) { store.back = nil; store.panel = p }
    private func face(_ t: String, _ icon: String) -> some View { VStack(spacing: 7) { Image(systemName: icon).font(.title3.weight(.medium)).foregroundStyle(Theme.ink).frame(width: 52, height: 52).background(Theme.cell, in: .circle); Text(t).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.75) }.frame(maxWidth: .infinity).contentShape(.rect) }
    private func tool(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { face(t, icon) }.buttonStyle(Press()) }
    private var page: Panel? { switch item { case .speaker: .speakers; case .sub: .sub; case .amp: .amp; case .extra: .format; default: nil } }
    private var sheet: Panel? { switch item { case .speaker: .piece(.casse); case .sub: .piece(.sub); case .amp: .piece(.ampli); default: nil } }
    private func which(_ p: Project) -> String { if case .speaker(let n) = item, p.speakers.count > 1, p.speakers.indices.contains(n) { return p.angle(p.speakers[n]) < 0 ? L("Cassa sinistra") : L("Cassa destra") }; return SeatMenu<EmptyView>.now(item, p) }
    private func warning(_ p: Project) -> String? {
        guard case .speaker = item else { return nil }
        return p.steep > 9 ? L("Tweeter \(num(abs(p.lift) * 100, 0)) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie") : p.airNeed.back - p.airAround.back > 0.06 ? L("Meglio almeno \(Int((p.airNeed.back * 20).rounded()) * 5) cm: più profondità e voci più pulite.") : nil
    }
    /// Il sub, l'ampli e il surround si possono togliere da qui; le due casse no, senza non c'è niente da ascoltare.
    private var gone: (() -> Void)? {
        switch item {
        case .sub(let n): { withAnimation(.sala) { store.remove(sub: n) } }
        case .amp: { withAnimation(.sala) { store.selected = nil; store.edit { $0.amp = Amp() } } }
        default: nil
        }
    }
    private var model: Panel { switch item { case .amp: .pickAmp; case .sub: .pickSub; case .extra(let c): c == "c" ? .format : .pickSurround; default: .pickSpeaker } }
    private func name(_ p: Project) -> String { if item == .amp { return p.amp.model?.label ?? L("Ampli") }; if sub { return p.subModel?.label ?? L("Il tuo sub") }; if case .extra(let c) = item { return Channel(rawValue: c)?.name ?? L("Cassa") }; return p.speaker.label }
    private func key(_ i: String, _ d: Double) -> some View { Button { withAnimation(.sala) { store.nudge(item, d) } } label: { Image(systemName: i).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).background(Theme.ink.opacity(0.07), in: .circle).contentShape(.circle) }.buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(Text(d < 0 ? L("Più vicina") : L("Più lontana"))) }
}

// MARK: Altro
/// Una pagina sola per tutto quello che non è la cosa da fare adesso. Cambia con dove sei.
struct MorePage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    var body: some View {
        PanelForm {
            if let i = item { thing(i) } else if store.tab == .build { craft } else if store.project.car != nil {
                Section {
                    MoreRow(title: L("Tutti i consigli"), icon: "lightbulb") { store.open(.improve) }
                    MoreRow(title: L("Modello"), detail: L("Forma e misure"), icon: "car") { store.open(.room) }
                    MoreRow(title: L("Impianto"), detail: L("Casse e ampli"), icon: "hifispeaker") { store.open(.system) }
                }
            } else { sound }
        }
    }
    private var item: Item? { switch store.selected { case .speaker, .sub, .extra: store.tab == .build ? nil : store.selected; default: nil } }

    @ViewBuilder private var sound: some View {
        let p = store.project, l = store.todo, n = l.filter(\.done).count
        if store.gained != nil { Section { MoreRow(title: L("Annulla l'ultima mossa"), detail: L("Rimette tutto com'era"), icon: "arrow.uturn.backward") { close(); withAnimation { store.undo() } } } }
        if store.moving {
            Section {
                if FloorView.can { MoreRow(title: L("Vedilo sul tuo pavimento"), detail: L("Con la fotocamera, nel punto giusto"), icon: "arkit") { close(); store.floor = true } }
                MoreRow(title: L("Annulla la mossa"), detail: L("Rimette tutto com'era"), icon: "arrow.uturn.backward") { close(); withAnimation { store.dropPlan(); store.undo() } }
            } header: { Text(L("Questa mossa")) }
        } else if let q = store.best, p.plan.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(store.effort(q)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    if !q.hear.isEmpty { Label(q.hear, systemImage: "ear").font(.subheadline).foregroundStyle(Theme.ink) }
                    if let w = store.why(q.id) { Text(w + store.uneven(q)).font(.subheadline).foregroundStyle(Theme.soft) }
                    NoteStrip()
                }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
                if FloorView.can { MoreRow(title: L("Vedilo sul tuo pavimento"), detail: L("Con la fotocamera, nel punto giusto"), icon: "arkit") { close(); store.floor = true } }
                MoreRow(title: L("Non posso farla"), detail: L("Ne cerco un'altra"), icon: "hand.thumbsdown") { close(); withAnimation { store.cannot(q) } }
            } header: { Text(L("Perché questa mossa")) }
        }
        if store.nuova {
            Section {
                NavigationLink { PadsPage() } label: { IconRow(title: L("Pannelli acustici"), detail: L("Tipo, misura e posto"), icon: "square.grid.3x3.square") }
            if p.places.count > 1 { NavigationLink { Page(title: L("Per tutto il divano")) { Section { SofaSection(close: close) } } } label: { IconRow(title: L("Per tutto il divano"), detail: L("Come suona a chi ti sta accanto"), icon: "person.3") } }
                MoreRow(title: L("I tuoi ascolti"), icon: "ear") { store.open(.goals) }
            } header: { Text(L("Ascolto e trattamento")) }
        } else {
        Section {
            MoreRow(title: L("Prova altri posti per le casse"), icon: "scope") { close(); store.bestPlace() }
            MoreRow(title: L("Cose da fare"), detail: n < l.count ? L("\(n) di \(l.count)") : L("Tutte fatte"), icon: "checklist") { store.open(.todo) }
            NavigationLink { BuyPage() } label: { IconRow(title: L("Prima di comprare"), detail: L("Prova tappeti, tende, casse e ampli"), icon: "cart") }
            if store.expert { MoreRow(title: L("Correggi"), detail: L("Curva, equalizzatore, pannelli"), icon: "slider.horizontal.3") { store.open(.improve) } }
        } header: { Text(L("La tua stanza")) }
        Section {
            MoreRow(title: L("Ascolta prima e dopo"), detail: L("Con un brano tuo, in cuffia"), icon: "headphones") { store.open(.listen) }
            MoreRow(title: L("Guarda le onde"), detail: L("Il suono che si muove nella stanza"), icon: "dot.radiowaves.left.and.right") { store.open(.sound) }
            MoreRow(title: L("Misura la stanza"), detail: store.measured == nil ? L("Con il microfono") : L("Fatta in questo punto."), icon: "mic") { store.open(.measure) }
            if p.places.count > 1 { NavigationLink { Page(title: L("Per tutto il divano")) { Section { SofaSection(close: close) } } } label: { IconRow(title: L("Per tutto il divano"), detail: L("Come suona a chi ti sta accanto"), icon: "person.3") } }
        } header: { Text(L("Ascolta e misura")) }
        Section {
            MoreRow(title: L("Come funziona il suono"), detail: L("Lezioni da toccare e giochi"), icon: "book") { store.open(.discover) }
            MoreRow(title: L("Stanze da visitare"), detail: L("Impianti già pronti, da girare"), icon: "safari") { store.open(.explore) }
            MoreRow(title: L("Storia della stanza"), detail: L("Mosse e misure, giorno per giorno"), icon: "clock.arrow.circlepath") { store.open(.story) }
        } header: { Text(L("Scopri")) }
        }
    }
    @ViewBuilder private func thing(_ i: Item) -> some View {
        let p = store.project
        Section {
            if i == .amp { Text((p.ampVerdict.map { $0.title + ". " + ($0.why.first ?? "") + " " } ?? "") + L("Conta solo per il volume. Se basta, uno più costoso non cambia il voto; se non basta, il voto scende.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } else { SeatMenu(item: i) { HStack { Text(L("Dove sta")); Spacer(); Text(SeatMenu<EmptyView>.now(i, p)).foregroundStyle(Theme.soft); Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft) }.foregroundStyle(Theme.ink).contentShape(.rect) } }
            if case .speaker = i { AimRow(); if p.steep > 9, let q = p.level { Button(L("Porta i tweeter all'altezza delle orecchie")) { withAnimation { store.edit { $0 = q } } } } }
        } footer: { if case .sub = i, let f = p.support(i) { Text(L("Mettici sotto dei piedini di gomma, così \(f.kind == .libreria || f.kind == .scrivania ? "la" : "il") \(f.kind.name.lowercased()) non vibra.")).font(.footnote).foregroundStyle(Theme.soft) } }
        Section {
            if case .speaker = i { NavigationLink { DuelPage() } label: { IconRow(title: L("Confronta con un altro modello"), detail: L("Stessa stanza, stesso posto"), icon: "arrow.left.arrow.right") } }
            if case .speaker = i { MoreRow(title: L("Trova il posto migliore"), detail: L("Provo tutta la stanza"), icon: "scope") { close(); store.go(.better); store.bestPlace() } }
            MoreRow(title: L("Tutte le opzioni"), detail: i == .amp ? L("Dove sta, cavi, potenza") : L("Finitura, altezza, livello"), icon: "slider.horizontal.3") { store.open({ switch i { case .amp: .amp; case .sub: .sub; case .extra: .format; default: .speakers } }()) }
        }
    }
    @ViewBuilder private var craft: some View {
        let sub = store.shop == .sub, b = store.shopBox
        Section {
            HStack { IconRow(title: L("Quanti woofer"), detail: "", icon: "circle.grid.2x1"); Spacer(minLength: 8); Picker(L("Quanti woofer"), selection: Binding(get: { b.count }, set: { n in withAnimation { store.edit { $0.count(n, sub: sub) } } })) { ForEach(sub ? [1, 2] : [1, 2, 3, 4], id: \.self) { Text("\($0)").tag($0) } }.pickerStyle(.segmented).labelsHidden().frame(width: sub ? 90 : 150).disabled(b.single) }
            MoreRow(title: L("Altre proposte"), icon: "sparkles") { store.open(.step(.proposte)) }
            MoreRow(title: L("Confronta i tipi"), icon: "chart.xyaxis.line") { store.open(.step(.tipi)) }
            if !sub { MoreRow(title: L("Crossover"), detail: "\(num(store.project.passive.fc, 0)) Hz", icon: "point.3.connected.trianglepath.dotted") { store.open(.step(.incrocio)) } }
            MoreRow(title: L("Tagli e fori"), icon: "ruler") { store.open(.step(.tagli)) }
        } footer: { if store.lit != nil { Text(store.kind.info).font(.footnote).foregroundStyle(Theme.soft) } }
        Section {
            MoreRow(title: L("Come suona"), icon: "waveform") { store.open(.step(.suono)) }
            if !sub { MoreRow(title: L("Camera anecoica"), icon: "waveform.path.ecg.rectangle") { store.open(.step(.camera)) } }
            MoreRow(title: store.air ? L("Chiudi la cassa") : L("Guarda l'aria"), icon: "wind") { close(); withAnimation { store.open = false; store.step = nil; store.air.toggle() } }
        }
        if store.project.car == nil {
            Section {
                NavigationLink { PadsPage() } label: { IconRow(title: L("Pannelli acustici"), detail: L("Tipo, misura e posto"), icon: "square.grid.3x3.square") }
                if !store.project.room.recipes.isEmpty { NavigationLink { RecipesPage() } label: { IconRow(title: L("Costruiscili da te"), detail: L("La spesa e i tagli, uno per uno"), icon: "hammer") } }
            }
        }
        Section {
            if !store.undoStack.isEmpty { MoreRow(title: L("Annulla l'ultima modifica"), icon: "arrow.uturn.backward") { withAnimation { store.undo() } } }
            MoreRow(title: L("Ricomincia"), icon: "arrow.counterclockwise") { close(); withAnimation(.sala) { store.edit("fase") { if sub { $0.phaseSub = 0 } else { $0.phaseMain = 0 } }; store.board = false; store.air = false; store.open = true; store.step = nil } }
        }
    }
}
