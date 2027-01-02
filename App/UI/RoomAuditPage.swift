import SwiftUI

struct RoomAuditPage: View {
    @Environment(Store.self) private var store
    @State private var comparison: RoomAudit.Comparison?
    @State private var checking = false
    @State private var failed = false
    @State private var tolerance = 2
    @State private var radius = 15
    @State private var target = 0.4
    @State private var modes = [RoomAudit.Mode]()
    @State private var zones = [RoomAudit.Zone]()
    @State private var echoes = [Echo]()
    @State private var ready = false
    private var p: Project { store.project }
    private var room: Room { p.room }
    private func num(_ x: Double) -> String { IT119.format("%.2f",x) }
    private func time(_ x: Double?) -> String { x.map { num($0) + " s" } ?? "—" }
    private func cm(_ x: Double) -> String { String(Int((x*100).rounded())) }
    private var report: String {
        var lines = [L("Verifica acustica"), L("Punto di ascolto") + " (x, y, z) m  " + [p.ear.x,p.ear.y,p.earZ].map(num).joined(separator:" / ")]
        for i in p.speakers.indices {
            let at = p.speakers[i]
            lines.append(L("Cassa") + " \(i+1) (x, y) m  " + num(at.x) + " / " + num(at.y))
        }
        lines.append(L("Stima per banda") + L(" · Sabine"))
        for i in Bands.hz.indices { lines.append("\(Int(Bands.hz[i])) Hz  " + time(room.echo(i))) }
        lines.append(L("Distanze dall’inizio della parete e quote da terra. Margine di 10 cm incluso."))
        for z in zones { lines.append(zoneText(z)) }
        lines.append(L("Conferma con una misura prima e dopo, a parità di volume e posizione."))
        return lines.joined(separator:"\n")
    }
    private func zoneText(_ z: RoomAudit.Zone) -> String {
        let span = cm(z.start) + "–" + cm(z.end) + " cm"
        let vertical = cm(z.bottom) + "–" + cm(z.top) + " cm"
        return L("Parete") + " \(z.wall+1) · " + span + " · ↕ " + vertical + (z.blocked ? " · " + L("Apertura presente. Lascia libero il passaggio.") : "")
    }
    var body: some View {
        PanelForm {
                Section(L("Preparazione")) {
                    NavigationLink(L("Condizioni della stanza")) { PanelForm { conditions }.navigationTitle(L("Condizioni della stanza")).cleanBar119() }
                    NavigationLink(L("Rilievo e microfono")) { SurveyPage(survey:p.survey ?? RoomSurvey()) }
                    if p.survey?.mismatch(room) == true { Text(L("Ricontrolla le diagonali della stanza.")).foregroundStyle(Theme.near) }
                }
                Section(L("Confronta i risultati")) {
                    NavigationLink(L("Riscontro col microfono")) { PanelForm { measurements }.navigationTitle(L("Riscontro col microfono")).cleanBar119() }
                    NavigationLink(L("Verifica su una seconda seduta")) { PanelForm { verification }.navigationTitle(L("Verifica acustica")).cleanBar119() }
                }
                Section(L("Approfondisci")) {
                    NavigationLink(L("Seduta e prime riflessioni")) {
                        PanelForm { uniformity; placement; diagnostics }.navigationTitle(L("Ascolto")).cleanBar119()
                    }
                    NavigationLink(L("Frequenze e riverbero")) {
                        PanelForm { modal; reverb }.navigationTitle(L("Risposta della stanza")).cleanBar119()
                    }
                }
                Section(L("Progetta un trattamento")) {
                    NavigationLink(L("Dove mettere i pannelli")) { PanelForm { panels }.navigationTitle(L("Dove mettere i pannelli")).cleanBar119() }
                    NavigationLink(L("Modello materiali porosi")) { PorousPage(c:room.soundSpeed) }
                    NavigationLink(L("Trattamenti su misura")) { ResonatorPage(lab:ResonatorLab(c:room.soundSpeed)) }
                }
                if ready { ShareLink(item: report) { Label(L("Esporta il riepilogo"),systemImage:"square.and.arrow.up") } }
            }
            .navigationTitle(L("Verifica acustica"))
            .cleanBar119().monospacedDigit()
        .onAppear { if let survey = p.survey { tolerance = Int((survey.tolerance*100).rounded()) } }
        .task(id: AuditKey(project:p, radius:radius, tolerance:tolerance)) {
            comparison = nil; failed = false
            ready = false
            let snapshot = p, rad = Double(radius)/100, err = Double(tolerance)/100
            let worker = Task.detached(priority:.userInitiated) {
                (RoomAudit.modes(snapshot,tolerance:err),RoomAudit.coverage(snapshot,radius:rad),Wave.echoes(snapshot))
            }
            let result = await worker.value
            guard !Task.isCancelled else { return }
            modes = result.0; zones = result.1; echoes = result.2; ready = true
        }
    }
    private struct AuditKey: Equatable { let project: Project; let radius, tolerance: Int }
    private var conditions: some View {
        Section {
            Temperature119()
            LabeledContent(L("Velocità del suono"),value:IT119.format("%.0f m/s",room.soundSpeed))
            Stepper(L("Persone") + "  \(room.occupants)",value:Binding(get:{room.occupants},set:{ v in store.edit("listeners") { $0.room.listeners = v } }),in:0...20)
        } header: { Text(L("Condizioni della stanza")) }
    }
    private var measurements: some View {
        Section {
            if let d = store.measured, let c = store.curve, let v = RoomAudit.deviation(d,c.sum) {
                LabeledContent(L("Scarto medio quadratico"),value:num(v)+" dB")
                Text(L("20–200 Hz, livelli allineati. La misura vicina può essere stata usata per la taratura.")).font(.footnote)
            }
            if let t = store.takes.last(where: { abs($0.z-p.earZ) < 0.05 && hypot($0.ear.x-p.ear.x,$0.ear.y-p.ear.y) < 0.05 && $0.holds(p) }), let d = t.decay {
                Text(L("Ultima misura in questo punto") + " · \(Int(d.rate)) Hz")
                if let info = d.detail { NavigationLink(L("Analisi dell’impulso")) { ImpulsePage(detail:info) } }
                DisclosureGroup(L("Tempi per frequenza")) {
                ForEach(d.results,id:\.hz) { row in
                    VStack(alignment:.leading) {
                        Text("\(row.hz) Hz").bold()
                        Text("EDT " + time(row.edt) + " · T20 " + time(row.t20) + " · T30 " + time(row.t30)).font(.footnote).monospacedDigit()
                        if row.split { Text(L("Decadimento non uniforme. Controlla la coda.")).foregroundStyle(.orange) }
                    }
                }
                Text(L("Stime dal picco più forte. Il trattino indica segnale o linearità insufficienti.")).font(.footnote)
                }
            } else { Text(L("Una misura singola mostra quanto dura il suono dopo che le casse si fermano.")).foregroundStyle(Theme.soft) }
        } header: { Text(L("Riscontro col microfono")) }
    }
    private var verification: some View {
        Section {
            Text(L("Teniamo da parte l’ultimo punto per verificare la previsione. Per questa prova rapida usa due sedute distanti almeno 35 cm, senza equalizzazione.")).font(.subheadline).foregroundStyle(Theme.soft)
            if !p.eqOn, RoomAudit.split(p,store.takes) != nil {
                if checking { ProgressView() }
                else {
                    Button(L("Verifica su una seduta esclusa")) {
                        let snapshot = p, data = store.takes
                        checking = true; failed = false
                        Task {
                            let test = await Task.detached(priority:.utility) {
                                Deep.run { RoomAudit.validate(snapshot,data) }
                            }.value
                            checking = false
                            guard p == snapshot, data == store.takes else { return }
                            comparison = test; failed = test == nil
                        }
                    }
                }
                if let c = comparison {
                    LabeledContent(L("Scarto (20–200 Hz)"),value:num(c.before)+" → "+num(c.after)+" dB")
                    Text("N = \(c.trainingCount) · (x, y) "+num(c.at.x)+" / "+num(c.at.y)+" m")
                    Text(L("Più basso è meglio. Questa prova non cambia la stanza.")).font(.footnote)
                }
                if failed { Text(L("Verifica non disponibile")) }
            } else { Text(L("Servono almeno due misure compatibili.")) }
        } header: { Text(L("Prova su un altro punto")) }
    }
    private var uniformity: some View {
        Section {
            if store.busy { ProgressView() }
            else if let c = store.curve, !c.side.isEmpty {
                let bins = c.spatial.filter { $0.frequency >= 25 && $0.frequency <= 120 }
                if let worst = bins.max(by: { $0.sigma < $1.sigma }) {
                    LabeledContent(L("Massima dispersione"),value:num(worst.sigma)+" dB · "+num(worst.frequency)+" Hz")
                }
                DisclosureGroup(L("Media energetica relativa e deviazione standard")) {
                    ForEach(bins,id:\.frequency) { v in
                        Text(num(v.frequency)+" Hz · "+num(v.energyMean)+" dB · σ "+num(v.sigma)+" dB").font(.footnote).monospacedDigit()
                    }
                }
                if let s = store.solution, let trial = RoomAudit.perturb(p,s,meters:0.03) {
                    LabeledContent("P10 · P50 · P90",value:num(trial.low)+" · "+num(trial.median)+" · "+num(trial.high)+" dB")
                    Text(L("Irregolarità a 25–120 Hz variando le casse di ±3 cm, fino a 64 prove. Più è bassa, meglio è.")).font(.footnote)
                }
            }
        } header: { Text(L("Bassi al centro e a circa 20 cm")) }
    }
    private var diagnostics: some View {
        Section {
            let risks = RoomAudit.flutter(p)
            ForEach(risks.indices,id:\.self) { i in
                let risk = risks[i]
                Text(L("Pareti parallele") + " \(risk.wall+1) ↔ \(risk.opposite+1) · " + num(risk.ms) + " ms")
            }
            if !risks.isEmpty {
                Text(L("Possibili echi ripetuti. Verifica con un battito di mani e prova un pannello su un solo lato.")).font(.footnote)
            }
            if let d = store.takes.last(where:{ $0.setup == MeasurementSetup(p) && $0.holds(p) && hypot($0.ear.x-p.ear.x,$0.ear.y-p.ear.y) < 0.05 && abs($0.z-p.earZ) < 0.05 })?.decay?.detail {
                let peaks = RoomAudit.isolated(d)
                ForEach(peaks,id:\.hz) { v in
                    let matching = modes.filter { $0.hz >= v.lower && $0.hz <= v.upper }
                    VStack(alignment:.leading) {
                        Text(num(v.hz)+" Hz · Q "+num(v.q)+" · T60 ≈ "+time(v.t60))
                        if ready && !modes.isEmpty { Text(L("Modi nella banda a −3 dB") + "  \(matching.count)").font(.footnote) }
                    }
                }
                Text(L("Solo picchi isolati e risolti. La coda teorica non sostituisce una misura.")).font(.footnote)
            }
        } header: { Text(L("Echi e risonanze")) }
    }
    private var placement: some View {
        Section {
            Stepper(L("Movimento della testa") + " ±\(radius) cm",value:$radius,in:5...40,step:5)
            if !ready { ProgressView() } else {
                if zones.isEmpty { Text(L("Nessuna riflessione laterale forte da trattare nei punti provati.")) }
                ForEach(zones,id:\.wall) { z in Text(zoneText(z)) }
                Text(L("Distanze dall’inizio della parete e quote da terra. Margine di 10 cm incluso.")).font(.footnote)
                if room.reverb < 0.25 { Text(L("Riverbero già breve. Prova prima a spostare le casse.")).foregroundStyle(.orange) }
                DisclosureGroup(L("Riflessioni e possibili cancellazioni")) {
                    ForEach(efIndices,id:\.self) { i in
                        let e = echoes[i]
                        VStack(alignment:.leading) {
                            Text(L("Cassa") + " \(e.speaker+1) · " + e.place)
                            Text(num(e.ms)+" ms · "+num(e.db)+" dB · ≈ "+num(500/e.ms)+" Hz").font(.footnote)
                            let ratio = pow(10.0,e.db/20)
                            Text("Δf "+num(1000/e.ms)+L(" Hz · min ")+num(dB(max(0.001,abs(1-ratio))))+" dB").font(.footnote)
                        }
                    }
                    Text(L("Primo minimo ideale con riflessione senza inversione. Verificalo spostando una cassa.")).font(.footnote)
                }
            }
        } header: { Text(L("Zona da provare con i pannelli")) }
    }
    private var efIndices: [Int] { echoes.indices.filter { echoes[$0].ms > 0.025 } }
    private var modal: some View {
        Section {
            Stepper(L("Errore sulle dimensioni") + " ±\(tolerance) cm",value:$tolerance,in:0...8)
            if ready && modes.isEmpty { Text(L("Il modello ideale richiede una stanza rettangolare con soffitto piano.")) }
            if ready && !modes.isEmpty {
                Text(L("Fino a 200 Hz. Intervallo geometrico e accoppiamento massimo delle casse al posto principale.")).font(.footnote)
                ForEach(1...3,id:\.self) { n in
                    DisclosureGroup([L("Assiali"),L("Tangenziali"),L("Obliqui")][n-1]) {
                        ForEach(modes.indices.filter { modes[$0].dimensions == n },id:\.self) { i in
                            let m = modes[i]
                            VStack(alignment:.leading) {
                                Text(m.order.map { String($0) }.joined(separator:" · ") + "    " + num(m.hz)+" Hz")
                                Text(num(m.low)+"–"+num(m.high)+" Hz · "+num(m.coupling)).font(.footnote)
                            }
                        }
                    }
                }
            }
        } header: { Text(L("Modi ideali")) }
    }
    private var reverb: some View {
        Section {
            Grid(alignment:.trailing,horizontalSpacing:12,verticalSpacing:9) {
                GridRow {
                    Text(L("Banda"))
                    Text(L("Con mobili"))
                    Text(L("Stanza vuota"))
                }.font(.subheadline.bold())
                ForEach(Bands.hz.indices,id:\.self) { i in
                    GridRow {
                        Text("\(Int(Bands.hz[i])) Hz")
                        Text(time(room.echo(i)))
                        Text(time(room.eyring(i)))
                    }.monospacedDigit()
                }
            }.font(.subheadline)
            Text(L("Sabine con arredi / Eyring per il solo involucro. A 125 Hz la prima cifra è una stima dei bassi.")).font(.footnote)
            Stepper(L("Obiettivo a 500 Hz") + "  " + time(target),value:$target,in:0.2...1.2,step:0.05)
            LabeledContent(L("Assorbimento aggiuntivo stimato"),value:num(max(0,0.161*room.volume*(1/target-1/max(room.reverb,0.01))))+" m²")
            Text(L("Area equivalente, non superficie di pannelli. Conferma con una misura prima e dopo.")).font(.footnote)
        } header: { Text(L("Stima per banda")) }
    }
    private func panelPosition(_ q:AcousticPanel) -> String {
        guard q.kind.corner, room.poly.indices.contains(q.wall) else { return L("Parete \(q.wall+1)") }
        let c = room.poly[q.wall], b = room.bounds
        let front = (c.y-(b.y0+b.y1)/2)*Setup118.direction(p) > 0
        let label = (front ? L("Angolo anteriore") : L("Angolo posteriore")) + (c.x < (b.x0+b.x1)/2 ? L(" sinistro") : L(" destro"))
        return room.poly.count == 4 ? label : label+L(" · vertice \(q.wall+1)")
    }
    private var panels: some View {
        Section {
            if room.panels.isEmpty { Text(L("Aggiungi un pannello alla stanza per impostarne i dati.")) }
            ForEach(room.panels) { q in
                NavigationLink(q.name + " · " + panelPosition(q)) { PanelAuditEditor(panel:q) }
            }
        } header: { Text(L("Dati dei pannelli")) }
    }
}

