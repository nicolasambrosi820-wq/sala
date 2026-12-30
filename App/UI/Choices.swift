import SwiftUI

/// Una di queste pagine aperta da sola.
struct SpotPage: View {
    let spot: Spot
    var body: some View {
        switch spot {
        case .buy: BuyPage()
        case .budget: BudgetPage()
        case .results: BudgetPage(done: true)
        case .duel: DuelPage(with: Catalog.speakers.first { $0.brand == "KEF" && $0.form == "s" })
        case .arm: ArmPage()
        case .guide: MeasureGuide()
        case .reliable: MeasureGuide(Self.sample)
        case .wall: WallQuiz()
        case .pads: PadsPage()
        case .materials: RoomPanel(stuff: true)
        }
    }
    /// Tre misure finte per le foto di prova: d'accordo tra loro tranne sotto i 50 Hz.
    private static var sample: Repeat? {
        let runs: [[Double]] = [-1.0, 0.2, 1.0].map { k in Audio.mf.map { f -> Double in let base: Double = 70 + 5 * sin(log(f) * 4); return base + (f < 50 ? 6 * k : 0.2 * k) } }
        return Repeat(runs, calibrated: false)
    }
}

// MARK: Eco sulle sei bande
/// Quanto dura il suono, dai bassi agli acuti: la barra è verde quando sta nella zona giusta.
struct EchoBars: View {
    let room: Room
    var body: some View {
        let v = room.echoes, top = max(0.7, v.max() ?? 1)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(v.indices, id: \.self) { k in bar(k, v[k], top) }
            }.frame(height: 120)
        }.padding(.vertical, 6).accessibilityElement(children: .ignore).accessibilityLabel(Text(v.indices.map { "\(Bands.name($0)): \(num(v[$0])) s" }.joined(separator: ", ")))
    }
    private func bar(_ k: Int, _ s: Double, _ top: Double) -> some View {
        let high: Double = k == 0 ? 0.8 : 0.6, ok = s <= high && s >= 0.2, tall: Double = max(6, 76 * min(1, s / top))
        return VStack(spacing: 4) {
            Text(num(s)).font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink)
            RoundedRectangle(cornerRadius: 5).fill(ok ? Theme.good : Theme.ember).frame(height: tall)
            Text(Bands.name(k)).font(.footnote).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth: .infinity)
    }
}

// MARK: Che muro hai?
/// Due domande e basta, e solo quando a occhio non si può sapere.
struct WallQuiz: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var hollow: Bool?
    var body: some View {
        let p = store.project, l = p.room.unsure
        Page(title: L("Che muro hai?")) {
            if let i = l.first {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(hollow == nil ? L("Bussa con le nocche") : L("Gli altri muri suonano uguale?")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                        Text(hollow == nil ? L("Prova su: \(p.wallName(i)). Bussa in due o tre punti lontani dagli angoli.") : L("Bussa un colpo su ognuno. Se anche solo uno è diverso, rispondi di no.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                    }.padding(.vertical, 4)
                }
                Section {
                    if let h = hollow {
                        answer(L("Sì, tutti uguali"), "checkmark") { finish(i, h, true) }; answer(L("No, sono diversi"), "xmark") { finish(i, h, false) }
                    } else {
                        answer(L("Suona vuoto"), "speaker.wave.2") { withAnimation { hollow = true; if l.count == 1 { finish(i, true, true) } } }; answer(L("Suona pieno, fa male alle dita"), "square.fill") { withAnimation { hollow = false; if l.count == 1 { finish(i, false, true) } } }
                    }
                } footer: { Text(L("Il cartongesso si muove coi bassi e li assorbe dieci volte più di un muro pieno: per questo cambia i consigli.")).font(.footnote).foregroundStyle(Theme.soft) }
            } else { Section { Label(L("I tuoi muri li conosco già."), systemImage: "checkmark.circle.fill").foregroundStyle(Theme.good) } }
        }
    }
    private func answer(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack { IconRow(title: t, detail: "", icon: icon); Spacer() }.frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain) }
    private func finish(_ i: Int, _ h: Bool, _ same: Bool) { store.edit { $0.room.knocked(i, hollow: h, same: same) }; dismiss() }
}
/// Si vede solo se il muro è incerto.
struct WallAsk: View {
    @Environment(Store.self) private var store
    var body: some View { if !store.project.room.unsure.isEmpty { NavigationLink { WallQuiz() } label: { IconRow(title: L("Che muro hai?"), detail: L("Bussa e rispondi a due domande"), icon: "hand.raised") } } }
}

