import SwiftUI

struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true); if let c = store.curve { Text(Sound(c.sum).meaning).foregroundStyle(Color.secondary) } }
            if store.fixes == nil, let n = store.note { Section { Label(n, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
            if let f = store.fixes, let now = store.curve?.flat { Section { ForEach(ranked(f)) { q in FixRow(fix: q, now: now, best: q.id == ranked(f).first?.id) } } header: { Text("Cosa puoi fare") } footer: { Text("Tocca un rimedio per provarlo nella stanza, puoi sempre annullare. I dB dicono di quanto i bassi si scostano dal piatto: meno è meglio.") } }
            else { Section { MainButton(title: store.fixing ? "Provo tutto sulla tua stanza" : "Trova come migliorare", icon: "wand.and.sparkles", busy: store.fixing) { store.compare() }.disabled(store.solution == nil) } footer: { Text(p.subs.isEmpty ? "Prova un sub, pannelli e DSP e ti dice quanto guadagni con ognuno." : "Prova posizione, secondo sub, pannelli e DSP e ti dice quanto guadagni con ognuno.") } }
            Section {
                NavigationLink { SoundPage() } label: { IconRow(title: "Vedi il suono", detail: "L'onda che esce dalle casse, in 3D", icon: "dot.radiowaves.left.and.right", color: .pink) }
                NavigationLink { ExamPage() } label: { IconRow(title: "Esame d'ascolto", detail: "Scena, rimbalzi, simmetria, durata", icon: "checklist", color: .teal) }
                NavigationLink { ListenPage() } label: { IconRow(title: "Ascolta la differenza", detail: "In cuffia, con un tuo brano", icon: "headphones") }
                NavigationLink { PadsPage() } label: { IconRow(title: "Pannelli acustici", detail: "Rimbombo \(num(p.room.reverb, 2)) s", icon: "square.grid.2x2.fill", color: .purple) }
                NavigationLink { MeasurePanel().navigationTitle("Misura").navigationBarTitleDisplayMode(.inline) } label: { IconRow(title: "Misura col microfono", detail: store.measured == nil ? "Mai fatta" : "Fatta", icon: "mic.fill", color: .orange) }
                NavigationLink { DSPPanel() } label: { IconRow(title: "Filtri per il DSP", detail: p.eqOn ? "\(p.eq.count) correzioni attive" : "Nessuna correzione", icon: "slider.vertical.3", color: .green) }
            }
        }
    }
}
/// Prima chi rende di più per la fatica che chiede: "tutto insieme" resta in fondo.
private func ranked(_ f: [Project.Fix]) -> [Project.Fix] { f.sorted { a, b in (a.id == "tutto" ? 1 : 0, a.flat) < (b.id == "tutto" ? 1 : 0, b.flat) } }
struct PadsPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        Page(title: "Pannelli acustici") {
            Section { LabeledContent("Rimbombo della stanza") { Text("\(num(p.room.reverb, 2)) s").foregroundStyle(p.room.reverb > 0.6 ? Color.orange : Color.secondary) } } footer: { Text("In casa si sta bene tra 0,3 e 0,5 secondi.") }
            Section { MainButton(title: "Mettili nei punti migliori", icon: "sparkles") { withAnimation { store.edit { $0.addTraps(); $0.addReflections() } } } }
            Section {
                ForEach(p.room.panels) { q in NavigationLink { PadEditor(id: q.id) } label: { LabeledContent(q.kind.name) { Text(q.kind == .trappola ? "Angolo \(q.wall + 1)" : "Parete \(q.wall + 1)") } } }.onDelete { s in store.edit { $0.room.panels.remove(atOffsets: s) } }
                Menu("Aggiungi", systemImage: "plus") { ForEach(PanelKind.allCases) { k in Button(k.name) { add(k) } } }
                if !p.room.panels.isEmpty { Button("Togli tutti", role: .destructive) { store.edit { $0.room.panels = [] } } }
            } footer: { Text("Assorbimenti tipici, non di una marca precisa.") }
        }
    }
    private func add(_ k: PanelKind) { store.edit { p in if k == .trappola { if let i = p.room.poly.indices.first(where: { p.room.trapFits($0) }) { p.room.panels.append(.init(kind: k, wall: i)) } } else { let i = p.room.poly.indices.max { p.room.length($0) < p.room.length($1) } ?? 0; p.room.panels.append(.init(kind: k, wall: i, s: p.room.length(i) / 2)) } } }
}
struct FixRow: View {
    var fix: Project.Fix, now: Double, best = false
    @Environment(Store.self) private var store
    var body: some View {
        let gain = now - fix.flat, good = gain > 0.3
        Button { withAnimation { store.use(fix) } } label: {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(good ? Color.green : Color.gray))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) { Text(fix.name).fontWeight(.semibold); if best, good { Text("Il migliore").font(.caption.weight(.semibold)).foregroundStyle(Color.green).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Color.green.opacity(0.14))) } }
                    if !fix.act.isEmpty { Text(fix.act).fixedSize(horizontal: false, vertical: true) }
                    Text(fix.say).font(.subheadline).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true)
                    Text("Scarto da \(num(now)) a \(num(fix.flat)) dB").font(.footnote).monospacedDigit().foregroundStyle(good ? Color.green : Color.secondary)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.primary).contentShape(.rect).padding(.vertical, 4)
        }
        .buttonStyle(.plain).accessibilityHint(Text("Applica questo rimedio"))
    }
    private var icon: String { switch fix.id { case "posto": "hifispeaker.fill"; case "due": "hifispeaker.2.fill"; case "dsp": "slider.vertical.3"; case "trappole": "square.stack.3d.up.fill"; case "pannelli": "square.grid.2x2.fill"; default: "sparkles" } }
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
struct DSPPanel: View {
    @Environment(Store.self) private var store
    @State private var rate = 48000.0
    var body: some View {
        let p = store.project, f = DSP.biquads(p)
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                SliderRow(label: "Protezione del sub", text: "\(num(p.lowCut, 0)) Hz", value: store.bind(\.lowCut), range: 8...40, step: 1)
                ForEach(f.indices, id: \.self) { i in LabeledContent("\(i + 1)", value: f[i].0) }
                LabeledContent("Livello", value: "\(num(p.filter.gain)) dB"); LabeledContent("Ritardo", value: "\(num(p.filter.delay, 2)) ms"); LabeledContent("Fase", value: p.filter.invert ? "invertita" : "normale")
            } header: { Text("Catena del sub") } footer: { Text("La protezione taglia le frequenze che muovono il cono senza farsi sentire. Con il reflex mettila poco sotto l'accordo.") }
            Section { Picker("Il tuo miniDSP", selection: $rate) { Text("48 kHz").tag(48000.0); Text("96 kHz").tag(96000.0) }; ShareLink("miniDSP, coefficienti", item: DSP.mini(p, fs: rate)); ShareLink("CamillaDSP, per il PC Linux", item: DSP.camilla(p)) } header: { Text("Esporta") } footer: { Text("Scegli la frequenza a cui lavora il tuo miniDSP, è scritta nella sua scheda: con quella sbagliata i filtri finiscono fuori posto. CamillaDSP è a 48 kHz. Le correzioni vanno su tutti i canali, sub e casse.") }
        }
        .navigationTitle("DSP").navigationBarTitleDisplayMode(.inline)
    }
}
