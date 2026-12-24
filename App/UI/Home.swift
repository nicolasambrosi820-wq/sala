import SwiftUI

/// Le tre parti dell'app. Ognuna mostra una scheda sola, con una cosa da fare per volta.
enum Tab: Hashable { case better, room, build }

/// Il pulsante che dice cosa fare adesso. Uno pieno per schermata, sempre in basso a portata di pollice.
struct BigButton: View {
    var title: String, icon: String? = nil, main = true, busy = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) { if busy { ProgressView().tint(main ? Theme.onInk : Theme.ink) } else if let icon { Image(systemName: icon) }; Text(title).lineLimit(1).minimumScaleFactor(0.75) }
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(main ? Theme.onInk : Theme.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 54)
                .background(RoundedRectangle(cornerRadius: 14).fill(main ? Theme.ink : Theme.quiet)).contentShape(.rect)
        }.buttonStyle(.plain).disabled(busy)
    }
}
/// Riga che porta a una pagina: icona sottile, nome e cosa c'è adesso.
struct Line: View {
    var title: String, value: String, icon: String
    var last = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 19, weight: .regular)).foregroundStyle(Theme.ink).frame(width: 28)
                Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer(minLength: 8); Text(value).font(.system(size: 16)).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.75)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.soft)
            }.frame(minHeight: 54).contentShape(.rect).overlay(alignment: .bottom) { if !last { Theme.line.frame(height: 1).padding(.leading, 42) } }
        }.buttonStyle(.plain)
    }
}
/// Voce piccola sotto il testo, per le cose che non sono il prossimo passo.
struct Small: View {
    var title: String, icon: String
    let action: () -> Void
    var body: some View { Button(action: action) { HStack(spacing: 6) { Image(systemName: icon).font(.system(size: 14, weight: .medium)); Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1) }.foregroundStyle(Theme.ink).frame(minHeight: 40).contentShape(.rect) }.buttonStyle(.plain) }
}
/// Impaginazione uguale ovunque: titolo grande, una frase, il resto. Sta sullo sfondo, senza riquadro.
struct Sheetlet<C: View>: View {
    var title: String, say: String, back: (() -> Void)? = nil
    @ViewBuilder var content: () -> C
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.system(size: 32, weight: .bold)).tracking(-0.6).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                    if !say.isEmpty { Text(say).font(.system(size: 17)).foregroundStyle(Theme.soft).lineLimit(4).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 0)
                if let back { Button(action: back) { Image(systemName: "xmark").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.soft).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text("Torna indietro")).padding(.top, -5).padding(.trailing, -12) }
            }
            content()
        }
        .padding(.horizontal, 24).padding(.top, 14).padding(.bottom, 14).frame(maxWidth: .infinity, alignment: .leading)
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
                Sheetlet(title: "Quanto è grande la stanza?", say: "Misura da muro a muro.") {
                    VStack(spacing: 10) { row("Larghezza", b.x1 - b.x0, 1.8...10) { size(w: $0) }; row("Profondità", b.y1 - b.y0, 1.8...12) { size(d: $0) }; row("Altezza", p.room.ceiling.high, 2...4.5) { size(h: $0) } }
                    HStack(spacing: 10) { BigButton(title: "Da una foto", icon: "camera", main: false) { store.photoNew = false; store.photo = true }; BigButton(title: "Avanti") { store.ask(1) } }
                }
            case 1: Sheetlet(title: "Che casse hai?", say: p.done.contains("casse") ? "\(p.speaker.full). \(p.speaker.seen == true ? "Misure ricontrollate sulla scheda." : "Misure indicative, le puoi correggere.")" : "Se non le trovi, scegline una simile.") { nav { if p.done.contains("casse") { BigButton(title: "Cambia", main: false) { store.panel = .pickSpeaker }; BigButton(title: "Sono queste") { store.ask(2) } } else { BigButton(title: "Cerca le mie", icon: "magnifyingglass") { store.panel = .pickSpeaker } } } }
            case 2: Sheetlet(title: "Hai un subwoofer?", say: "La cassa che fa solo i bassi. Se non sai cos'è, rispondi no.") { nav { BigButton(title: "No", main: false) { store.edit { $0.subs = []; $0.tidy() }; store.ask(p.speaker.active ? 4 : 3) }; BigButton(title: "Sì, lo cerco") { store.panel = .pickSub } } }
            case 3: Sheetlet(title: p.amp.model.map { $0.full } ?? "Che amplificatore hai?", say: p.amp.model == nil ? "Serve a dirti se basta per le tue casse." : p.ampSay) { nav { BigButton(title: p.amp.model == nil ? "Salta" : "Cambia", main: false) { if p.amp.model == nil { store.ask(4) } else { store.panel = .pickAmp } }; BigButton(title: p.amp.model == nil ? "Lo cerco" : "Avanti") { if p.amp.model == nil { store.panel = .pickAmp } else { store.ask(4) } } } }
            default: Sheetlet(title: "Metti tutto al suo posto", say: "Trascina casse e mobili dove sono davvero. Tocca un muro per aggiungere porte e finestre.") { nav { BigButton(title: "È così", icon: "checkmark") { store.ask(nil) } } }
            }
        }.id(at).transition(.opacity)
    }
    private func nav<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) { Dots(at: at, of: 5) { k in if k < at { store.ask(k) } }; HStack(spacing: 10) { Button { store.ask(at == 4 && store.project.speaker.active ? 2 : at - 1) } label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink).frame(width: 54, height: 54).background(RoundedRectangle(cornerRadius: 14).fill(Theme.quiet)).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text("Indietro")); c() } }
    }
    private func size(w: Double? = nil, d: Double? = nil, h: Double? = nil) { let b = store.project.room.bounds; store.edit("misure") { $0.resize(w ?? b.x1 - b.x0, d ?? b.y1 - b.y0, h ?? $0.room.ceiling.high) } }
    private func row(_ t: String, _ v: Double, _ r: ClosedRange<Double>, _ set: @escaping (Double) -> Void) -> some View {
        HStack { Text(t).font(.system(size: 17)); Spacer(); ValuePill(label: t, text: "\(num(v, 2)) m", step: 0.1, tick: 0.05, range: r, value: Binding(get: { v }, set: set)) }
    }
}
/// Quanto vale il risultato che stai guardando, e cosa manca per renderlo più vero.
struct TrustBadge: View {
    @Environment(Store.self) private var store
    var body: some View {
        let t = store.trust
        Small(title: t.name, icon: t.measured ? "checkmark.seal" : "scope") { store.panel = .trust }.accessibilityHint(Text("Quanto fidarti di questo risultato"))
    }
}
struct TrustPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let t = store.trust
        PanelForm {
            Section { ForEach(t.items) { i in HStack(spacing: 13) { Image(systemName: i.ok ? "checkmark.circle.fill" : "circle.dashed").font(.system(size: 22)).foregroundStyle(i.ok ? Theme.ink : Theme.ember); VStack(alignment: .leading, spacing: 1) { Text(i.name); Text(i.say).font(.subheadline).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true) } }.padding(.vertical, 2) } }
            if !t.measured { Section { NavigationLink { MeasurePanel() } label: { IconRow(title: "Misura col telefono", detail: "Il passo che conta di più", icon: "mic.fill") } } }
            Section { Text("Sala calcola le onde nella tua stanza tra 20 e 200 Hz, dove è la stanza a decidere come suonano i bassi. Muri, porte e mobili veri possono spostare rimbombi e buchi: per questo una misura vale più di qualsiasi calcolo.").foregroundStyle(Color.secondary); Text("Voci e alti dipendono soprattutto dalle casse: lì l'app dà indicazioni, non numeri.").foregroundStyle(Color.secondary) } header: { Text("Cosa può sbagliare") }
        }
    }
}