// MARK: Spessori
struct PlushRows: View {
    let id: UUID
    @Environment(Store.self) private var store
    var body: some View {
        if let f = store.project.room.furniture.first(where: { $0.id == id }) {
            if f.kind == .tappeto {
                Section { Picker(L("Spessore"), selection: Binding(get: { f.plush }, set: { v in set { $0.thick = v } })) { ForEach(Furniture.piles, id: \.self) { Text(Pile.say($0)).tag($0) } }.pickerStyle(.navigationLink) } footer: { note(L("Più è spesso, più calma voci e acuti. Sui bassi nessun tappeto fa quasi niente.")) }
            } else if f.kind == .libreria {
                Section { Picker(L("Quanto è piena"), selection: Binding(get: { f.stuffed }, set: { v in set { $0.fill = v } })) { Text(L("Piena")).tag(1.0); Text(L("A metà")).tag(0.5); Text(L("Quasi vuota")).tag(0.15); if ![1, 0.5, 0.15].contains(f.stuffed) { Text("\(Int((f.stuffed * 100).rounded()))%").tag(f.stuffed) } } } footer: { note(L("Libri, dischi e scatole assorbono: vuota conta molto meno.")) }
            } else if f.padded {
                Section {
                    Picker(L("Imbottitura"), selection: Binding(get: { f.plush }, set: { v in set { $0.thick = v } })) { Text(L("Sottile")).tag(80.0); Text(L("Normale")).tag(150.0); Text(L("Spessa")).tag(250.0) }
                    if f.kind != .letto, f.kind != .lettoDoppio { Toggle(L("Rivestito di pelle"), isOn: Binding(get: { f.hide == true }, set: { v in set { $0.hide = v ? true : nil } })) }
                } footer: { note(L("La pelle lascia passare meno suono della stoffa: a parità di divano la stanza resta un po' più viva.")) }
            }
        }
    }
    private func note(_ t: String) -> some View { Text(t).font(.footnote).foregroundStyle(Theme.soft) }
    private func set(_ f: @escaping (inout Furniture) -> Void) { store.edit("spessore") { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { f(&p.room.furniture[k]) } } }
}

