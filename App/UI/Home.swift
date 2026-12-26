import SwiftUI

/// Le tre parti dell'app. Ognuna mostra una scheda sola, con una cosa da fare per volta.
enum Tab: Hashable { case better, room, build }

/// Il pulsante che dice cosa fare adesso. Uno pieno per schermata, sempre in basso a portata di pollice.
struct BigButton: View {
    @Environment(\.horizontalSizeClass) private var size
    var title: String, icon: String? = nil, main = true, busy = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) { if busy { ProgressView().tint(main ? Theme.onInk : Theme.ink) } else if let icon { Image(systemName: icon) }; Text(title).lineLimit(1).minimumScaleFactor(0.75) }
                .font(.body.weight(.semibold)).foregroundStyle(main ? Theme.onInk : Theme.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: size == .compact ? 48 : 54)
                .key(main).contentShape(.rect)
        }.buttonStyle(.plain).disabled(busy)
    }
}
/// Riga che porta a una pagina: icona sottile, nome e cosa c'è adesso.
struct Line: View {
    @Environment(\.horizontalSizeClass) private var size
    var title: String, value: String, icon: String
    var last = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.body.weight(.regular)).foregroundStyle(Theme.ink).frame(width: 28)
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                Spacer(minLength: 8); Text(value).font(.callout).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.75)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.soft)
            }.frame(minHeight: size == .compact ? 44 : 54).contentShape(.rect).overlay(alignment: .bottom) { if !last { Theme.line.frame(height: 1).padding(.leading, 42) } }
        }.buttonStyle(.plain)
    }
}
/// Voce piccola sotto il testo, per le cose che non sono il prossimo passo.
struct Small: View {
    var title: String, icon: String
    let action: () -> Void
    var body: some View { Button(action: action) { HStack(spacing: 6) { Image(systemName: icon).font(.footnote.weight(.medium)); Text(title).font(.subheadline.weight(.medium)).lineLimit(1) }.foregroundStyle(Theme.ink).frame(minHeight: 40).contentShape(.rect) }.buttonStyle(.plain) }
}
/// Impaginazione uguale ovunque: titolo grande, una frase, il resto. Sta sullo sfondo, senza riquadro.
struct Sheetlet<C: View>: View {
    @Environment(\.horizontalSizeClass) private var size
    private var slim: Bool { size == .compact }
    var title: String, say: String, back: (() -> Void)? = nil
    @ViewBuilder var content: () -> C
    var body: some View {
        VStack(alignment: .leading, spacing: slim ? 11 : 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: slim ? 3 : 6) {
                    Text(title).font((slim ? Font.title2 : .title).weight(.bold)).tracking(-0.6).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                    if !say.isEmpty { Text(say).font(slim ? .subheadline : .body).foregroundStyle(Theme.soft).lineLimit(4).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 0)
                if let back { Button(action: back) { Image(systemName: "xmark").font(.body.weight(.medium)).foregroundStyle(Theme.soft).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Torna indietro"))).padding(.top, -5).padding(.trailing, -12) }
            }
            content()
        }
        .padding(.horizontal, slim ? 20 : 24).padding(.top, slim ? 2 : 14).padding(.bottom, slim ? 8 : 14).frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Prima apertura
/// Una domanda per schermata, e la stanza sopra cambia mentre rispondi.
struct SetupCard: View {
    let at: Int
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.room.bounds
        Group {
            switch at {
            case 0:
                Sheetlet(title: L("Quanto è grande la stanza?"), say: L("Misura da muro a muro.")) {
                    Dots(at: 0, of: 5)
                    VStack(spacing: 10) { row(L("Larghezza"), b.x1 - b.x0, 1.8...10) { size(w: $0) }; row(L("Profondità"), b.y1 - b.y0, 1.8...12) { size(d: $0) }; row(L("Altezza"), p.room.ceiling.high, 2...4.5) { size(h: $0) } }
                    // Tre misure bastano per un primo risultato: il resto si aggiunge dopo, quando si è capito a cosa serve.
                    BigButton(title: L("Vedi come suona")) { store.quick() }
                    HStack(spacing: 10) { if ScanView.can { BigButton(title: L("Scansiona"), icon: "sensor.fill", main: false) { store.scan = true } } else { BigButton(title: L("Da una foto"), icon: "camera", main: false) { store.photoNew = false; store.photo = true } }; BigButton(title: L("Scelgo le casse"), main: false) { store.ask(1) } }
                }
            case 1: Sheetlet(title: L("Che casse hai?"), say: p.done.contains("casse") ? "\(p.speaker.label). \(p.speaker.seen == true ? L("Misure ricontrollate sulla scheda.") : L("Misure indicative, le puoi correggere."))" : L("Se non le trovi, scegline una simile.")) { nav { if p.done.contains("casse") { BigButton(title: L("Cambia"), main: false) { store.panel = .pickSpeaker }; BigButton(title: L("Sono queste")) { store.ask(2) } } else { BigButton(title: L("Cerca le mie"), icon: "magnifyingglass") { store.panel = .pickSpeaker } } } }
            // Chi ha cominciato da Costruisci il sub ce l'ha già in stanza: non si cancella rispondendo di fretta.
            case 2 where !p.subs.isEmpty: Sheetlet(title: L("Il subwoofer è questo?"), say: p.subModel?.label ?? L("Quello che stai costruendo.")) { nav { BigButton(title: "No", main: false) { withAnimation { store.edit { $0.subs = []; $0.tidy() } } }; BigButton(title: L("Sì")) { store.ask(p.speaker.active ? 4 : 3) } } }
            case 2: Sheetlet(title: L("Hai un subwoofer?"), say: L("La cassa che fa solo i bassi. Se non sai cos'è, rispondi no.")) { nav { BigButton(title: "No", main: false) { store.edit { $0.subs = []; $0.tidy() }; store.ask(p.speaker.active ? 4 : 3) }; BigButton(title: L("Sì, lo cerco")) { store.panel = .pickSub } } }
            case 3: Sheetlet(title: p.amp.model.map { $0.label } ?? L("Che amplificatore hai?"), say: p.amp.model == nil ? L("Serve a dirti se basta per le tue casse.") : p.ampSay) { nav { BigButton(title: p.amp.model == nil ? L("Salta") : L("Cambia"), main: false) { if p.amp.model == nil { store.ask(4) } else { store.panel = .pickAmp } }; BigButton(title: p.amp.model == nil ? L("Lo cerco") : L("Avanti")) { if p.amp.model == nil { store.panel = .pickAmp } else { store.ask(4) } } } }
            default: Sheetlet(title: L("Metti tutto al suo posto"), say: L("Trascina casse e mobili dove sono davvero. Tocca un muro per aggiungere porte e finestre.")) { nav { BigButton(title: L("È così"), icon: "checkmark") { store.ask(nil) } } }
            }
        }.id(at).transition(.opacity)
    }
    private func nav<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) { Dots(at: at, of: 5) { k in if k < at { store.ask(k) } }; HStack(spacing: 10) { Button { store.ask(at == 4 && store.project.speaker.active ? 2 : at - 1) } label: { Image(systemName: "chevron.left").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 54, height: 54).key(false).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Indietro"))); c() } }
    }
    private func size(w: Double? = nil, d: Double? = nil, h: Double? = nil) { let b = store.project.room.bounds; store.edit("misure") { $0.resize(w ?? b.x1 - b.x0, d ?? b.y1 - b.y0, h ?? $0.room.ceiling.high) } }
    private func row(_ t: String, _ v: Double, _ r: ClosedRange<Double>, _ set: @escaping (Double) -> Void) -> some View {
        HStack { Text(t).font(.body); Spacer(); ValuePill(label: t, text: Units.long(v), step: 0.1, tick: 0.05, range: r, value: Binding(get: { v }, set: set)) }
    }
}

// MARK: Stanza
struct RoomCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.room.bounds
        VStack(spacing: 0) {
            Line(title: L("Casse"), value: p.speaker.label, icon: "hifispeaker") { withAnimation(.smooth) { store.selected = .speaker(0) } }
            Line(title: L("Sub"), value: p.subs.isEmpty ? L("Nessuno") : p.subModel?.label ?? L("Costruito da te"), icon: "dot.square") { if p.subs.isEmpty { store.panel = .sub } else { withAnimation(.smooth) { store.selected = .sub(0) } } }
            Line(title: L("Ampli"), value: p.amp.model?.label ?? (p.speaker.active ? L("Dentro le casse") : L("Da scegliere")), icon: "amplifier") { store.panel = .amp }
            Line(title: L("Surround"), value: p.format.parts[0] > 2 ? p.formatName : p.subs.isEmpty ? L("No, solo stereo") : L("\(p.formatName), musica"), icon: "film") { store.panel = .format }
            Line(title: L("Stanza"), value: Units.area(b.x1 - b.x0, b.y1 - b.y0), icon: "ruler") { store.panel = .room }
            let l = store.todo, n = l.filter(\.done).count; Line(title: L("Cose da fare"), value: n < l.count ? L("\(n) di \(l.count)") : L("Tutte fatte"), icon: "checklist", last: true) { store.panel = .todo }
            BigButton(title: L("Sposta casse e mobili"), icon: "hand.draw") { withAnimation(.smooth) { store.arranging = true; store.top = true } }.padding(.top, 10)
        }.padding(.horizontal, 20).padding(.bottom, 6)
    }
}
struct CarCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        Sheetlet(title: L("La tua auto"), say: L("Scegli il modello, poi casse e sub. Il disegno è una prima versione: forma di base, non quella esatta.")) {
            HStack(spacing: 10) { BigButton(title: L("Modello"), main: false) { store.panel = .room }; BigButton(title: L("Casse e ampli")) { store.panel = .system } }
        }
    }
}

