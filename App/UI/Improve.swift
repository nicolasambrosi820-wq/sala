import SwiftUI

struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true) }
            if store.fixes == nil, let n = store.note { Section { Label(n, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
            if let f = store.fixes, let now = store.curve?.flat { Section { ForEach(f) { FixRow(fix: $0, now: now) } } footer: { Text("Meno dB, bassi più regolari. Tocca un rimedio per usarlo, puoi sempre annullare.") } }
            else { Section { MainButton(title: store.fixing ? "Provo tutto sulla tua stanza" : "Trova come migliorare", icon: "wand.and.sparkles", busy: store.fixing) { store.compare() }.disabled(store.solution == nil) } footer: { Text(p.subs.isEmpty ? "Prova un sub, pannelli e DSP e ti dice quanto guadagni con ognuno." : "Prova posizione, secondo sub, pannelli e DSP e ti dice quanto guadagni con ognuno.") } }
            Section {
                NavigationLink { ListenPage() } label: { IconRow(title: "Ascolta la differenza", detail: "In cuffia, con un tuo brano", icon: "headphones") }
                NavigationLink { PadsPage() } label: { IconRow(title: "Pannelli acustici", detail: "Rimbombo \(num(p.room.reverb, 2)) s", icon: "square.grid.2x2.fill", color: .purple) }
                NavigationLink { MeasurePanel().navigationTitle("Misura").navigationBarTitleDisplayMode(.inline) } label: { IconRow(title: "Misura col microfono", detail: store.measured == nil ? "Mai fatta" : "Fatta", icon: "mic.fill", color: .orange) }
                NavigationLink { DSPPanel() } label: { IconRow(title: "Filtri per il DSP", detail: p.eqOn ? "\(p.eq.count) correzioni attive" : "Nessuna correzione", icon: "slider.vertical.3", color: .green) }
            }
        }
    }
}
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
    var fix: Project.Fix, now: Double
    @Environment(Store.self) private var store
    var body: some View {
        let good = fix.flat < now - 0.2
        Button { withAnimation { store.use(fix) } } label: {
            HStack(spacing: 11) {
                ZStack { Circle().stroke(Color.primary.opacity(0.08), lineWidth: 5); Circle().trim(from: 0, to: min(1, max(0.02, 1 - fix.flat / 9))).stroke(good ? Color.green : Color.gray, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90)); Text(num(fix.flat)).font(.footnote.weight(.semibold)).monospacedDigit() }.frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) { Text(fix.name).fontWeight(.medium); Text(fix.detail).font(.footnote).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true) }
                Spacer(minLength: 0)
                Text(good ? "−\(num(now - fix.flat))" : "0").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(good ? Color.green : Color.secondary)
            }
            .foregroundStyle(Color.primary).contentShape(.rect).padding(.vertical, 3)
        }
        .buttonStyle(.plain).accessibilityHint(Text("Applica questo rimedio"))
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