// MARK: Comprare
/// Un posto solo per chi sta per spendere: prima si prova, poi si sceglie.
struct BuyPage: View {
    @Environment(Store.self) private var store
    @State private var list: [Trial]?
    @State private var job: Task<Void, Never>?
    @State private var tried: String?
    var body: some View {
        Page(title: L("Prima di comprare")) {
            Section { NavigationLink { BudgetPage() } label: { IconRow(title: L("Che casse e ampli prendo?"), detail: L("Tre domande, tre abbinamenti provati qui"), icon: "cart") } }
            Section {
                if let l = list {
                    if l.isEmpty { Text(L("Qui non serve altro di morbido: la stanza è già a posto.")).foregroundStyle(Theme.soft) }
                    ForEach(l.prefix(8)) { row($0) }
                } else { HStack(spacing: 10) { ProgressView(); Text(L("Provo tappeti, tende e pannelli")).foregroundStyle(Theme.soft) }.frame(minHeight: 44) }
            } header: { Text(L("Prova in stanza")) } footer: { Text(L("Tocca per metterlo nella stanza. Per toglierlo, tocca ancora. Assorbimenti da tabelle pubblicate, non di una marca precisa.")).font(.footnote).foregroundStyle(Theme.soft) }
        }.task(id: store.solution == nil) { await run() }
    }
    private func run() async {
        guard list == nil, let c = store.curve else { return }; let p = store.project
        let l = await Task.detached(priority: .userInitiated) { Deep.run { p.trials(c) } }.value; withAnimation { list = l }
    }
    private func row(_ t: Trial) -> some View {
        let on = tried == t.id, up = Int(t.gain.rounded())
        return Button { withAnimation { if on { store.undo(); tried = nil } else { if tried != nil { store.undo() }; store.edit { $0 = t.project }; tried = t.id } } } label: {
            HStack(spacing: 12) {
                Image(systemName: t.icon).foregroundStyle(Theme.ink).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.name).foregroundStyle(Theme.ink); Text(t.say).font(.footnote).foregroundStyle(Theme.soft)
                    Text(L("Eco da \(num(t.before, 2)) a \(num(t.after, 2)) s")).font(.footnote).monospacedDigit().foregroundStyle(Theme.soft)
                }.fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Text(up > 0 ? "+\(up)" : up < 0 ? "\(up)" : "=").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(up > 0 ? Theme.good : Theme.soft)
                Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Theme.good : Theme.soft)
            }.padding(.vertical, 3).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? .isSelected : [])
    }
}
struct BudgetPage: View {
    @Environment(Store.self) private var store
    @State private var step = 0
    @State private var wish = Spend()
    @State private var found: [Match]?
    @State private var no: Set<String> = []
    private var notes: Notebook { .shared }
    /// `done` solo per le foto di prova: salta le domande.
    init(done: Bool = false) { _step = State(initialValue: done ? 3 : 0) }
    var body: some View {
        Page(title: L("Che casse e ampli prendo?")) {
            switch step {
            case 0: ask(L("Quanto vuoi spendere in tutto?"), 1) { ForEach(Spend.budgets, id: \.self) { b in choice("\(num(b, 0)) €", wish.budget == b) { wish.budget = b; next() } }; NumberRow(label: L("Un'altra cifra"), unit: "€", value: $wish.budget, digits: 0, range: 100...100000); Button(L("Avanti")) { next() }.fontWeight(.semibold) }
            case 1: ask(L("Cosa ci fai di più?"), 2) { choice(L("Musica"), false) { wish.films = false; next() }; choice(L("Film"), false) { wish.films = true; next() } }
            case 2: ask(L("Dove le metti?"), 3) { choice(L("Su un mobile o su stand"), false) { wish.form = "s"; next() }; choice(L("Per terra"), false) { wish.form = "f"; next() }; choice(L("Fa lo stesso"), false) { wish.form = nil; next() } }
            default: results
            }
        }.onAppear { if step == 3, found == nil { run() } }
    }
    private func next() { withAnimation { step += 1 }; if step == 3 { run() } }
    private func ask<C: View>(_ t: String, _ n: Int, @ViewBuilder _ c: () -> C) -> some View { Section { Text(t).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.vertical, 4); c() } header: { Text(L("Domanda \(n) di 3")) } }
    private func choice(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack { Text(t).foregroundStyle(Theme.ink); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft) }.frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain) }
    @ViewBuilder private var results: some View {
        if let l = found {
            if l.isEmpty { Section { Text(L("Con questa spesa non trovo un abbinamento che basti. Alza la cifra o cambia risposta.")).foregroundStyle(Theme.soft) } }
            ForEach(l) { m in
                Section {
                    HStack(spacing: 12) {
                        Portrait(m: m.speaker).frame(width: 60, height: 84)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(m.speaker.label).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(m.amp.map { L("con \($0.label)") } ?? L("Ampli già dentro")).font(.subheadline).foregroundStyle(Theme.soft); Text(L("Voto nella tua stanza: \(Int(m.score.rounded()))")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink); if let t = m.tip { Text(t).font(.footnote).foregroundStyle(Theme.soft) }
                        }.fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(m.keys, id: \.id) { k in NumberRow(label: k.name, unit: "€", value: price(k.id), digits: 0, range: 0...200000, zero: L("Scrivi il prezzo")) }
                    total(m)
                    Button(L("Provali in stanza"), systemImage: "cube") { withAnimation { store.edit { p in p = m.project } } }
                    Menu { Button(L("Altre casse")) { no.insert(m.speaker.id); run() }; if let a = m.amp { Button(L("Un altro ampli")) { no.insert(a.id); run() } } } label: { Label(L("Proponi altro"), systemImage: "arrow.triangle.2.circlepath") }
                }
            }
            Section { Button(L("Ricomincia"), systemImage: "arrow.counterclockwise") { withAnimation { step = 0; found = nil; no = [] } } } footer: { Text(L("In ordine di come suonano nella tua stanza. Il timbro è gusto: ascoltale prima. I prezzi li scrivi tu.")).font(.footnote).foregroundStyle(Theme.soft) }
        } else { Section { HStack(spacing: 10) { ProgressView(); Text(L("Le provo tutte nella tua stanza")).foregroundStyle(Theme.soft) }.frame(minHeight: 60) } }
    }
    private func price(_ id: String) -> Binding<Double> { Binding(get: { notes.book.prices[id] ?? 0 }, set: { v in notes.edit { $0.prices[id] = v > 0 ? v : nil } }) }
    @ViewBuilder private func total(_ m: Match) -> some View {
        let v = m.keys.map { notes.book.prices[$0.id] ?? 0 }, sum = v.reduce(0, +), blank = v.contains { $0 <= 0 }
        if sum > 0 {
            HStack { Text(L("In tutto")).fontWeight(.semibold); Spacer(); Text("\(num(sum, 0)) €").fontWeight(.semibold).monospacedDigit().foregroundStyle(sum > wish.budget ? Theme.ember : blank ? Theme.ink : Theme.good) }
            if sum > wish.budget { Button(L("Fuori budget: cercane un'altra"), systemImage: "arrow.triangle.2.circlepath") { run() } }
        }
    }
    private func run() {
        withAnimation { found = nil }; let p = store.project, w = wish; var prices = notes.book.prices; for k in no { prices[k] = .infinity }; let list = prices
        Task { let l = await Task.detached(priority: .userInitiated) { p.matches(w, prices: list) }.value; withAnimation { found = l } }
    }
}