// MARK: Suono
/// Prima il problema, poi la cosa che rende di più, poi i passi da fare davvero. Mai due cose insieme.
struct BetterCard: View {
    @Environment(Store.self) private var store
    @State private var open = false
    @Environment(\.horizontalSizeClass) private var size
    private var slim: Bool { size == .compact }
    /// Il motivo in parole normali, per chi non ne sa niente.
    private func why(_ id: String) -> String? {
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
    private func uneven(_ q: Project.Fix) -> String {
        guard ["insieme", "assetto", "casse"].contains(q.id), let o = q.project.offAxis else { return "" }
        return " " + (o > 0 ? L("Le distanze dai lati sono diverse perché ti siedi \(o) cm più a destra del centro della stanza: le casse stanno alla stessa distanza da te, e questo conta di più.") : L("Le distanze dai lati sono diverse perché ti siedi \(-o) cm più a sinistra del centro della stanza: le casse stanno alla stessa distanza da te, e questo conta di più."))
    }
    /// Quanti passi, quanto tempo e quanto vale: gli stessi che poi si vedono uno per uno.
    private func sum(_ q: Project.Fix) -> String {
        let s = q.project.steps(from: store.project), a = store.score?.total ?? 0, sc = Score(q), b = sc.total, sure = Project.Fix.sure(sc.exact - (store.score?.exact ?? 0))
        return (q.buy ? L("Da comprare. ") : "") + (s.isEmpty ? "" : s.size + ". ") + (b > a ? L("Voto da \(a) a \(b), \(sure).") : "")
    }
    var body: some View {
        let p = store.project, todo = p.plan.firstIndex { !$0.done }
        Group {
            if p.car != nil { CarBest() }
            else if let k = todo { step(p.plan[k], k, p.plan.count) }
            else if !p.plan.isEmpty { done }
            else if Theme.fresh { neat }
            else { problem }
        }.transition(.opacity)
    }
    /// Il problema in due parole, una mossa sola, un pulsante.
    @ViewBuilder private var problem: some View {
        if let c = store.curve {
            let s = { var s = Sound(c.sum); if store.project.speaker.form == "f", store.project.subs.isEmpty { s.enough = 45 }; return s }(), q = store.best, ready = store.fixes != nil
            let moves: [(String, String)] = q?.id == "insieme" ? store.project.moves(to: q!.project) : []
            let bad = q?.id == "assetto" || store.project.wrong == .covered ? store.project.wrong : nil
            Sheetlet(title: bad?.title ?? (store.expert ? s.title : s.plain), say: slim && !open && bad == nil ? "" : bad?.say ?? (store.expert ? s.meaning : cause(q, s))) {
                ScoreLine().padding(.vertical, -6)
                NoteStrip()
                VStack(alignment: .leading, spacing: slim ? 9 : 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(!ready ? L("Cerco la mossa migliore") : q.map { trim(moves.count > 1 ? moves[0].0 : $0.act.isEmpty ? $0.name : $0.act) } ?? (store.refused ? L("Hai scartato le mosse che contano di più") : L("Non c'è niente da spostare"))).font((moves.count < 2 && (q?.act.count ?? 0) > 75 ? Font.callout : .body).weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(4).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0); if let q { if why(q.id) != nil { Button { withAnimation(.smooth(duration: 0.25)) { open.toggle() } } label: { Image(systemName: open ? "xmark.circle" : "questionmark.circle").font(.title3).foregroundStyle(Theme.soft).frame(width: 44, height: 30).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Perché?"))) } }
                    }
                    if open, let w = q.flatMap({ why($0.id) }) { Text((q.map { $0.hear.isEmpty ? "" : $0.hear + ". " } ?? "") + w + (q.map(uneven) ?? "")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                    else if !ready { TimelineView(.periodic(from: .now, by: 0.3)) { _ in HStack(spacing: 9) { ProgressView().controlSize(.small); Text(store.tried > 0 ? L("Posizioni provate: \(store.tried)") : L("Comincio a provare")).monospacedDigit().contentTransition(.numericText()) }.font(.subheadline).foregroundStyle(Theme.soft) } }
                    else if let t = q.map({ sum($0) + (store.expert ? " " + $0.say : "") }) ?? store.spot { Text(t).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(slim ? 1 : 3).fixedSize(horizontal: false, vertical: true) }
                    if let q { HStack(spacing: 10) { BigButton(title: L("Non posso"), main: false) { withAnimation { open = false; store.cannot(q) } }; BigButton(title: L("Mostrami")) { withAnimation { open = false; store.use(q) } } } }
                    else if !ready { EmptyView() }
                    else if store.refused { BigButton(title: L("Rivedi le mosse")) { withAnimation { store.reconsider() } } }
                    else { BigButton(title: L("Prova altri posti per le casse"), main: false, busy: store.placing) { store.bestPlace() } }
                }
                Trio()
            }
        } else { Sheetlet(title: L("Ascolto la stanza"), say: L("Calcolo come suonano i bassi dove ti siedi.")) { ProgressView().frame(maxWidth: .infinity, minHeight: 54) } }
    }
    /// Il vestito nuovo: quanto suona bene, una mossa, un pulsante. La curva e il perché stanno a un tocco.
    @ViewBuilder private var neat: some View {
        if let c = store.curve {
            let s = { var s = Sound(c.sum); if store.project.speaker.form == "f", store.project.subs.isEmpty { s.enough = 45 }; return s }(), q = store.best, ready = store.fixes != nil
            let moves: [(String, String)] = q?.id == "insieme" ? store.project.moves(to: q!.project) : []
            let bad = q?.id == "assetto" || store.project.wrong == .covered ? store.project.wrong : nil
            let p0 = store.project
            VStack(alignment: .leading, spacing: Theme.gap) {
                Button { store.panel = .score } label: {
                    HStack(spacing: 14) {
                        if let v = store.score { Ring(value: v.total) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bad?.title ?? (store.expert ? s.title : s.plain)).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.8)
                            Text(bad?.say ?? (store.expert ? s.meaning : cause(q, s))).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(2)
                        }.multilineTextAlignment(.leading)
                        Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                    }.contentShape(.rect)
                }.buttonStyle(.plain).accessibilityElement(children: .combine)
                if !p0.done.contains("casse") { Button { store.panel = .pickSpeaker } label: { HStack(spacing: 10) { Image(systemName: "hifispeaker").foregroundStyle(Theme.blue); Text(L("Queste sono casse d'esempio")).font(.subheadline).foregroundStyle(Theme.ink); Spacer(minLength: 4); Text(L("Scegli le tue")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue) }.lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 14).frame(minHeight: 44).background(Theme.blue.opacity(0.1), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain) }
                Divider()
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(!ready ? L("Cerco la mossa migliore") : q.map { trim(moves.count > 1 ? moves[0].0 : $0.act.isEmpty ? $0.name : $0.act) } ?? (store.refused ? L("Hai scartato le mosse che contano di più") : L("Non c'è niente da spostare"))).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(4)
                        if !ready { TimelineView(.periodic(from: .now, by: 0.3)) { _ in Text(store.tried > 0 ? L("Posizioni provate: \(store.tried)") : L("Comincio a provare")).monospacedDigit().contentTransition(.numericText()) }.font(.subheadline).foregroundStyle(Theme.soft) }
                        else if let t = q.map({ sum($0) + (store.expert ? " " + $0.say : "") }) ?? store.spot { Text(t).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(3) }
                    }.fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if !ready { ProgressView() } else { Button { withAnimation(.smooth(duration: 0.25)) { open.toggle() } } label: { Image(systemName: open ? "chevron.up.circle.fill" : "questionmark.circle").font(.title3).foregroundStyle(Theme.blue).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).padding(.trailing, -10).padding(.top, -10).accessibilityLabel(Text(L("Perché?"))) }
                }
                if open, ready { if let h = q?.hear, !h.isEmpty { Label(h, systemImage: "ear").font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink) }; if let w = q.flatMap({ why($0.id) }) { Text(w + (q.map(uneven) ?? "")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }; NoteStrip() }
                if let q { HStack(spacing: 10) { soft(L("Non posso")) { open = false; store.cannot(q) }; strong(L("Mostrami")) { open = false; store.use(q) } } }
                else if !ready { EmptyView() }
                else if store.refused { strong(L("Rivedi le mosse")) { store.reconsider() } }
                else { soft(L("Prova altri posti per le casse")) { store.bestPlace() }.disabled(store.placing) }
                Trio()
            }.padding(.horizontal, Theme.rim).padding(.top, 4).padding(.bottom, 10)
        } else { VStack(spacing: Theme.gap) { ProgressView(); Text(L("Calcolo come suonano i bassi dove ti siedi.")).font(.subheadline).foregroundStyle(Theme.soft).multilineTextAlignment(.center) }.frame(maxWidth: .infinity, minHeight: 150).padding(Theme.rim) }
    }
    private func strong(_ t: String, _ f: @escaping () -> Void) -> some View { Button { withAnimation { f() } } label: { Text(t).fontWeight(.semibold).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(Theme.blue) }
    private func soft(_ t: String, _ f: @escaping () -> Void) -> some View { Button { withAnimation { f() } } label: { Text(t).fontWeight(.semibold).lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity) }.buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.large).tint(Theme.blue) }
    /// La causa se si vede, altrimenti cosa senti. Una frase sola.
    private func cause(_ q: Project.Fix?, _ s: Sound) -> String {
        let p = store.project
        if q?.id == "posto", let b = p.subs.first { let d = p.room.poly.indices.map { Sim.segment(b.x, b.y, p.room.poly[$0], p.room.poly[p.room.next($0)]) }.sorted(); if d.count > 1, d[1] < 0.75 { return L("Il sub è troppo vicino all'angolo.") }; return L("Il sub non è nel punto giusto.") }
        if q?.id == "siediti" { return L("Sei seduto in un punto sfortunato della stanza.") }; if q?.id == "altezza" { return p.lift < 0 ? L("Gli alti puntano sotto le tue orecchie.") : L("Gli alti passano sopra la tua testa.") }; if q?.id == "casse" { return L("Le casse non sono alla distanza giusta dal muro.") }
        return s.meaning.components(separatedBy: ". ").first.map { $0.hasSuffix(".") ? $0 : $0 + "." } ?? ""
    }
    private func trim(_ t: String) -> String { t.hasSuffix(".") ? String(t.dropLast()) : t }
    private func step(_ q: Step, _ k: Int, _ n: Int) -> some View {
        Sheetlet(title: q.what, say: q.how) {
            Dots(at: k, of: n)
            HStack(spacing: 10) { BigButton(title: L("Annulla"), main: false) { withAnimation { store.dropPlan(); store.undo() } }; BigButton(title: L("Fatto"), icon: "checkmark") { withAnimation { store.tick(q.id) } } }
            if FloorView.can { Button { store.floor = true } label: { Label(L("Vedilo sul tuo pavimento"), systemImage: "arkit").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain) }
        }.id(q.id).sensoryFeedback(.impact(weight: .medium), trigger: k)
    }
    private var done: some View {
        Sheetlet(title: L("Mossa fatta"), say: (store.before.flatMap { a in store.score.map { $0.total > a ? L("Il voto è passato da \(a) a \($0.total). ") : "" } } ?? "") + L("Cerco la prossima, oppure misuri e vedi se nella stanza vera è andata così.")) {
            HStack(spacing: 10) { BigButton(title: L("Prossima"), main: false) { withAnimation { store.dropPlan() } }; BigButton(title: L("Misura"), icon: "mic.fill") { withAnimation { store.dropPlan() }; store.panel = .measure } }
        }
    }
}
/// Il voto come un anello: si legge prima ancora del numero.
struct Ring: View {
    var value: Int
    @ScaledMetric(relativeTo: .title3) private var side = 56.0
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.1), lineWidth: 5)
            Circle().trim(from: 0, to: Double(value) / 100).stroke(value < 45 ? Theme.ember : Theme.blue, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Text("\(value)").font(.title3.weight(.bold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink)
        }.padding(3).frame(width: side, height: side).animation(.smooth(duration: 0.6), value: value).accessibilityElement(children: .ignore).accessibilityLabel(Text("\(value) " + L("su 100")))
    }
}
/// Le cose che puoi fare col suono: sempre le stesse, sempre qui.
struct Trio: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 0) {
            one(L("Ascolta"), "headphones", .listen); one(L("Misura"), "mic", .measure); one(L("Onde in 3D"), "dot.radiowaves.left.and.right", .sound); if store.expert { one(L("Correggi"), "slider.horizontal.3", .improve) }
        }.padding(.top, 10).overlay(alignment: .top) { Theme.line.frame(height: 1) }
    }
    private func one(_ t: String, _ icon: String, _ p: Panel) -> some View {
        Button { store.panel = p } label: { VStack(spacing: 5) { Image(systemName: icon).font(.title3).frame(height: 24); Text(t).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 46).contentShape(.rect) }.buttonStyle(.plain)
    }
}
struct Dots: View {
    var at: Int, of: Int, tap: ((Int) -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) { ForEach(0..<max(1, of), id: \.self) { i in Capsule().fill(i <= at ? Theme.touch : Color.primary.opacity(0.13)).frame(height: 5).padding(.vertical, 8).contentShape(.rect).onTapGesture { tap?(i) } } }.padding(.vertical, -8)
            Text(L("Passo \(at + 1) di \(of)")).font(.footnote).foregroundStyle(Theme.soft)
        }.accessibilityElement(children: .ignore).accessibilityLabel(Text(L("Passo \(at + 1) di \(of)")))
    }
}

