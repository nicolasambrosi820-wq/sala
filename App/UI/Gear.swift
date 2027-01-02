import PhotosUI
import SwiftUI

// Il tuo impianto: i pezzi con la loro scheda, il rack, i dischi, la serata, i sogni e le stanze da visitare.

extension Store {
    /// Apre il rack da vicino. Se non c'è ancora, lo porta in casa con quello che hai.
    func openRack(_ id: UUID? = nil, back: Bool = false) {
        guard gara == nil else { return }; if project.rack == nil { edit { $0.bringDeck() } }; guard let f = id.flatMap({ i in project.room.furniture.first { $0.id == i } }) ?? project.rack else { return }; panel = nil; self.back = nil; selected = nil; arranging = false; top = false; sit(false); slot = nil; behind = back; wire = back ? project.wires.first?.id : nil; rack = f.id
    }
    /// Mette su un disco, un CD o una cassetta col dito, da vicino, poi si allarga sulla sala. Con VoiceOver, che non può trascinare, si va subito in sala.
    func wake(_ q: Gear) {
        guard var on = awake, let f = project.room.furniture.first(where: { $0.id == rack }) else { return }; UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(.sala) { hint = nil; if on.contains(q) { if f.late(q, on) { hint = L("Prima spegni chi muove le casse: se no senti un colpo.") }; on.remove(q) } else { if f.early(q, on) { hint = L("\(q.name) va per ultimo: così le casse non fanno il botto.") }; on.insert(q) }; awake = on }; style { $0.power(q, on.contains(q)) }
    }
    /// Apre i comandi dell'accensione. `fresh`: si parte da tutto spento.
    func powerUp(fresh: Bool = false) { guard let f = project.room.furniture.first(where: { $0.id == rack }) else { return }; hint = nil; if fresh { style { p in for q in f.sleepers { p.power(q, false) } } }; awake = project.running(f) }
    /// Accende o spegne tutto il mobile, uno per volta e nell'ordine giusto.
    func powerAll(_ on: Bool) {
        guard let f = project.room.furniture.first(where: { $0.id == rack }), let now = awake else { return }; let l = on ? f.sleepers.filter { !now.contains($0) } : f.sleepers.reversed().filter { now.contains($0) }
        Task { for q in l { guard let a = awake, a.contains(q) != on else { continue }; wake(q); try? await Task.sleep(for: .milliseconds(520)) } }
    }
    /// Uno spinotto in una presa. Se era occupata, i due si scambiano; se non entra resta dov'era.
    func plug(_ t: Spinotto, _ h: Foro?, _ bad: String?) {
        guard var q = patch else { return }; hint = bad; if bad != nil { return }; q.tried = false; let old = q.placed[t.id]
        if let h { if let o = q.tip(in: h), o != t.id { q.placed[o] = old }; q.placed[t.id] = h } else { q.placed[t.id] = nil }; patch = q
    }
    func startPatch(_ f: Furniture, game: Bool) { withAnimation(.sala) { hint = nil; wire = nil; showing = false; behind = true; patch = game ? project.puzzle(f, Int.random(in: 0..<10_000)) : Patch(); start = game ? patch?.placed : nil } }
    func endRite() {
        switch riteKind { case .metti: flipped = false; startEvening(); case .gira: flipped.toggle(); startEvening(); case .pulisci: if visiting { closeRack(); return }; if let i = Notebook.shared.book.on ?? Notebook.shared.book.playing { Notebook.shared.edit { $0.wash(i) } }; closeRack(); media = .vinile; panel = .records }
    }
    func startRite(_ m: Media, _ k: Rite = .metti) {
        if !project.room.furniture.contains(where: { $0.racks.contains(m.player) }) { edit { _ = $0.bring(m.player) } }
        guard !UIAccessibility.isVoiceOverRunning, let f = project.room.furniture.first(where: { $0.racks.contains(m.player) }) else { if k == .pulisci { riteKind = k; endRite() } else { startEvening() }; return }; evening = false; style { $0.power(m.player, true) }; openRack(f.id); riteStep = 0; riteKind = k; rite = m
    }
    func closeRack() { rite = nil; awake = nil; patch = nil; showing = false; hint = nil; rack = nil; slot = nil; behind = false; wire = nil }
    /// Cambia solo l'aspetto: niente da ricalcolare.
    func setMood(_ f: (inout Mood) -> Void) { var m = project.mood ?? Mood(); f(&m); style { $0.mood = m == Mood() ? nil : m } }
    func startEvening() { if project.off != nil { style { $0.off = nil } }; panel = nil; back = nil; selected = nil; arranging = false; top = false; sit(false); closeRack(); evening = true }
    /// Passa dall'impianto vero ai sogni e ritorno.
    func dream(_ on: Bool) { selected = nil; edit { $0.dream(on) } }
    var dreaming: Bool { project.dreaming == true }
}

