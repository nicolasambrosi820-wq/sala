import SwiftUI

/// Suono: prima cosa si sente, poi cosa fare, poi gli strumenti.
struct ImprovePanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { CurveView(full: true); if let c = store.curve { Text(Sound(c.sum).meaning).foregroundStyle(Color.secondary) } }
            PlanSection()
            advice
            Section {
                NavigationLink { MeasurePanel() } label: { IconRow(title: "Misura la stanza", detail: measure, icon: "mic.fill", color: .orange) }
                NavigationLink { FilmTestPage() } label: { IconRow(title: "Test film", detail: "Elicottero ed esplosione, dal divano", icon: "film.fill", color: .indigo) }
                NavigationLink { SoundPage() } label: { IconRow(title: "Vedi il suono", detail: "In 3D, dove rimbomba e dove sparisce", icon: "dot.radiowaves.left.and.right", color: .pink) }
                NavigationLink { ExamPage() } label: { IconRow(title: "Controlla l'ascolto", detail: "Scena, voce, rimbalzi", icon: "checklist", color: .teal) }
                NavigationLink { DSPPanel() } label: { IconRow(title: "Correggi col DSP", detail: store.project.eqOn ? "Attivo" : "Spento", icon: "slider.vertical.3", color: .green) }
                NavigationLink { ListenPage() } label: { IconRow(title: "Prima e dopo", detail: "Ascolta e confronta", icon: "headphones") }
            } header: { Text("Strumenti") }
        }
        .onAppear { store.advise(after: 0.3) }
    }
    private var measure: String { let p = store.project; return store.takes.isEmpty ? "Rende veri i consigli" : p.room.damp != 1 || p.low != 1 ? "Fatta, i consigli sono i tuoi" : "Fatta" }
    @ViewBuilder private var advice: some View {
        if let n = store.note { Section { Label(n, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
        if let f = store.fixes, let now = store.curve?.flat {
            let list = ranked(f), top = Array(list.filter { $0.id != "tutto" }.prefix(2))
            Section {
                ForEach(top) { q in FixRow(fix: q, now: now, best: q.id == top.first?.id) }
                NavigationLink { FixesPage() } label: { Text("Tutti i rimedi") }
            } header: { Text("Cosa ti conviene") } footer: { Text("Toccane uno: la stanza cambia e ti scrivo cosa fare col metro. Puoi sempre annullare.") }
        } else { Section { MainButton(title: store.fixing ? "Provo tutto sulla tua stanza" : "Cosa posso migliorare?", icon: "wand.and.sparkles", busy: store.fixing) { store.compare() }.disabled(store.solution == nil) } }
    }
}
/// Il consiglio tradotto in cose da fare col metro in mano, una alla volta.
struct PlanSection: View {
    @Environment(Store.self) private var store
    var body: some View {
        let list = store.project.plan
        if !list.isEmpty {
            Section {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, q in
                    Button { withAnimation { store.tick(q.id) } } label: {
                        HStack(alignment: .top, spacing: 13) {
                            ZStack { Circle().fill(q.done ? Color.green : Color.blue); if q.done { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)) } else { Text("\(i + 1)").font(.system(size: 15, weight: .semibold)) } }.foregroundStyle(Color.white).frame(width: 30, height: 30)
                            VStack(alignment: .leading, spacing: 2) { Text(q.what).fontWeight(.semibold).foregroundStyle(q.done ? Color.secondary : Color.primary); if !q.how.isEmpty { Text(q.how).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true) } }
                            Spacer(minLength: 0)
                        }.padding(.vertical, 3).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityHint(Text(q.done ? "Fatto" : "Segna come fatto"))
                }
                if list.allSatisfy(\.done) { NavigationLink { MeasurePanel() } label: { Label("Misura e senti la differenza", systemImage: "mic.fill") } }
                Button("Chiudi l'elenco") { withAnimation { store.dropPlan() } }.foregroundStyle(Color.secondary)
            } header: { Text("Adesso fallo davvero") } footer: { Text("Le distanze sono dal bordo della cassa al muro. Tocca una riga quando l'hai fatta.") }
        }
    }
}
struct FixesPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        Page(title: "Tutti i rimedi") {
            if let f = store.fixes, let now = store.curve?.flat {
                Section { ForEach(ranked(f)) { q in FixRow(fix: q, now: now, best: false) } }
                Details { ForEach(ranked(f)) { q in LabeledContent(q.name, value: "\(num(now)) → \(num(q.flat)) dB") }; Text("Di quanto i bassi si scostano dal piatto tra 25 e 120 Hz. Meno è meglio.").font(.footnote).foregroundStyle(Color.secondary) }
            } else { Section { Label(store.note ?? "Applicato.", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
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
            Section { Text(p.room.reverb > 0.6 ? "La stanza è viva: l'eco copre le voci. Servono materiali morbidi." : p.room.reverb < 0.25 ? "La stanza è già molto spenta." : "L'eco è giusta per ascoltare musica."); LabeledContent("Durata dell'eco") { Text("\(num(p.room.reverb)) s, bene tra 0,3 e 0,5").foregroundStyle(p.room.reverb > 0.6 ? Color.orange : Color.secondary) } }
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