private struct PanelAuditEditor: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var panel: AcousticPanel
    @State private var angle = 0.0
    @State private var resistance = 0.0
    @State private var custom = false
    @State private var bands = [Double](repeating:0,count:6)
    @State private var source = ""
    private var layers: some View {
        Section {
            Stepper(L("Incidenza") + " \(Int(angle))°",value:$angle,in:0...85,step:5)
            Stepper(L("Tessuto") + " \(Int(resistance)) Pa·s/m",value:$resistance,in:0...1200,step:20)
            let stack: [LayerAudit.Layer] = [.facing(resistance),.fibre(panel.depth,panel.resistivity ?? 10000),.air(panel.kind.corner ? 0 : panel.gap ?? 0)]
            ForEach(Bands.hz,id:\.self) { f in
                if let v = LayerAudit.solve(stack,frequency:f,speed:store.project.room.soundSpeed,angle:angle) {
                    LabeledContent("\(Int(f)) Hz",value:IT119.format("α %.2f · Z/Z₀ %.2f %+.2fj",v.alpha,v.impedance.re,v.impedance.im))
                } else { LabeledContent("\(Int(f)) Hz",value:"—") }
            }
            Text(L("Anteprima a fondo rigido. Angolo e tessuto valgono solo qui. Il trattino indica un risultato fuori modello.")).font(.footnote)
        } header: { Text(L("Strati del pannello")) }
    }
    var body: some View {
        PanelForm {
            if panel.kind.wool {
                Section {
                    Stepper("\(Int(panel.resistivity ?? 10000)) Pa·s/m²",value:Binding(get:{panel.resistivity ?? 10000},set:{panel.resistivity = $0}),in:2000...50000,step:500)
                    LabeledContent(L("Resistenza specifica"),value:IT119.format("%.0f Pa·s/m",(panel.resistivity ?? 10000)*panel.depth))
                    LabeledContent("λ/4",value:IT119.format("%.0f Hz",store.project.room.soundSpeed/(4*max(0.001,panel.depth+(panel.kind.corner ? 0 : panel.gap ?? 0)))))
                } header: { Text(L("Resistività al flusso")) }
            }
            if panel.kind.wool { layers }
            Section {
                Toggle(L("Usa coefficienti misurati"),isOn:$custom)
                if custom {
                    TextField(L("Fonte e montaggio di prova"),text:$source)
                    ForEach(Bands.hz.indices,id:\.self) { i in
                        Stepper("\(Int(Bands.hz[i])) Hz · "+IT119.format("%.2f",bands[i]),value:$bands[i],in:0...1,step:0.01)
                    }
                    Text(L("Solo valori energetici tra 0 e 1. Sotto 125 Hz resta il modello del materiale.")).font(.footnote)
                }
            }
            Button(L("Salva")) {
                let key = panel.id
                store.edit { p in
                    guard let i = p.room.panels.firstIndex(where:{ $0.id == key }) else { return }
                    p.room.panels[i].resistivity = panel.resistivity
                    p.room.panels[i].testedBands = custom ? bands : nil
                    p.room.panels[i].testMount = custom ? source : nil
                }
                dismiss()
            }.disabled(custom && source.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }
        .navigationTitle(panel.name)
        .onAppear {
            if let data = panel.testedBands, data.count == 6 { bands = data; custom = true; source = panel.testMount ?? "" }
            else { bands = Bands.hz.indices.map { panel.part($0) } }
        }
    }
}


struct Temperature119: View {
    @Environment(Store.self) private var store
    private var room: Room { store.project.room }
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Stepper(value:Binding(get:{ room.temperature119 },set:{ value in
                store.edit("temperature") { $0.room.airCelsius = value }
            }),in:0...40,step:0.5) {
                VStack(alignment:.leading,spacing:3) {
                    Text(L("Temperatura"))
                    Text(room.temperatureLabel119).foregroundStyle(Theme.soft).monospacedDigit()
                }
            }
            if room.airCelsius == nil {
                Button(L("Conferma 20 °C")) { store.edit { $0.room.airCelsius = 20 } }
                    .buttonStyle(.borderless).frame(minHeight:44)
            }
        }
    }
}