// MARK: Stanza
struct RoomCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.room.bounds
        VStack(spacing: 0) {
            ScoreLine().padding(.bottom, 2)
            Line(title: "Casse", value: p.speaker.full, icon: "hifispeaker") { store.panel = .speakers }
            Line(title: "Sub", value: p.subs.isEmpty ? "Nessuno" : p.subModel?.full ?? "Costruito da te", icon: "hifispeaker.fill") { store.panel = .sub }
            Line(title: "Ampli", value: p.amp.model?.full ?? (p.speaker.active ? "Dentro le casse" : "Da scegliere"), icon: "amplifier") { store.panel = .amp }
            Line(title: "Stanza", value: "\(num(b.x1 - b.x0, 2)) × \(num(b.y1 - b.y0, 2)) m", icon: "ruler") { store.panel = .room }
            Line(title: "Film", value: p.format == .stereo ? "Solo musica" : p.formatName, icon: "film", last: true) { store.panel = .format }
            BigButton(title: "Sposta casse e mobili", icon: "hand.draw") { withAnimation(.smooth) { store.arranging = true; store.top = true } }.padding(.top, 12)
            Text("Oppure tieni premuta una cosa e trascinala.").font(.system(size: 14)).foregroundStyle(Theme.soft).padding(.top, 8)
        }.padding(.horizontal, 24).padding(.vertical, 6)
    }
}
struct CarCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        Sheetlet(title: "La tua auto", say: "Scegli il modello, poi casse e sub.") {
            HStack(spacing: 10) { BigButton(title: "Modello", main: false) { store.panel = .room }; BigButton(title: "Casse e ampli") { store.panel = .system } }
        }
    }
}