// MARK: Costruisci
/// Un passo per volta: quello che c'è adesso, cambialo o vai avanti.
struct BuildCard: View {
    enum Phase: CaseIterable { case cosa, cassa, tagli, montaggio, fine }
    @Environment(Store.self) private var store
    private var sub: Bool { store.shop == .sub }
    /// Letti ogni volta dal progetto: catturati fuori restavano quelli di prima.
    private var b: Box { store.shopBox }
    private var w: Woofer { store.shopWoofer }
    private let list = Phase.allCases
    private var key: WritableKeyPath<Project, Int> { sub ? \.phaseSub : \.phaseMain }
    private var at: Int { min(list.count - 1, max(0, store.project[keyPath: key])) }
    private func move(_ k: Int) { let n = min(list.count - 1, max(0, k)); withAnimation(.smooth) { store.edit("fase") { $0[keyPath: key] = n }; stage(list[n]) } }
    /// Cosa si vede sopra: la cassa intera, i pezzi o il crossover.
    private func stage(_ f: Phase) { store.board = false; if f != .cassa { store.air = false }; store.open = f == .cosa || f == .tagli; store.step = f == .montaggio ? now : nil }
    private var stepKey: WritableKeyPath<Project, Int> { sub ? \.stepSub : \.stepMain }
    private var steps: Int { Build.steps(store.shopBox, main: !sub).count }
    private var now: Int { min(steps - 1, max(0, store.project[keyPath: stepKey])) }
    var body: some View {
        let bad = Build.problems(b, w, main: !sub)
        Group {
            switch list[at] {
            case .cosa:
                let kind = store.kind, own = store.lit == nil
                Sheetlet(title: L("Cosa costruisci?"), say: own ? L("Personalizzato. Tocca una grandezza per una proposta dell'app.") : kind.info) {
                    Picker(L("Tipo"), selection: Binding(get: { kind }, set: { store.turn($0) })) { ForEach([Style.torre, .scaffale, .monitor, .sub]) { Text($0.name).tag($0) } }.pickerStyle(.segmented).controlSize(.large)
                    Picker(L("Grandezza"), selection: Binding(get: { store.lit ?? -1 }, set: { store.design(kind, $0) })) { Text(L("Piccola")).tag(0); Text(L("Media")).tag(1); Text(L("Grande")).tag(2) }.pickerStyle(.segmented).controlSize(.large)
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.designing ? L("Provo il catalogo sulla tua stanza") : b.count == 1 ? w.name : "\(b.count) × \(w.name)").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                            Text(store.designing ? L("\(Drivers.all.count) altoparlanti, un attimo.") : L("Scende a \(num(Audio.f3(w, b), 0)) Hz, \(num(b.w, 0)) × \(num(b.h, 0)) × \(num(b.d, 0)) cm") + (sub ? "" : store.project.tweeterTail)).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0); if store.designing { ProgressView() }
                    }
                    pair(L("Altre proposte"), { store.panel = .step(.proposte) })
                }
            case .cassa:
                Sheetlet(title: L("Progettala"), say: "") {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            Image(systemName: "circle.grid.2x1").font(.body).foregroundStyle(Theme.ink).frame(width: 28); Text(L("Quanti woofer")).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Spacer(minLength: 8)
                            Picker(L("Quanti woofer"), selection: Binding(get: { b.count }, set: { n in withAnimation { store.edit { $0.count(n, sub: sub) } } })) { ForEach(sub ? [1, 2] : [1, 2, 3, 4], id: \.self) { Text("\($0)").tag($0) } }.pickerStyle(.segmented).frame(width: sub ? 90 : 160).disabled(b.single)
                        }.frame(minHeight: 54).overlay(alignment: .bottom) { Theme.line.frame(height: 1).padding(.leading, 42) }
                        Line(title: sub ? L("Altoparlante") : "Woofer", value: w.name, icon: "circle.circle") { store.panel = .step(.cono) }
                        Line(title: Lingua.italian ? "Cassa" : "Box", value: L("\(b.kind.name), \(num(b.litres, 0)) litri"), icon: "shippingbox") { store.panel = .step(.cassa) }
                        Line(title: L("Confronta i tipi"), value: "", icon: "chart.xyaxis.line") { store.panel = .step(.tipi) }
                        if !sub { Line(title: L("Camera anecoica"), value: "", icon: "waveform.path.ecg.rectangle") { store.panel = .step(.camera) } }
                        Line(title: store.air ? L("Chiudi la cassa") : L("Guarda l'aria"), value: "", icon: "wind", last: sub) { withAnimation { store.open = false; store.step = nil; store.air.toggle() } }
                        if !sub { Line(title: L("Crossover"), value: "\(num(store.project.passive.fc, 0)) Hz", icon: "point.3.connected.trianglepath.dotted", last: true) { store.panel = .step(.incrocio) } }
                    }
                    if let q = bad.first { Label(q, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(Theme.ember).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
                    pair(L("Come suona"), { store.panel = .step(.suono) })
                }
            case .tagli: Sheetlet(title: L("Taglia il legno"), say: L("\(b.wood.name) da \(num(b.t * 10, 0)) mm. Nella pagina trovi misure, fori e come metterli sul foglio.")) { dots; pair(L("Vedi i tagli"), { store.panel = .step(.tagli) }) }
            case .montaggio:
                let all = Build.steps(b, main: !sub), k = now
                Sheetlet(title: all[k].title, say: all[k].text) {
                    Dots(at: k, of: all.count) { assemble($0) }
                    HStack(spacing: 10) { BigButton(title: L("Indietro"), main: false) { if k == 0 { move(at - 1) } else { assemble(k - 1) } }; BigButton(title: L("Fatto"), icon: "checkmark") { if k == all.count - 1 { move(at + 1) } else { assemble(k + 1) } } }
                }.onAppear { store.step = k }
            case .fine:
                Sheetlet(title: used ? L("È nella stanza") : L("Finito"), say: used ? L("È già nei calcoli: guarda in Suono cosa cambia.") : L("Mettilo nella stanza: Sala ti dice come suona da te e dove va.")) {
                    if used { BigButton(title: L("Senti in Suono")) { store.go(.better) } } else { BigButton(title: L("Mettilo nella stanza")) { store.place() } }
                    HStack(spacing: 10) { BigButton(title: L("Ricomincia"), main: false) { move(0) }; BigButton(title: L("Come suona"), main: false) { store.panel = .step(.suono) } }
                }
            }
        }
        .id("\(sub)\(at)").transition(.opacity)
    }
    private var used: Bool { store.placed }
    private var dots: some View { Dots(at: at, of: list.count - 1) { move($0) } }
    private func assemble(_ k: Int) { withAnimation { store.edit("passo") { $0[keyPath: stepKey] = k } }; store.step = k }
    private func pair(_ t: String, _ f: @escaping () -> Void) -> some View { HStack(spacing: 10) { BigButton(title: t, main: false, action: f); BigButton(title: L("Avanti"), icon: nil) { move(at + 1) } } }
}
/// Le pagine di Costruisci che si aprono dalla scheda.
enum Craft: Hashable { case proposte, tipi, cono, cassa, incrocio, tagli, suono, camera }
