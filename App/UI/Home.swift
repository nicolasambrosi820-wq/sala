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
                .font(.body.weight(.semibold)).foregroundStyle(main ? Theme.onInk : Theme.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: Theme.tall)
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
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading).padding(.vertical, 7).layoutPriority(value.isEmpty ? 1 : 0)
                Spacer(minLength: 8); if !value.isEmpty { Text(value).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.75) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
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
struct Sheetlet<C: View, F: View>: View {
    @Environment(\.cardRoom) private var room
    @Environment(\.horizontalSizeClass) private var size
    private var slim: Bool { size == .compact }
    var title: String, say: String, back: (() -> Void)? = nil
    @ViewBuilder var content: () -> C
    @ViewBuilder var foot: () -> F
    var body: some View {
        VStack(alignment: .leading, spacing: slim ? 11 : 16) { Fitted(limit: room - (F.self == EmptyView.self ? 24 : 108)) { text }; foot() }
        .padding(.horizontal, Theme.rim).padding(.top, slim ? 2 : 14).padding(.bottom, slim ? 12 : 14).frame(maxWidth: .infinity, alignment: .leading)
    }
    private var text: some View {
        VStack(alignment: .leading, spacing: slim ? 11 : 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: slim ? 3 : 6) {
                    Text(title).font((slim ? Font.title3 : .title).weight(.bold)).tracking(-0.6).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                    if !say.isEmpty { Text(say).font(slim ? .subheadline : .body).foregroundStyle(Theme.soft).lineLimit(4).fixedSize(horizontal: false, vertical: true) }
                }
                Spacer(minLength: 0)
                if let back { Button(action: back) { Image(systemName: "xmark").font(.body.weight(.medium)).foregroundStyle(Theme.soft).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Torna indietro"))).padding(.top, -5).padding(.trailing, -12) }
            }
            content()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
extension Sheetlet where F == EmptyView {
    init(title: String, say: String, back: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) { self.init(title: title, say: say, back: back, content: content, foot: { EmptyView() }) }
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
                let again = p.redo == true
                Sheetlet(title: L("Quanto è grande la stanza?"), say: L("Misura da muro a muro.")) {
                    if again { Dots(at: 0, of: 5) }
                    ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(RoomShape.allCases) { s in ShapeKey(shape: s) { store.edit { $0.reshape(s) } } } } }.scrollIndicators(.hidden)
                    VStack(spacing: 10) { row(L("Larghezza"), b.x1 - b.x0, 1.5...15) { size(w: $0) }; row(L("Profondità"), b.y1 - b.y0, 1.5...15) { size(d: $0) }; row(L("Altezza"), p.room.ceiling.high, 1.8...6) { size(h: $0) } }
                } foot: {
                    // Poi casse, ampli, posizioni e com'è fatta la stanza. Chi ha fretta salta tutto alla domanda dopo.
                    BigButton(title: L("Avanti")) { store.ask(1) }
                    Button { store.loading = true } label: { Text(L("Hai già il file della stanza? Caricalo")).font(.subheadline.weight(.medium)).multilineTextAlignment(.center).foregroundStyle(Theme.blue).frame(maxWidth: .infinity, minHeight: 36).contentShape(.rect) }.buttonStyle(.plain)
                }
            case 1: Sheetlet(title: L("Che casse hai?"), say: p.done.contains("casse") ? "\(p.speaker.label). \(p.speaker.seen == true ? L("Misure ricontrollate sulla scheda.") : L("Misure indicative, le puoi correggere."))" : L("Anche una soundbar va bene. Se non le trovi, scegline una simile.")) { if p.done.contains("casse"), p.speaker.form != "b" { Toggle(L("Ne ho una sola"), isOn: Binding(get: { p.speakers.count == 1 }, set: { on in withAnimation { store.edit { $0.single(on) } } })).font(.body) } } foot: { nav { if p.done.contains("casse") { BigButton(title: L("Cambia"), main: false) { store.panel = .pickSpeaker }; BigButton(title: L("Sono queste")) { store.ask(2) } } else { if p.redo != true { BigButton(title: L("Salta"), main: false) { store.quick() } }; BigButton(title: L("Cerca le mie"), icon: "magnifyingglass") { store.panel = .pickSpeaker } } } }
            // Chi ha cominciato da Costruisci il sub ce l'ha già in stanza: non si cancella rispondendo di fretta.
            case 2 where !p.subs.isEmpty: Sheetlet(title: L("Il subwoofer è questo?"), say: p.subModel?.label ?? L("Quello che stai costruendo.")) {} foot: { nav { BigButton(title: "No", main: false) { withAnimation { store.edit { $0.subs = []; $0.tidy() } } }; BigButton(title: L("Sì")) { store.ask(p.speaker.active ? 4 : 3) } } }
            case 2: Sheetlet(title: L("Hai un subwoofer?"), say: L("La cassa che fa solo i bassi. Se non sai cos'è, rispondi no.")) {} foot: { nav { BigButton(title: "No", main: false) { store.edit { $0.subs = []; $0.tidy() }; store.ask(p.speaker.active ? 4 : 3) }; BigButton(title: L("Sì, lo cerco")) { store.panel = .pickSub } } }
            case 3: Sheetlet(title: p.amp.model.map { $0.label } ?? L("Che amplificatore hai?"), say: p.amp.model == nil ? L("Serve a dirti se basta per le tue casse.") : p.ampSay) {} foot: { nav { BigButton(title: p.amp.model == nil ? L("Salta") : L("Cambia"), main: false) { if p.amp.model == nil { store.ask(4) } else { store.panel = .pickAmp } }; BigButton(title: p.amp.model == nil ? L("Lo cerco") : L("Avanti")) { if p.amp.model == nil { store.panel = .pickAmp } else { store.ask(4) } } } }
            case 5: TwinCard()
            case 6: ReachCard()
            default: Sheetlet(title: L("Metti tutto al suo posto"), say: L("Trascina casse e mobili dove sono davvero. Tocca un muro per aggiungere porte e finestre.")) {} foot: { nav { BigButton(title: L("È così"), icon: "checkmark") { store.ask(5) } } }
            }
        }.id(at).transition(.swap)
    }
    private func nav<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) { Dots(at: at, of: 5) { k in if k < at { store.ask(k) } }; HStack(spacing: 10) { RoundKey(icon: "chevron.left", name: L("Indietro")) { store.ask(at == 4 && store.project.speaker.active ? 2 : at - 1) }; c() } }
    }
    private func size(w: Double? = nil, d: Double? = nil, h: Double? = nil) { let b = store.project.room.bounds; store.edit("misure") { $0.resize(w ?? b.x1 - b.x0, d ?? b.y1 - b.y0, h ?? $0.room.ceiling.high) } }
    private func row(_ t: String, _ v: Double, _ r: ClosedRange<Double>, _ set: @escaping (Double) -> Void) -> some View {
        HStack { Text(t).font(.body); Spacer(); ValuePill(label: t, text: Units.long(v), step: 0.1, tick: 0.05, range: r, value: Binding(get: { v }, set: set)) }
    }
}