/// Le pagine dell'impianto.
struct GearPages: View {
    let panel: Panel
    let close: () -> Void
    var body: some View {
        switch panel {
        case .piece(let k): PiecePage(kind: k, close: close)
        case .decks: DecksPage(close: close)
        case .units(let g): UnitsPage(gear: g)
        case .cabinet(let id): CabinetPage(id: id)
        case .shelf(let id, let n): ShelfPage(id: id, at: n, close: close)
        case .records: RecordsPage(close: close)
        case .mood: MoodPage(close: close)
        case .dream: DreamPage(close: close)
        case .explore: ExplorePage()
        default: EmptyView()
        }
    }
}
// MARK: Impianto
struct GearPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    private var notes: Notebook { .shared }
    var body: some View {
        let p = store.project, dues = notes.book.dues(p.pieces, tubes: p.amp.model?.kind == .valvole)
        PanelForm {
            if p.other != nil { Section { Switcher() } }
            Section {
                ForEach(p.pieces) { g in
                    MoreRow(title: g.kind.name, detail: g.name, icon: g.kind.icon) { store.open(.piece(g.kind)) }
                }
                DisclosureGroup(L("Aggiungi apparecchio")) {
                    if !p.pieces.contains(where: { $0.kind == .casse }) {
                        MoreRow(title: L("Le tue casse"), icon: "hifispeaker") { store.open(.pickSpeaker) }
                    }
                    if !p.speaker.active && p.amp.model == nil {
                        MoreRow(title: L("Amplificatore"), icon: "hifispeaker.2") { store.open(.pickAmp) }
                    }
                    if p.subs.isEmpty { MoreRow(title: L("Un subwoofer"), icon: "dot.square") { store.open(.sub) } }
                    if !p.hasDeck { MoreRow(title: L("Giradischi"), icon: "opticaldisc") { store.open(.decks) } }
                    MoreRow(title: L("Lettori e sorgenti"), detail: L("Scegli un ripiano del rack"), icon: "play.rectangle") { store.openRack() }
                }
            } header: { Text(L("I tuoi apparecchi")) }
            Section {
                MoreRow(title: L("Sistema il rack"), detail: L("Componi i ripiani"), icon: "cabinet") { store.openRack() }
                MoreRow(title: L("Collega i cavi"), detail: L("Guarda dietro"), icon: "cable.connector") { store.openRack(back: true) }
                MoreRow(title: L("Configura i canali"), detail: p.formatName, icon: "film") { store.open(.format) }
            } header: { Text(L("Organizza l’impianto")) }
            if let d = dues.first, !store.dreaming { Section { NavigationLink { CarePage() } label: { IconRow(title: d.title, detail: dues.count > 1 ? d.say + " " + L("E altre \(dues.count - 1).") : d.say, icon: d.now ? "exclamationmark.circle" : "bell", color: d.now ? Theme.bad : Theme.near) } } }
            if !store.nuova {
                Section {
                    Tile(title: L("Collezione"), value: notes.book.records.isEmpty ? L("La tua libreria") : L("\(notes.book.records.count) in libreria"), icon: "opticaldisc") { store.open(.records) }
                    Tile(title: L("Serata"), value: L("Luci e atmosfera"), icon: "moon.stars") { store.open(.mood) }
                    Tile(title: L("Sogni"), value: p.other == nil ? L("Senza limiti") : p.wishes.isEmpty ? L("Uguale al tuo") : p.wishes.count == 1 ? L("1 desiderio") : L("\(p.wishes.count) desideri"), icon: "sparkles") { store.open(.dream) }
                    Tile(title: L("Esplora"), value: L("Impianti pronti"), icon: "safari") { store.open(.explore) }
                    Tile(title: L("Scopri"), value: L("Come funziona il suono"), icon: "book") { store.open(.discover) }
                    MoreRow(title: L("Oggi"), icon: "sun.max") { store.open(.today) }
                }
            }
            if RackAR.can, p.rack != nil { Section { MoreRow(title: L("Il rack a casa tua"), detail: L("Con la fotocamera, a grandezza vera"), icon: "arkit") { store.panel = nil; store.rackAR = true } } }
        }
    }
}
/// Vero o dei sogni: un tocco.
struct Switcher: View {
    @Environment(Store.self) private var store
    var body: some View { Picker(L("Quale impianto"), selection: Binding(get: { store.dreaming }, set: { v in withAnimation(.sala) { store.dream(v) } })) { Text(L("Il tuo")).tag(false); Text(L("Dei sogni")).tag(true) }.pickerStyle(.segmented).listRowInsets(EdgeInsets()).listRowBackground(Color.clear) }
}
/// La scheda di un pezzo: cosa farci, le tue foto, quando l'hai preso.
struct PiecePage: View {
    let kind: GearPiece.Kind
    let close: () -> Void
    @Environment(Store.self) private var store
    @State private var picks: [PhotosPickerItem] = []
    @State private var papers: [PhotosPickerItem] = []
    @State private var big: Shot?
    @State private var camera: String?
    private struct Shot: Identifiable { var id: String }
    private var notes: Notebook { .shared }
    var body: some View {
        if let g = store.project.pieces.first(where: { $0.kind == kind }) {
            let c = notes.bind(g)
            PanelForm {
                Section {
                    Text(g.count > 1 ? g.name + " × \(g.count)" : g.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                    if see != nil { MoreRow(title: L("Guarda da vicino"), icon: "viewfinder") { let s = see; close(); if kind == .giradischi { store.openRack() } else { withAnimation(.sala) { store.selected = s } } } }
                    MoreRow(title: L("Cambia modello"), icon: "arrow.triangle.2.circlepath") { store.back = .piece(kind); store.panel = pick }
                    if kind == .casse { MoreRow(title: L("Posizione e regolazioni"), icon: "slider.horizontal.3") { store.open(.speakers) } }
                    if kind == .ampli { MoreRow(title: L("Regolazioni"), icon: "slider.horizontal.3") { store.open(.amp) } }
                    if kind == .sub { MoreRow(title: L("Regolazioni"), icon: "slider.horizontal.3") { store.open(.sub) } }
                    if kind == .giradischi || kind == .cd { MoreRow(title: L("Collezione"), icon: "opticaldisc") { store.media = kind == .cd ? .cd : .vinile; store.open(.records) } }
                    MoreRow(title: L("Collega i cavi"), icon: "cable.connector") { store.openRack(back: true) }
                }
                if !store.dreaming {
                    if kind == .giradischi || kind == .ampli && store.project.amp.model?.kind == .valvole { wear(g, c) }
                    Section { strip(c.photos, $picks, L("Aggiungi foto"), "foto") } header: { Text(L("Le tue foto")) }
                    Section {
                        maybe(L("Quando l'hai preso"), c.bought, .now); HStack { Text(L("Quanto l'hai pagato")); Spacer(); TextField("0", value: c.price, format: .number.locale(Lingua.locale)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(maxWidth: 110); Text("€").foregroundStyle(Theme.soft) }
                        HStack { Text(L("Dove")); Spacer(minLength: 12); TextField(L("Negozio"), text: c.shop).multilineTextAlignment(.trailing) }; maybe(L("Garanzia fino al"), c.warranty, .now.addingTimeInterval(730 * 86400))
                    } header: { Text(L("Acquisto")) }
                    Section { strip(c.receipts, $papers, L("Aggiungi scontrino"), "scontrino") } header: { Text(L("Scontrino")) }
                    Section { TextField(L("Scrivi quello che vuoi ricordare"), text: c.note, axis: .vertical).lineLimit(2...8) } header: { Text(L("Note")) } footer: { Text(L("Foto e dati restano su questo telefono.")).font(.footnote).foregroundStyle(Theme.soft) }
                }
            }
            .onChange(of: picks) { _, n in load(n, c.photos); if !n.isEmpty { picks = [] } }.onChange(of: papers) { _, n in load(n, c.receipts); if !n.isEmpty { papers = [] } }
            .fullScreenCover(item: $big) { s in Big(name: s.id) { notes.edit { b in var q = b.card(g); q.photos.removeAll { $0 == s.id }; q.receipts.removeAll { $0 == s.id }; b.cards[g.id] = q }; notes.drop(s.id) } }
            .fullScreenCover(isPresented: Binding(get: { camera != nil }, set: { if !$0 { camera = nil } })) { let to = camera; Snap { i in camera = nil; if let i, let n = notes.keep(i) { if to == "foto" { c.photos.wrappedValue.append(n) } else { c.receipts.wrappedValue.append(n) } } }.ignoresSafeArea() }
        } else { ContentUnavailableView(L("Non è più nel tuo impianto"), systemImage: kind.icon) }
    }
    private var see: Item? { switch kind { case .casse: .speaker(0); case .sub: .sub(0); case .ampli: store.project.ampBox == nil ? nil : .amp; case .giradischi: .amp; default: nil } }
    private var pick: Panel { switch kind { case .cd: .units(.cd); case .casse: .pickSpeaker; case .sub: .pickSub; case .ampli: .pickAmp; case .giradischi: .decks; default: .format } }
    @ViewBuilder private func wear(_ g: GearPiece, _ c: Binding<Passport>) -> some View {
        let m = notes.book.limit(g), h = c.wrappedValue.hours
        Section {
            VStack(alignment: .leading, spacing: 8) { HStack { Text(kind == .giradischi ? L("Puntina") : L("Valvole")); Spacer(); Text(L("\(num(h, 0)) ore su \(num(m, 0))")).monospacedDigit().foregroundStyle(h >= m ? Theme.bad : Theme.soft) }; ProgressView(value: min(1, h / max(1, m))).tint(h >= m ? Theme.bad : h >= m * 0.9 ? Theme.near : Theme.good) }.padding(.vertical, 4)
            if kind == .giradischi { Picker(L("Taglio della punta"), selection: c.tip) { ForEach(Tip.allCases) { Text($0.name).tag($0) } } }
            Stepper(value: Binding(get: { c.wrappedValue.hours }, set: { c.wrappedValue.hours = max(0, $0) }), in: 0...20000, step: 10) { Text(L("Ore già fatte")) }
            Stepper(value: Binding(get: { m }, set: { c.wrappedValue.limit = $0 }), in: 100...10000, step: 100) { Text(L("Durata")) }
            Button(kind == .giradischi ? L("Puntina cambiata") : L("Valvole cambiate"), systemImage: "arrow.counterclockwise") { withAnimation { c.wrappedValue.hours = 0 } }
        } header: { Text(L("Cura")) } footer: { Text(kind == .giradischi ? L("Le ore salgono quando metti un disco. La durata è quella dichiarata da Audio-Technica per quel taglio: guarda anche il manuale della tua.") : L("Le ore salgono quando metti un disco. Quanto durano cambia molto: da mille a oltre tremila ore. Cambia il numero se il tuo manuale dice altro.")).font(.footnote).foregroundStyle(Theme.soft) }
    }
    @ViewBuilder private func maybe(_ t: String, _ d: Binding<Date?>, _ start: Date) -> some View {
        if d.wrappedValue != nil { HStack { DatePicker(t, selection: Binding(get: { d.wrappedValue ?? start }, set: { d.wrappedValue = $0 }), displayedComponents: .date); Button { withAnimation { d.wrappedValue = nil } } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.soft).frame(minWidth: 36, minHeight: 44) }.buttonStyle(.plain).accessibilityLabel(Text(L("Togli la data"))) } }
        else { Button { withAnimation { d.wrappedValue = start } } label: { HStack { Text(t).foregroundStyle(Color.primary); Spacer(); Text(L("Aggiungi")).foregroundStyle(Theme.blue) }.contentShape(.rect) }.buttonStyle(.plain) }
    }
    private func strip(_ l: Binding<[String]>, _ p: Binding<[PhotosPickerItem]>, _ add: String, _ to: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if !l.wrappedValue.isEmpty { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { ForEach(l.wrappedValue, id: \.self) { n in if let i = notes.image(n) { Button { big = Shot(id: n) } label: { Image(uiImage: i).resizable().scaledToFill().frame(width: 104, height: 104).clipShape(.rect(cornerRadius: Theme.mid)) }.buttonStyle(.plain).accessibilityLabel(Text(L("Foto"))) } } } } }
            HStack(spacing: 18) { PhotosPicker(selection: p, maxSelectionCount: 6, matching: .images) { Label(add, systemImage: "photo") }; if Snap.can { Button(L("Scatta"), systemImage: "camera") { camera = to } } }.font(.subheadline.weight(.medium)).buttonStyle(.borderless).foregroundStyle(Theme.blue).frame(minHeight: 36)
        }.padding(.vertical, 4)
    }
    private func load(_ n: [PhotosPickerItem], _ to: Binding<[String]>) { guard !n.isEmpty else { return }; Task { for i in n { if let d = try? await i.loadTransferable(type: Data.self), let u = UIImage(data: d), let k = notes.keep(u) { to.wrappedValue.append(k) } } } }
}
/// Una foto grande, con il cestino.
private struct Big: View {
    let name: String, drop: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack { Color.black.ignoresSafeArea(); if let i = Notebook.shared.image(name) { Image(uiImage: i).resizable().scaledToFit() } }
            .overlay(alignment: .topTrailing) { HStack(spacing: 12) { Button { dismiss(); drop() } label: { Image(systemName: "trash").frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle) }.accessibilityLabel(Text(L("Elimina"))); Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 48, height: 48).glassEffect(.regular.interactive(), in: .circle) }.accessibilityLabel(Text(L("Chiudi"))) }.font(.body.weight(.semibold)).foregroundStyle(.white).buttonStyle(.plain).padding(16) }
    }
}
/// Tutto quello da curare, in un elenco solo.
struct CarePage: View {
    @Environment(Store.self) private var store
    @State private var denied = false
    private var notes: Notebook { .shared }
    var body: some View {
        let p = store.project, l = notes.book.dues(p.pieces, tubes: p.amp.model?.kind == .valvole)
        Page(title: L("Cura")) {
            Section {
                if l.isEmpty { Label(L("È tutto a posto."), systemImage: "checkmark.circle").foregroundStyle(Theme.good) }
                ForEach(l) { d in VStack(alignment: .leading, spacing: 6) { IconRow(title: d.title, detail: d.say, icon: d.kind == .garanzia ? "checkmark.seal" : d.kind == .lavaggio ? "drop" : d.kind == .valvole ? "lightbulb" : "record.circle"); if d.kind != .garanzia { Button(d.kind == .lavaggio ? L("Puliti") : d.kind == .pulizia ? L("Pulita") : L("Fatto")) { withAnimation { done(d) } }.buttonStyle(.borderless).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 36).padding(.leading, 41) } } }
            }
            Section { Stepper(L("Pulisci un disco ogni \(notes.book.washAfter) ascolti"), value: Binding(get: { notes.book.washAfter }, set: { v in notes.edit { $0.washAfter = v } }), in: 5...100, step: 5); Stepper(L("Pulisci la puntina ogni \(notes.book.brushAfter) dischi"), value: Binding(get: { notes.book.brushAfter }, set: { v in notes.edit { $0.brushAfter = v } }), in: 1...50); Toggle(L("Avvisami"), isOn: Binding(get: { notes.alerts }, set: { on in if on { Remind.ask { ok in notes.alerts = ok; denied = !ok } } else { notes.alerts = false } })) } footer: { Text(denied ? L("Le notifiche sono spente. Le accendi in Impostazioni > Sala.") : L("Un avviso solo quando c'è da fare qualcosa.")).font(.footnote).foregroundStyle(denied ? Theme.ember : Theme.soft) }
        }
    }
    private func done(_ d: Due) { notes.edit { b in if d.kind == .lavaggio { for k in b.records.indices where b.records[k].dusty >= b.washAfter { b.records[k].dusty = 0 } } else if let q = d.piece { if d.kind == .pulizia { b.cards[q]?.strokes = nil } else { b.cards[q, default: Passport()].hours = 0; b.cards[q]?.strokes = nil } } } }
}
/// I giradischi, guardandoli.
struct DecksPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    @State private var pics: [String: UIImage] = [:]
    var body: some View {
        let p = store.project, on = p.hasDeck ? p.turntable.id : ""
        PanelForm {
            Section {
                ForEach(Deck.all) { d in
                    Button { withAnimation { store.edit { q in q.bringDeck(); if q.deck != d.id { q.deck = d.id; q.deckHue = nil } } } } label: {
                        HStack(spacing: 14) { Group { if let i = pics[d.id] { Image(uiImage: i).resizable().scaledToFit() } else { Color.clear } }.frame(width: 104, height: 72); VStack(alignment: .leading, spacing: 2) { Text(d.label).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(L("\(num(d.w / 10, 0)) × \(num(d.d / 10, 0)) cm, alto \(num(d.h / 10, 0))")).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) }; Spacer(minLength: 0); if d.id == on { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.blue) } }.contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityAddTraits(d.id == on ? .isSelected : [])
                    if d.id == on, d.hues.count > 1 { HStack(spacing: 10) { ForEach(d.hues.indices, id: \.self) { k in Button { withAnimation { store.edit { $0.deckHue = k == 0 ? nil : k } } } label: { Circle().fill(Color(uiColor: UIColor(hex: d.hues[k]))).stroke((p.deckHue ?? 0) == k ? Theme.blue : Color.primary.opacity(0.15), lineWidth: (p.deckHue ?? 0) == k ? 3 : 1).frame(width: 32, height: 32).frame(minWidth: 40, minHeight: 40) }.buttonStyle(.plain).accessibilityLabel(Text(L("Colore \(k + 1)"))) }; Spacer() } }
                }
            } footer: { Text(L("Misure dichiarate da chi li fa. Le forme sono rifatte da più foto, senza loghi.")).font(.footnote).foregroundStyle(Theme.soft) }
            if p.hasDeck { Section { Picker(L("Testina"), selection: Binding(get: { p.head ?? .mm }, set: { v in store.edit { $0.head = v } })) { ForEach(Head.allCases, id: \.self) { Text($0.name).tag($0) } } } footer: { Text(L("Serve a capire se il tuo ingresso Phono va bene.")).font(.footnote).foregroundStyle(Theme.soft) } }
            if p.hasDeck { Section { NavigationLink { ArmPage() } label: { IconRow(title: L("Regola la puntina"), detail: L("Peso, allineamento e antiskating"), icon: "dial.medium") } } }
            if p.hasDeck { Section { MoreRow(title: L("Vedilo sul rack"), icon: "cabinet") { store.openRack() }; Button(L("Togli il giradischi"), systemImage: "trash", role: .destructive) { withAnimation { store.edit { q in for k in q.room.furniture.indices where q.room.furniture[k].kind == .rack { q.room.furniture[k].gear = q.room.furniture[k].racks.map { $0 == .giradischi ? .vuoto : $0 } } } } } } }
        }.task { for d in Deck.all { pics[d.id] = Figurine.deck(d, nil); await Task.yield() } }
    }
}

