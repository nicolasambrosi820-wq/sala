import SwiftUI

/// Per chi vuole mettere mano ai numeri: la curva e i due modi di correggerla.
struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                NavigationLink { DSPPanel() } label: { IconRow(title: "Equalizzatore", detail: store.project.eqOn ? "Attivo" : "Abbassa i rimbombi", icon: "slider.vertical.3") }
                NavigationLink { PadsPage() } label: { IconRow(title: "Pannelli acustici", detail: store.project.room.panels.isEmpty ? "Nessuno" : "\(store.project.room.panels.count) in stanza", icon: "square.grid.2x2") }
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
            if store.referenceCurve != nil { Button("Scambia con quella salvata", systemImage: "arrow.left.arrow.right") { withAnimation { store.swapReference() } }; Button("Togli il confronto", role: .destructive) { store.dropReference() } }
            else { Button("Salva la disposizione di adesso", systemImage: "square.and.arrow.down") { store.saveReference() }.disabled(store.curve == nil) }
        } header: { Text("Confronta due disposizioni") } footer: { Text(store.referenceCurve == nil ? "Salvala, sposta qualcosa e guarda le due curve insieme." : "Grigia quella salvata, blu quella di adesso.") }
    }
}
/// Prima chi rende di più per la fatica che chiede: "tutto insieme" resta in fondo.
func ranked(_ f: [Project.Fix]) -> [Project.Fix] { f.sorted { a, b in (a.id == "tutto" ? 2 : a.buy ? 1 : 0, a.flat) < (b.id == "tutto" ? 2 : b.buy ? 1 : 0, b.flat) } }
struct PadsPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        Page(title: "Pannelli acustici") {
            Section { Text(p.room.reverb > 0.6 ? "La stanza è viva: l'eco copre le voci. Servono materiali morbidi." : p.room.reverb < 0.25 ? "La stanza è già molto spenta." : "L'eco è giusta per ascoltare musica."); LabeledContent("Durata dell'eco") { Text("\(num(p.room.reverb)) s, bene tra 0,3 e 0,5").foregroundStyle(p.room.reverb > 0.6 ? Theme.ember : Color.secondary) } }
            Section { MainButton(title: "Mettili nei punti migliori", icon: "sparkles") { withAnimation { store.edit { $0.addTraps(); $0.addReflections(); $0.addClouds() } } } }
            Section {
                ForEach(p.room.panels) { q in NavigationLink { PadEditor(id: q.id) } label: { LabeledContent(q.kind.name) { Text(q.kind == .trappola ? "Angolo \(q.wall + 1)" : "Parete \(q.wall + 1)") } } }.onDelete { s in store.edit { $0.room.panels.remove(atOffsets: s) } }
                ForEach(p.room.clouds) { c in LabeledContent("Pannello a soffitto") { Button("Gira", systemImage: "rotate.right") { withAnimation { store.edit { q in if let k = q.room.clouds.firstIndex(where: { $0.id == c.id }) { q.room.clouds[k].turned.toggle(); q.tidy() } } } }.labelStyle(.iconOnly).buttonStyle(.borderless) } }.onDelete { s in store.edit { $0.room.clouds.remove(atOffsets: s) } }
                Menu("Aggiungi", systemImage: "plus") { ForEach(PanelKind.allCases) { k in Button(k.name) { add(k) } }; if p.room.ceiling.kind == .flat { Button("Pannelli a soffitto") { withAnimation { store.edit { $0.addClouds() } } } } }
                if !p.room.panels.isEmpty || !p.room.clouds.isEmpty { Button("Togli tutti", role: .destructive) { store.edit { $0.room.panels = []; $0.room.clouds = [] } } }
            } footer: { Text("Assorbimenti tipici, non di una marca precisa.") }
        }
    }
    private func add(_ k: PanelKind) { store.edit { p in if k == .trappola { if let i = p.room.poly.indices.first(where: { p.room.trapFits($0) }) { p.room.panels.append(.init(kind: k, wall: i)) } } else { let i = p.room.poly.indices.max { p.room.length($0) < p.room.length($1) } ?? 0; p.room.panels.append(.init(kind: k, wall: i, s: p.room.length(i) / 2)) } } }
}
struct PadEditor: View {
    let id: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let r = store.project.room
        if let k = r.panels.firstIndex(where: { $0.id == id }), r.poly.indices.contains(r.panels[k].wall) {
            let q = r.panels[k], L = r.length(q.wall), w = q.kind.size.w / 2, h = q.kind.size.h / 2
            PanelForm {
                Section {
                    Text(q.kind.info).foregroundStyle(.secondary)
                    Picker(q.kind == .trappola ? "Angolo" : "Parete", selection: bind(k, \.wall)) { ForEach(r.poly.indices, id: \.self) { Text("\($0 + 1)").tag($0) } }
                    if q.kind != .trappola {
                        SliderRow(label: "Lungo la parete", text: "\(num(q.s, 2)) m", value: bind(k, \.s), range: w...max(w + 0.05, L - w), step: 0.05)
                        SliderRow(label: "Altezza del centro", text: "\(num(q.z, 2)) m", value: bind(k, \.z), range: h...max(h + 0.05, r.ceiling.high - h), step: 0.05)
                    }
                }
                Section { Button("Togli", role: .destructive) { dismiss(); store.edit { $0.room.panels.removeAll { $0.id == id } } } }
            }
            .navigationTitle(q.kind.name).navigationBarTitleDisplayMode(.inline)
        }
    }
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
            Section { MainButton(title: p.eq.isEmpty ? "Calcola la correzione" : "Ricalcola", icon: "wand.and.sparkles") { flat = !store.correct() }.disabled(store.solution == nil) } footer: { Text(source) }
            if flat { Section { Text("Non ci sono rimbombi da abbassare.") } }
            if !p.eq.isEmpty { Section { Toggle("Correzione attiva", isOn: store.bind(\.eqOn)); Text(p.eq.count == 1 ? "Abbassa un rimbombo." : "Abbassa \(p.eq.count) rimbombi.").foregroundStyle(Color.secondary) } footer: { Text("Il DSP abbassa quello che c'è di troppo. I bassi che mancano non li crea.") } }
            if !p.eq.isEmpty || !p.subs.isEmpty { export(p) }
            Details { details(p) }
        }
        .navigationTitle("DSP").navigationBarTitleDisplayMode(.inline)
    }
    private var source: String { store.measured != nil ? "Dalla tua misura, per il punto in cui sei." : "Dal calcolo, per il punto in cui sei. Con una misura è più precisa." }
    private func export(_ p: Project) -> some View {
        Section { if !p.eq.isEmpty { ShareLink("Equalizzatore, formato REW", item: text(p)) }; ShareLink("CamillaDSP", item: DSP.camilla(p)); ShareLink("miniDSP", item: DSP.mini(p, fs: rate)); Picker("Il tuo miniDSP lavora a", selection: $rate) { Text("48 kHz").tag(48000.0); Text("96 kHz").tag(96000.0) } } header: { Text("Manda al tuo impianto") }
    }
    @ViewBuilder private func details(_ p: Project) -> some View {
        ForEach(p.eq, id: \.self) { b in LabeledContent("\(num(b.f)) Hz") { Text("\(num(b.g)) dB, Q \(num(b.q))").monospacedDigit() } }
        if !p.subs.isEmpty { let f = DSP.biquads(p); SliderRow(label: "Protezione del sub", text: "\(num(p.lowCut, 0)) Hz", value: store.bind(\.lowCut), range: 8...40, step: 1); ForEach(f.indices, id: \.self) { i in LabeledContent("Filtro \(i + 1)", value: f[i].0) }; LabeledContent("Livello e ritardo", value: "\(num(p.filter.gain)) dB, \(num(p.filter.delay, 2)) ms"); LabeledContent("Fase", value: p.filter.invert ? "invertita" : "normale") }
        Text("Le correzioni vanno su tutti i canali. CamillaDSP è a 48 kHz. Con la frequenza sbagliata i filtri del miniDSP finiscono fuori posto.").font(.footnote).foregroundStyle(Color.secondary)
    }
    private func text(_ p: Project) -> String { "Preamp: 0 dB\n" + p.eq.enumerated().map { "Filter \($0.offset + 1): ON PK Fc \($0.element.f) Hz Gain \($0.element.g) dB Q \($0.element.q)" }.joined(separator: "\n") }
}
