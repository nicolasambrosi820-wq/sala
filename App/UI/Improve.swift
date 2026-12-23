import SwiftUI

struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true); LabeledContent("Rimbombo della stanza") { Text("\(num(p.room.reverb, 2)) s").foregroundStyle(p.room.reverb > 0.6 ? Color.orange : Color.secondary) } } footer: { Text("Per ascoltare musica in casa si sta bene tra 0,3 e 0,5 secondi.") }
            Section {
                Button(store.fixing ? "Provo tutto sulla tua stanza…" : "Confronta i rimedi", systemImage: "wand.and.sparkles") { store.compare() }.fontWeight(.semibold).disabled(store.fixing || store.solution == nil)
                if let f = store.fixes, let now = store.curve?.flat { ForEach(f) { FixRow(fix: $0, now: now, reverb: p.room.reverb) } }
            } header: { Text("Come sistemare le punte") } footer: { Text("Barra più corta, bassi più regolari. Il DSP abbassa i picchi ma non riempie i buchi: per quelli servono posizione, altri sub o trappole.") }
            Section {
                Button("Mettili nei punti migliori", systemImage: "sparkles") { store.edit { $0.addTraps(); $0.addReflections() } }
                ForEach(p.room.panels) { q in NavigationLink { PadEditor(id: q.id) } label: { LabeledContent(q.kind.name) { Text(q.kind == .trappola ? "Angolo \(q.wall + 1)" : "Parete \(q.wall + 1)") } } }.onDelete { s in store.edit { $0.room.panels.remove(atOffsets: s) } }
                Menu("Aggiungi", systemImage: "plus") { ForEach(PanelKind.allCases) { k in Button(k.name) { add(k) } } }
                if !p.room.panels.isEmpty { Button("Togli tutti", role: .destructive) { store.edit { $0.room.panels = [] } } }
            } header: { Text("Pannelli e trappole") } footer: { Text("Aggiungi anche quelli che hai già. In automatico mette trappole negli angoli liberi e pannelli dove il suono rimbalza verso di te. Assorbimenti tipici, non di una marca precisa.") }
            Section { NavigationLink { MeasurePanel().navigationTitle("Misura").navigationBarTitleDisplayMode(.inline) } label: { Label("Misura vera e correzione", systemImage: "mic") }; NavigationLink { DSPPanel() } label: { Label("Filtri per il DSP", systemImage: "slider.vertical.3") } }
        }
    }
    private func add(_ k: PanelKind) { store.edit { p in if k == .trappola { if let i = p.room.poly.indices.first(where: { p.room.trapFits($0) }) { p.room.panels.append(.init(kind: k, wall: i)) } } else { let i = p.room.poly.indices.max { p.room.length($0) < p.room.length($1) } ?? 0; p.room.panels.append(.init(kind: k, wall: i, s: p.room.length(i) / 2)) } } }
}
struct FixRow: View {
    var fix: Project.Fix, now: Double, reverb: Double
    @Environment(Store.self) private var store
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) { Text(fix.name).fontWeight(.medium); Spacer(); Text("\(num(fix.flat)) dB").monospacedDigit().foregroundStyle(fix.flat < now - 0.2 ? Color.green : Color.secondary) }
            GeometryReader { g in let W = Double(g.size.width), m = max(now, fix.flat, 0.1); ZStack(alignment: .leading) { Capsule().fill(Color.primary.opacity(0.08)).frame(width: W * now / m); Capsule().fill(fix.flat < now - 0.2 ? Color.green : Color.gray).frame(width: W * fix.flat / m) } }.frame(height: 6)
            Text(fix.detail + (fix.reverb < reverb - 0.03 ? " Rimbombo da \(num(reverb, 2)) a \(num(fix.reverb, 2)) s." : "")).font(.subheadline).foregroundStyle(.secondary)
            Button("Usa questo") { withAnimation { store.edit { $0 = fix.project } } }.buttonStyle(.bordered).controlSize(.small)
        }
        .padding(.vertical, 4)
    }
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
                Section { CurveView(full: true) }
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
    private func bind<V: Equatable>(_ k: Int, _ p: WritableKeyPath<AcousticPanel, V>) -> Binding<V> { Binding(get: { let a = store.project.room.panels; return a[min(k, a.count - 1)][keyPath: p] }, set: { v in store.edit(p) { if $0.room.panels.indices.contains(k) { $0.room.panels[k][keyPath: p] = v } } }) }
}
struct DSPPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, f = DSP.biquads(p)
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                SliderRow(label: "Protezione del sub", text: "\(num(p.lowCut, 0)) Hz", value: store.bind(\.lowCut), range: 8...40, step: 1)
                ForEach(f.indices, id: \.self) { i in LabeledContent("\(i + 1)", value: f[i].0) }
                LabeledContent("Livello", value: "\(num(p.filter.gain)) dB"); LabeledContent("Ritardo", value: "\(num(p.filter.delay, 2)) ms"); LabeledContent("Fase", value: p.filter.invert ? "invertita" : "normale")
            } header: { Text("Catena del sub") } footer: { Text("La protezione taglia le frequenze che muovono il cono senza farsi sentire. Con il reflex mettila poco sotto l'accordo.") }
            Section { ShareLink("miniDSP, coefficienti", item: DSP.mini(p)); ShareLink("CamillaDSP, per il PC Linux", item: DSP.camilla(p)) } header: { Text("Esporta") } footer: { Text("Calcolati a 48 kHz. Molti miniDSP lavorano a 96 kHz: se il tuo è uno di quelli non usare questi coefficienti, scrivi a mano frequenze e dB dell'elenco.") }
        }
        .navigationTitle("DSP").navigationBarTitleDisplayMode(.inline)
    }
}