/// I modelli veri di un tipo di apparecchio, guardandoli.
struct UnitsPage: View {
    let gear: Gear
    @Environment(Store.self) private var store
    @State private var pics: [String: UIImage] = [:]
    var body: some View {
        let p = store.project, on = p.unit(gear)?.id
        PanelForm {
            Section {
                row(L("Tipo semplice"), size(gear.size.w * 100, gear.size.d * 100, gear.size.h * 100), pics[""], on == nil) { set(nil) }
                ForEach(Unit.of(gear)) { u in row(u.label, size(u.w / 10, u.d / 10, u.h / 10), pics[u.id], on == u.id) { set(u) } }
            } footer: { Text(L("Misure dichiarate da chi li fa. Le forme sono rifatte da più foto, senza loghi.")).font(.footnote).foregroundStyle(Theme.soft) }
            if p.room.furniture.contains(where: { $0.racks.contains(gear) }) { Section { MoreRow(title: L("Vedilo sul rack"), icon: "cabinet") { store.openRack() } } }
        }.task { var q = store.project; q.units = nil; pics[""] = Figurine.gear(gear, q); for u in Unit.of(gear) { pics[u.id] = Figurine.unit(u); await Task.yield() } }
    }
    private func size(_ w: Double, _ d: Double, _ h: Double) -> String { L("\(num(w, 0)) × \(num(d, 0)) cm, alto \(num(h, 0))") }
    private func set(_ u: Unit?) { withAnimation { store.edit { q in q.choose(u, for: gear); q.bring(gear) } } }
    private func row(_ name: String, _ say: String, _ pic: UIImage?, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 14) { Group { if let i = pic { Image(uiImage: i).resizable().scaledToFit() } else { Color.clear } }.frame(width: 104, height: 72); VStack(alignment: .leading, spacing: 2) { Text(name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(say).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) }; Spacer(minLength: 0); if on { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.blue) } }.contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: Rack