/// Tutto quello che si può fare, ognuno con una frase che dice a cosa serve.
struct ToolRows: View {
    @Environment(Store.self) private var store
    var body: some View {
        let auto = store.project.car != nil
        VStack(spacing: 0) {
            if !auto {
                row("Ascolta prima e dopo", "Senti con le cuffie come cambierebbero i bassi", "headphones") { store.go(.better); store.panel = .listen }
                row("Misura col telefono", "Il microfono controlla se i calcoli sono giusti", "mic") { store.go(.better); store.panel = .measure }
                row("Vedi il suono in 3D", "Le onde che girano nella tua stanza", "dot.radiowaves.left.and.right") { store.go(.better); store.panel = .sound }
                row("Voto a bassi e posizione", "Come farlo salire, senza giudicare le casse", "gauge.with.needle") { store.panel = .score }
                row("Tutti i consigli", "Ogni rimedio, dal più utile al meno", "list.bullet") { store.go(.better); store.panel = .fixes }
                row("Siediti sul divano", "Guardi la stanza con i tuoi occhi", "sofa") { store.panel = nil; store.sit(true) }
                row(store.top ? "Torna in 3D" : "Guarda dall'alto", "La piantina, comoda per spostare le cose", store.top ? "cube" : "square.dashed") { store.panel = nil; store.top.toggle() }
            }
            if store.expert, !auto {
                row("Nota per nota", "Quanto è forte ogni frequenza", "waveform") { store.go(.better); withAnimation(.smooth) { store.noting = true } }
                row("Filtri e rimedi", "Equalizzatore, ritardi e incroci", "slider.horizontal.3") { store.go(.better); store.panel = .improve }
            }
            Toggle(isOn: Binding(get: { store.expert }, set: { v in withAnimation { store.expert = v } })) { VStack(alignment: .leading, spacing: 1) { Text("Modo esperto").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.ink); Text("Mostra numeri, curve e filtri").font(.system(size: 14)).foregroundStyle(Theme.soft) } }.tint(Theme.ink).padding(.vertical, 12)
        }
    }
    private func row(_ t: String, _ say: String, _ icon: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 19)).foregroundStyle(Theme.ink).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) { Text(t).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.ink); Text(say).font(.system(size: 14)).foregroundStyle(Theme.soft).lineLimit(2).multilineTextAlignment(.leading) }
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.soft)
            }.padding(.vertical, 10).frame(minHeight: 56).contentShape(.rect).overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
        }.buttonStyle(.plain)
    }
}

