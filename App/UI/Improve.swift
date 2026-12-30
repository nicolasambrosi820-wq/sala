import SwiftUI

/// Per chi vuole mettere mano ai numeri: la curva e i due modi di correggerla.
struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                NavigationLink { DSPPanel() } label: { IconRow(title: L("Equalizzatore"), detail: store.project.eqOn ? L("Attivo") : L("Abbassa i rimbombi"), icon: "slider.vertical.3") }
                NavigationLink { PadsPage() } label: { IconRow(title: L("Pannelli acustici"), detail: store.project.room.panels.isEmpty ? L("Nessuno") : L("\(store.project.room.panels.count) in stanza"), icon: "square.grid.2x2") }
            }
            CompareSection()
        }
    }
}
/// Due disposizioni a confronto: si salva quella di adesso, si sposta qualcosa e si guardano insieme.
struct CompareSection: View {
    @Environment(Store.self) private var store
    var body: some View {
        Section {
            if store.referenceCurve != nil { Button(L("Scambia con quella salvata"), systemImage: "arrow.left.arrow.right") { withAnimation { store.swapReference() } }; Button(L("Togli il confronto"), role: .destructive) { store.dropReference() } }
            else { Button(L("Salva la disposizione di adesso"), systemImage: "square.and.arrow.down") { store.saveReference() }.disabled(store.curve == nil) }
        } header: { Text(L("Confronta due disposizioni")) } footer: { Text(store.referenceCurve == nil ? L("Salvala, sposta qualcosa e guarda le due curve insieme.") : L("Grigia quella salvata, arancione quella di adesso.")).font(.footnote).foregroundStyle(Theme.soft) }
    }
}
/// Prima chi rende di più per la fatica che chiede: "tutto insieme" resta in fondo.
func ranked(_ f: [Project.Fix]) -> [Project.Fix] { f.sorted { a, b in (a.id == "tutto" ? 2 : a.buy ? 1 : 0, a.flat) < (b.id == "tutto" ? 2 : b.buy ? 1 : 0, b.flat) } }
struct PadsPage: View {
    @Environment(Store.self) private var store
    @State private var busy = false
    private func place() {
        guard let s = store.solution else { return }; busy = true; let p = store.project
        Task { let q = await Task.detached(priority: .userInitiated) { p.treated(s) }.value; busy = false; guard store.project == p else { return }; withAnimation { store.edit { $0 = q } } }
    }
    var body: some View {
        let p = store.project
        Page(title: L("Pannelli acustici")) {
            Section { Text(p.room.reverb > 0.6 ? L("La stanza è viva: l'eco copre le voci. Servono materiali morbidi.") : p.room.reverb < 0.25 ? L("La stanza è già molto spenta.") : L("L'eco è giusta per ascoltare musica.")); LabeledContent(L("Durata dell'eco")) { Text(L("\(num(p.room.reverb)) s, bene tra 0,3 e 0,5")).foregroundStyle(p.room.reverb > 0.6 ? Theme.ember : Color.secondary) }; EchoBars(room: p.room); Text(p.room.extra == nil ? L("Stimata da materiali e mobili. La misura col telefono la rende la tua.") : L("Misurata nella tua stanza.")).font(.footnote).foregroundStyle(Theme.soft); WallAsk() }
            Section {} footer: { Text(L("Provo tipi e misure diversi nella tua stanza e tengo i più piccoli tra quelli che rendono di più.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                if !p.room.recipes.isEmpty { NavigationLink { RecipesPage() } label: { IconRow(title: L("Costruiscili da te"), detail: L("La spesa e i tagli, uno per uno"), icon: "hammer") } }
                ForEach(p.room.panels) { q in NavigationLink { PadEditor(id: q.id) } label: { VStack(alignment: .leading, spacing: 2) { Text(q.name); Text((q.kind.corner ? L("Angolo \(q.wall + 1)") : L("Parete \(q.wall + 1)")) + ", " + q.measure).font(.footnote).foregroundStyle(Theme.soft) } } }.onDelete { s in store.edit { $0.room.panels.remove(atOffsets: s) } }
                ForEach(p.room.clouds) { c in LabeledContent(L("Pannello a soffitto")) { Button(L("Gira"), systemImage: "rotate.right") { withAnimation { store.edit { q in if let k = q.room.clouds.firstIndex(where: { $0.id == c.id }) { q.room.clouds[k].turned.toggle(); q.tidy() } } } }.labelStyle(.iconOnly).buttonStyle(.borderless) } }.onDelete { s in store.edit { $0.room.clouds.remove(atOffsets: s) } }
                if !p.room.panels.isEmpty || !p.room.clouds.isEmpty { Button(L("Togli tutti"), role: .destructive) { store.edit { $0.room.panels = []; $0.room.clouds = [] } } }
            }
            Section(L("Aggiungi per voci e alti")) { ForEach([PanelKind.spesso, .sottile, .doghe, .diffusore]) { card($0) }; if p.room.ceiling.kind == .flat { Button { withAnimation { store.edit { $0.addClouds() } } } label: { PadCard(kind: nil) }.buttonStyle(.plain) } }
            Section { ForEach([PanelKind.trappola, .tubo, .profondo, .accordato]) { card($0) } } header: { Text(L("Aggiungi per i bassi")) } footer: { Text(L("Toccane uno per metterlo in stanza, poi scegli le misure.")).font(.footnote).foregroundStyle(Theme.soft) }
        }.foot { MainButton(title: L("Mettili nei punti migliori"), icon: "sparkles", busy: busy) { place() }.disabled(store.solution == nil) }
    }
    private func card(_ k: PanelKind) -> some View { Button { add(k) } label: { PadCard(kind: k) }.buttonStyle(.plain).disabled(k.corner && !store.project.room.poly.indices.contains { store.project.room.trapFits($0) }) }
    /// Lo mette in un posto libero e apre subito le sue misure.
    private func add(_ k: PanelKind) {
        var new: UUID?
        store.edit { p in
            var q = AcousticPanel(kind: k, wall: 0); if k.corner { guard let i = p.room.poly.indices.first(where: { p.room.trapFits($0) }) else { return }; q.wall = i; p.room.panels.append(q); new = q.id; return }
            q.z = max(q.size.h / 2 + 0.05, p.earZ); let step = 0.2
            for i in p.room.poly.indices.sorted(by: { p.room.length($0) > p.room.length($1) }) { let l = p.room.length(i), w = q.size.w / 2; q.wall = i; for s in stride(from: 0.0, to: l / 2 - w, by: step) { for v in [l / 2 - s, l / 2 + s] { q.s = v; let shut = p.room.openings.contains { $0.wall == i && abs($0.s - v) < $0.w / 2 + w }; if !shut, !p.taken(q, p.room.panels) { p.room.panels.append(q); new = q.id; p.tidy(); return } } } }
        }
        if let new { withAnimation { store.panel = .pad(new) } }
    }
}
/// Un tipo di pannello col suo disegno, a cosa serve e la misura di partenza. Senza tipo è quello a soffitto.
struct PadCard: View {
    var kind: PanelKind?
    var body: some View {
        HStack(spacing: 14) {
            Canvas { x, s in draw(x, s) }.frame(width: 46, height: 62).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) { Text(kind?.name ?? L("Pannelli a soffitto")).fontWeight(.semibold); Text(kind?.info ?? L("Fermano il rimbalzo dall'alto, tra te e le casse")).font(.footnote).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 4); Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(Theme.ink)
        }.padding(.vertical, 4).contentShape(.rect)
    }
    private func draw(_ x: GraphicsContext, _ s: CGSize) {
        let w = Double(s.width), h = Double(s.height), cloth = Color(red: 0.80, green: 0.77, blue: 0.71), oak = Color(red: 0.72, green: 0.54, blue: 0.36), shade = Color(red: 0.55, green: 0.41, blue: 0.27), felt = Color(red: 0.14, green: 0.14, blue: 0.15)
        func box(_ a: Double, _ b: Double, _ c: Double, _ d: Double, _ k: Color, _ r: Double = 1.5) { x.fill(Path(roundedRect: CGRect(x: a, y: b, width: c, height: d), cornerRadius: r), with: .color(k)) }
        func slab(_ deep: Double) { var p = Path(); p.move(to: CGPoint(x: w - deep, y: 2)); p.addLine(to: CGPoint(x: w, y: 2 + deep * 0.5)); p.addLine(to: CGPoint(x: w, y: h)); p.addLine(to: CGPoint(x: w - deep, y: h - deep * 0.5)); p.closeSubpath(); x.fill(p, with: .color(Color(red: 0.62, green: 0.59, blue: 0.53))); box(2, 2, w - deep - 2, h - 2 - deep * 0.5, cloth) }
        switch kind {
        case .sottile: slab(4)
        case .spesso: slab(9)
        case .profondo: slab(17)
        case .accordato: slab(12); box(5, 5, w - 20, h - 14, oak); x.stroke(Path(ellipseIn: CGRect(x: w / 2 - 14, y: h / 2 - 11, width: 16, height: 16)), with: .color(shade), lineWidth: 2)
        case .doghe: box(2, 2, w - 4, h - 4, felt); for i in 0..<7 { box(3.5 + Double(i) * 5.8, 2, 4, h - 4, oak, 0.5) }
        case .diffusore: box(2, 2, w - 4, h - 4, shade); for (i, d) in [0.0, 1, 4, 2, 2, 4, 1].enumerated() { box(3.5 + Double(i) * 5.8, 4, 5, h - 8, Color(red: 0.78 - d * 0.11, green: 0.60 - d * 0.09, blue: 0.41 - d * 0.065), 0.5) }
        case .trappola: var p = Path(); p.move(to: CGPoint(x: 3, y: 10)); p.addLine(to: CGPoint(x: w / 2, y: 2)); p.addLine(to: CGPoint(x: w - 3, y: 10)); p.closeSubpath(); x.fill(p, with: .color(oak)); box(3, 10, w - 6, h - 12, cloth); box(3, h / 2 + 4, w - 6, 1, shade, 0)
        case .tubo: box(9, 8, w - 18, h - 15, cloth, 0); x.fill(Path(ellipseIn: CGRect(x: 9, y: h - 12, width: w - 18, height: 10)), with: .color(cloth)); x.fill(Path(ellipseIn: CGRect(x: 9, y: 2, width: w - 18, height: 11)), with: .color(oak))
        case nil: var p = Path(); p.move(to: CGPoint(x: 10, y: 24)); p.addLine(to: CGPoint(x: w - 2, y: 24)); p.addLine(to: CGPoint(x: w - 10, y: 40)); p.addLine(to: CGPoint(x: 2, y: 40)); p.closeSubpath(); x.fill(p, with: .color(cloth)); for a in [12.0, w - 6] { var q = Path(); q.move(to: CGPoint(x: a, y: 4)); q.addLine(to: CGPoint(x: a, y: 25)); x.stroke(q, with: .color(shade), lineWidth: 1.2) }
        }
    }
}
/// Una riga con la parte di suono che resta nel pannello.
struct Soak: View {
    var name: String, part: Double
    var body: some View { HStack(spacing: 12) { Text(name).frame(width: 64, alignment: .leading); ScoreBar(value: Int((part * 100).rounded())).frame(height: 6); Text("\(Int((part * 100).rounded()))%").monospacedDigit().foregroundStyle(Theme.soft).frame(width: 48, alignment: .trailing) }.accessibilityElement(children: .combine) }
}
struct PadEditor: View {
    let id: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let r = store.project.room
        if let k = r.panels.firstIndex(where: { $0.id == id }), r.poly.indices.contains(r.panels[k].wall) {
            let q = r.panels[k], long = r.length(q.wall), w = q.size.w / 2, h = q.size.h / 2 + 0.02, top = r.ceiling.high - 0.04
            PanelForm {
                Section {
                    Text(q.kind.info).foregroundStyle(.secondary)
                    Picker(q.kind.corner ? L("Angolo") : L("Parete"), selection: bind(k, \.wall)) { ForEach(r.poly.indices, id: \.self) { Text("\($0 + 1)").tag($0) } }
                    NavigationLink { StuffList(group: "a", like: nil, now: q.made) { s in store.edit { if $0.room.panels.indices.contains(k) { $0.room.panels[k].stuff = s?.id } } } } label: { IconRow(title: L("Di che tipo, di preciso"), detail: q.made?.name ?? L("Se lo sai, il conto migliora"), icon: "square.stack.3d.up") }
                    if !q.kind.corner {
                        SliderRow(label: L("Lungo la parete"), text: Units.turn("\(num(q.s, 2)) m"), value: bind(k, \.s), range: w...max(w + 0.05, long - w), step: 0.05)
                        SliderRow(label: L("Altezza del centro"), text: Units.turn("\(num(q.z, 2)) m"), value: bind(k, \.z), range: h...max(h + 0.05, r.ceiling.high - h), step: 0.05)
                    }
                }
                Section(L("Misure")) {
                    SliderRow(label: q.kind == .tubo ? L("Diametro") : q.kind == .trappola ? L("Larghezza su ogni muro") : L("Larghezza"), text: Units.turn("\(num(q.size.w * 100, 0)) cm"), value: size(k, \.w) { $0.size.w }, range: q.kind.widths.lowerBound...min(q.kind.widths.upperBound, max(q.kind.widths.lowerBound + 0.05, long - 0.02)), step: 0.05)
                    SliderRow(label: L("Altezza"), text: Units.turn("\(num(q.size.h * 100, 0)) cm"), value: size(k, \.h) { $0.size.h }, range: q.kind.heights.lowerBound...min(q.kind.heights.upperBound, top), step: 0.05)
                    if let d = q.kind.depths { SliderRow(label: L("Spessore"), text: Units.turn("\(num(q.size.d * 100, 0)) cm"), value: size(k, \.d) { $0.size.d }, range: d, step: 0.01) }
                    if q.kind.wool, !q.kind.corner { SliderRow(label: L("Stacco dal muro"), text: Units.turn("\(num((q.gap ?? 0) * 100, 0)) cm"), value: size(k, \.gap) { $0.gap ?? 0 }, range: 0...0.2, step: 0.01) }
                    if q.kind == .accordato { SliderRow(label: L("Accordato a"), text: "\(num(q.hz ?? 60, 0)) Hz", value: size(k, \.hz) { $0.hz ?? 60 }, range: 30...150, step: 1) }
                    if q.w != nil || q.h != nil || q.d != nil || q.hz != nil || q.gap != nil { Button(L("Torna alle misure normali")) { store.edit { $0.room.panels[k].w = nil; $0.room.panels[k].h = nil; $0.room.panels[k].d = nil; $0.room.panels[k].hz = nil; $0.room.panels[k].gap = nil; $0.tidy() } } }
                }
                Section { ForEach([(50.0, "50 Hz"), (100, "100 Hz"), (500, "500 Hz"), (2000, "2 kHz")], id: \.0) { f in Soak(name: f.1, part: q.alpha(f.0)) } } header: { Text(L("Quanto assorbe")) } footer: { Text(q.kind.wool ? L("Calcolato per lana minerale contro il muro. Raddoppiare lo spessore è quello che aiuta di più sui bassi.") : L("Valori tipici per questo tipo, non di una marca precisa.")).font(.footnote).foregroundStyle(Theme.soft) }
                Section { Button(L("Togli questo pannello"), role: .destructive) { dismiss(); if store.panel == .pad(id) { store.panel = nil }; store.edit { $0.room.panels.removeAll { $0.id == id } } } }
            }
            .navigationTitle(q.name).navigationBarTitleDisplayMode(.inline)
        }
    }
    private func size(_ k: Int, _ p: WritableKeyPath<AcousticPanel, Double?>, _ now: @escaping (AcousticPanel) -> Double) -> Binding<Double> { Binding(get: { let a = store.project.room.panels; return a.indices.contains(k) ? now(a[k]) : 0 }, set: { v in store.edit("pannello") { if $0.room.panels.indices.contains(k) { $0.room.panels[k][keyPath: p] = v; if p != \.w, p != \.h { $0.room.panels[k].stuff = nil } } } }) }
    private func bind<V: Equatable>(_ k: Int, _ p: WritableKeyPath<AcousticPanel, V>) -> Binding<V> { Binding(get: { let a = store.project.room.panels; return (a.indices.contains(k) ? a[k] : AcousticPanel(kind: .spesso, wall: 0))[keyPath: p] }, set: { v in store.edit(p) { if $0.room.panels.indices.contains(k) { $0.room.panels[k][keyPath: p] = v } } }) }
}
/// Tutto il DSP in un posto: si calcola, si accende, si esporta.
struct DSPPanel: View {
    @Environment(Store.self) private var store
    @State private var rate = 48000.0
    @State private var flat = false
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true) }
            Section {} footer: { Text(source).font(.footnote).foregroundStyle(Theme.soft) }
            if flat { Section { Text(L("Non ci sono rimbombi da abbassare.")) } }
            if !p.eq.isEmpty { Section { Toggle(L("Correzione attiva"), isOn: store.bind(\.eqOn)); Text(p.eq.count == 1 ? L("Abbassa un rimbombo.") : L("Abbassa \(p.eq.count) rimbombi.")).foregroundStyle(Theme.soft) } footer: { Text(L("Il DSP abbassa quello che c'è di troppo. I bassi che mancano non li crea.")).font(.footnote).foregroundStyle(Theme.soft) } }
            if !p.eq.isEmpty || !p.subs.isEmpty { export(p) }
            Details { details(p) }
        }.foot { MainButton(title: p.eq.isEmpty ? L("Calcola la correzione") : L("Ricalcola"), icon: "wand.and.sparkles") { flat = !store.correct() }.disabled(store.solution == nil) }
        .navigationTitle("DSP").navigationBarTitleDisplayMode(.inline)
    }
    private var source: String { store.measured != nil ? L("Dalla tua misura, per il punto in cui sei.") : L("Dal calcolo, per il punto in cui sei. Con una misura è più precisa.") }
    private func export(_ p: Project) -> some View {
        Section { if !p.eq.isEmpty { ShareLink(L("Equalizzatore, formato REW"), item: text(p)) }; ShareLink("CamillaDSP", item: DSP.camilla(p)); ShareLink("miniDSP", item: DSP.mini(p, fs: rate)); Picker(L("Il tuo miniDSP lavora a"), selection: $rate) { Text("48 kHz").tag(48000.0); Text("96 kHz").tag(96000.0) } } header: { Text(L("Manda al tuo impianto")) }
    }
    @ViewBuilder private func details(_ p: Project) -> some View {
        ForEach(p.eq, id: \.self) { b in LabeledContent("\(num(b.f)) Hz") { Text("\(num(b.g)) dB, Q \(num(b.q))").monospacedDigit() } }
        if !p.subs.isEmpty { let f = DSP.biquads(p); SliderRow(label: L("Protezione del sub"), text: "\(num(p.lowCut, 0)) Hz", value: store.bind(\.lowCut), range: 8...40, step: 1); ForEach(f.indices, id: \.self) { i in LabeledContent(L("Filtro \(i + 1)"), value: f[i].0) }; LabeledContent(L("Livello e ritardo"), value: "\(num(p.filter.gain)) dB, \(num(p.filter.delay, 2)) ms"); LabeledContent(L("Fase"), value: p.filter.invert ? "invertita" : "normale") }
        Text(L("Le correzioni vanno su tutti i canali. CamillaDSP è a 48 kHz. Con la frequenza sbagliata i filtri del miniDSP finiscono fuori posto.")).font(.footnote).foregroundStyle(Theme.soft)
    }
    private func text(_ p: Project) -> String { L("Preamp: 0 dB\n") + p.eq.enumerated().map { L("Filter \($0.offset + 1): ON PK Fc \($0.element.f) Hz Gain \($0.element.g) dB Q \($0.element.q)") }.joined(separator: "\n") }
}