/// La scheda sotto il rack: davanti i ripiani, dietro un cavo per volta.
struct RackCard: View {
    let id: UUID
    @Environment(Store.self) private var store
    @State private var more = false
    var body: some View {
        let p = store.project
        if let f = p.room.furniture.first(where: { $0.id == id }) {
            if let m = store.rite { playing(m) } else if let on = store.awake { power(f, on) } else if store.behind, let q = store.patch { patch(p, f, q) } else if store.behind { back(p, f) } else { front(p, f) }
        }
    }
    private func playing(_ m: Media) -> some View {
        let b = Notebook.shared.book, r = b.records.first { $0.id == b.on ?? b.playing }, name = store.visiting ? store.vinyl.map { "\($0.title), \($0.who)" } ?? m.name : r?.name ?? m.name
        let say = switch (m, store.riteStep) { case (.vinile, 0) where store.riteKind == .gira: L("Tocca il disco per girarlo"); case (.vinile, 0) where store.riteKind == .pulisci: L("Passa la spazzola sul disco"); case (.vinile, 2) where store.riteKind == .pulisci: L("Pulito"); case (.vinile, 0): L("Sfila il disco e portalo sul piatto"); case (.vinile, 1): L("Porta la puntina sul disco"); case (.cd, 0): L("Trascina il CD nel cassettino"); case (.cd, 1): L("Spingi dentro il cassettino"); case (.cassetta, 0): L("Trascina la cassetta nella piastra"); case (.cassetta, 1): L("Chiudi lo sportello"); default: L("Buon ascolto") }
        return Card { VStack(alignment: .leading, spacing: 4) { Text(say).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity); Text(name).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(1) } } foot: { if store.riteKind == .pulisci { BigButton(title: L("Annulla"), main: false) { store.closeRack() } } else { BigButton(title: L("Vai alla sala"), icon: "sofa", main: false) { store.startEvening() } } }
    }
    private func power(_ f: Furniture, _ on: Set<Gear>) -> some View {
        let next = f.sleepers.first { !on.contains($0) }
        return Card {
            VStack(alignment: .leading, spacing: 4) {
                Text(on.isEmpty ? L("Tutto spento") : next == nil ? L("Tutto acceso") : L("Accesi \(on.count) su \(f.sleepers.count)")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                Text(store.hint ?? (next == nil ? L("Per spegnere si fa il contrario: prima chi muove le casse.") : L("Tocca un apparecchio per accenderlo o spegnerlo. Il prossimo è: \(next?.name ?? "")."))).font(.subheadline).foregroundStyle(store.hint == nil ? Theme.soft : Theme.near).fixedSize(horizontal: false, vertical: true)
            }
        } foot: {
            HStack(spacing: 10) {
                if next == nil { BigButton(title: L("Comincia la serata"), icon: "play.fill") { store.startEvening() } } else { BigButton(title: L("Accendi tutto"), icon: "power", main: false) { store.powerAll(true) } }
                if !on.isEmpty { RoundKey(icon: "powersleep", name: L("Spegni tutto")) { store.powerAll(false) } }
                RoundKey(icon: "xmark", name: L("Chiudi")) { withAnimation(.sala) { store.awake = nil; store.hint = nil } }
            }
        }
    }
    /// Attacchi tu, spinotto per spinotto. Puoi sbagliare: lo scopri quando accendi.
    private func patch(_ p: Project, _ f: Furniture, _ q: Patch) -> some View {
        let l = p.pluggable(f), t = p.tips(f).filter { q.placed[$0.id] == nil }, now = t.first.flatMap { x in l.first { $0.id == x.wire } }, bad = p.faults(f, q.placed), won = q.tried && bad.isEmpty, wrong = q.tried ? bad.first : nil, was = q.game ? p.faults(f, store.start ?? q.placed).first : nil
        let title = won ? (q.game ? L("Trovato!") : L("Suona tutto come deve")) : wrong?.title ?? was?.title ?? now?.title ?? L("Tutto attaccato")
        let say = won ? L("Ogni cavo è nella sua presa.") : store.hint ?? wrong?.say ?? (q.game ? (store.showing ? was?.say : nil) ?? L("Un cavo è fuori posto. Trovalo e rimettilo nella presa giusta.") : now?.say ?? L("Accendi: vediamo se è tutto a posto."))
        return Card {
            VStack(alignment: .leading, spacing: 4) {
                HStack { Text(title).font(.title3.weight(.bold)).foregroundStyle(wrong == nil ? Theme.ink : Theme.bad).fixedSize(horizontal: false, vertical: true); Spacer(); if wrong != nil, bad.count > 1 { Text(L("1 di \(bad.count)")).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) } else if let now, !q.game, wrong == nil { Text(L("\((l.firstIndex(of: now) ?? 0) + 1) di \(l.count)")).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) } }
                Text(say).font(.subheadline).foregroundStyle(store.hint == nil ? Theme.soft : Theme.near).fixedSize(horizontal: false, vertical: true)
                if !q.tried, store.hint == nil, q.game || q.placed.isEmpty { Text(L("Trascina gli spinotti col dito. Tocca un apparecchio per avvicinarti.")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true) }
            }
        } foot: {
            HStack(spacing: 10) {
                if won { ShareLink(item: CableCard(), preview: SharePreview(L("I miei cavi"))) { Image(systemName: "square.and.arrow.up").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 48, height: 48).background(Theme.ink.opacity(0.07), in: .circle) }.buttonStyle(.plain).accessibilityLabel(Text(L("Condividi la foto dei cavi"))); RoundKey(icon: "magnifyingglass", name: L("Trova un altro errore")) { store.startPatch(f, game: true) }; BigButton(title: L("Accendi l'impianto"), icon: "power") { withAnimation(.sala) { store.patch = nil; store.behind = false; store.powerUp(fresh: true) } } }
                else {
                    RoundKey(icon: store.showing ? "lightbulb.fill" : "lightbulb", name: L("Mostrami dove va")) { withAnimation(.sala) { store.showing.toggle(); store.hint = nil } }
                    if q.placed.isEmpty { RoundKey(icon: "magnifyingglass", name: L("Trova l'errore")) { store.startPatch(f, game: true) } }
                    BigButton(title: L("Accendi e prova"), icon: "power", main: t.isEmpty || q.game) { withAnimation(.sala) { store.hint = nil; store.patch?.tried = true }; if bad.isEmpty { Notebook.shared.edit { $0.feats.insert(q.game ? "errore" : "cavi") } } }
                }
            }.sensoryFeedback(trigger: q.tried) { _, on in on ? (bad.isEmpty ? .success : .warning) : nil }
        }
    }
    private func front(_ p: Project, _ f: Furniture) -> some View {
        let n = p.rackNotes(f), a = p.accords, s = store.slot
        return Card {
            if let s, f.slots.indices.contains(s) {
                VStack(alignment: .leading, spacing: 2) { Text(L("Cosa ci metti qui?")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(f.slots[s].free > 5 ? L("Sopra è libero") : L("Spazio sopra: \(num(f.slots[s].free * 100, 0)) cm")).font(.subheadline).foregroundStyle(Theme.soft).monospacedDigit() }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) { ForEach(quick(f, s)) { q in chip(q.name, f.racks[s] == q) { put(q, s) } }; chip(L("Altro"), false) { store.back = nil; store.panel = .shelf(id, s) } }
                if let m = f.racks[s].media { Button { store.media = m; store.back = nil; store.panel = .records } label: { Text(L("Apri la collezione")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 36).contentShape(.rect) }.buttonStyle(.plain) }
                if p.unit(f.racks[s]).map({ $0.tones.count > 1 }) ?? f.racks[s].tinted { tones(f, f.racks[s]) }
                if !Unit.of(f.racks[s]).isEmpty { Button { store.back = nil; store.panel = .units(f.racks[s]) } label: { Text(p.unit(f.racks[s])?.label ?? L("Scegli un modello vero")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).lineLimit(1).frame(minHeight: 36).contentShape(.rect) }.buttonStyle(.plain) }
                if f.racks[s].power, let m = p.amp.model, p.speakers.count > 1, m.pairs || m.mono { TwinPick() }
                if f.racks[s] == .giradischi || f.racks[s].power { Button { store.back = nil; store.panel = f.racks[s].power ? .pickAmp : .decks } label: { Text(f.racks[s].power ? p.amp.model?.label ?? L("Scegli l'ampli") : p.turntable.label).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).lineLimit(1).frame(minHeight: 36).contentShape(.rect) }.buttonStyle(.plain) }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(n.first.map { $0.bad ? L("Così non ci sta") : L("Gli serve più aria") } ?? a.first?.title ?? L("Ci sta tutto e va d'accordo")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                    if let q = n.first { Text(q.say).font(.subheadline).foregroundStyle(q.bad ? Theme.bad : Theme.near) } else if let t = a.first { Text(t.say).font(.subheadline).foregroundStyle(t.bad ? Theme.near : Theme.soft); if let q = t.add { Button { withAnimation(.sala) { store.edit { $0.settle(q) } } } label: { Label(L("Aggiungi: \(q.name)"), systemImage: "plus.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 40).contentShape(.rect) }.buttonStyle(.plain) } }
                    if n.isEmpty, a.count > 1 {
                        Button { withAnimation(.sala) { more.toggle() } } label: { Text(more ? L("Mostra meno") : a.count == 2 ? L("C'è un'altra cosa") : L("Ci sono altre \(a.count - 1) cose")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 36).contentShape(.rect) }.buttonStyle(.plain)
                        if more { ForEach(a.dropFirst()) { t in VStack(alignment: .leading, spacing: 2) { Text(t.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink); Text(t.say).font(.footnote).foregroundStyle(Theme.soft) }.padding(.vertical, 3) } }
                    }
                    Text(L("Trascina un apparecchio su un altro ripiano, o toccalo per cambiarlo.")).font(.subheadline).foregroundStyle(Theme.soft)
                }.fixedSize(horizontal: false, vertical: true)
            }
        } foot: {
            if store.slot != nil { BigButton(title: L("Fatto")) { withAnimation(.sala) { store.slot = nil } } }
            else { HStack(spacing: 10) { BigButton(title: L("Gira"), icon: "arrow.trianglehead.2.clockwise.rotate.90") { withAnimation(.sala) { store.behind = true; store.wire = p.wires.first?.id } }; if !f.sleepers.isEmpty { RoundKey(icon: "power", name: L("Accendi o spegni")) { withAnimation(.sala) { store.powerUp() } } }; RoundKey(icon: "cabinet", name: L("Cambia mobile")) { store.back = nil; store.panel = .cabinet(id) } } }
        }
    }
    private func back(_ p: Project, _ f: Furniture) -> some View {
        let l = p.wires, k = l.firstIndex { $0.id == store.wire } ?? 0
        return Card {
            if l.indices.contains(k) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack { Text(l[k].title).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Spacer(); Text(L("\(k + 1) di \(l.count)")).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) }
                    Text(l[k].say).font(.body).foregroundStyle(Theme.ink)
                    CordRow(wire: l[k])
                    if k == 0 { Text(Retro.documented.contains(p.amp.model?.full ?? "") ? L("Disposizione da manuale. Distanze stimate.") : L("Forma tipica. Le prese possono cambiare posizione.")).font(.footnote).foregroundStyle(Theme.soft) }
                }.fixedSize(horizontal: false, vertical: true)
            } else { Text(L("Metti un apparecchio sul rack per vedere i suoi cavi.")).font(.body).foregroundStyle(Theme.soft) }
        } foot: {
            HStack(spacing: 10) {
                if k > 0 { RoundKey(icon: "chevron.left", name: L("Cavo prima")) { withAnimation(.sala) { store.wire = l[k - 1].id } } }
                if !p.pluggable(f).isEmpty { RoundKey(icon: "hand.draw", name: L("Attacca tu i cavi")) { store.startPatch(f, game: false) } }
                if k + 1 < l.count { BigButton(title: L("Prossimo cavo")) { withAnimation(.sala) { store.wire = l[k + 1].id } } } else { BigButton(title: L("Torna davanti")) { withAnimation(.sala) { store.behind = false; store.wire = nil } } }
            }
        }
    }
    /// I più comuni, e quello che c'è già. Tutti gli altri stanno in "Altro".
    private func quick(_ f: Furniture, _ s: Int) -> [Gear] { let l = f.choices(s); return l.filter { [.giradischi, .ampli, .cd, .vinili].contains($0) || $0 == f.racks[s] && $0 != .vuoto } + [.vuoto] }
    private func tones(_ f: Furniture, _ q: Gear) -> some View {
        HStack(spacing: 8) { Text(L("Colore")).font(.subheadline).foregroundStyle(Theme.soft); Spacer(); ForEach(Array([(UInt32(0x222327), L("Nero")), (0xC3C2BD, L("Argento")), (0xCDB98C, L("Oro"))].enumerated()).filter { store.project.unit(q)?.tones.contains($0.offset) ?? true }, id: \.offset) { k, c in let on = store.project.tone(q, in: f) == k
            Button { withAnimation { store.edit { p in if let n = p.room.furniture.firstIndex(where: { $0.id == id }) { p.room.furniture[n].tones = (p.room.furniture[n].tones ?? [:]).merging([q.rawValue: k]) { $1 } } } } } label: { Circle().fill(Color(uiColor: UIColor(hex: c.0))).stroke(on ? Theme.blue : Color.primary.opacity(0.15), lineWidth: on ? 3 : 1).frame(width: 30, height: 30).frame(minWidth: 44, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(c.1)).accessibilityAddTraits(on ? .isSelected : []) } }
    }
    private func chip(_ name: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(on ? Theme.onInk : Theme.ink).padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 46).background(on ? Theme.touch : Theme.ink.opacity(0.06), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) }
    /// Uno solo per tipo: se sta già su un altro ripiano si sposta.
    private func put(_ q: Gear, _ s: Int) { withAnimation(.sala) { store.edit { $0.put(q, rack: id, at: s) } } }
}
/// Un ampli solo per tutte e due le casse, o uno per cassa.
struct TwinPick: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, forced = p.amp.model?.mono == true
        VStack(alignment: .leading, spacing: 6) {
            Picker(L("Quanti ampli"), selection: Binding(get: { p.twin }, set: { v in withAnimation(.sala) { store.edit { $0.setTwin(v) } } })) { Text(L("Uno per tutte e due")).tag(false); Text(L("Uno per cassa")).tag(true) }.pickerStyle(.segmented).disabled(forced)
            if forced { Text(L("Questo ha un canale solo: ne servono due.")).font(.footnote).foregroundStyle(Theme.soft) } else if p.twin, let t = p.missing { Text(t).font(.footnote).foregroundStyle(Theme.near).fixedSize(horizontal: false, vertical: true) }
        }
    }
}
/// Tutto quello che si può mettere su un ripiano, guardandolo. Chi non ci sta c'è lo stesso, spento, col perché.
struct ShelfPage: View {
    let id: UUID, at: Int
    let close: () -> Void
    @Environment(Store.self) private var store
    @State private var pics: [Gear: UIImage] = [:]
    var body: some View {
        if let f = store.project.room.furniture.first(where: { $0.id == id }), f.racks.indices.contains(at) {
            let ok = Set(f.choices(at)), on = f.racks[at]
            PanelForm {
                ForEach(Gear.Group.allCases) { g in
                    Section(g.name) {
                        ForEach(g.all.filter { $0 != .gemello || store.project.twin }) { q in let can = ok.contains(q)
                            Button { withAnimation(.sala) { store.edit { $0.put(q, rack: id, at: at) } }; close() } label: {
                                HStack(spacing: 14) {
                                    Group { if let i = pics[q] { Image(uiImage: i).resizable().scaledToFit() } else { Color.clear } }.frame(width: 92, height: 60)
                                    VStack(alignment: .leading, spacing: 2) { Text(q.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(can ? q.say : why(f, q)).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                                    Spacer(minLength: 0); if q == on { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.blue) }
                                }.opacity(can ? 1 : 0.45).contentShape(.rect)
                            }.buttonStyle(.plain).disabled(!can).accessibilityAddTraits(q == on ? .isSelected : [])
                        }
                    }
                }
                Section { Text(L("Forme e misure tipiche, non di un modello preciso.")).font(.footnote).foregroundStyle(Theme.soft) }.listRowBackground(Color.clear)
            }.task { let p = store.project; for q in Gear.Group.allCases.flatMap(\.all) { pics[q] = Figurine.gear(q, p); await Task.yield() } }
        }
    }
    private func why(_ f: Furniture, _ q: Gear) -> String {
        let s = f.slots[at], open = s.free > 5; if q == .giradischi { return L("Vuole aria sopra: mettilo sul piano più alto.") }; if q.media != nil, open { return L("Sta dentro un ripiano, non sopra.") }
        return q.size.h > s.free ? L("Serve più altezza: \(num(q.size.h * 100, 0)) cm.") : L("È troppo largo per questo ripiano.")
    }
}
struct CabinetPage: View {
    let id: UUID
    @Environment(Store.self) private var store
    @State private var pics: [Cabinet: UIImage] = [:]
    @State private var lost: [Gear] = []
    var body: some View {
        if let f = store.project.room.furniture.first(where: { $0.id == id }) {
            PanelForm {
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                        ForEach(Cabinet.allCases) { c in let on = f.frame == c
                            Button { withAnimation(.sala) { store.edit { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }), p.room.furniture[k].frame != c { lost = p.room.furniture[k].change(c); p.tidy() } } } } label: {
                                VStack(spacing: 6) { Group { if let i = pics[c] { Image(uiImage: i).resizable().scaledToFit() } else { Color.clear } }.frame(height: 84); Text(c.name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8); Text(L("\(num(c.size.w * 100, 0)) cm, \(c.slots.count) posti")).font(.footnote).foregroundStyle(Theme.soft).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity).padding(10).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).overlay { RoundedRectangle(cornerRadius: Theme.mid).strokeBorder(on ? Theme.blue : .clear, lineWidth: 2.5) }.contentShape(.rect)
                            }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }.padding(.vertical, 6)
                } footer: { if !lost.isEmpty { Text(L("Qui non ci sta: \(lost.map(\.name).joined(separator: ", ")).")).font(.footnote).foregroundStyle(Theme.near) } }
                Section { ColorRow(label: L("Colore"), start: f.frame.tint, value: Binding(get: { store.project.room.furniture.first { $0.id == id }?.color }, set: { c in store.edit("mobile") { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { p.room.furniture[k].color = c } } })) }
                Section { NavigationLink { FurniturePage(id: id) } label: { IconRow(title: L("Misure"), detail: Units.area(f.w, f.d), icon: "ruler") } }
            }.task { for c in Cabinet.allCases { pics[c] = Figurine.cabinet(c); await Task.yield() } }
        }
    }
}