// MARK: Due modelli a confronto
struct DuelPage: View {
    @Environment(Store.self) private var store
    @State private var other: SpeakerModel?
    @State private var a: Side?
    @State private var b: Side?
    struct Side { var score: Double, low: Double, peak: Double, amp: Verdict? }
    init(with m: SpeakerModel? = nil) { _other = State(initialValue: m) }
    var body: some View {
        let now = store.project.speaker
        Page(title: L("Due modelli a confronto")) {
            Section { HStack(alignment: .top, spacing: 12) { face(now); Text(L("o")).foregroundStyle(Theme.soft).padding(.top, 50); if let o = other { face(o) } else { Image(systemName: "questionmark").font(.title).foregroundStyle(Theme.soft).frame(maxWidth: .infinity, minHeight: 120) } } }
            Section { NavigationLink { CatalogView(title: L("Confronta con"), list: Catalog.speakers, current: other) { m in other = m; run(m) } } label: { IconRow(title: other == nil ? L("Scegli l'altra") : L("Cambia l'altra"), detail: "", icon: "arrow.left.arrow.right") } }
            if let o = other {
                if let a, let b {
                    Section {
                        line(L("Voto nella tua stanza"), a.score, b.score, "", 0, up: true); line(L("Bassi fino a"), a.low, b.low, " Hz", 0, up: false); line(L("Volume massimo"), a.peak, b.peak, " dB", 0, up: true); line(L("Altezza"), now.h / 10, o.h / 10, " cm", 0, up: nil); line(L("Larghezza"), now.w / 10, o.w / 10, " cm", 0, up: nil)
                    } footer: { Text(L("Stesso posto, stesso ampli, stessa stanza. Il timbro non si calcola: quello lo decidi ascoltando.")).font(.footnote).foregroundStyle(Theme.soft) }
                    if let v = b.amp { Section { Text(v.title + ". " + (v.why.first ?? "")).foregroundStyle(v.level == .good ? Theme.ink : Theme.ember) } header: { Text(L("\(o.label) col tuo ampli")) } }
                } else { Section { HStack(spacing: 10) { ProgressView(); Text(L("Le provo nella tua stanza")).foregroundStyle(Theme.soft) } } }
            }
        }.foot { if let o = other, a != nil, b != nil { MainButton(title: L("Metti queste nella stanza"), icon: "cube") { store.edit { $0.speaker = o; $0.speakerFinish = Dress.natural(o); $0.speakerZ = o.form == "f" ? 0 : max(0.5, $0.speakerZ); $0.tidy() }; other = nil; self.a = nil; self.b = nil } } }.onAppear { if let o = other, a == nil { run(o) } }
    }
    private func face(_ m: SpeakerModel) -> some View { VStack(spacing: 6) { Portrait(m: m).frame(height: 110); Text(m.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.center) }.frame(maxWidth: .infinity) }
    /// Vince il numero in grassetto; dove non c'è un meglio restano uguali.
    private func line(_ t: String, _ x: Double, _ y: Double, _ u: String, _ d: Int, up: Bool?) -> some View {
        let same = abs(x - y) < 0.5, one = up.map { !same && ($0 ? x > y : x < y) } ?? false, two = up.map { !same && ($0 ? y > x : y < x) } ?? false
        return HStack { Text(num(x, d) + u).fontWeight(one ? .bold : .regular).foregroundStyle(one ? Theme.good : Theme.ink).frame(width: 84, alignment: .leading); Text(t).font(.subheadline).foregroundStyle(Theme.soft).frame(maxWidth: .infinity).multilineTextAlignment(.center); Text(num(y, d) + u).fontWeight(two ? .bold : .regular).foregroundStyle(two ? Theme.good : Theme.ink).frame(width: 84, alignment: .trailing) }.monospacedDigit().accessibilityElement(children: .combine)
    }
    private func run(_ m: SpeakerModel) {
        a = nil; b = nil; let p = store.project
        Task {
            let r = await Task.detached(priority: .userInitiated) { Deep.run { (p.duel(p.speaker), p.duel(m)) } }.value; guard other?.id == m.id, let x = r.0, let y = r.1 else { return }
            withAnimation { a = Side(score: x.score, low: x.low, peak: x.peak, amp: x.amp); b = Side(score: y.score, low: y.low, peak: y.peak, amp: y.amp) }
        }
    }
}