// MARK: Suono
/// Prima il problema, poi la cosa che rende di più, poi i passi da fare davvero. Mai due cose insieme.
struct BetterCard: View {
    @Environment(Store.self) private var store
    @State private var open = false
    /// Il motivo in parole normali, per chi non ne sa niente.
    private func why(_ id: String) -> String? {
        switch id {
        case "assetto": "Tu e le due casse dovete formare un triangolo. Solo così la voce di chi canta sta in mezzo, come se fosse lì davanti."
        case "posto": "Nell'angolo i muri spingono sempre le stesse note: suonano più forti, durano di più e coprono le altre. Spostando il sub quelle note si calmano."
        case "siediti": "In ogni stanza ci sono punti dove una nota si raddoppia e altri dove sparisce. Spostarti di poco basta per uscirne, senza comprare niente."
        case "casse": "Il suono rimbalza sul muro dietro le casse e torna in ritardo: alcune note si cancellano. La distanza dal muro decide quali."
        case "trappole": "Assorbono le note basse che restano a girare negli angoli, così finiscono quando finisce la musica."
        case "sub2", "due": "Due sub in punti diversi si correggono a vicenda: dove uno crea un buco, l'altro lo riempie."
        case "dsp": "Un filtro abbassa solo le note troppo forti. Non riempie i buchi, ma toglie il rimbombo."
        default: nil
        }
    }
    var body: some View {
        let p = store.project, todo = p.plan.firstIndex { !$0.done }
        Group {
            if p.car != nil { Sheetlet(title: "La tua auto", say: "Curva, consigli e filtri.") { BigButton(title: "Apri i consigli") { store.panel = .improve } } }
            else if store.noting { NoteCard() }
            else if let k = todo { step(p.plan[k], k, p.plan.count) }
            else if !p.plan.isEmpty { done }
            else { problem }
        }.transition(.opacity)
    }
    /// Il problema in due parole, una mossa sola, un pulsante.
    @ViewBuilder private var problem: some View {
        if let c = store.curve {
            let s = { var s = Sound(c.sum); if store.project.speaker.form == "f", store.project.subs.isEmpty { s.enough = 45 }; return s }(), q = store.best, ready = store.fixes != nil
            let bad = q?.id == "assetto" ? store.project.wrong : nil
            Sheetlet(title: bad?.title ?? (store.expert ? s.title : s.plain), say: bad?.say ?? (store.expert ? s.meaning : cause(q, s))) {
                ScoreLine().padding(.vertical, -6)
                if bad == nil, store.expert || store.wide || store.ghost != nil { MiniCurve() }
                if bad == nil, let t = store.swapped { Text(t).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                Theme.line.frame(height: 1)
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(!ready ? "Cerco la mossa migliore" : q.map { trim($0.act.isEmpty ? $0.name : $0.act) } ?? "Non c'è niente da spostare").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        Text(!ready ? "Provo tutto sulla tua stanza." : q == nil && store.spot != nil ? store.spot! : q.map { store.expert || $0.id == "assetto" ? $0.say : s.plainChange(c.sum, $0.curve) } ?? (store.refused ? "Hai scartato le mosse che contano di più." : "Ho provato tutti i rimedi: nessuno cambia in modo che si senta.")).font(.system(size: 15)).foregroundStyle(Theme.soft).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0); if ready { VStack(alignment: .trailing, spacing: 0) { TrustBadge().padding(.top, -10); if let q { Text(q.buy ? "Da comprare" : "Gratis").font(.system(size: 14, weight: .semibold)).foregroundStyle(q.buy ? Theme.soft : Theme.ember) } } }
                }
                if let w = q.flatMap({ why($0.id) }) {
                    Button { withAnimation(.smooth(duration: 0.25)) { open.toggle() } } label: { HStack(spacing: 6) { Text("Perché?").font(.system(size: 15, weight: .semibold)); Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 11, weight: .bold)); Spacer() }.foregroundStyle(Theme.ink).frame(minHeight: 28).contentShape(.rect) }.buttonStyle(.plain).padding(.vertical, -6)
                    if open || store.wide { Text(w).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                }
                if let q { HStack(spacing: 10) { BigButton(title: "Non posso", main: false) { withAnimation { store.cannot(q) } }; BigButton(title: "Mostrami") { withAnimation { store.use(q) } } } }
                else { HStack(spacing: 10) { if ready { if store.refused { BigButton(title: "Rivedi le mosse", main: false) { withAnimation { store.reconsider() } } } else { BigButton(title: "Posto casse", main: false, busy: store.placing) { store.bestPlace() } } }; BigButton(title: ready ? "Misura" : "Un attimo", busy: !ready) { store.panel = .measure } } }
            }
        } else { Sheetlet(title: "Ascolto la stanza", say: "Calcolo come suonano i bassi dove ti siedi.") { ProgressView().frame(maxWidth: .infinity, minHeight: 54) } }
    }
    /// La causa se si vede, altrimenti cosa senti. Una frase sola.
    private func cause(_ q: Project.Fix?, _ s: Sound) -> String {
        let p = store.project
        if q?.id == "posto", let b = p.subs.first { let d = p.room.poly.indices.map { Sim.segment(b.x, b.y, p.room.poly[$0], p.room.poly[p.room.next($0)]) }.sorted(); if d.count > 1, d[1] < 0.75 { return "Il sub è troppo vicino all'angolo." }; return "Il sub non è nel punto giusto." }
        if q?.id == "siediti" { return "Sei seduto in un punto sfortunato della stanza." }; if q?.id == "casse" { return "Le casse non sono alla distanza giusta dal muro." }
        return s.meaning.components(separatedBy: ". ").first.map { $0.hasSuffix(".") ? $0 : $0 + "." } ?? ""
    }
    private func trim(_ t: String) -> String { t.hasSuffix(".") ? String(t.dropLast()) : t }
    private func step(_ q: Step, _ k: Int, _ n: Int) -> some View {
        Sheetlet(title: q.what, say: q.how) {
            Dots(at: k, of: n)
            HStack(spacing: 10) { BigButton(title: "Annulla", main: false) { withAnimation { store.dropPlan(); store.undo() } }; BigButton(title: "Fatto", icon: "checkmark") { withAnimation { store.tick(q.id) } } }
        }.id(q.id).sensoryFeedback(.impact(weight: .medium), trigger: k)
    }
    private var done: some View {
        Sheetlet(title: "Mossa fatta", say: "Cerco la prossima, oppure misuri e vedi se nella stanza vera è andata così.") {
            HStack(spacing: 10) { BigButton(title: "Prossima", main: false) { withAnimation { store.dropPlan() } }; BigButton(title: "Misura", icon: "mic.fill") { withAnimation { store.dropPlan() }; store.panel = .measure } }
        }
    }
}
/// La curva senza numeri: serve solo a riconoscere a colpo d'occhio gobbe e buchi.
struct MiniCurve: View {
    @Environment(Store.self) private var store
    var body: some View {
        Canvas { x, s in
            guard let c = store.curve else { return }; let d = Learn.soft(c.sum, 3), W = Double(s.width), H = Double(s.height), f = Sim.freqs
            func Y(_ v: Double) -> Double { H * 0.5 - 12 * tanh(v / 12) * H / 27 }
            x.fill(Path(roundedRect: CGRect(x: 0, y: Y(3), width: W, height: Y(-3) - Y(3)), cornerRadius: 5), with: .color(Theme.good.opacity(0.13)))
            if let g = store.ghost { let o = Learn.soft(g.sum, 3); var p = Path(); for i in f.indices where f[i] >= 20 && f[i] <= 200 { let q = CGPoint(x: W * log(f[i] / 20) / log(10), y: Y(o[i] - g.mean)); if p.isEmpty { p.move(to: q) } else { p.addLine(to: q) } }; x.stroke(p, with: .color(Color.primary.opacity(0.24)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)) }
            var p = Path(); for i in f.indices where f[i] >= 20 && f[i] <= 200 { let q = CGPoint(x: W * log(f[i] / 20) / log(10), y: Y(d[i] - c.mean)); if p.isEmpty { p.move(to: q) } else { p.addLine(to: q) } }
            x.stroke(p, with: .linearGradient(Gradient(stops: [.init(color: Color(uiColor: Theme.pair(0xCB4A17, 0xF07A45)), location: 0), .init(color: Color(uiColor: Theme.pair(0x8D897F, 0x9A958B)), location: 0.4), .init(color: Color(uiColor: Theme.pair(0x8D897F, 0x9A958B)), location: 0.6), .init(color: Color(uiColor: Theme.pair(0x3D6FA8, 0x7FA9D8)), location: 1)]), startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: H)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }.frame(height: 54).accessibilityHidden(true)
        if store.expert, let c = store.curve { HStack { ForEach([20, 40, 80, 200], id: \.self) { f in Text(f == 200 ? "200 Hz" : "\(f)"); if f != 200 { Spacer() } } }.font(.system(size: 12)).foregroundStyle(Color.secondary).padding(.top, -10).accessibilityHidden(true); HStack(spacing: 8) { Text("Scarto \(num(c.flat)) dB").font(.system(size: 14, weight: .semibold)).monospacedDigit().foregroundStyle(Color.secondary) } }
    }
}
struct Dots: View {
    var at: Int, of: Int, tap: ((Int) -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) { ForEach(0..<max(1, of), id: \.self) { i in Capsule().fill(i <= at ? Theme.ink : Color.primary.opacity(0.13)).frame(height: 5).padding(.vertical, 8).contentShape(.rect).onTapGesture { tap?(i) } } }.padding(.vertical, -8)
            Text("Passo \(at + 1) di \(of)").font(.system(size: 14)).foregroundStyle(Color.secondary)
        }.accessibilityElement(children: .ignore).accessibilityLabel(Text("Passo \(at + 1) di \(of)"))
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
    private func stage(_ f: Phase) { store.board = false; store.open = f == .cosa || f == .tagli; store.step = f == .montaggio ? now : nil }
    private var stepKey: WritableKeyPath<Project, Int> { sub ? \.stepSub : \.stepMain }
    private var steps: Int { Build.steps(store.shopBox, main: !sub).count }
    private var now: Int { min(steps - 1, max(0, store.project[keyPath: stepKey])) }
    var body: some View {
        let bad = Build.problems(b, w, main: !sub)
        Group {
            switch list[at] {
            case .cosa:
                let kind: Style = sub ? .sub : store.project.style ?? .scaffale, k = store.size(kind), d = store.designs.first { $0.pick.driver.name == w.name && $0.style == kind }
                Sheetlet(title: "Cosa costruisci?", say: kind.info) {
                    Picker("Tipo", selection: Binding(get: { kind }, set: { store.design($0, store.size($0)) })) { ForEach([Style.torre, .scaffale, .monitor, .sub]) { Text($0.name).tag($0) } }.pickerStyle(.segmented).controlSize(.large)
                    Picker("Grandezza", selection: Binding(get: { k }, set: { store.design(kind, $0) })) { Text("Piccola").tag(0); Text("Media").tag(1); Text("Grande").tag(2) }.pickerStyle(.segmented).controlSize(.large)
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.designing ? "Provo il catalogo sulla tua stanza" : b.count == 1 ? w.name : "\(b.count) × \(w.name)").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                            Text(store.designing ? "\(Drivers.all.count) altoparlanti, un attimo." : "Scende a \(num(d?.pick.f3 ?? Audio.f3(w, b), 0)) Hz, \(num(b.w, 0)) × \(num(b.h, 0)) × \(num(b.d, 0)) cm" + (sub ? "" : ", tweeter \(store.project.tweeter)")).font(.system(size: 15)).foregroundStyle(Theme.soft).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0); if store.designing { ProgressView() }
                    }
                    pair("Altre proposte", { store.panel = .step(.proposte) })
                }
            case .cassa:
                Sheetlet(title: "Progettala", say: "Va già bene così. Tocca una riga se vuoi cambiarla.") {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            Image(systemName: "circle.grid.2x1").font(.system(size: 19)).foregroundStyle(Theme.ink).frame(width: 28); Text("Quanti woofer").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink); Spacer(minLength: 8)
                            Picker("Quanti woofer", selection: Binding(get: { b.count }, set: { n in withAnimation { store.edit { $0.count(n, sub: sub) } } })) { ForEach(sub ? [1, 2] : [1, 2, 3, 4], id: \.self) { Text("\($0)").tag($0) } }.pickerStyle(.segmented).frame(width: sub ? 90 : 160).disabled(b.kind == .passabanda || b.kind == .tromba)
                        }.frame(minHeight: 54).overlay(alignment: .bottom) { Theme.line.frame(height: 1).padding(.leading, 42) }
                        Line(title: sub ? "Altoparlante" : "Woofer", value: w.name, icon: "circle.circle") { store.panel = .step(.cono) }
                        Line(title: "Cassa", value: "\(b.kind.name), \(num(b.litres, 0)) litri", icon: "shippingbox", last: sub) { store.panel = .step(.cassa) }
                        if !sub { Line(title: "Crossover", value: "\(num(store.project.passive.fc, 0)) Hz", icon: "point.3.connected.trianglepath.dotted", last: true) { store.panel = .step(.incrocio) } }
                    }
                    if let q = bad.first { Label(q, systemImage: "exclamationmark.triangle.fill").font(.system(size: 15)).foregroundStyle(Theme.ember).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
                    pair("Come suona", { store.panel = .step(.suono) })
                }
            case .tagli: Sheetlet(title: "Taglia il legno", say: "\(b.wood.name) da \(num(b.t * 10, 0)) mm. Nella pagina trovi misure, fori e come metterli sul foglio.") { dots; pair("Vedi i tagli", { store.panel = .step(.tagli) }) }
            case .montaggio:
                let all = Build.steps(b, main: !sub), k = now
                Sheetlet(title: all[k].title, say: all[k].text) {
                    Dots(at: k, of: all.count) { assemble($0) }
                    HStack(spacing: 10) { BigButton(title: "Indietro", main: false) { if k == 0 { move(at - 1) } else { assemble(k - 1) } }; BigButton(title: "Fatto", icon: "checkmark") { if k == all.count - 1 { move(at + 1) } else { assemble(k + 1) } } }
                }.onAppear { store.step = k }
            case .fine:
                Sheetlet(title: used ? "È nella stanza" : "Finito", say: used ? "È già nei calcoli: guarda in Suono cosa cambia." : "Mettilo nella stanza: Sala ti dice come suona da te e dove va.") {
                    if used { BigButton(title: "Senti in Suono") { store.go(.better) } } else { BigButton(title: "Mettilo nella stanza") { store.place() } }
                    HStack(spacing: 10) { BigButton(title: "Ricomincia", main: false) { move(0) }; BigButton(title: "Come suona", main: false) { store.panel = .step(.suono) } }
                }
            }
        }
        .id("\(sub)\(at)").transition(.opacity)
    }
    private var used: Bool { store.placed }
    private var dots: some View { Dots(at: at, of: list.count - 1) { move($0) } }
    private func assemble(_ k: Int) { withAnimation { store.edit("passo") { $0[keyPath: stepKey] = k } }; store.step = k }
    private func pair(_ t: String, _ f: @escaping () -> Void) -> some View { HStack(spacing: 10) { BigButton(title: t, main: false, action: f); BigButton(title: "Avanti", icon: nil) { move(at + 1) } } }
}
/// Le pagine di Costruisci che si aprono dalla scheda.
enum Craft: Hashable { case proposte, cono, cassa, incrocio, tagli, suono }