struct CarCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        Sheetlet(title: L("La tua auto"), say: L("Scegli il modello, poi casse e sub. Il disegno è una prima versione: forma di base, non quella esatta.")) {
            HStack(spacing: 10) {
                Tile(title: L("Modello"), value: L("Forma e misure"), icon: "car") { store.back = nil; store.panel = .room }
                Tile(title: L("Impianto"), value: L("Casse e ampli"), icon: "hifispeaker") { store.back = nil; store.panel = .system }
            }
        }
    }
}

// MARK: Suono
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
    private func move(_ k: Int) { let n = min(list.count - 1, max(0, k)); withAnimation(.sala) { store.edit("fase") { $0[keyPath: key] = n }; stage(list[n]) } }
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
                Sheetlet(title: L("Cosa costruisci?"), say: own ? L("Personalizzato. Tocca una grandezza per una proposta dell'app.") : "") {
                    Picker(L("Tipo"), selection: Binding(get: { kind }, set: { store.turn($0) })) { ForEach([Style.torre, .scaffale, .monitor, .sub]) { Text($0.name).tag($0) } }.pickerStyle(.segmented).controlSize(.large)
                    Picker(L("Grandezza"), selection: Binding(get: { store.lit ?? -1 }, set: { store.design(kind, $0) })) { Text(L("Piccola")).tag(0); Text(L("Media")).tag(1); Text(L("Grande")).tag(2) }.pickerStyle(.segmented).controlSize(.large)
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.designing ? L("Provo il catalogo sulla tua stanza") : b.count == 1 ? w.name : "\(b.count) × \(w.name)").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                            Text(store.designing ? L("\(Drivers.all.count) altoparlanti, un attimo.") : L("Scende a \(num(Audio.f3(w, b), 0)) Hz, \(num(b.w, 0)) × \(num(b.h, 0)) × \(num(b.d, 0)) cm") + (sub ? "" : store.project.tweeterTail)).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0); if store.designing { ProgressView() }
                    }
                } foot: {
                    next
                }
            case .cassa:
                Sheetlet(title: L("Progettala"), say: "") {
                    HStack(spacing: 10) {
                        Tile(title: sub ? L("Altoparlante") : "Woofer", value: w.name, icon: "circle.circle") { store.back = nil; store.panel = .step(.cono) }
                        Tile(title: Lingua.italian ? "Cassa" : "Box", value: L("\(b.kind.name), \(num(b.litres, 0)) litri"), icon: "shippingbox") { store.back = nil; store.panel = .step(.cassa) }
                    }
                    if let q = bad.first { Label(q, systemImage: "exclamationmark.triangle.fill").font(.subheadline).foregroundStyle(Theme.ember).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
                } foot: {
                    next
                }
            case .tagli: Sheetlet(title: L("Taglia il legno"), say: L("\(b.wood.name) da \(num(b.t * 10, 0)) mm. Nella pagina trovi misure, fori e come metterli sul foglio.")) { Tile(title: L("Tagli e fori"), value: L("Misure e foglio di taglio"), icon: "ruler") { store.back = nil; store.panel = .step(.tagli) } } foot: { next }
            case .montaggio:
                let all = Build.steps(b, main: !sub), k = now
                Sheetlet(title: all[k].title, say: all[k].text) {
                    Dots(at: k, of: all.count) { assemble($0) }
                } foot: {
                    Actions(title: L("Fatto"), icon: "checkmark", back: { if k == 0 { move(at - 1) } else { assemble(k - 1) } }) { if k == all.count - 1 { move(at + 1) } else { assemble(k + 1) } }
                }.onAppear { store.step = k }
            case .fine:
                Sheetlet(title: used ? L("È nella stanza") : L("Finito"), say: used ? L("È già nei calcoli: guarda in Suono cosa cambia.") : L("Mettilo nella stanza: Sala ti dice come suona da te e dove va.")) {} foot: {
                    Actions(title: used ? L("Senti in Suono") : L("Mettilo nella stanza"), back: { move(at - 1) }) { if used { store.go(.better) } else { store.place() } }
                }
            }
        }
        .id("\(sub)\(at)").transition(.swap)
    }
    private var used: Bool { store.placed }
    private func assemble(_ k: Int) { withAnimation { store.edit("passo") { $0[keyPath: stepKey] = k } }; store.step = k }
    private var next: some View { Actions(title: L("Avanti"), back: at > 0 ? { move(at - 1) } : nil) { move(at + 1) } }
}
/// Le pagine di Costruisci che si aprono dalla scheda.
enum Craft: Hashable { case proposte, tipi, cono, cassa, incrocio, tagli, suono, camera }