// MARK: Regolare la puntina
struct ArmPage: View {
    @AppStorage("puntina.peso") private var weight = 1.8
    @AppStorage("puntina.braccio") private var long = 230.0
    @State private var done: Set<Int> = []
    var body: some View {
        let l = Arm.steps(weight: weight, long: long), now = l.first { !done.contains($0.id) }
        Page(title: L("Regola la puntina")) {
            Section {
                NumberRow(label: L("Peso consigliato"), unit: "g", value: $weight, range: 0.5...5, quick: [1.5, 1.8, 2, 2.5, 3]); NumberRow(label: L("Lunghezza effettiva del braccio"), unit: "mm", value: $long, digits: 0, range: 180...320, quick: [230, 237, 254])
            } header: { Text(L("I tuoi numeri")) } footer: { Text(L("Il peso è sulla scheda della testina, la lunghezza su quella del giradischi. 230 mm è il braccio più comune.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                ForEach(l) { s in
                    Button { withAnimation { if done.remove(s.id) == nil { done.insert(s.id) } } } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: done.contains(s.id) ? "checkmark.circle.fill" : "\(s.id + 1).circle").font(.title3).foregroundStyle(done.contains(s.id) ? Theme.good : s.id == now?.id ? Theme.blue : Theme.soft)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) { Text(s.title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Spacer(minLength: 6); if let n = s.number { Text(n).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.ink) } }
                                if s.id == now?.id { Text(s.say).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                            }
                        }.padding(.vertical, 4).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityElement(children: .combine)
                }
            } header: { Text(now == nil ? L("Fatto") : L("Un passo per volta")) } footer: { Text(now == nil ? L("Metti un disco che conosci: le voci devono stare ferme in mezzo e non sibilare.") : L("Se il libretto del tuo giradischi dice altro, segui quello.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
}

// MARK: Misura passo passo
struct MeasureGuide: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var meter = Meter()
    @State private var step = 0
    @State private var runs: [[Double]] = []
    @State private var result: Repeat?
    init(_ r: Repeat? = nil) { _result = State(initialValue: r); _step = State(initialValue: r == nil ? 0 : 3) }
    var body: some View {
        Page(title: L("Misura affidabile")) {
            switch step {
            case 0: card(L("Collega l'impianto"), L("Il suono deve uscire dalle tue casse, non dal telefono: cavo, AirPlay o Bluetooth. Volume come quando ascolti un po' forte."), "cable.connector")
            case 1: card(L("Metti il telefono dove tieni la testa"), L("Su un cavalletto o una pila di libri sul divano, microfono verso il soffitto. Non tenerlo in mano. Finestre chiuse, niente lavatrice."), "iphone")
            case 2:
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L("Misura \(min(Repeat.least, runs.count + 1)) di \(Repeat.least)")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                        if case .failed(let t) = meter.phase { Label(t, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                        else { Text(L("Resta fermo e in silenzio. Tre volte lo stesso suono: così si vede quali note sono sicure.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true); if case .running(let v) = meter.phase { ProgressView(value: v) } else { ProgressView(value: 0) } }
                    }.padding(.vertical, 6)
                }
            default:
                if let r = result {
                    Section {
                        VStack(alignment: .leading, spacing: 10) { Label(r.say, systemImage: r.good == nil ? "exclamationmark.triangle.fill" : "checkmark.seal.fill").font(.body.weight(.semibold)).foregroundStyle(r.good == nil ? Theme.ember : Theme.good).fixedSize(horizontal: false, vertical: true); SpreadBar(r: r).frame(height: 26) }.padding(.vertical, 6)
                    } footer: { Text(L("Verde: le tre misure dicono la stessa cosa. Grigio: non fidarti di quella zona della curva.")).font(.footnote).foregroundStyle(Theme.soft) }
                    if r.good != nil { Section { CurveView(full: true) } }
                }
            }
        }.foot { next }.onDisappear { meter.cancel() }.sensoryFeedback(.success, trigger: runs.count)
    }
    @ViewBuilder private var next: some View {
        switch step {
        case 0: MainButton(title: L("È collegato"), icon: "checkmark") { withAnimation { step = 1 } }
        case 1: MainButton(title: L("È a posto"), icon: "checkmark") { withAnimation { step = 2; go() } }
        case 2: if case .failed = meter.phase { MainButton(title: L("Riprova"), icon: "arrow.clockwise") { go() } }
        default: if let r = result { if r.good != nil { MainButton(title: L("Usa questa misura"), icon: "checkmark") { dismiss() } } else { MainButton(title: L("Rifai le tre misure"), icon: "arrow.clockwise") { runs = []; result = nil; step = 2; go() } } }
        }
    }
    private func card(_ t: String, _ s: String, _ icon: String) -> some View {
        Group {
            Section { VStack(alignment: .leading, spacing: 10) { Image(systemName: icon).font(.title).foregroundStyle(Theme.blue); Text(t).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(s).font(.body).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 6) }
        }
    }
    private func go() {
        meter.keep = { d in
            runs.append(d); if runs.count < Repeat.least { Task { try? await Task.sleep(for: .milliseconds(700)); if step == 2 { go() } } }
            else { let r = Repeat(runs, calibrated: Mics.shared.cal != nil); if let r, r.good != nil { store.remember(r.mean) }; withAnimation { result = r; step = r == nil ? 0 : 3 } }
        }
        meter.start(play: true)
    }
}
/// Dove le misure sono d'accordo, dai bassi agli acuti.
struct SpreadBar: View {
    let r: Repeat
    var body: some View {
        Canvas { x, s in
            let n = r.spread.count, w: Double = Double(s.width) / Double(max(1, n)); guard n > 0 else { return }
            for k in 0..<n { let f = Audio.mf[k], ok = r.good.map { $0.contains(f) } ?? false; x.fill(Path(CGRect(x: Double(k) * w, y: 0, width: w + 0.6, height: 10)), with: .color(ok ? Theme.good : Theme.soft.opacity(0.35))) }
            for f in [50.0, 200, 1000, 5000] { let u: Double = log(f / 20) / log(1000) * Double(s.width); x.draw(Text(f < 1000 ? "\(Int(f)) Hz" : "\(Int(f / 1000)) kHz").font(.footnote).foregroundStyle(Theme.soft), at: CGPoint(x: u, y: 19)) }
        }.accessibilityHidden(true)
    }
}