// MARK: Sogni
struct DreamPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    @State private var worth: [(piece: GearPiece, gain: Double)]?
    private var notes: Notebook { .shared }
    var body: some View {
        let p = store.project, w = p.wishes, bill = notes.book.bill(w)
        PanelForm {
            if p.other == nil {
                Section { VStack(alignment: .leading, spacing: 8) { Text(L("L'impianto dei tuoi sogni, nella tua stanza")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(L("Scegli le casse, l'ampli e il giradischi che vorresti, senza pensare al prezzo. Il tuo impianto vero resta al sicuro: torni indietro con un tocco.")).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 4) }
            } else {
                Section { Switcher() }
                if w.isEmpty { Section { Text(L("Per ora è uguale al tuo. Passa a Dei sogni e cambia casse, ampli o giradischi.")).foregroundStyle(Theme.soft) } }
                else {
                    Section {
                        ForEach(w) { g in HStack(spacing: 12) { Image(systemName: g.kind.icon).foregroundStyle(Theme.ink).frame(width: 28); VStack(alignment: .leading, spacing: 1) { Text(g.name).font(.body.weight(.medium)).lineLimit(2).minimumScaleFactor(0.85); Text(g.count > 1 && g.kind == .casse ? L("La coppia") : g.count > 1 ? L("In tutto, sono \(g.count)") : g.kind.name).font(.footnote).foregroundStyle(Theme.soft) }; Spacer(minLength: 6); TextField(L("Prezzo"), value: Binding(get: { notes.book.prices[g.id] }, set: { v in notes.edit { $0.prices[g.id] = v } }), format: .number.locale(Lingua.locale)).keyboardType(.decimalPad).multilineTextAlignment(.trailing).monospacedDigit().frame(width: 84, height: 40); Text("€").foregroundStyle(Theme.soft) } }
                        HStack { Text(L("Ti mancano")).font(.body.weight(.semibold)); Spacer(); Text(bill.sum == 0 && bill.blank > 0 ? "–" : num(bill.sum, 0) + " €").font(.title3.weight(.bold)).monospacedDigit().contentTransition(.numericText()) }.foregroundStyle(Theme.ink)
                    } header: { Text(L("Da comprare")) } footer: { Text(bill.blank > 0 ? L("Scrivi i prezzi che trovi: l'app non li inventa. Ne mancano \(bill.blank).") : L("Prezzi scritti da te.")).font(.footnote).foregroundStyle(Theme.soft) }
                    first
                }
            }
        }.foot { if p.other == nil { MainButton(title: L("Comincia a sognare"), icon: "sparkles") { withAnimation { store.dream(true) }; store.back = nil; store.panel = .gear } } }
        .task(id: w.map(\.id)) { guard !w.isEmpty else { worth = nil; return }; worth = nil; let q = store.project; let r = await Task.detached(priority: .userInitiated) { q.worth() }.value; if !Task.isCancelled { withAnimation { worth = r } } }
    }
    @ViewBuilder private var first: some View {
        Section {
            if let l = worth {
                if let b = l.first, b.gain >= 1 { VStack(alignment: .leading, spacing: 4) { Text(b.piece.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(L("Da solo porta il voto della tua stanza su di \(num(b.gain, 0)) punti: è quello che senti di più.")).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).padding(.vertical, 4) }
                else { Text(l.isEmpty ? L("Giradischi e lettore non cambiano il voto: scegli quello che ti piace.") : L("Nessuno di questi pezzi alza il voto da solo: nella tua stanza oggi conta di più come sono messe le cose. Compra quello che ti piace di più.")).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
            } else { HStack(spacing: 10) { ProgressView(); Text(L("Provo un pezzo per volta nella tua stanza")).foregroundStyle(Theme.soft) } }
        } header: { Text(L("Quale comprare per primo")) }
    }
}

// MARK: Serata
struct MoodPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    @State private var full = false
    /// Il camino va su un muro libero. Se non ci sta non si mette, e lo dice.
    private func hearth() {
        var p = store.project; let id = UUID(); p.add(.camino, id: id); let i = Item.furniture(id)
        guard let q = p.position(i), !p.collides(i, q.x, q.y) else { withAnimation { full = true }; return }
        withAnimation(.sala) { store.edit { $0 = p } }
    }
    private var windowed: Bool { store.project.room.openings.contains { $0.kind != .porta && $0.kind != .varco } }
    private static let glows: [UInt32] = [0xFFB45A, 0xFF6A4D, 0xE24BC0, 0x7B5CFF, 0x4F7BFF, 0x38C7E0, 0x57D98A]
    var body: some View {
        let m = store.project.air
        PanelForm {
            Section { Text(L("Luci basse e il disco che gira. La musica la metti tu.")).font(.subheadline).foregroundStyle(Theme.soft) }
            Section {
                Toggle(L("Segui l'ora vera"), isOn: Binding(get: { m.live == true }, set: { on in withAnimation(.sala) { store.setMood { $0.live = on ? true : nil } } }))
                if m.live != true { Picker(L("Ora"), selection: Binding(get: { m.sky }, set: { v in withAnimation(.sala) { store.setMood { $0.sky = v } } })) { ForEach(Mood.Sky.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented) }
                Picker(L("Fuori"), selection: Binding(get: { m.outside }, set: { v in withAnimation(.sala) { store.setMood { $0.out = v == .sereno ? nil : v } } })) { ForEach(Outside.allCases) { Label($0.name, systemImage: $0.icon).tag($0) } }
            } header: { Text(L("Dalla finestra")) } footer: { Text(windowed ? m.live == true ? L("Alba e tramonto sono calcolati dal fuso orario, non dalla tua posizione.") : L("Lo scegli tu, non è il meteo vero.") : L("Nella stanza non c'è una finestra: aggiungine una per vedere fuori.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                HStack(spacing: 8) {
                    Button { store.setMood { $0.strip = nil } } label: { Image(systemName: "nosign").font(.body.weight(.medium)).foregroundStyle(Theme.soft).frame(width: 32, height: 32).overlay { if m.strip == nil { Circle().strokeBorder(Theme.ink, lineWidth: 2) } }.frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Spenta")))
                    ForEach(Self.glows, id: \.self) { c in Button { store.setMood { $0.strip = c } } label: { Circle().fill(Color(uiColor: UIColor(hex: c))).stroke(m.strip == c ? Theme.ink : .clear, lineWidth: 3).frame(width: 30, height: 30).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Luce \((Self.glows.firstIndex(of: c) ?? 0) + 1)"))).accessibilityAddTraits(m.strip == c ? .isSelected : []) }
                }
            } header: { Text(L("Striscia di luce")) } footer: { Text(L("Sta dietro la TV o il mobile dell'impianto. Di sera si vede di più.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { ColorRow(label: L("Colore dei muri"), start: 0xF4F2EC, value: Binding(get: { store.project.room.wallColor }, set: { c in store.edit("muri") { $0.room.wallColor = c } })) }
            Section {
                if let f = store.project.room.furniture.first(where: { $0.kind == .camino }) { MoreRow(title: L("Camino"), detail: L("Di sera è acceso"), icon: "flame") { store.back = .mood; store.panel = .furniture(f.id) } }
                else { MoreRow(title: L("Aggiungi un camino"), detail: full ? L("Non c'è un muro libero abbastanza largo") : L("Il fuoco si muove e scalda la stanza"), icon: "flame") { hearth() } }
                MoreRow(title: L("Aggiungi una lampada"), detail: L("Piantana, applique o lampadario"), icon: "lamp.floor") { store.open(.things) }
            } footer: { Text(L("Camino e lampade contano nel calcolo come gli altri mobili.")).font(.footnote).foregroundStyle(Theme.soft) }
        }.foot { MainButton(title: L("Comincia la serata"), icon: "play.fill") { store.startEvening() } }
    }
}
/// Quello che resta sullo schermo durante la serata: niente, finché non tocchi.
struct EveningVeil: View {
    @Environment(Store.self) private var store
    @State private var shown = true
    var body: some View {
        let r = Notebook.shared.book.records.first { $0.id == Notebook.shared.book.on ?? Notebook.shared.book.playing }
        ZStack(alignment: .bottom) {
            Color.clear.contentShape(.rect).onTapGesture { withAnimation(.sala) { shown.toggle() } }.accessibilityLabel(Text(L("Serata d'ascolto"))).accessibilityAddTraits(.isButton)
            if shown {
                VStack(spacing: 14) {
                    if let t = ears.say { Text(t).font(.footnote).foregroundStyle(.white.opacity(0.8)).multilineTextAlignment(.center).padding(.horizontal, 40) }
                    if store.visiting { if let v = store.vinyl { VStack(spacing: 2) { Text(verbatim: v.title).font(.title3.weight(.bold)); Text(verbatim: v.who).font(.subheadline).opacity(0.8) }.foregroundStyle(.white) } } else if let r { VStack(spacing: 2) { Text(r.kind == .vinile ? r.name + " · " + (store.flipped ? L("Lato B") : L("Lato A")) : r.name).font(.title3.weight(.bold)); if !r.artist.isEmpty { Text(r.artist).font(.subheadline).opacity(0.7) } }.foregroundStyle(.white).lineLimit(1) }
                    HStack(spacing: 12) {
                    if r?.kind == .vinile || store.vinyl != nil, store.project.hasDeck { round("arrow.trianglehead.2.clockwise.rotate.90", L("Gira il disco"), false) { store.startRite(.vinile, .gira) } }
                    if screens { round(ears.on ? "mic.fill" : "mic", ears.on ? L("Smetti di ascoltare") : L("Fai seguire la musica alle lancette"), ears.on) { ears.toggle() } }
                    Button { withAnimation(.sala) { store.evening = false } } label: { Text(L("Fine")).font(.body.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 34).frame(minHeight: 50).glassEffect(.regular.interactive(), in: .capsule) }.buttonStyle(.plain)
                    }
                }.padding(.bottom, 26).transition(.opacity)
            }
        }
        .task(id: shown) { guard shown, !CommandLine.arguments.contains("-shot") else { return }; try? await Task.sleep(for: .seconds(6)); if !Task.isCancelled { withAnimation(.sala) { shown = false } } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false; ears.stop() }.statusBarHidden(!shown)
    }
    private var ears: Ears { .shared }
    private var screens: Bool { let l: Set<Gear> = [.spettro, .vu, .finale, .cassette, .bobine]; return store.project.room.furniture.contains { !l.isDisjoint(with: $0.racks) } }
    private func round(_ icon: String, _ name: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button { withAnimation(.sala) { f() } } label: { Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(on ? .black : .white).frame(width: 50, height: 50).background(on ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: .circle).glassEffect(.regular.interactive(), in: .circle).contentShape(.circle) }.buttonStyle(.plain).accessibilityLabel(Text(name)) }
}

// MARK: Esplora
struct ExplorePage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let seen = Notebook.shared.book.feats
        func room(_ r: Ready) -> some View { Button { store.visit(r) } label: { PictureTile(title: r.name, detail: r.say, done: seen.contains("stanza." + r.rawValue)) { Plate(name: r.rawValue) } }.buttonStyle(Press()) }
        return PicturePage {
            Button { store.panel = .museum } label: { PictureTile(title: L("Museo dell'hi-fi"), detail: L("Una sala per decennio, dagli anni 50 a oggi"), ratio: 1.7) { Plate(name: "a70") } }.buttonStyle(Press())
            Block(title: L("Da ascoltare"), say: L("Entra, gira intorno e copia quello che ti piace.")) { Tiles { ForEach(Ready.allCases.filter { !Ready.labs.contains($0) }) { room($0) } } }
            Block(title: L("Per capire il suono")) { Tiles { ForEach(Ready.labs) { room($0) } } }
            Text(L("Stanze inventate da noi, con pezzi veri.")).font(.footnote).foregroundStyle(Theme.soft)
        }
    }
}
/// Sei in visita: i pezzi si toccano per copiarli tra i tuoi sogni.
struct VisitCard: View {
    @Environment(Store.self) private var store
    var body: some View { if store.nuova { nuova } else { prima } }
    /// Prima cosa puoi fare, poi cosa puoi copiare.
    private var nuova: some View {
        let l = store.project.pieces.filter { $0.kind != .cd && $0.kind != .surround }, n = store.copies.count
        return Card {
            VStack(alignment: .leading, spacing: 3) { Text(store.name).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); if let t = Decade.find(store.name)?.learn ?? Ready.allCases.first(where: { store.name.hasPrefix($0.name) })?.learn { Text(t).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }.padding(.horizontal, 4)
            if let at = store.hall { ThingsList(at: at) }
            if !l.isEmpty { VStack(alignment: .leading, spacing: 8) { Text(L("Copia nel tuo impianto dei sogni")).font(.body.weight(.bold)).foregroundStyle(Theme.ink).padding(.horizontal, 4); pieces(l) } }
        } foot: { BigButton(title: n == 0 ? L("Torna a casa") : L("Copia e torna a casa")) { withAnimation { store.home() } } }
    }
    private func pieces(_ l: [GearPiece]) -> some View { Lane(edge: Theme.rim) { ForEach(l) { g in let on = store.copies.contains(g.kind); Button { withAnimation(.snappy(duration: 0.2)) { if on { store.copies.remove(g.kind) } else { store.copies.insert(g.kind) } } } label: { ProductTile(name: g.name, image: Portrait.photo(g.name), icon: g.kind.icon, on: on, side: 104) }.buttonStyle(Press()) } }.sensoryFeedback(.selection, trigger: store.copies) }
    private var prima: some View {
        let l = store.project.pieces.filter { $0.kind != .cd && $0.kind != .surround }, n = store.copies.count
        return Card {
            VStack(alignment: .leading, spacing: 3) { Text(store.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); if let t = Decade.find(store.name)?.learn ?? Ready.allCases.first(where: { store.name.hasPrefix($0.name) })?.learn { Text(t).font(.subheadline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true) }; Text(L("Tocca quello che vuoi copiare nel tuo impianto dei sogni.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
            Lane(edge: Theme.rim) { ForEach(l) { g in let on = store.copies.contains(g.kind); Button { withAnimation(.snappy(duration: 0.2)) { if on { store.copies.remove(g.kind) } else { store.copies.insert(g.kind) } } } label: { ProductTile(name: g.name, image: Portrait.photo(g.name), icon: g.kind.icon, on: on, side: 104) }.buttonStyle(Press()) } }.sensoryFeedback(.selection, trigger: store.copies)
        } foot: { BigButton(title: n == 0 ? L("Torna a casa") : L("Copia e torna a casa"), icon: n == 0 ? "house" : "sparkles") { withAnimation { store.home() } } }
    }
}
