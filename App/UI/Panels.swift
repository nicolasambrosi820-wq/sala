import SwiftUI

struct PanelView: View {
    let panel: Panel
    @Environment(Store.self) private var store
    private var auto: Bool { store.project.car != nil }
    let close: () -> Void
    var body: some View {
        NavigationStack {
            Group {
                switch panel {
                case .room: if auto { CarPanel() } else { RoomPanel() }
                case .system: CarSystemPanel()
                case .improve: if auto { CarAdvice() } else { ImprovePanel() }
                case .measure: MeasurePanel()
                case .trust: TodoPage { store.panel = nil }
                case .todo: TodoPage(close: close)
                case .story: DiaryPage()
                case .more: MorePage(close: close)
                case .gear: GearPage(close: close)
                case .piece, .decks, .units, .cabinet, .shelf, .records, .mood, .dream, .explore: GearPages(panel: panel, close: close)
                case .today: TodayPage()
                case .quiz: QuizPage()
                case .museum: MuseumPage()
                case .fivehundred: SfidaPage()
                case .goals: ListeningPage()
                case .discover: DiscoverPage()
                case .lesson(let l): LessonPage(lesson: l)
                case .recap: RecapPage()
                case .recipes: RecipesPage()
                case .clip: ClipPage()
                case .spot(let s): SpotPage(spot: s)
                case .doors: OpeningsPage()
                case .things: ThingsPage(close: close)
                case .manage: ManagePage(close: close)
                case .settings: SettingsPage()
                case .score: ScorePage(close: close)
                case .speakers: SpeakersPage()
                case .sub: SubPage()
                case .amp: AmpPage()
                case .format: FormatPage()
                case .pickSpeaker: CatalogView(title: L("Le tue casse"), list: Catalog.speakers, current: store.project.speaker, pick: { m in store.edit { $0.fit(m); $0.speakerFinish = Dress.natural(m) }; store.mark("casse"); close() }, role: .cassa)
                case .pickSub: CatalogView(title: L("Il tuo sub"), list: Catalog.subs, current: store.project.subModel) { m in let q = store.project.ask != nil; store.edit { p in if p.subs.isEmpty { let b = p.room.bounds; p.subs = [Sub(x: b.x0 + 0.4, y: b.y0 + 1.35, turns: 1)] }; p.subModel = m; p.tidy() }; if q { store.ask(3) } else { close() } }
                case .pickSurround: CatalogView(title: L("Surround"), list: Catalog.speakers.filter { $0.form != "b" }, current: store.project.surround.model) { m in store.edit { $0.surround.model = m }; close() }
                case .pickAmp: AmpCatalog(done: close)
                case .templates: TemplatesPage(sub: store.shop == .sub)
                case .pad(let i): PadEditor(id: i)
                case .step(let c): let sub = store.shop == .sub; switch c { case .cono: SpeakerStep(sub: sub); case .cassa: BoxStep(sub: sub); case .proposte: ProposalsPage(); case .tipi: KindsPage(sub: sub); case .incrocio: CrossoverForm(); case .camera: ChamberPage(); case .tagli: CutPanel(sub: sub); case .suono: ResultStep(sub: sub) }
                case .wall(let i): WallPanel(index: i)
                case .furniture(let id): FurniturePage(id: id)
                case .listen: ListenPage()
                case .sound: SoundPage()
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { if let b = store.back, b != panel { ToolbarItem(placement: .topBarLeading) { Button(L("Indietro"), systemImage: "chevron.left") { store.back = nil; store.panel = b } } }; ToolbarItem(placement: .topBarTrailing) { Button(L("Chiudi"), systemImage: "xmark", action: close) } }
        }
        .id(panel)
    }
    private var title: String { switch panel { case .museum: L("Museo dell'hi-fi"); case .fivehundred: L("Da spendere meno"); case .goals: L("I tuoi ascolti"); case .discover: L("Scopri"); case .lesson(let l): l.title; case .today: L("Oggi"); case .quiz: L("Indovina il disco"); case .recap: L("Il tuo mese"); case .recipes: L("Costruiscili da te"); case .clip: L("Video da condividere"); case .spot: ""; case .piece(let k): k.name; case .decks: L("Giradischi"); case .units(let g): g.name; case .cabinet: L("Mobile"); case .shelf: L("Cosa ci metti qui?"); case .records: L("Collezione"); case .mood: L("Serata"); case .dream: L("Impianto dei sogni"); case .explore: L("Esplora"); case .pad: L("Pannello"); case .room: auto ? L("Auto") : L("Stanza"); case .system: L("Casse e ampli"); case .improve: auto ? L("Consigli") : L("Correggi"); case .measure: L("Misura"); case .trust: L("Cose da fare"); case .todo: L("Cose da fare"); case .score: L("Il voto"); case .speakers: L("Casse"); case .sub: L("Sub"); case .amp: L("Amplificatore"); case .format: "Surround"; case .pickSpeaker: L("Le tue casse"); case .pickSub: L("Il tuo sub"); case .pickSurround: L("Surround"); case .pickAmp: L("Il tuo ampli"); case .templates: L("Progetti pronti"); case .step(let c): switch c { case .proposte: L("Proposte"); case .tipi: L("Confronta i tipi"); case .cono: L("Altoparlante"); case .cassa: L("Cassa"); case .incrocio: L("Crossover"); case .tagli: L("Tagli e fori"); case .suono: L("Come suona"); case .camera: L("Camera anecoica") }; case .wall(let i): L("Parete \(i + 1)"); case .furniture: L("Mobile"); case .listen: L("Prima e dopo"); case .sound: L("Onde in 3D"); case .manage: L("Gestisci"); case .settings: L("Impostazioni"); case .story: L("Storia della stanza"); case .more: L("Altro"); case .gear: L("Impianto"); case .doors: L("Porte e finestre"); case .things: L("Mobili") } }
}

/// Riga con icona, titolo e riassunto: è il mattone di tutti i pannelli.
struct IconRow: View {
    var title: String, detail: String, icon: String
    var color = Theme.ink
    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: icon).font(.body).foregroundStyle(Theme.ink).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) { Text(title).foregroundStyle(Color.primary); if !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(2).fixedSize(horizontal: false, vertical: true) } }
        }
        .padding(.vertical, 3)
    }
}
/// Pagina interna: titolo e contenuto.
struct Page<C: View>: View {
    var title: String
    @ViewBuilder var content: () -> C
    var body: some View { PanelForm(content: content).navigationTitle(title).navigationBarTitleDisplayMode(.inline) }
}
/// Il tecnico sta qui dentro, chiuso finché non lo apri.
struct Details<C: View>: View {
    @ViewBuilder var content: () -> C
    @State private var open = false
    var body: some View { Section { DisclosureGroup(isExpanded: $open) { content() } label: { Text(L("Dettagli")).foregroundStyle(Theme.soft) } } }
}
/// Azione principale, una sola per pannello.
struct MainButton: View {
    var title: String, icon: String
    var busy = false
    let action: () -> Void
    var body: some View {
        Button(action: action) { HStack(spacing: 9) { if busy { ProgressView().tint(Theme.onInk) } else { Image(systemName: icon) }; Text(title) }.font(.body.weight(.semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: Theme.tall).key(true).contentShape(.rect) }
            .buttonStyle(.plain).disabled(busy).opacity(busy ? 0.6 : 1).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}

/// Modulo con lo stesso aspetto ovunque: fondo chiaro, riquadri bianchi.
struct PanelForm<C: View>: View {
    @Environment(\.horizontalSizeClass) private var width
    /// Altezza del contenuto, per aprire il pannello della misura giusta anche quando ci torni.
    @State private var own = 0.0
    /// Dentro il vetro dell'iPad il fondo non serve.
    private var clear: Bool { width != .compact }
    @ViewBuilder var content: () -> C
    var body: some View { Form { Group { content() }.listRowBackground(Theme.cell).listRowSeparatorTint(Theme.line) }.scrollContentBackground(.hidden).contentMargins(.top, 6, for: .scrollContent).listSectionSpacing(16)
        .onScrollGeometryChange(for: Double.self) { Double($0.contentSize.height + $0.contentInsets.top + max(0, $0.contentInsets.bottom - 40)) } action: { _, n in own = n; Store.shared.panelNeed = n }.onAppear { if own > 0 { Store.shared.panelNeed = own } }.background(clear ? Color.clear : Theme.form).containerBackground(.clear, for: .navigation) }
}

/// Quanto vale uno scatto e fin dove si va, in base all'unità.
struct Scale {
    var step: Double, tick: Double, range: ClosedRange<Double>, quick: [Double]
    static func of(_ unit: String, _ v: Double) -> Scale {
        switch unit {
        case "m": Scale(step: 0.05, tick: 0.01, range: 0...30, quick: [])
        case "cm": Scale(step: 1, tick: 0.5, range: 0...500, quick: [])
        case "mm": Scale(step: 0.5, tick: 0.5, range: 0...100, quick: [])
        case "cm²": v > 1500 ? Scale(step: 100, tick: 50, range: 0...20000, quick: []) : Scale(step: 10, tick: 5, range: 0...20000, quick: [])
        case "Hz": v >= 300 ? Scale(step: 50, tick: 10, range: 0...20000, quick: []) : Scale(step: 1, tick: 0.5, range: 0...500, quick: [])
        case "l": v < 20 ? Scale(step: 0.5, tick: 0.5, range: 0...1000, quick: [10, 20, 40, 60, 100]) : Scale(step: 5, tick: 1, range: 0...1000, quick: [20, 40, 60, 100, 150])
        case "W": Scale(step: 10, tick: 5, range: 0...5000, quick: [50, 100, 200, 300, 500])
        case "€": v > 200 ? Scale(step: 10, tick: 5, range: 0...10000, quick: [0, 50, 100, 200, 400]) : Scale(step: 5, tick: 1, range: 0...10000, quick: [0, 50, 100, 200, 400])
        case "dB": Scale(step: 0.5, tick: 0.5, range: 0...130, quick: [84, 87, 90, 93])
        case "Ω": Scale(step: 0.1, tick: 0.1, range: 0...50, quick: [])
        default: Scale(step: 0.01, tick: 0.01, range: 0...5, quick: [])
        }
    }
}
/// Meno, valore, più. Il numero si trascina di lato, si tocca per aprire il righello.
struct ValuePill: View {
    var label: String, text: String, step: Double, tick: Double, range: ClosedRange<Double>
    @Binding var value: Double
    var open = false
    var tap: () -> Void = {}
    @State private var from: Double?
    @GestureState private var scrubbing = false
    var body: some View {
        HStack(spacing: 0) {
            key("minus", -1)
            Text(text).fontWeight(.medium).monospacedDigit().foregroundStyle(open || scrubbing ? Theme.onInk : Theme.ink).lineLimit(1).minimumScaleFactor(0.7).frame(minWidth: 66, minHeight: 34).padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: Theme.small).fill(open || scrubbing ? Theme.touch : Color.clear)).contentShape(.rect)
                .onTapGesture(perform: tap)
                .highPriorityGesture(DragGesture(minimumDistance: 6).updating($scrubbing) { _, s, _ in s = true }.onChanged { v in
                    guard abs(v.translation.width) > abs(v.translation.height) || from != nil else { return }
                    if from == nil { from = value }; let n = (Double(v.translation.width) / 7).rounded(); set((from ?? value) + n * tick)
                }.onEnded { _ in from = nil })
            key("plus", 1)
        }
        .background(Capsule().fill(Theme.pill)).fixedSize()
        .sensoryFeedback(.selection, trigger: value)
        .onChange(of: scrubbing) { _, on in if !on { from = nil } }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(label)).accessibilityValue(Text(text)).accessibilityAdjustableAction { d in switch d { case .increment: move(1); case .decrement: move(-1); default: break } }
    }
    private func key(_ i: String, _ d: Double) -> some View {
        Button { move(d) } label: { Image(systemName: i).font(.footnote.weight(.bold)).foregroundStyle(Theme.ink).frame(width: 40, height: 36).contentShape(.rect) }.accessibilityLabel(Text(d < 0 ? L("Diminuisci: \(label)") : L("Aumenta: \(label)"))).buttonStyle(.plain).buttonRepeatBehavior(.enabled).disabled(d < 0 ? value <= range.lowerBound : value >= range.upperBound)
    }
    /// Uno scatto porta sempre su un numero tondo.
    private func move(_ d: Double) { let q = value / step; set((d > 0 ? floor(q + 1.0001) : ceil(q - 1.0001)) * step) }
    private func set(_ v: Double) { let q = (min(range.upperBound, max(range.lowerBound, v)) / tick).rounded() * tick, r = (q * 1000).rounded() / 1000; if abs(r - value) > 1e-7 { value = r } }
}
/// Righello che scorre sotto il dito, come una rotella.
struct Ruler: View {
    var tick: Double, range: ClosedRange<Double>, major: Int
    @Binding var value: Double
    @State private var from: Double?
    private let gap = 9.0
    @State private var run = 0
    /// Dopo la spinta continua un po' e rallenta, come una rotella.
    private func glide(_ a: Double, _ b: Double) {
        run += 1; let mine = run; guard abs(b - a) > tick * 2 else { return }
        Task { @MainActor in for i in 1...28 { try? await Task.sleep(for: .milliseconds(16)); guard run == mine, from == nil else { return }; let t = Double(i) / 28; put(a + (b - a) * (1 - pow(1 - t, 3))) } }
    }
    var body: some View {
        Canvas { x, s in
            let W = Double(s.width), H = Double(s.height), c = value / tick, n = Int(W / gap / 2) + 2, base = Int(c.rounded())
            for k in (base - n)...(base + n) {
                let v = Double(k) * tick; if v < range.lowerBound - 1e-9 || v > range.upperBound + 1e-9 { continue }
                let px = W / 2 + (Double(k) - c) * gap, big = k % major == 0, mid = k % (major / 2) == 0, fade = max(0, 1 - abs(px - W / 2) / (W / 2)), h = big ? 24.0 : mid ? 17 : 11
                var p = Path(); p.move(to: CGPoint(x: px, y: 8)); p.addLine(to: CGPoint(x: px, y: 8 + h)); x.stroke(p, with: .color(.primary.opacity((big ? 0.75 : 0.35) * fade)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                if big { x.draw(Text(num(v, 2)).font(.caption2).foregroundStyle(Color.secondary.opacity(fade)), at: CGPoint(x: px, y: H - 1), anchor: .bottom) }
            }
            var p = Path(); p.move(to: CGPoint(x: W / 2, y: 2)); p.addLine(to: CGPoint(x: W / 2, y: 36)); x.stroke(p, with: .color(Theme.touch), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        .frame(height: 54).contentShape(.rect)
        .highPriorityGesture(DragGesture(minimumDistance: 3).onChanged { v in
            if from == nil { from = value; run += 1 }; put((from ?? value) - Double(v.translation.width) / gap * tick)
        }.onEnded { v in let now = (from ?? value) - Double(v.translation.width) / gap * tick, end = (from ?? value) - Double(v.predictedEndTranslation.width) / gap * tick; from = nil; glide(now, end) })
        .accessibilityHidden(true)
    }
    private func put(_ v: Double) { let q = (min(range.upperBound, max(range.lowerBound, v)) / tick).rounded() * tick, r = (q * 1000).rounded() / 1000; if abs(r - value) > 1e-7 { value = r } }
}
/// Riga con un numero, uguale in tutta l'app. `zero` è la parola da mostrare quando vale 0.
struct NumberRow: View {
    var label: String, unit: String
    @Binding var value: Double
    var digits = 2
    var range: ClosedRange<Double>?
    var quick: [Double]?
    var zero: String?
    @State private var open = false
    @State private var typing = false
    @FocusState private var on: Bool
    var body: some View {
        let s = Scale.of(unit, value), r = range ?? s.range, picks = (quick ?? s.quick).filter { r.contains($0) }
        VStack(spacing: 10) {
            HStack(spacing: 10) { Text(label).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); ValuePill(label: label, text: show(value), step: s.step, tick: s.tick, range: r, value: $value, open: open) { withAnimation(.sala) { open.toggle(); typing = false } } }
            if open {
                Ruler(tick: s.tick, range: r, major: 10, value: $value)
                HStack(spacing: 6) {
                    if typing { TextField(label, value: Binding(get: { value }, set: { value = min(r.upperBound, max(r.lowerBound, $0)) }), format: .number.precision(.fractionLength(0...digits))).keyboardType(.decimalPad).multilineTextAlignment(.center).focused($on).frame(height: 34).background(RoundedRectangle(cornerRadius: Theme.small).fill(Theme.pill)); Button(L("Fine")) { on = false; typing = false }.fontWeight(.semibold).buttonStyle(.borderless) }
                    else {
                        ForEach(picks, id: \.self) { q in Button(show(q)) { withAnimation(.sala) { value = q } }.font(.footnote.weight(.medium)).buttonStyle(.bordered).controlSize(.small).lineLimit(1).minimumScaleFactor(0.7) }
                        Spacer(minLength: 0); Button(L("Scrivi il numero"), systemImage: "keyboard") { typing = true; on = true }.labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
            }
        }
        .padding(.vertical, 1)
    }
    private func show(_ v: Double) -> String { if v == 0, let zero { return zero }; return unit.isEmpty ? num(v, digits) : Units.turn("\(num(v, digits)) \(unit)") }
}
struct SliderRow: View {
    var label: String, text: String
    @Binding var value: Double
    var range: ClosedRange<Double>, step: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) { Text(label).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); ValuePill(label: label, text: text, step: step, tick: step, range: range, value: $value) }
            Slider(value: Binding(get: { value }, set: { v in let q = (v / step).rounded() * step; if q != value { value = q } }), in: range) { Text(label) }.accessibilityHidden(true)
        }
        .padding(.vertical, 2)
    }
}

/// Le misure: prima la forma e tre numeri, poi la pianta per chi vuole spostare gli angoli.
struct RoomPanel: View {
    @Environment(Store.self) private var store
    /// Apre subito i materiali, senza passare dalla pianta.
    var stuff = false
    var body: some View { if stuff { materials } else { plan } }
    private var plan: some View {
        let r = store.project.room
        return PanelForm {
            Section {
                ScrollView(.horizontal) { HStack(spacing: 10) { ForEach(RoomShape.allCases) { s in ShapeKey(shape: s) { apply(s) } } }.padding(.vertical, 4) }.scrollIndicators(.hidden)
                NumberRow(label: L("Larghezza"), unit: "m", value: side(true), range: 1.5...15); NumberRow(label: L("Profondità"), unit: "m", value: side(false), range: 1.5...15)
                NumberRow(label: r.ceiling.kind == .flat ? L("Altezza") : L("Punto più alto"), unit: "m", value: store.number(\.room.ceiling.high, 1.8...6), range: 1.8...6)
            }
            Section { PlanEditor().frame(height: 270).listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)) } header: { Text(L("Pianta")) } footer: { Text(L("Gli angoli si trascinano nella pianta. + ne aggiunge uno, tieni premuto per toglierlo.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                NavigationLink { roof } label: { IconRow(title: L("Soffitto"), detail: r.ceiling.kind.name, icon: "triangle") }
                NavigationLink { materials } label: { IconRow(title: L("Materiali e colori"), detail: "\(r.floor.name), \((r.walls.first ?? .muro).name.lowercased())", icon: "square.stack.3d.up.fill") }
                NavigationLink { PadsPage() } label: { IconRow(title: L("Pannelli acustici"), detail: r.panels.isEmpty && r.clouds.isEmpty ? L("Nessuno") : L("\(r.panels.count + r.clouds.count) montati"), icon: "square.grid.2x2.fill") }
            }
        }
        .onChange(of: store.project.room.poly) { _, _ in store.mark("stanza") }.onChange(of: store.project.room.ceiling.high) { _, _ in store.mark("stanza") }
    }
    private var roof: some View {
        let r = store.project.room
        return Page(title: L("Soffitto")) {
            Section {
                Picker(L("Forma"), selection: store.bind(\.room.ceiling.kind)) { ForEach(CeilingKind.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                NumberRow(label: r.ceiling.kind == .flat ? L("Altezza") : L("Punto più alto"), unit: "m", value: store.number(\.room.ceiling.high, 1.8...6), range: 1.8...6)
                if r.ceiling.kind != .flat { NumberRow(label: L("Punto più basso"), unit: "m", value: store.number(\.room.ceiling.low, 0.8...6), range: 0.8...6); if r.ceiling.kind != .press { Toggle(L("Pendenza sull'altro lato"), isOn: Binding(get: { !store.project.room.ceiling.alongX }, set: { v in store.edit { $0.room.ceiling.alongX = !v; $0.tidy() } })) } }
                Stepper(r.ceiling.beams.map { $0 > 0 ? L("Travi a vista: \($0)") : L("Travi a vista: nessuna") } ?? L("Travi a vista: nessuna"), value: Binding(get: { store.project.room.ceiling.beams ?? 0 }, set: { v in store.edit("travi") { $0.room.ceiling.beams = v > 0 ? v : nil } }), in: 0...12)
                if (r.ceiling.beams ?? 0) > 0 { ColorRow(label: L("Colore delle travi"), start: 0x8A6242, value: store.bind(\.room.ceiling.beamColor)) }
            }
        }
    }
    private var materials: some View {
        let r = store.project.room
        return Page(title: L("Materiali e colori")) {
            if !r.unsure.isEmpty { Section { WallAsk() } }
            Section(L("Colori")) { ColorRow(label: L("Pareti"), start: (r.walls.first ?? .muro).hex, value: store.bind(\.room.wallColor)); ColorRow(label: L("Pavimento"), start: r.floor.hex, value: store.bind(\.room.floorColor)) }
            Section { ForEach(r.poly.indices, id: \.self) { i in DisclosureGroup { ColorRow(label: L("Colore"), start: (r.wallColor ?? r.walls[min(i, r.walls.count - 1)].hex), value: tint(i)) } label: { LabeledContent(store.project.wallName(i)) { if let t = r.tints?[i] { Circle().fill(Color(uiColor: UIColor(hex: t))).frame(width: 20, height: 20) } } } } } header: { Text(L("Una parete diversa")) }
            Section { MatPicker(label: L("Pavimento"), mat: store.bind(\.room.floor)); StuffRow(side: .floor); MatPicker(label: L("Soffitto"), mat: store.bind(\.room.top)); StuffRow(side: .top) }
            Section { ForEach(r.poly.indices, id: \.self) { i in MatPicker(label: store.project.wallName(i), mat: wall(i)) } } footer: { Text(L("Mentre sposti le cose puoi anche toccare una parete.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { EchoBars(room: r) } header: { Text(L("Quanto dura il suono, dai bassi agli acuti")) } footer: { Text(L("In secondi. Assorbimenti da tabelle pubblicate: i tuoi materiali possono essere un po' diversi, la misura li corregge.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func tint(_ i: Int) -> Binding<UInt32?> { Binding(get: { store.project.room.tints?[i] }, set: { v in store.edit("parete\(i)") { p in var t = p.room.tints ?? [:]; t[i] = v; p.room.tints = t.isEmpty ? nil : t } }) }
    private func wall(_ i: Int) -> Binding<Mat> { Binding(get: { let w = store.project.room.walls; return w.indices.contains(i) ? w[i] : .muro }, set: { v in store.edit { if $0.room.walls.indices.contains(i) { $0.room.walls[i] = v; $0.room.knock = true } } }) }
    private func apply(_ s: RoomShape) { store.selected = nil; store.edit { $0.reshape(s) } }
    private func side(_ x: Bool) -> Binding<Double> {
        Binding(get: { let b = store.project.room.bounds; return x ? b.x1 - b.x0 : b.y1 - b.y0 }, set: { v in store.edit(x ? "larghezza" : L("profondità")) { p in let b = p.room.bounds, k = min(15, max(1.5, v)) / (x ? b.x1 - b.x0 : b.y1 - b.y0); p.room.poly = p.room.poly.map { x ? Pt(x: b.x0 + ($0.x - b.x0) * k, y: $0.y) : Pt(x: $0.x, y: b.y0 + ($0.y - b.y0) * k) }; p.tidy() } })
    }
}
/// Tinte pronte più quella libera.
struct ColorRow: View {
    var label: String, start: UInt32
    @Binding var value: UInt32?
    private static let tints: [UInt32] = [0xFAF8F4, 0xE8E2D6, 0xDCE5DF, 0xD5DEE8, 0xE9D8D0, 0xB9C4B4, 0x8C9BAA, 0x5A5F66, 0xB98A5E, 0xC05A38, 0x6B4A34]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text(label); Spacer(); if value != nil { Button(L("Originale")) { value = nil }.font(.subheadline).buttonStyle(.borderless) }; ColorPicker(label, selection: Binding(get: { Color(uiColor: UIColor(hex: value ?? start)) }, set: { value = UIColor($0).hex }), supportsOpacity: false).labelsHidden() }
            HStack(spacing: 7) { ForEach(Self.tints, id: \.self) { t in Button { value = t } label: { Circle().fill(Color(uiColor: UIColor(hex: t))).stroke(value == t ? Theme.ink : Color.primary.opacity(0.15), lineWidth: value == t ? 3 : 1).frame(height: 26).frame(maxWidth: .infinity) }.buttonStyle(.plain) } }
        }
        .padding(.vertical, 4)
    }
}
/// Misure, altezza da terra e colore di un mobile.
struct FurniturePage: View {
    let id: UUID
    @Environment(Store.self) private var store
    private var index: Int? { store.project.room.furniture.firstIndex { $0.id == id } }
    var body: some View {
        if let k = index {
            let f = store.project.room.furniture[k], top = store.project.room.ceiling.high
            Page(title: f.kind.name) {
                if f.kind == .rack {
                    Section { MoreRow(title: L("Componi il rack"), detail: f.racks.filter { $0 != .vuoto }.map(\.name).joined(separator: ", "), icon: "cabinet") { store.openRack(id) } }
                }
                Section { row(L("Larghezza"), \.w, 0.2...6); if !f.kind.hung { row(L("Profondità"), \.d, 0.15...4) }; if ![.letto, .lettoDoppio, .divano, .tappeto].contains(f.kind) { row(f.kind == .lampada ? L("Quanto scende") : L("Altezza"), \.h, 0.2...max(0.3, top - 0.02)) } } footer: { if f.kind == .tv { Text(L("\(num(Project.inches(f.w), 0)) pollici")) } }
                if f.kind != .tappeto, f.kind != .lampada { Section { SliderRow(label: L("Da terra"), text: Units.turn("\(num(f.z * 100, 0)) cm"), value: value(\.z), range: 0...max(0.05, top - f.h), step: 0.01) } }
                if f.kind == .libreria {
                    Section { Stepper(L("Ripiani: \(f.shelves)"), value: whole(\.shelves), in: 1...10); Toggle(L("Vano grande in basso"), isOn: Binding(get: { f.low > 0 }, set: { on in set { $0.low = on ? max(0.4, store.project.subLook.h / 1000 + 0.05) : 0 } })); if f.low > 0 { SliderRow(label: L("Altezza del vano"), text: Units.turn("\(num(f.low * 100, 0)) cm"), value: value(\.low), range: 0.2...max(0.3, f.h - 0.3), step: 0.01) } } footer: { Text(L("Per il sub lascia 3 cm d'aria sopra e 2 ai lati: non deve toccare il mobile.")).font(.footnote).foregroundStyle(Theme.soft) }
                }
                if [.tappeto, .tavolo, .specchio].contains(f.kind) { Section { Toggle(f.kind == .tappeto ? L("Rotondo") : L("Tondo"), isOn: Binding(get: { f.round == true }, set: { on in withAnimation { set { $0.round = on ? true : nil; if on { let m = $0.kind == .specchio ? min($0.w, $0.h) : min($0.w, $0.d); $0.w = m; if $0.kind == .specchio { $0.h = m } else { $0.d = m } } } } })) } }
                PlushRows(id: id)
                if f.kind == .quadro { FaceRows(id: id) }
                if f.kind.painted { Section { ColorRow(label: L("Colore"), start: f.kind == .lampada || f.kind == .piantana || f.kind == .applique ? 0xF4EFE6 : f.kind == .termosifone ? 0xF6F6F4 : f.kind == .camino ? 0xEDEAE4 : f.kind == .quadro ? 0x2B2724 : 0xA66E43, value: Binding(get: { index.map { store.project.room.furniture[$0].color } ?? nil }, set: { c in set { $0.color = c } })) } }
                Section { Button(L("Ruota"), systemImage: "rotate.right") { withAnimation { store.edit { $0.spin(id); $0.tidy() } } }; if f.made == nil { Button(L("Duplica"), systemImage: "plus.square.on.square") { store.edit { p in let n = UUID(); p.add(f.kind, id: n); if let j = p.room.furniture.firstIndex(where: { $0.id == n }) { var c = f; c.id = n; c.x = p.room.furniture[j].x; c.y = p.room.furniture[j].y; c.turns = p.room.furniture[j].turns; p.room.furniture[j] = c }; p.tidy() } }; Button(L("Salva nei preferiti"), systemImage: kept(f) ? "star.fill" : "star") { withAnimation { store.keep(Favorite(name: title(f), role: .mobile, furniture: f)) } } }; Button(L("Elimina"), systemImage: "trash", role: .destructive) { store.selected = nil; if case .furniture = store.panel { store.panel = nil }; store.edit { $0.drop(furniture: id) } } }
            }
        } else { ContentUnavailableView(L("Mobile eliminato"), systemImage: "trash") }
    }
    private func title(_ f: Furniture) -> String { f.kind.name + " " + num(f.w * 100, 0) + " cm" }
    private func kept(_ f: Furniture) -> Bool { store.saved.contains { $0.role == .mobile && $0.name == title(f) } }
    private func set(_ f: @escaping (inout Furniture) -> Void) { store.edit("mobile") { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { f(&p.room.furniture[k]); p.tidy() } } }
    private func value(_ k: WritableKeyPath<Furniture, Double>) -> Binding<Double> { Binding(get: { index.map { store.project.room.furniture[$0][keyPath: k] } ?? 0 }, set: { v in set { $0[keyPath: k] = v } }) }
    private func whole(_ k: WritableKeyPath<Furniture, Int>) -> Binding<Int> { Binding(get: { index.map { store.project.room.furniture[$0][keyPath: k] } ?? 1 }, set: { v in set { $0[keyPath: k] = v } }) }
    private func row(_ t: String, _ k: WritableKeyPath<Furniture, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: "m", value: Binding(get: { value(k).wrappedValue }, set: { v in set { $0[keyPath: k] = min(r.upperBound, max(r.lowerBound, v)); if $0.kind == .tv, k == \.w { $0.h = $0.w * 0.577 } } }), range: r, quick: k == \.w ? widths : []) }
    /// Larghezze che si trovano davvero nei negozi.
    private var widths: [Double] { switch index.map({ store.project.room.furniture[$0].kind }) { case .letto: [0.8, 0.9, 1, 1.2]; case .lettoDoppio: [1.4, 1.6, 1.7, 1.8]; case .libreria: [0.4, 0.6, 0.8, 1.2]; case .armadio: [1, 1.5, 2, 2.5]; case .divano: [1.6, 1.9, 2.2, 2.6]; case .mobileTV: [1.2, 1.5, 1.8, 2.4]; case .scrivania, .tavolo: [1, 1.2, 1.4, 1.6]; case .tv: [0.95, 1.23, 1.44, 1.66]; default: [] } }
}
struct OpeningsPage: View {
    @Environment(Store.self) private var store
    @State private var made: UUID?
    var body: some View {
        let r = store.project.room
        PanelForm {
            Section { HStack(spacing: 10) { new(.porta, L("Porta"), "door.left.hand.closed"); new(.finestra, L("Finestra"), "window.vertical.closed"); new(.varco, L("Passaggio"), "rectangle.portrait") }.padding(.vertical, 6) } header: { Text(L("Tocca per aggiungere")) }
            if !r.openings.isEmpty {
                Section { ForEach(r.openings) { o in NavigationLink { OpeningEditor(id: o.id) } label: { LabeledContent(o.name) { Text(store.project.wallName(o.wall)) } } }.onDelete { s in store.edit { $0.room.openings.remove(atOffsets: s) } } } header: { Text(L("Nella stanza")) } footer: { Text(L("Una porta aperta fa uscire i bassi: le punte si abbassano, ma ne perdi un po'.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
        }.navigationDestination(item: $made) { OpeningEditor(id: $0) }
    }
    private func new(_ k: Opening.Kind, _ t: String, _ icon: String) -> some View {
        Button { let old = Set(store.project.room.openings.map(\.id)); add(k); made = store.project.room.openings.first { !old.contains($0.id) }?.id } label: { VStack(spacing: 6) { Image(systemName: icon).font(.title3).foregroundStyle(Theme.blue).frame(height: 30); Text(t).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity, minHeight: 78).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect) }.buttonStyle(.plain)
    }
    private func add(_ k: Opening.Kind) { store.edit { p in let w = k == .porta ? 0.8 : 1.2; func free(_ i: Int) -> Double { p.room.length(i) - p.room.openings.filter { $0.wall == i }.map(\.w).reduce(0, +) }; let i = p.room.poly.indices.max { free($0) < free($1) } ?? 0, l = p.room.length(i); let s = stride(from: w / 2 + 0.1, through: max(w / 2 + 0.1, l - w / 2), by: 0.1).first { v in !p.room.openings.contains { $0.wall == i && abs($0.s - v) < ($0.w + w) / 2 + 0.1 } } ?? l / 2; p.room.openings.append(Opening(kind: k, wall: i, s: s, w: w, h: k == .finestra ? 1.2 : 2.1, z: k == .finestra ? 0.9 : 0)); p.tidy() } }
}
struct OpeningEditor: View {
    let id: UUID
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let r = store.project.room
        if let k = r.openings.firstIndex(where: { $0.id == id }) {
            let o = r.openings[k], long = r.length(o.wall)
            Page(title: o.kind.name) {
                Section { Picker(L("Parete"), selection: bind(\.wall, 0)) { ForEach(r.poly.indices.filter { r.length($0) > 0.3 || $0 == o.wall }, id: \.self) { Text(store.project.wallName($0)).tag($0) } }.pickerStyle(.menu); SliderRow(label: L("Lungo la parete"), text: Units.turn("\(num(o.s, 2)) m"), value: bind(\.s, 0), range: o.w / 2...max(o.w / 2 + 0.05, long - o.w / 2), step: 0.01); if o.kind != .varco { Toggle(L("Aperta"), isOn: bind(\.open, true)) } } footer: { Text(L("Puoi anche toccare un muro nella stanza: ci va sopra.")).font(.footnote).foregroundStyle(Theme.soft) }
                Section { SliderRow(label: L("Larghezza"), text: Units.turn("\(num(o.w * 100, 0)) cm"), value: bind(\.w, 1), range: 0.4...max(0.5, min(5, long - 0.1)), step: 0.01); SliderRow(label: L("Altezza"), text: Units.turn("\(num(o.h * 100, 0)) cm"), value: bind(\.h, 1), range: 0.3...max(0.4, r.ceiling.high - o.z), step: 0.01); if o.kind == .finestra { SliderRow(label: L("Da terra"), text: Units.turn("\(num(o.z * 100, 0)) cm"), value: bind(\.z, 0), range: 0...max(0.05, r.ceiling.high - o.h), step: 0.01) } }
                if o.kind == .finestra {
                    Section { Picker(L("Tenda"), selection: bind(\.curtain, nil)) { Text(L("Nessuna")).tag(Curtain?.none); ForEach(Curtain.allCases) { Text($0.name).tag(Curtain?.some($0)) } }.pickerStyle(.segmented); if o.curtain != nil { Toggle(L("Chiusa"), isOn: bind(\.closed, true)); ColorRow(label: L("Colore"), start: 0xE6DFD3, value: bind(\.cloth, nil)) } } header: { Text(L("Tenda")) } footer: { Text(L("Da chiusa calma voci e alti che rimbalzano sul vetro. I bassi passano lo stesso.")).font(.footnote).foregroundStyle(Theme.soft) }
                }
                Section { Button(L("Elimina"), role: .destructive) { dismiss(); store.edit { $0.room.openings.removeAll { $0.id == id } } } }
            }.onAppear { store.hang = id }.onDisappear { if store.hang == id { store.hang = nil } }
        }
    }
    private func bind<V: Equatable>(_ p: WritableKeyPath<Opening, V>, _ none: V) -> Binding<V> { Binding(get: { store.project.room.openings.first { $0.id == id }?[keyPath: p] ?? none }, set: { v in store.edit(p) { if let k = $0.room.openings.firstIndex(where: { $0.id == id }) { $0.room.openings[k][keyPath: p] = v; $0.tidy() } } }) }
}
struct MatPicker: View {
    var label: String
    @Binding var mat: Mat
    var body: some View { Picker(label, selection: $mat) { ForEach(Mat.allCases) { Text($0.name).tag($0) } }.pickerStyle(.menu) }
}
struct WallPanel: View {
    let index: Int
    @Environment(Store.self) private var store
    var body: some View {
        let w = store.project.room.walls, now = w.indices.contains(index) ? w[index] : .muro
        PanelForm {
            Section { StuffRow(side: .wall(index)) }
            Section {
                ForEach(Mat.allCases) { m in
                    Button { store.edit { if $0.room.walls.indices.contains(index) { $0.room.walls[index] = m; $0.room.knock = true } } } label: {
                        HStack(spacing: 12) { RoundedRectangle(cornerRadius: Theme.small).fill(Color(uiColor: UIColor(hex: m.hex))).strokeBorder(.primary.opacity(0.12)).frame(width: 34, height: 34); Text(Ld(m.name)).foregroundStyle(Color.primary); Spacer(); if m == now { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) } }.contentShape(.rect)
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

/// Pianta con gli angoli da trascinare.
struct PlanEditor: View {
    @Environment(Store.self) private var store
    @State private var frozen: (Double, Double, Double, Double)?
    @State private var active: Int?
    var body: some View {
        GeometryReader { g in
            let W = Double(g.size.width), H = Double(g.size.height), r = store.project.room, b = frozen ?? (r.bounds.x0, r.bounds.y0, r.bounds.x1, r.bounds.y1), k: Double = min((W - 150) / (b.2 - b.0), (H - 56) / (b.3 - b.1)), ox: Double = (W - (b.2 - b.0) * k) / 2 - b.0 * k, oy: Double = (H - (b.3 - b.1) * k) / 2 - b.1 * k
            let at: (Pt) -> CGPoint = { CGPoint(x: ox + $0.x * k, y: oy + $0.y * k) }
            ZStack {
                Path { p in p.addLines(r.poly.map(at)); p.closeSubpath() }.fill(Theme.quiet.opacity(0.6))
                Path { p in p.addLines(r.poly.map(at)); p.closeSubpath() }.stroke(.primary.opacity(0.75), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                ForEach(r.poly.indices, id: \.self) { i in
                    let p = at(r.poly[i]), q = at(r.poly[r.next(i)]), m = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), l = max(1, hypot(q.x - p.x, q.y - p.y)), s = outward(r.poly), n = CGPoint(x: (q.y - p.y) / l * s, y: -(q.x - p.x) / l * s)
                    // I muri corti stanno più in fuori, così le scritte non si toccano.
                    if l > 26 { Text(Units.turn("\(num(r.length(i), 2)) m")).font((l < 60 ? Font.caption2 : .footnote).weight(.medium)).monospacedDigit().foregroundStyle(.secondary).position(x: m.x + n.x * 38, y: m.y + n.y * 17) }
                    if l > 70 { Button { split(i) } label: { Image(systemName: "plus.circle.fill").font(.body).foregroundStyle(Theme.onInk, Theme.touch).frame(width: 40, height: 40).contentShape(.rect) }.buttonStyle(.plain).position(m).accessibilityLabel(Text(L("Aggiungi un angolo sulla parete \(i + 1)"))) }
                }
                ForEach(r.poly.indices, id: \.self) { i in
                    Circle().fill(.white).stroke(Theme.touch, lineWidth: 3).frame(width: active == i ? 24 : min(18, max(11, near(i) * k * 0.55))).shadow(color: .black.opacity(0.15), radius: 3, y: 1).frame(width: 44, height: 44).contentShape(.circle)
                        .contextMenu { if r.poly.count > 3 { Button(L("Togli angolo"), systemImage: "trash", role: .destructive) { remove(i) } } }
                        .position(at(r.poly[i]))
                        .highPriorityGesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("pianta")).onChanged { v in
                            if frozen == nil { frozen = b; active = i }; let lx = Double(v.location.x), ly = Double(v.location.y); move(i, Pt(x: (lx - ox) / k, y: (ly - oy) / k))
                        }.onEnded { _ in withAnimation(.sala) { frozen = nil; active = nil }; store.edit("angolo") { $0.tidy() } })
                        .accessibilityLabel(Text(L("Angolo \(i + 1)")))
                }
            }
            .coordinateSpace(.named("pianta"))
        }
        .sensoryFeedback(.selection, trigger: active)
    }
    /// Distanza dall'angolo più vicino: i punti fitti si disegnano più piccoli.
    private func near(_ i: Int) -> Double { let p = store.project.room.poly; return p.indices.filter { $0 != i }.map { hypot(p[$0].x - p[i].x, p[$0].y - p[i].y) }.min() ?? 9 }
    private func outward(_ p: [Pt]) -> Double { p.indices.reduce(0.0) { let a = p[$1], b = p[($1 + 1) % p.count]; return $0 + a.x * b.y - b.x * a.y } > 0 ? 1 : -1 }
    /// Scatti di 5 cm e aggancio agli angoli vicini, così i muri restano dritti.
    private func move(_ i: Int, _ p: Pt) {
        let v = store.project.room.poly, n = v.count, near = [v[(i + n - 1) % n], v[(i + 1) % n]]; var q = Pt(x: (p.x * 20).rounded() / 20, y: (p.y * 20).rounded() / 20)
        for o in near { if abs(o.x - p.x) < 0.12 { q.x = o.x }; if abs(o.y - p.y) < 0.12 { q.y = o.y } }
        var w = v; w[i] = q; if q != v[i], Room.valid(w) { store.edit("angolo") { $0.room.poly = w } }
    }
    private func split(_ i: Int) { store.edit { p in let a = p.room.poly[i], b = p.room.poly[p.room.next(i)]; p.room.poly.insert(Pt(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), at: i + 1); p.room.walls.insert(p.room.walls[i], at: i + 1); let half = p.room.length(i); for k in p.room.panels.indices { if p.room.panels[k].wall > i { p.room.panels[k].wall += 1 } else if p.room.panels[k].wall == i, p.room.panels[k].kind != .trappola, p.room.panels[k].s > half { p.room.panels[k].wall += 1; p.room.panels[k].s -= half } }; for k in p.room.openings.indices { if p.room.openings[k].wall > i { p.room.openings[k].wall += 1 } else if p.room.openings[k].wall == i, p.room.openings[k].s > half { p.room.openings[k].wall += 1; p.room.openings[k].s -= half } }; p.tidy() } }
    private func remove(_ i: Int) { store.edit { p in var w = p.room.poly; w.remove(at: i); if Room.valid(w) { p.room.poly = w; p.room.walls.remove(at: i); p.room.panels.removeAll { $0.wall == i }; for k in p.room.openings.indices where p.room.openings[k].wall >= i && p.room.openings[k].wall > 0 { p.room.openings[k].wall -= 1 }; for k in p.room.panels.indices where p.room.panels[k].wall > i { p.room.panels[k].wall -= 1 }; p.tidy() } } }
}

struct FormatPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        Page(title: L("Surround")) {
            Section {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(Format.allCases) { f in
                        let on = f == p.shownFormat
                        Button { withAnimation { store.use(f) } } label: { VStack(spacing: 3) { Text(f.rawValue).font(.title3.weight(.semibold)).monospacedDigit(); Text(f.atmos ? "Atmos" : f.parts[0] <= 2 ? L("Musica") : L("Film")).font(.footnote).opacity(0.75) }.foregroundStyle(on ? Theme.onInk : Theme.ink).frame(maxWidth: .infinity, minHeight: 66).background(RoundedRectangle(cornerRadius: Theme.mid).fill(on ? Theme.blue : Theme.quiet)) }.buttonStyle(.plain)
                    }
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear)
            } footer: { Text(p.shownFormat.info + L(". Le casse vanno da sole al loro posto.")).font(.footnote).foregroundStyle(Theme.soft) }
            if p.format.parts[0] > 2 {
                Section {
                    Toggle(L("Centrale fantasma"), isOn: Binding(get: { p.phantom }, set: { v in withAnimation { store.edit { $0.phantom = v; $0.arrange() } } }))
                    if !p.phantom { Text(L("Attivala se non hai la centrale.")).font(.footnote).foregroundStyle(Theme.soft).listRowSeparator(.hidden, edges: .top) }
                    if !p.phantom { NavigationLink { CatalogView(title: L("Centrale"), list: Catalog.centres, current: p.surround.centre) { m in store.edit { $0.surround.centre = m; $0.tidy() } } } label: { LabeledContent(L("Centrale")) { Text(p.surround.centre?.label ?? L("Generica")).lineLimit(1) } } }
                    if p.format.parts[0] > 3 { NavigationLink { SurroundPage() } label: { LabeledContent(L("Surround")) { Text((p.surround.model?.label ?? L("Generiche")) + (p.surround.bipole ? L(", bipolari") : "")).lineLimit(1) } } }
                } footer: { Text(p.phantom ? L("Hai un \(p.formatName): le voci le fanno sinistra e destra. ") + (p.offCenter < 0.15 ? L("Sei al centro, funziona bene.") : L("Sei spostato di \(num(p.offCenter * 100, 0)) cm verso una cassa: le voci tireranno da quella parte.")) : "").font(.footnote).foregroundStyle(Theme.soft) }
            }
            if p.format.parts[0] > 2 {
                Section {
                    NavigationLink { FilmPage() } label: { IconRow(title: L("Guida film"), detail: L("Schermo e valori del sintoampli"), icon: "film") }
                    NavigationLink { FilmTestPage() } label: { IconRow(title: L("Prova un film"), detail: L("Un elicottero ti gira intorno"), icon: "play.circle") }
                }
            }
            if !p.extras.isEmpty {
                Section { ForEach(p.extras) { e in let ok = p.good(e); Button { store.selected = .extra(e.id) } label: { HStack { VStack(alignment: .leading, spacing: 1) { Text(e.ch.name).foregroundStyle(Color.primary); if !ok { Text(L("Ideale tra \(num(p.target(e.ch).lo, 0)) e \(num(p.target(e.ch).hi, 0))°")).font(.subheadline).foregroundStyle(Theme.soft) } }; Spacer(); Text("\(num(p.measured(e), 0))°").monospacedDigit().foregroundStyle(Theme.soft); Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(ok ? Theme.ink : Theme.ember) }.contentShape(.rect) }.buttonStyle(.plain) } } header: { Text(L("Angoli da dove ascolti")) } footer: { Text(L("Secondo le guide Dolby. In arancione quelli da ritoccare.")).font(.footnote).foregroundStyle(Theme.soft) }
                Section { Button(L("Rimetti agli angoli giusti"), systemImage: "arrow.triangle.2.circlepath") { withAnimation { store.edit { $0.arrange() } } } }
            }
        }
    }
}
struct SurroundPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let u = store.project.surround
        Page(title: L("Surround")) {
            Section {
                NavigationLink { CatalogView(title: L("Surround"), list: Catalog.speakers, current: u.model) { m in store.edit { $0.surround.model = m } } } label: { LabeledContent(L("Modello")) { Text(u.model?.label ?? L("Generiche")).lineLimit(1) } }
                if store.project.speaker != u.model { Button(L("Uguali alle casse davanti")) { store.edit { $0.surround.model = $0.speaker } } }
                if u.model != nil { Button(L("Torna alle generiche")) { store.edit { $0.surround.model = nil } } }
            } footer: { Text(L("Stessa marca e serie delle casse davanti: gli effetti che girano intorno non cambiano timbro.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                Picker(L("Montaggio"), selection: store.bind(\.surround.mount)) { ForEach(Surround.Mount.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                SliderRow(label: L("Sopra le orecchie"), text: Units.turn("\(num(u.raise * 100, 0)) cm"), value: Binding(get: { u.raise }, set: { v in store.edit("raise") { p in p.surround.raise = v; for k in p.extras.indices { p.extras[k].z = p.extraZ(p.extras[k]) } } }), range: 0...1, step: 0.05)
            } footer: { Text(store.project.format.atmos ? L("Con Atmos tienile all'altezza delle orecchie: in alto ci pensano le casse a soffitto.") : L("Un po' sopra le orecchie: chi hai accanto non le copre.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                Picker(L("Tipo"), selection: Binding(get: { u.bipole }, set: { v in withAnimation { store.edit { $0.surround.bipole = v; $0.arrange() } } })) { Text(L("Dirette")).tag(false); Text(L("Bipolari")).tag(true) }.pickerStyle(.segmented)
            } footer: { Text(u.bipole ? L("Suonano verso due lati: avvolgono di più e vanno bene se le hai molto vicine. Stanno di fianco, tra 90 e 110 gradi. Con Atmos sono sconsigliate.") : L("Puntano verso di te: effetti precisi. Vanno appena dietro, tra 110 e 120 gradi nel 5.1.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
}
struct FilmPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, front = p.speakers.isEmpty ? 2.5 : p.speakers.map { hypot($0.x - p.ear.x, $0.y - p.ear.y) }.reduce(0, +) / Double(p.speakers.count), d = p.screen?.meters ?? front
        Page(title: L("Guida film")) {
            Section {
                if let s = p.screen { LabeledContent(L("La tua TV"), value: L("\(num(s.inches, 0)) pollici a \(num(s.meters, 1)) m")); LabeledContent(L("Quanto riempie")) { Text("\(num(s.angle, 0))°").foregroundStyle(s.angle < 28 ? Theme.ember : Theme.ink) } }
                else { Button(L("Aggiungi la TV"), systemImage: "tv") { store.edit { $0.add(.tv) } } }
                LabeledContent(L("Da \(num(d, 1)) m ci starebbe"), value: L("\(num(Project.inches(Project.screenWidth(d, angle: 30)), 0))-\(num(Project.inches(Project.screenWidth(d, angle: 40)), 0)) pollici"))
            } header: { Text(L("Schermo")) } footer: { Text(L("Come al cinema: lo schermo dovrebbe riempire tra 30 e 40 gradi di quello che vedi.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                ForEach(p.setup) { c in LabeledContent(c.name) { Text((Units.feet ? "\(num(c.meters / 0.3048, 1)) ft" : "\(num(c.meters, 2)) m") + (c.id.hasPrefix("sub") ? "" : ", \(c.trim > 0 ? "+" : "")\(num(c.trim)) dB")).monospacedDigit() } }
                LabeledContent(L("Tutte le casse"), value: L("Piccola, \(num(p.filter.fc, 0)) Hz")); LabeledContent(L("Filtro LFE"), value: "120 Hz"); if p.phantom { LabeledContent(L("Centrale"), value: L("Nessuna")) }
                ShareLink(L("Condividi i valori"), item: text(p))
            } header: { Text(L("Da scrivere nel sintoampli")) } footer: { Text(L("Distanze misurate dall'app. I dB valgono con casse uguali: se sono diverse, controlla col fonometro.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                if p.phantom { tip("person.wave.2", L("Centrale su Nessuna"), L("Se lasci la centrale attiva nel sintoampli senza averla collegata, perdi le voci.")) }
                if p.phantom { tip("arrow.left.and.right", L("Siediti al centro"), L("Senza centrale le voci sembrano venire dallo schermo solo da lì. Se guardate in tanti, vale la pena aggiungerla.")) }
                tip("dial.medium", L("Porta tutto a 75 dB"), L("Col rumore di prova del sintoampli e un fonometro dove ti siedi, regola ogni cassa finché segnano uguale."))
                tip("speaker.wave.3", L("Casse su Piccola"), L("Anche quelle grandi: sotto \(num(p.filter.fc, 0)) Hz lavora il sub e le voci restano pulite."))
                tip("text.bubble", L("Voci basse?"), L("Alza la centrale\(p.phantom ? L(" fantasma, cioè sinistra e destra,") : "") di 2 o 3 dB, prima di alzare tutto il volume."))
                tip("moon", L("Di notte"), L("Accendi il controllo della dinamica (DRC o Night): botti più bassi, voci uguali."))
            } header: { Text(L("Consigli")) }
        }
    }
    private func tip(_ i: String, _ t: String, _ d: String) -> some View { HStack(alignment: .top, spacing: 13) { Image(systemName: i).foregroundStyle(Theme.ink).frame(width: 26); VStack(alignment: .leading, spacing: 2) { Text(t).fontWeight(.medium); Text(d).font(.subheadline).foregroundStyle(Theme.soft) } }.padding(.vertical, 2) }
    private func text(_ p: Project) -> String { "IMPIANTO \(p.formatName)\n" + p.setup.map { "\($0.name): \(num($0.meters, 2)) m" + ($0.id.hasPrefix("sub") ? "" : ", \(num($0.trim)) dB") }.joined(separator: "\n") + L("\nCasse: Piccola, taglio \(num(p.filter.fc, 0)) Hz\nLFE: 120 Hz") + (p.phantom ? L("\nCentrale: Nessuna") : "") }
}
struct AmpPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, v = p.ampVerdict
        Page(title: L("Amplificatore")) {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    if let m = p.amp.model, let i = Portrait.photo(m.full) { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity).frame(height: 150).accessibilityHidden(true) }
                    Text(p.amp.model == nil ? (p.speaker.active ? L("Non ti serve") : L("Che ampli hai?")) : p.ampVerdict?.title ?? "").font(.title3.weight(.bold)).tracking(-0.4).foregroundStyle(v == nil || v?.level == .good ? Theme.ink : Theme.ember)
                    if let v { ForEach(v.why, id: \.self) { Text($0).font(.body).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }; Text(L("Il timbro è gusto: quello non si calcola.")).font(.footnote).foregroundStyle(Theme.soft) } else { Text(p.ampSay).font(.body).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                }.padding(.vertical, 4)
            }
            Section { NavigationLink { AmpCatalog() } label: { IconRow(title: p.amp.model?.label ?? L("Scegli il tuo"), detail: p.amp.model == nil ? L("\(Amps.all.count) modelli") : L("\(p.amp.channels) canali da \(num(p.amp.watt, 0)) W"), icon: "amplifier") } }
            if let m = p.amp.model, p.speakers.count > 1, m.pairs || m.mono { Section { TwinPick().padding(.vertical, 4) } footer: { Text(L("Con uno per cassa ne compri due uguali: ognuno muove la sua, e il cavo è più corto.")).font(.footnote).foregroundStyle(Theme.soft) } }
            if p.amp.model != nil {
                Section { Picker(L("Dove sta"), selection: Binding(get: { p.amp.place ?? "" }, set: { v in withAnimation { store.edit { $0.amp.place = v.isEmpty ? nil : v } } })) { Text(L("Scegli tu")).tag(""); if p.ampInside { Text(L("Già nel mobile")).tag("mobile") }; ForEach(p.ampPlaces) { f in Text(f.name).tag(f.id) }; Text(L("Per terra")).tag("terra") } } footer: { Text(p.ampPlaces.isEmpty ? L("Su nessun mobile c'è posto: togli qualcosa o mettine uno più grande.") : L("Da solo lo metto sul mobile della TV, vicino alle casse.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
            if let q = p.lead { Section { LabeledContent(L("Sezione giusta"), value: "\(num(q.mm, q.mm < 3 ? 1 : 0)) mm²"); LabeledContent(L("Si perde nel cavo"), value: "\(num(q.loss, 2)) dB") } header: { Text(L("Cavo delle casse")) } footer: { Text(q.enough ? L("Rame, per \(num(q.metres, 1)) m e casse da \(num(q.ohm, 0)) Ω. Più grosso o più caro non si sente.") : L("È un cavo molto lungo: avvicina l'ampli alle casse.")).font(.footnote).foregroundStyle(Theme.soft) } }
            if let l = p.cable(0), let r = p.cable(1) { Section { LabeledContent(L("Cavo a sinistra"), value: Units.turn("\(num(l, 1)) m")); LabeledContent(L("Cavo a destra"), value: Units.turn("\(num(r, 1)) m")) } footer: { Text(L("Seguendo i muri, col margine già dentro. Prendili lunghi uguali: \(num(max(l, r), 1)) m per parte.")).font(.footnote).foregroundStyle(Theme.soft) } }
            Section {
                Picker(L("Le tue casse sono da"), selection: Binding(get: { p.amp.ohm }, set: { v in store.edit { q in q.amp.ohm = v; if let m = q.amp.model { q.amp.watt = m.watt(v) } } })) { Text("4 Ω").tag(4.0); Text("6 Ω").tag(6.0); Text("8 Ω").tag(8.0) }
                NumberRow(label: L("Sensibilità delle casse"), unit: "dB", value: store.number(\.sens, 75...110), digits: 1, range: 75...110)
            } footer: { Text(L("Li trovi dietro le casse o sulla scheda. Con 4 Ω controlla che l'ampli li accetti.")).font(.footnote).foregroundStyle(Theme.soft) }
            Details {
                Stepper(L("Canali: \(p.amp.channels)"), value: own(\.amp.channels), in: 1...16)
                NumberRow(label: L("Watt per canale"), unit: "W", value: Binding(get: { p.amp.watt }, set: { v in store.edit("watt") { $0.amp.watt = min(2000, max(1, v)); $0.amp.model = nil } }), digits: 0, range: 1...2000)
                Text(L("Conto fatto sulla cassa più lontana, a \(num(p.farthest, 1)) m. I sub attivi hanno il loro ampli.")).font(.footnote).foregroundStyle(Theme.soft)
            }
        }
    }
    /// Se scrivi i numeri a mano il modello non vale più.
    private func own(_ k: WritableKeyPath<Project, Int>) -> Binding<Int> { Binding(get: { store.project[keyPath: k] }, set: { v in store.edit { $0[keyPath: k] = v; $0.amp.model = nil } }) }
}
/// Gli ampli come le casse: foto, una scelta, un pulsante.
struct AmpCatalog: View {
    var done: (() -> Void)? = nil
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var fit = false
    @State private var chosen: String?
    var body: some View {
        let words = query.split(separator: " ").map(String.init), p = store.project, on = chosen ?? p.amp.model?.id
        let list = ((Amps.mine.map { [$0] } ?? []) + Amps.all).filter { m in words.allSatisfy { m.label.localizedCaseInsensitiveContains($0) } && (!fit || { var q = p; q.pick(m); return q.ampOK }()) }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Theme.soft); TextField(L("Marca o modello"), text: $query).font(.body).autocorrectionDisabled() }.padding(.horizontal, 14).frame(height: 50).overlay { RoundedRectangle(cornerRadius: Theme.mid).strokeBorder(Theme.soft.opacity(0.6), lineWidth: 1) }
                Toggle(L("Solo quelli che ti bastano"), isOn: $fit).font(.subheadline.weight(.semibold)).tint(Theme.touch)
                if list.isEmpty { Text(L("Non c'è. Scrivi i watt a mano nella pagina dell'ampli.")).foregroundStyle(Theme.soft) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 26) { ForEach(list) { m in cell(m, m.id == on) } }
                Text(L("Watt e misure indicativi. Il segno indica quelli ricontrollati sulla scheda. Le immagini sono disegni.")).font(.footnote).foregroundStyle(Theme.soft)
            }.padding(.horizontal, Theme.rim).padding(.top, 8).padding(.bottom, 20)
        }
        .onAppear { store.panelNeed = 0 }.background(Theme.form).navigationTitle(L("Amplificatori")).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { if let m = Amps.mine.flatMap({ $0.id == on ? $0 : nil }) ?? Amps.all.first(where: { $0.id == on }) { BigButton(title: L("È questo")) { store.edit { $0.pick(m) }; store.mark("ampli"); if let done { done() } else { dismiss() } }.fixedBar119() } }
    }
    /// Modelli che per ora usano il disegno di un fratello della stessa serie.
    private static let rough: Set<String> = ["Yamaha_A_S301", "Yamaha_A_S701", "Yamaha_A_S801", "Yamaha_RX_V4A", "Yamaha_RX_V6A", "Emotiva_BasX_A2", "Emotiva_BasX_A300", "Denon_AVR_X3800H", "Denon_AVC_X4800H"]
    private func cell(_ m: AmpModel, _ on: Bool) -> some View {
        Button { chosen = m.id; Rete.shared.want(Cotta.slug(m.full)) } label: {
            VStack(spacing: 4) {
                Group { if let i = Portrait.photo(m.full) { Image(uiImage: i).resizable().scaledToFit() } else { Image(systemName: "amplifier").font(.system(size: 40)).foregroundStyle(Theme.soft) } }.frame(height: 100).accessibilityHidden(true)
                HStack(spacing: 7) { if on { Circle().fill(Theme.touch).frame(width: 9, height: 9) }; Text(Ld(m.name)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7) }
                Text(Ld(m.brand)).font(.footnote).foregroundStyle(Theme.soft)
                if Self.rough.contains(Cotta.slug(m.full)) { Text(L("Forma indicativa")).font(.footnote).foregroundStyle(Theme.soft) }
                HStack(spacing: 4) { Text("\(m.channels) × \(num(m.w8, 0)) W"); if m.seen { Image(systemName: "checkmark.seal").accessibilityLabel(Text(L("Dati controllati"))) } }.font(.footnote).foregroundStyle(Theme.soft)
            }.frame(maxWidth: .infinity).contentShape(.rect)
        }.buttonStyle(.plain)
    }
}
struct SpeakersPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, kept = store.saved.contains { $0.role == .cassa && $0.name == p.speaker.full }
        Page(title: L("Casse")) {
            Section {
                Picker(L("Finitura"), selection: store.bind(\.speakerFinish)) { ForEach(Finish.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
            }
            Section { if let f = p.support(.speaker(0)) { LabeledContent(L("Appoggiate su"), value: f.kind.name.lowercased()) } else { NumberRow(label: L("Altezza da terra"), unit: "m", value: store.number(\.speakerZ, 0...2.5), range: 0...2.5) }; NumberRow(label: L("Altezza delle tue orecchie"), unit: "m", value: store.number(\.earZ, 0.4...2.2), range: 0.4...2.2) }
            if p.speakers.count == 2 { Section { Toggle(L("Incassate nel muro"), isOn: Binding(get: { store.project.flush == true }, set: { v in store.edit { $0.embed(v) } })) } footer: { Text(L("Come negli studi: a filo della parete, rivolte verso di te. Quella parete non fa più rimbalzi.")) } }
            if p.speaker.form != "b" { Section { Toggle(L("Ne ho una sola"), isOn: Binding(get: { p.speakers.count == 1 }, set: { on in withAnimation { store.edit { $0.single(on) } } })) } }
            Section { if p.speakers.count == 2 { Button(L("Siediti alla distanza giusta"), systemImage: "triangle") { triangle() } }; NavigationLink { DuelPage() } label: { Label(L("Confronta con un altro modello"), systemImage: "arrow.left.arrow.right") } }
            Details {
                if p.speakers.count == 2 { LabeledContent(L("Tra le casse"), value: Units.turn("\(num(d(p.speakers[0], p.speakers[1]), 2)) m")); LabeledContent(L("Tu e la sinistra"), value: Units.turn("\(num(d(p.speakers[0], p.ear), 2)) m")); LabeledContent(L("Tu e la destra"), value: Units.turn("\(num(d(p.speakers[1], p.ear), 2)) m")) }; LabeledContent(L("Scendono fino a"), value: "\(num(p.speaker.f3 * p.low, 0)) Hz")
                NavigationLink(L("Non c'è il tuo modello? Scrivi le misure")) { FreeSize(sub: false).onDisappear { store.mark("casse") } }
                Button(kept ? L("Nei preferiti") : L("Salva nei preferiti"), systemImage: kept ? "star.fill" : "star") { withAnimation { store.keep(Favorite(name: p.speaker.full, role: .cassa, speaker: p.speaker, finish: p.speakerFinish)) } }
            }
        }
    }
    private func d(_ a: Pt, _ b: Pt) -> Double { hypot(a.x - b.x, a.y - b.y) }
    private func triangle() { store.edit { p in let a = p.speakers[0], b = p.speakers[1], mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2, h = 3.0.squareRoot() / 2, ax = -(b.y - a.y) * h, ay = (b.x - a.x) * h, u = Pt(x: mx + ax, y: my + ay), v = Pt(x: mx - ax, y: my - ay); p.ear = p.placed(.ear, d(u, p.ear) < d(v, p.ear) ? u : v) } }
}
/// Le tue casse, riconosciute a occhio: foto grandi, una scelta, un pulsante.
/// Dice al conto in corso di fermarsi, quando chiudi la pagina.
final class Halted: @unchecked Sendable { var on = false }
struct CatalogView: View {
    let title: String, list: [SpeakerModel], current: SpeakerModel?
    let pick: (SpeakerModel) -> Void
    var role: Favorite.Role?
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var brand: String?
    @State private var chosen: String?
    /// Il voto che avresti con ogni modello nella tua stanza.
    @State private var votes: [String: Int] = [:]
    private var rows: Bool { store.nuova }
    private var judged: Bool { rows && role == .cassa && store.project.ask == nil && store.project.car == nil && !store.visiting }
    var body: some View {
        let shown = found, on = chosen ?? current?.id
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.soft); TextField(L("Marca o modello"), text: $query).font(.body).autocorrectionDisabled()
                    if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).frame(width: 36, height: 36).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Cancella"))) }
                }.padding(.horizontal, 14).frame(height: 50).overlay { RoundedRectangle(cornerRadius: Theme.mid).strokeBorder(Theme.soft.opacity(0.6), lineWidth: 1) }
                ScrollViewReader { q in
                    ScrollView(.horizontal) { HStack(spacing: 8) { chip(L("Tutte"), nil); ForEach(brands, id: \.self) { chip($0, $0) } }.padding(.horizontal, Theme.rim) }.scrollIndicators(.hidden).padding(.horizontal, -Theme.rim)
                        .onAppear { if let b = brand { q.scrollTo(b, anchor: .center) } }
                }
                if query.isEmpty, brand == nil, let r = role { mine(r) }
                if shown.isEmpty { Text(L("Non c'è. Scegline una simile, poi correggi le misure nella sua pagina.")).foregroundStyle(Theme.soft) }
                if judged { Text(L("Il voto è quello che avresti nella tua stanza, senza spostare niente.")).font(.subheadline).foregroundStyle(Theme.soft).padding(.bottom, -8) }
                if rows { LazyVStack(spacing: 0) { ForEach(shown) { m in line(m, m.id == on) } }.padding(.horizontal, 14).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous)) } else { LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 26) { ForEach(shown) { m in cell(m, m.id == on) } } }
                Text(L("Il segno indica le misure ricontrollate sulla scheda. Le immagini sono disegni, non foto del prodotto.")).font(.footnote).foregroundStyle(Theme.soft)
                Shelf()
            }.padding(.horizontal, Theme.rim).padding(.top, 8).padding(.bottom, 20)
        }
        .task { await judge() }
        .onAppear { store.panelNeed = 0 }.background(Theme.form).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { if let m = list.first(where: { $0.id == on }) { BigButton(title: role == .sub ? L("È questo") : L("Sono queste")) { pick(m); dismiss() }.fixedBar119() } }
    }
    private func judge() async {
        guard judged, votes.isEmpty else { return }; let p = store.project, l = list, flag = Halted()
        await withTaskCancellationHandler {
            for await some in AsyncStream<[String: Int]> { c in DispatchQueue.global(qos: .utility).async { p.votes(l, stop: { flag.on }) { c.yield($0) }; c.finish() } } { votes.merge(some) { $1 } }
        } onCancel: { flag.on = true }
    }
    /// Un modello in una riga: com'è fatto, quanto è grande e il voto nella tua stanza.
    private func line(_ m: SpeakerModel, _ on: Bool) -> some View {
        let mine = m.id == current?.id, now = store.score?.total, v = mine ? now : votes[m.id]
        return Button { withAnimation(.snappy(duration: 0.2)) { chosen = m.id }; Rete.shared.want(Cotta.slug(m)) } label: {
            HStack(spacing: 13) {
                Portrait(m: m).frame(width: 62, height: 72)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Ld(m.name)).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(Ld(m.brand)).font(.subheadline).foregroundStyle(Theme.soft)
                    HStack(spacing: 4) { Text(Units.turn("\(num(m.h / 10, 0)) × \(num(m.w / 10, 0)) × \(num(m.d / 10, 0)) cm")); if m.seen == true { Image(systemName: "checkmark.seal").accessibilityLabel(Text(L("Misure controllate"))) } }.font(.footnote).foregroundStyle(Theme.soft)
                }
                Spacer(minLength: 4)
                if judged {
                    if let v { VStack(alignment: .trailing, spacing: 0) { Text("\(v)").font(.title3.weight(.bold)).foregroundStyle(Theme.ink); if mine { Text(L("adesso")).font(.footnote).foregroundStyle(Theme.soft) } else if let now, v != now { Text(v > now ? "+\(v - now)" : "−\(now - v)").font(.footnote.weight(.semibold)).foregroundStyle(v > now ? Theme.good : Theme.soft) } }.monospacedDigit().transition(.opacity) } else { ProgressView().controlSize(.small) }
                }
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Theme.ink : Theme.line)
            }.padding(.vertical, 8).contentShape(.rect).overlay(alignment: .bottom) { Theme.line.opacity(0.7).frame(height: 1).padding(.leading, 75) }
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
    private func cell(_ m: SpeakerModel, _ on: Bool) -> some View {
        Button { chosen = m.id; Rete.shared.want(Cotta.slug(m)) } label: {
            VStack(spacing: 4) {
                Portrait(m: m).frame(height: 150)
                HStack(spacing: 7) { if on { Circle().fill(Theme.touch).frame(width: 9, height: 9) }; Text(Ld(m.name)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7) }
                Text(Ld(m.brand)).font(.footnote).foregroundStyle(Theme.soft)
                HStack(spacing: 4) { Text(Units.turn("\(num(m.h / 10, 0)) × \(num(m.w / 10, 0)) × \(num(m.d / 10, 0)) cm")); if m.seen == true { Image(systemName: "checkmark.seal").accessibilityLabel(Text(L("Misure controllate"))) } }.font(.footnote).foregroundStyle(Theme.soft)
            }.frame(maxWidth: .infinity).contentShape(.rect)
        }.buttonStyle(.plain)
    }
    private func chip(_ t: String, _ b: String?) -> some View {
        let on = brand == b
        return Button { withAnimation(.sala) { brand = b } } label: { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(on ? Theme.onInk : Theme.ink).padding(.horizontal, 15).frame(height: 38).background(Capsule().fill(on ? Theme.touch : Theme.quiet)).contentShape(.capsule) }.buttonStyle(.plain).id(t).accessibilityAddTraits(on ? .isSelected : [])
    }
    /// Prima le marche di cui abbiamo più modelli.
    private var brands: [String] { let n = Dictionary(grouping: list, by: \.brand).mapValues(\.count); return n.keys.filter { $0 != "Generica" }.sorted { n[$0]! != n[$1]! ? n[$0]! > n[$1]! : $0.lowercased() < $1.lowercased() } + (n["Generica"] == nil ? [] : ["Generica"]) }
    /// Basta che ci siano tutte le parole, in qualsiasi ordine. Quella di adesso sta davanti.
    private var found: [SpeakerModel] {
        let w = query.split(separator: " ").map(String.init), r = list.filter { m in (brand == nil || m.brand == brand) && w.allSatisfy { m.label.localizedCaseInsensitiveContains($0) } }
        guard query.isEmpty, brand == nil else { return r }
        // Senza cercare niente si parte dai modelli più comuni, quelli già dentro l'app.
        let near = r.filter { Cotta.common($0) }, ids = Set(near.map(\.id)); var o = near + r.filter { !ids.contains($0.id) }; guard let c = current, let k = o.firstIndex(where: { $0.id == c.id }) else { return o }; o.insert(o.remove(at: k), at: 0); return o
    }
    @ViewBuilder private func mine(_ r: Favorite.Role) -> some View {
        let list = store.saved.filter { $0.role == r }
        if !list.isEmpty { VStack(alignment: .leading, spacing: 0) { Text(L("I tuoi preferiti")).font(.subheadline.weight(.semibold)); ForEach(list) { f in Button { store.place(f); dismiss() } label: { HStack { Label(f.name, systemImage: "star"); Spacer() }.frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain) } } }
    }
}
/// I modelli 3D che non stanno nell'app: arrivano da soli quando li scegli, oppure tutti insieme.
struct Shelf: View {
    private var r: Rete { .shared }
    var body: some View {
        if r.missing > 0 {
            VStack(alignment: .leading, spacing: 8) {
                Text(r.stuck ? L("Non riesco a scaricare i modelli 3D. Controlla la connessione.") : L("I modelli 3D meno comuni si scaricano quando li scegli e poi restano sul telefono.")).font(.footnote).foregroundStyle(Theme.soft)
                Button { r.all() } label: { Text(r.left.map { L("Ne mancano \($0). Ferma") } ?? L("Scarica tutti (\(num(r.weight, 0)) MB)")).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink).frame(minHeight: 40).contentShape(.rect) }.buttonStyle(.plain)
            }
        }
    }
}
/// L'immagine calcolata del modello. Se manca resta il disegno dalle misure.
struct Portrait: View {
    let m: SpeakerModel
    var body: some View { if let i = Portrait.image(m) { Image(uiImage: i).resizable().scaledToFit().accessibilityHidden(true) } else { Front(m: m).padding(.vertical, 14).padding(.horizontal, 30) } }
    private static let kept = NSCache<NSString, UIImage>()
    static func file(_ full: String) -> String { full.unicodeScalars.reduce(into: "") { o, c in if c.isASCII, CharacterSet.alphanumerics.contains(c) { o.unicodeScalars.append(c) } else if o.last != "_" { o += "_" } }.trimmingCharacters(in: CharacterSet(charactersIn: "_")) }
    private static func image(_ m: SpeakerModel) -> UIImage? { photo(m.full) }
    static func photo(_ full: String) -> UIImage? {
        let n = file(full); if let i = kept.object(forKey: n as NSString) { return i }
        guard let u = Bundle.main.url(forResource: n, withExtension: "webp"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) else { return Cotta.photo(n) }; kept.setObject(i, forKey: n as NSString); return i
    }
}
/// Il frontale in piccolo, disegnato dalle misure: così riconosci la tua a colpo d'occhio.
struct Front: View {
    let m: SpeakerModel
    var body: some View {
        Canvas { x, s in
            let k: Double = min(Double(s.width) / m.w, Double(s.height) / m.h), W: Double = m.w * k, H: Double = m.h * k, x0: Double = (Double(s.width) - W) / 2, y0: Double = Double(s.height) - H, look = Brand.of(m), dress = Dress(m), corner: Double = dress.shape == .sfera ? min(W, H) / 2 : dress.rounded ? min(W, H) * 0.3 : dress.shape == .smusso ? 5 : 2.5
            x.fill(Path(roundedRect: CGRect(x: x0, y: y0, width: W, height: H), cornerRadius: corner), with: .color(Color(uiColor: UIColor(hex: dress.cheeks ? dress.side : dress.flat))))
            if dress.cheeks { x.fill(Path(CGRect(x: x0 + W * 0.1, y: y0, width: W * 0.8, height: H)), with: .color(Color(uiColor: UIColor(hex: dress.flat)))) }
            if dress.grille != nil { return }
            for c in m.cones {
                let cx: Double = x0 + (c.x ?? 0.5) * W, cy: Double = y0 + (1 - c.y) * H
                if c.kind == .panel { x.fill(Path(CGRect(x: x0 + W * 0.1, y: y0 + H * 0.06, width: W * 0.8, height: H * 0.86)), with: .color(Color(uiColor: UIColor(hex: 0x8A8780)))); continue }
                let r: Double = max(1.1, c.mm * k / 2), small = c.mm < 40 || c.kind == .dome
                let box = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
                x.fill(Path(ellipseIn: box), with: .color(Color(uiColor: UIColor(hex: small ? 0xC5CAD1 : look.cone))))
                if !small { let q: Double = r * 0.34; x.fill(Path(ellipseIn: CGRect(x: cx - q, y: cy - q, width: q * 2, height: q * 2)), with: .color(Color(uiColor: UIColor(hex: c.kind == .coax ? 0xD8DCE1 : 0x1B1C1F)))) }
            }
        }.accessibilityHidden(true)
    }
}
/// La scheda di una cassa: si apre toccandola nella stanza.
struct FreeSize: View {
    let sub: Bool
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { row(L("Altezza"), \.h, 100...1800); row(L("Larghezza"), \.w, 80...800); row(L("Profondità"), \.d, 80...900) } header: { Text(L("Misure")) }
            Section { NumberRow(label: L("Scende fino a"), unit: "Hz", value: Binding(get: { store.project.speaker.f3 }, set: { v in store.edit("f3") { $0.speaker = custom($0.speaker); $0.speaker.f3 = min(150, max(15, v)) } }), digits: 0, range: 15...150) } footer: { Text(L("È il numero più basso della risposta in frequenza scritta sulla scheda della cassa.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .navigationTitle(L("Dimensioni libere")).navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ t: String, _ k: WritableKeyPath<SpeakerModel, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: "cm", value: Binding(get: { store.project.speaker[keyPath: k] / 10 }, set: { v in store.edit(k) { $0.speaker = custom($0.speaker); $0.speaker[keyPath: k] = min(r.upperBound, max(r.lowerBound, v * 10)); $0.tidy() } }), digits: 1, range: r.lowerBound / 10...r.upperBound / 10) }
    private func custom(_ m: SpeakerModel) -> SpeakerModel { var q = m; q.brand = ""; q.name = L("Su misura"); return q }
}

struct SubPage: View {
    @Environment(Store.self) private var store
    @State private var shown = true
    var body: some View {
        let p = store.project
        Page(title: L("Sub")) {
            // Un comando solo: aprendo la pagina il pavimento mostra già dove suona meglio, il pulsante ci mette il sub.
            Section { Text(store.note ?? (p.subs.isEmpty ? L("Sceglie posto, livello e ritardo per dove ascolti.") : L("Verde è dove il sub suona meglio per te."))).font(.subheadline).foregroundStyle(Theme.soft) }
            Section {
                Stepper(L("Quanti: \(p.subs.count)"), value: Binding(get: { store.project.subs.count }, set: setCount), in: 0...4)
                if !p.subs.isEmpty { kind(p) }
            }
            if !p.subs.isEmpty {
                Details { Toggle(L("Colora il pavimento"), isOn: Binding(get: { store.heat != nil }, set: { on in shown = on; store.toggleHeat() })).disabled(store.solution == nil); tuning; keep(p) }
            }
        }.foot { MainButton(title: p.subs.isEmpty ? L("Aggiungi un sub al posto giusto") : L("Trova il posto migliore"), icon: "wand.and.sparkles") { withAnimation { store.optimize() } }.disabled(store.solution == nil) }
        .task(id: "\(store.solution == nil) \(p0)") { try? await Task.sleep(for: .milliseconds(450)); if !Task.isCancelled, shown, store.heat == nil, store.solution != nil, !store.project.subs.isEmpty { store.toggleHeat() } }
        .onDisappear { store.clearHeat() }
    }
    /// Cambia quando il sub si sposta o se ne aggiunge uno: allora i colori si rifanno.
    private var p0: String { store.project.subs.map { "\($0.x) \($0.y)" }.joined(separator: " ") }
    @ViewBuilder private func kind(_ p: Project) -> some View {
        Picker(L("Tipo"), selection: Binding(get: { p.subModel == nil }, set: { own in store.edit { $0.subModel = own ? nil : Catalog.subs[0]; $0.tidy() } })) { Text(L("Già pronto")).tag(false); Text(L("Lo costruisco")).tag(true) }.pickerStyle(.segmented)
        if let m = p.subModel { NavigationLink { CatalogView(title: L("Modelli"), list: Catalog.subs, current: m) { n in store.edit { $0.subModel = n; $0.tidy() } } } label: { LabeledContent(L("Modello")) { Text(m.label).lineLimit(1) } } } else { Button(L("Apri in Costruisci"), systemImage: "hammer") { store.openShop(.sub) } }
        Picker(L("Finitura"), selection: store.bind(\.subFinish)) { ForEach(Finish.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
    }
    @ViewBuilder private func keep(_ p: Project) -> some View {
        let f = Favorite(name: p.subModel?.full ?? L("Il mio sub da ") + num(p.box.litres, 0) + L(" litri"), role: .sub, speaker: p.subModel, finish: p.subFinish, box: p.subModel == nil ? p.box : nil, woofer: p.subModel == nil ? p.woofer : nil), on = store.saved.contains { $0.role == .sub && $0.name == f.name }
        Button(on ? L("Nei preferiti") : L("Salva nei preferiti"), systemImage: on ? "star.fill" : "star") { withAnimation { store.keep(f) } }
    }
    @ViewBuilder private var tuning: some View {
        let f = store.project.filter
        Toggle(L("Dividi i bassi tra sub e casse"), isOn: store.bind(\.filter.on))
        if f.on { SliderRow(label: L("Taglio"), text: "\(num(f.fc, 0)) Hz", value: store.bind(\.filter.fc), range: 40...160, step: 5); Picker(L("Pendenza"), selection: store.bind(\.filter.slope)) { ForEach(Slope.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented) }
        SliderRow(label: L("Livello"), text: "\(num(f.gain)) dB", value: store.bind(\.filter.gain), range: -15...15, step: 0.5); SliderRow(label: L("Ritardo"), text: "\(num(f.delay, 2)) ms", value: store.bind(\.filter.delay), range: 0...25, step: 0.25); Toggle(L("Fase invertita"), isOn: store.bind(\.filter.invert))
        Button(L("Allinea senza spostarlo"), systemImage: "wand.and.sparkles") { withAnimation { store.align() } }.disabled(store.solution == nil)
    }
    private func setCount(_ n: Int) { store.selected = nil; store.edit { p in while p.subs.count > n { p.subs.removeLast() }; let b = p.room.bounds, c = [Pt(x: b.x1, y: b.y0), Pt(x: b.x0, y: b.y1), Pt(x: b.x1, y: b.y1), Pt(x: b.x0, y: b.y0)]; while p.subs.count < n { let q = c[p.subs.count % 4]; p.subs.append(Sub(x: q.x, y: q.y)) }; p.tidy() } }
}
struct WooferPanel: View {
    let key: WritableKeyPath<Project, Woofer>
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { TextField(L("Nome"), text: store.bind(key.appending(path: \.name))) }
            Section {
                NumberRow(label: "Fs", unit: "Hz", value: store.number(key.appending(path: \.fs), 5...200), digits: 1, range: 5...200); NumberRow(label: "Qts", unit: "", value: store.number(key.appending(path: \.qts), 0.1...2), range: 0.1...2); NumberRow(label: "Qes", unit: "", value: store.number(key.appending(path: \.qes), 0.1...3), range: 0.1...3); NumberRow(label: "Vas", unit: "l", value: store.number(key.appending(path: \.vas), 1...1000), digits: 1, range: 1...1000)
                NumberRow(label: "Re", unit: "Ω", value: store.number(key.appending(path: \.re), 0.5...20), range: 0.5...20); NumberRow(label: "Sd", unit: "cm²", value: store.number(key.appending(path: \.sd), 20...2500), digits: 1, range: 20...2500); NumberRow(label: "Xmax", unit: "mm", value: store.number(key.appending(path: \.xmax), 1...60), digits: 1, range: 1...60)
            } header: { Text(L("Parametri")) } footer: { Text(L("Sono i parametri di Thiele e Small, li trovi sulla scheda dell'altoparlante.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .navigationTitle(L("Altoparlante")).navigationBarTitleDisplayMode(.inline)
    }
}

/// Usa le misure per avvicinare il calcolo alla stanza vera.
struct LearnSection: View {
    @Environment(Store.self) private var store
    private var tuned: Bool { store.project.room.damp != 1 || store.project.low != 1 || store.project.room.extra != nil }
    var body: some View {
        Section {
            if let v = store.learning { VStack(alignment: .leading, spacing: 10) { Text(L("Confronto calcolo e realtà")); ProgressView(value: v) }.padding(.vertical, 4) } else { MainButton(title: tuned ? L("Impara di nuovo") : L("Impara dalla mia stanza"), icon: "brain") { store.learn() } }
        } header: { Text(L("Rendi veri i consigli")) } footer: { Text(L("Sala corregge muri e casse finché il calcolo somiglia alla tua misura. Cambiano i consigli, non il suono.")).font(.footnote).foregroundStyle(Theme.soft) }
        if store.learned != nil || tuned {
            Section {
                if let t = store.learned { Text(t).foregroundStyle(tuned ? Theme.ink : Theme.ember) }
                if tuned { Button(L("Cosa mi conviene fare"), systemImage: "arrow.right.circle.fill") { store.go(.better); store.compare() }.fontWeight(.semibold); values }
            } footer: { Text(note).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    /// I materiali che la misura ha corretto: da quanto a quanto assorbono.
    private func soaks(_ r: Room) -> [(name: String, text: String)] {
        let all: [Mat] = Array(Set(r.walls + [r.floor, r.top])).sorted { (a: Mat, b: Mat) -> Bool in a.rawValue < b.rawValue }; var out: [(name: String, text: String)] = []
        for m in all { let was: Double = m.alpha, now: Double = m.soaked(r.damp); if abs(now - was) > 0.004 { out.append((m.name, L("dal \(num(was * 100, 0))% al \(num(now * 100, 0))%"))) } }
        return out
    }
    @ViewBuilder private var values: some View {
        let p = store.project, walls: String = p.room.damp > 1.2 ? L("più del previsto") : L("come previsto"), low: String = num(p.speaker.f3 * p.low, 0) + L(" Hz, dichiarati ") + num(p.speaker.f3, 0)
        LabeledContent(L("I tuoi muri assorbono"), value: walls)
        ForEach(soaks(p.room), id: \.name) { q in LabeledContent(q.name, value: q.text) }
         LabeledContent(L("Le casse scendono a"), value: low); Button(L("Torna ai valori da manuale")) { store.unlearn() }
    }
    private var note: String { store.takes.count == 1 ? L("Hai misurato un punto. Il prossimo fallo dove ti siedi davvero: sposta te nella stanza, metti lì il microfono e rifai.") : L("Hai misurato \(store.takes.count) punti della stanza.") }
}
struct MeasurePanel: View {
    @Environment(Store.self) private var store
    @State private var meter = Meter()
    @State private var remote = false
    // Solo per le foto di controllo: apre subito una delle due pagine.
    @State private var spots = CommandLine.arguments.contains("punti")
    @State private var audit = CommandLine.arguments.contains("verifica")
    var body: some View {
        Page(title: L("Misura la stanza")) {
            if case .running(let v) = meter.phase {
                Section {
                    VStack(alignment:.leading,spacing:16) {
                        Label(L("Ascolto la stanza, resta in silenzio"),systemImage:"waveform").font(.headline)
                        ProgressView(value:v)
                        Button(L("Interrompi"),role:.cancel) { meter.cancel() }
                    }.padding(.vertical,12)
                }
            } else {
                if case .failed(let t) = meter.phase { Section { Label(t, systemImage:"exclamationmark.triangle.fill").foregroundStyle(Theme.near) } }
                Section(L("Da dove vuoi partire?")) {
                    NavigationLink { MeasureGuide() } label: {
                        IconRow(title:L("Misura passo passo"),detail:L("Tre registrazioni guidate"),icon:"mic.fill")
                    }
                    NavigationLink { TrialPage().cleanBar119() } label: {
                        IconRow(title:L("Misura in più punti"),detail:L("Confronta 3 o 6 misure nella stanza"),icon:"point.3.connected.trianglepath.dotted")
                    }
                }
                Section {
                    Button(L("Una sola, veloce"),systemImage:"bolt") { meter.start(play:true) }
                } footer: { Text(L("Collega questo dispositivo all'impianto e tienilo dove tieni la testa. Volume medio, tutti zitti per 10 secondi.")) }
            if store.measured != nil { Section { CurveView(full: true) } }
                Section(L("Dopo la misura")) {
                NavigationLink { RoomAuditPage() } label: { IconRow(title: L("Verifica acustica"), detail: L("Echi, note della stanza, materiali"), icon: "waveform.path.ecg") }
                NavigationLink { DiaryPage() } label: { IconRow(title: L("Storia della stanza"), detail: store.diary.isEmpty ? L("Mosse e misure, giorno per giorno") : L("\(store.diary.count) momenti"), icon: "clock.arrow.circlepath") }
                }
                Section {
                    NavigationLink { PanelForm { MicSection(); ProofSection(); if store.takes.contains(where: { $0.holds(store.project) }) { LearnSection() } }.navigationTitle(L("Microfono e taratura")).cleanBar119() } label: {
                        Label(L("Microfono e taratura"),systemImage:"slider.horizontal.3")
                    }
                }
            Section {
                DisclosureGroup(L("Non arriva il cavo?"), isExpanded: $remote) {
                    Text(L("Manda il suono al PC o a un altro telefono collegato all'impianto. Poi tocca Ascolta e fallo partire subito.")).foregroundStyle(Theme.soft)
                    if let u = Meter.file() { ShareLink(L("1. Manda il suono"), item: u) }; Button(L("2. Ascolta per 20 secondi"), systemImage: "ear") { meter.start(play: false) }.disabled(meter.running)
                }
            }
            if store.measured != nil { Section { Button(L("Cancella questa misura"), role: .destructive) { store.forget(); meter.phase = .idle } } }
            }
        }
        .navigationDestination(isPresented: $spots) { TrialPage().cleanBar119() }.navigationDestination(isPresented: $audit) { RoomAuditPage() }
        .sensoryFeedback(.success, trigger: meter.phase == .done).onDisappear { meter.cancel() }
    }
}

struct CrossoverForm: View {
    @Environment(Store.self) private var store
    private var part: String? { store.part }
    var body: some View { form(store.project.passive).navigationTitle(L("Crossover")).navigationBarTitleDisplayMode(.inline).onAppear { store.board = true }.onDisappear { store.board = false; store.part = nil } }
    private func form(_ p: Passive) -> some View {
        ScrollViewReader { proxy in
            PanelForm {
                Section { FilterCurve(passive: p).frame(height: 150) } footer: { Text(L("Blu il woofer, arancio il tweeter.")).font(.footnote).foregroundStyle(Theme.soft) }
                Section {
                    NumberRow(label: L("Taglio"), unit: "Hz", value: store.number(\.passive.fc, 300...8000), digits: 0, range: 300...8000, quick: [2000, 2500, 3000, 3500])
                    Picker(L("Pendenza"), selection: store.bind(\.passive.slope)) { ForEach(Slope.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                    Picker(L("Altoparlanti"), selection: store.bind(\.passive.ohm)) { Text("4 Ω").tag(4.0); Text("6 Ω").tag(6.0); Text("8 Ω").tag(8.0) }.pickerStyle(.segmented)
                } footer: { Text(p.slope == .lr2 ? L("Con 12 dB collega il tweeter con + e − scambiati.") : "").font(.footnote).foregroundStyle(Theme.soft) }
                list("Woofer", Audio.parts(p, high: false)); list("Tweeter", Audio.parts(p, high: true))
                Section {} footer: { Text(L("Valori per altoparlanti ideali: prima di comprare i pezzi, controlla l'impedenza vera sulle loro schede.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
            .onChange(of: part) { _, n in if let n { withAnimation { proxy.scrollTo(n, anchor: .center) } } }
        }
    }
    private func list(_ t: String, _ ps: [Audio.Part]) -> some View {
        Section(t) { ForEach(ps) { q in
            Button { store.part = part == q.tag ? nil : q.tag } label: { HStack { Text(q.tag).fontWeight(.semibold).frame(width: 34, alignment: .leading); Text(q.coil ? L("Bobina") : L("Condensatore")); Spacer(); Text(q.text).monospacedDigit().foregroundStyle(Theme.soft) }.foregroundStyle(Color.primary).contentShape(.rect) }.buttonStyle(.plain)
                .listRowBackground(part == q.tag ? Color.yellow.opacity(0.25) : Theme.cell).id(q.tag)
        } }
    }
}
