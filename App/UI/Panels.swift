import SwiftUI

struct PanelView: View {
    let panel: Panel
    let close: () -> Void
    @FocusState private var typing: Bool
    var body: some View {
        NavigationStack {
            Group {
                switch panel {
                case .room: RoomPanel()
                case .speakers: SpeakersPanel()
                case .sub: SubPanel()
                case .measure: MeasurePanel()
                case .wall(let i): WallPanel(index: i)
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Chiudi", systemImage: "xmark", action: close) } }
        }
    }
    private var title: String { switch panel { case .room: "Stanza"; case .speakers: "Casse"; case .sub: "Sub"; case .measure: "Misura"; case .wall(let i): "Parete \(i + 1)" } }
}

/// Modulo con lo stesso aspetto ovunque: fondo chiaro, riquadri bianchi.
struct PanelForm<C: View>: View {
    @ViewBuilder var content: () -> C
    var body: some View { Form { Group { content() }.listRowBackground(Color.white) }.scrollContentBackground(.hidden).background(Color(uiColor: UIColor(hex: 0xF2F3F6))) }
}

/// Riga con un numero: tastierino, unità e tasto Fine.
struct NumberRow: View {
    var label: String, unit: String
    @Binding var value: Double
    var digits = 2
    @FocusState private var on: Bool
    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 5) { TextField(label, value: $value, format: .number.precision(.fractionLength(0...digits))).keyboardType(.decimalPad).multilineTextAlignment(.trailing).focused($on).frame(minWidth: 60).foregroundStyle(.tint).monospacedDigit(); Text(unit).foregroundStyle(.secondary) }
        }
        .contentShape(.rect).onTapGesture { on = true }
        .toolbar { ToolbarItemGroup(placement: .keyboard) { if on { Spacer(); Button("Fine") { on = false }.fontWeight(.semibold) } } }
    }
}
struct SliderRow: View {
    var label: String, text: String
    @Binding var value: Double
    var range: ClosedRange<Double>, step: Double
    var body: some View { VStack(alignment: .leading, spacing: 4) { HStack { Text(label); Spacer(); Text(text).monospacedDigit().foregroundStyle(.secondary) }; Slider(value: Binding(get: { value }, set: { v in let q = (v / step).rounded() * step; if q != value { value = q } }), in: range) { Text(label) } }.padding(.vertical, 2) }
}

struct RoomPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let r = store.project.room
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                PlanEditor().frame(height: 230).listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                Menu { ForEach(RoomShape.allCases) { s in Button(s.name) { apply(s) } } } label: { LabeledContent("Parti da una forma") { Image(systemName: "chevron.up.chevron.down").font(.footnote) } }
                NumberRow(label: "Larghezza", unit: "m", value: side(true)); NumberRow(label: "Profondità", unit: "m", value: side(false))
            } header: { Text("Pianta") } footer: { Text("Trascina gli angoli. + ne aggiunge uno, tieni premuto per toglierlo.") }
            Section("Soffitto") {
                Picker("Forma", selection: store.bind(\.room.ceiling.kind)) { ForEach(CeilingKind.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                NumberRow(label: r.ceiling.kind == .flat ? "Altezza" : "Punto più alto", unit: "m", value: store.number(\.room.ceiling.high, 1.8...6))
                if r.ceiling.kind != .flat { NumberRow(label: "Punto più basso", unit: "m", value: store.number(\.room.ceiling.low, 0.8...6)); Toggle("Pendenza sull'altro lato", isOn: Binding(get: { !store.project.room.ceiling.alongX }, set: { v in store.edit { $0.room.ceiling.alongX = !v; $0.tidy() } })) }
            }
            Section("Materiali") {
                ForEach(r.poly.indices, id: \.self) { i in MatPicker(label: "Parete \(i + 1), \(num(r.length(i), 2)) m", mat: wall(i)) }
                MatPicker(label: "Pavimento", mat: store.bind(\.room.floor)); MatPicker(label: "Soffitto", mat: store.bind(\.room.top))
            }
            Section {
                ForEach(r.furniture) { f in
                    HStack { Label(f.kind.name, systemImage: f.kind.icon); Spacer(); Button("Ruota", systemImage: "rotate.right") { store.edit { p in if let k = p.room.furniture.firstIndex(where: { $0.id == f.id }) { p.room.furniture[k].turns = (p.room.furniture[k].turns + 1) % 4; p.tidy() } } }.labelStyle(.iconOnly).buttonStyle(.borderless) }
                }
                .onDelete { s in store.selected = nil; store.edit { $0.room.furniture.remove(atOffsets: s) } }
                Menu("Aggiungi un mobile", systemImage: "plus") { ForEach(FurnitureKind.allCases) { k in Button(k.name, systemImage: k.icon) { add(k) } } }
            } header: { Text("Mobili") } footer: { Text("Solo armadio, libreria e mobile TV cambiano i bassi.") }
        }
    }
    private func wall(_ i: Int) -> Binding<Mat> { Binding(get: { let w = store.project.room.walls; return w.indices.contains(i) ? w[i] : .muro }, set: { v in store.edit { if $0.room.walls.indices.contains(i) { $0.room.walls[i] = v } } }) }
    private func apply(_ s: RoomShape) { store.selected = nil; store.edit { p in let b = p.room.bounds; p.room.poly = s.points(b.x1 - b.x0, b.y1 - b.y0); let m = p.room.walls.first ?? .muro; p.room.walls = p.room.poly.map { _ in m }; p.tidy() } }
    private func side(_ x: Bool) -> Binding<Double> {
        Binding(get: { let b = store.project.room.bounds; return x ? b.x1 - b.x0 : b.y1 - b.y0 }, set: { v in store.edit(x ? "larghezza" : "profondità") { p in let b = p.room.bounds, k = min(15, max(1.5, v)) / (x ? b.x1 - b.x0 : b.y1 - b.y0); p.room.poly = p.room.poly.map { x ? Pt(x: b.x0 + ($0.x - b.x0) * k, y: $0.y) : Pt(x: $0.x, y: b.y0 + ($0.y - b.y0) * k) }; p.tidy() } })
    }
    private func add(_ k: FurnitureKind) { let id = UUID(); store.edit { $0.add(k, id: id) }; store.selected = .furniture(id) }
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
            Section { CurveView(full: true) }
            Section("Materiale") {
                ForEach(Mat.allCases) { m in
                    Button { store.edit { if $0.room.walls.indices.contains(index) { $0.room.walls[index] = m } } } label: {
                        HStack(spacing: 12) { RoundedRectangle(cornerRadius: 8).fill(Color(uiColor: UIColor(hex: m.hex))).strokeBorder(.primary.opacity(0.12)).frame(width: 34, height: 34); Text(m.name).foregroundStyle(Color.primary); Spacer(); if m == now { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.blue) } }.contentShape(.rect)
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
            let W = Double(g.size.width), H = Double(g.size.height), r = store.project.room, b = frozen ?? (r.bounds.x0, r.bounds.y0, r.bounds.x1, r.bounds.y1), k: Double = min((W - 90) / (b.2 - b.0), (H - 70) / (b.3 - b.1)), ox: Double = (W - (b.2 - b.0) * k) / 2 - b.0 * k, oy: Double = (H - (b.3 - b.1) * k) / 2 - b.1 * k
            let at: (Pt) -> CGPoint = { CGPoint(x: ox + $0.x * k, y: oy + $0.y * k) }
            ZStack {
                Path { p in p.addLines(r.poly.map(at)); p.closeSubpath() }.fill(.blue.opacity(0.07))
                Path { p in p.addLines(r.poly.map(at)); p.closeSubpath() }.stroke(.primary.opacity(0.75), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                ForEach(r.poly.indices, id: \.self) { i in
                    let p = at(r.poly[i]), q = at(r.poly[r.next(i)]), m = CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), l = max(1, hypot(q.x - p.x, q.y - p.y)), s = outward(r.poly), n = CGPoint(x: (q.y - p.y) / l * s, y: -(q.x - p.x) / l * s)
                    Text("\(num(r.length(i), 2)) m").font(.footnote.weight(.medium)).monospacedDigit().foregroundStyle(.secondary).position(x: m.x + n.x * 24, y: m.y + n.y * 16)
                    if l > 70 { Button { split(i) } label: { Image(systemName: "plus.circle.fill").font(.system(size: 17)).foregroundStyle(.white, .blue).frame(width: 40, height: 40).contentShape(.rect) }.buttonStyle(.plain).position(m).accessibilityLabel(Text("Aggiungi un angolo sulla parete \(i + 1)")) }
                }
                ForEach(r.poly.indices, id: \.self) { i in
                    Circle().fill(.white).stroke(.blue, lineWidth: 3).frame(width: active == i ? 24 : 18).shadow(color: .black.opacity(0.15), radius: 3, y: 1).frame(width: 44, height: 44).contentShape(.circle)
                        .contextMenu { if r.poly.count > 3 { Button("Togli angolo", systemImage: "trash", role: .destructive) { remove(i) } } }
                        .position(at(r.poly[i]))
                        .highPriorityGesture(DragGesture(minimumDistance: 2, coordinateSpace: .named("pianta")).onChanged { v in
                            if frozen == nil { frozen = b; active = i }; let lx = Double(v.location.x), ly = Double(v.location.y); move(i, Pt(x: (lx - ox) / k, y: (ly - oy) / k))
                        }.onEnded { _ in withAnimation(.snappy) { frozen = nil; active = nil }; store.edit("angolo") { $0.tidy() } })
                        .accessibilityLabel(Text("Angolo \(i + 1)"))
                }
            }
            .coordinateSpace(.named("pianta"))
        }
        .sensoryFeedback(.selection, trigger: active)
    }
    private func outward(_ p: [Pt]) -> Double { p.indices.reduce(0.0) { let a = p[$1], b = p[($1 + 1) % p.count]; return $0 + a.x * b.y - b.x * a.y } > 0 ? 1 : -1 }
    /// Scatti di 5 cm e aggancio agli angoli vicini, così i muri restano dritti.
    private func move(_ i: Int, _ p: Pt) {
        let v = store.project.room.poly, n = v.count, near = [v[(i + n - 1) % n], v[(i + 1) % n]]; var q = Pt(x: (p.x * 20).rounded() / 20, y: (p.y * 20).rounded() / 20)
        for o in near { if abs(o.x - p.x) < 0.12 { q.x = o.x }; if abs(o.y - p.y) < 0.12 { q.y = o.y } }
        var w = v; w[i] = q; if q != v[i], Room.valid(w) { store.edit("angolo") { $0.room.poly = w } }
    }
    private func split(_ i: Int) { store.edit { p in let a = p.room.poly[i], b = p.room.poly[p.room.next(i)]; p.room.poly.insert(Pt(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), at: i + 1); p.room.walls.insert(p.room.walls[i], at: i + 1) } }
    private func remove(_ i: Int) { store.edit { p in var w = p.room.poly; w.remove(at: i); if Room.valid(w) { p.room.poly = w; p.room.walls.remove(at: i); p.tidy() } } }
}

struct SpeakersPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true) }
            Section("Modello") {
                NavigationLink { CatalogView(title: "Casse", list: Catalog.speakers, current: p.speaker) { m in store.edit { $0.speaker = m; $0.tidy() } } } label: { LabeledContent("Casse") { Text(p.speaker.full).lineLimit(1) } }
                NavigationLink("Dimensioni libere") { FreeSize(sub: false) }
                Picker("Finitura", selection: store.bind(\.speakerFinish)) { ForEach(Finish.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
            }
            Section("Altezze") {
                NumberRow(label: "Casse da terra", unit: "m", value: store.number(\.speakerZ, 0...2.5)); NumberRow(label: "Orecchie da terra", unit: "m", value: store.number(\.earZ, 0.4...2.2))
            }
            Section {
                LabeledContent("Tra le casse", value: "\(num(d(p.speakers[0], p.speakers[1]), 2)) m"); LabeledContent("Tu e la sinistra", value: "\(num(d(p.speakers[0], p.ear), 2)) m"); LabeledContent("Tu e la destra", value: "\(num(d(p.speakers[1], p.ear), 2)) m")
                Button("Metti a triangolo") { triangle() }
            } header: { Text("Distanze") } footer: { Text("Mette te e le casse alla stessa distanza. Ottimo per lo stereo, ma i bassi possono peggiorare: poi riallinea il sub.") }
        }
    }
    private func d(_ a: Pt, _ b: Pt) -> Double { hypot(a.x - b.x, a.y - b.y) }
    private func triangle() { store.edit { p in let a = p.speakers[0], b = p.speakers[1], mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2, h = 3.0.squareRoot() / 2, ax = -(b.y - a.y) * h, ay = (b.x - a.x) * h, u = Pt(x: mx + ax, y: my + ay), v = Pt(x: mx - ax, y: my - ay); p.ear = p.placed(.ear, d(u, p.ear) < d(v, p.ear) ? u : v) } }
}
struct CatalogView: View {
    let title: String, list: [SpeakerModel], current: SpeakerModel?
    let pick: (SpeakerModel) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let shown = query.isEmpty ? list : list.filter { $0.full.localizedCaseInsensitiveContains(query) }; let brands = shown.reduce(into: [String]()) { if !$0.contains($1.brand) { $0.append($1.brand) } }
        PanelForm { ForEach(brands, id: \.self) { b in Section(b) { ForEach(shown.filter { $0.brand == b }) { m in
            Button { pick(m); dismiss() } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(m.name).foregroundStyle(Color.primary); Text("\(num(m.h / 10)) × \(num(m.w / 10)) × \(num(m.d / 10)) cm, da \(num(m.f3, 0)) Hz").font(.subheadline).foregroundStyle(Color.secondary) }; Spacer(); if m == current { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.blue) } }.contentShape(.rect) }.buttonStyle(.plain)
        } } } }
        .searchable(text: $query, prompt: "Marca o modello").navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .overlay { if shown.isEmpty { ContentUnavailableView.search(text: query) } }
    }
}
struct FreeSize: View {
    let sub: Bool
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { row("Altezza", \.h, 100...1800); row("Larghezza", \.w, 80...800); row("Profondità", \.d, 80...900) } header: { Text("Misure") }
            Section { NumberRow(label: "Scende fino a", unit: "Hz", value: Binding(get: { store.project.speaker.f3 }, set: { v in store.edit("f3") { $0.speaker = custom($0.speaker); $0.speaker.f3 = min(150, max(15, v)) } }), digits: 0) } footer: { Text("È il numero più basso della risposta in frequenza scritta sulla scheda della cassa.") }
        }
        .navigationTitle("Dimensioni libere").navigationBarTitleDisplayMode(.inline)
    }
    private func row(_ t: String, _ k: WritableKeyPath<SpeakerModel, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: "cm", value: Binding(get: { store.project.speaker[keyPath: k] / 10 }, set: { v in store.edit(k) { $0.speaker = custom($0.speaker); $0.speaker[keyPath: k] = min(r.upperBound, max(r.lowerBound, v * 10)); $0.tidy() } }), digits: 1) }
    private func custom(_ m: SpeakerModel) -> SpeakerModel { var q = m; q.brand = ""; q.name = "Su misura"; return q }
}

struct SubPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, f = p.filter
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                Button("Trova il posto migliore", systemImage: "scope") { store.clearHeat(); withAnimation { store.optimize() } }.fontWeight(.semibold).disabled(store.solution == nil)
                if let n = store.note { Text(n).font(.subheadline).foregroundStyle(.secondary) }
                Button(store.heat == nil ? "Colora il pavimento" : "Nascondi i colori", systemImage: "square.grid.3x3.fill") { store.toggleHeat() }.disabled(store.solution == nil)
                Button("Allinea senza spostarlo", systemImage: "wand.and.sparkles") { store.align() }.disabled(p.subs.isEmpty || store.solution == nil)
                Stepper("Sub: \(p.subs.count)", value: Binding(get: { store.project.subs.count }, set: setCount), in: 0...4)
            } header: { Text("Posizione") } footer: { Text("Verde: qui il sub suona più regolare dove ascolti.") }
            Section("Che sub è") {
                Picker("Tipo", selection: Binding(get: { p.subModel == nil }, set: { own in store.edit { $0.subModel = own ? nil : Catalog.subs[0]; $0.tidy() } })) { Text("Lo costruisco").tag(true); Text("Già pronto").tag(false) }.pickerStyle(.segmented)
                if let m = p.subModel { NavigationLink { CatalogView(title: "Sub", list: Catalog.subs, current: m) { n in store.edit { $0.subModel = n; $0.tidy() } } } label: { LabeledContent("Modello") { Text(m.full).lineLimit(1) } } }
                else { NavigationLink { BoxPanel() } label: { LabeledContent("Progetta la cassa") { Text("\(num(p.box.litres, 0)) litri") } } }
                Picker("Finitura", selection: store.bind(\.subFinish)) { ForEach(Finish.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
            }
            Section("Taglio tra sub e casse") {
                Toggle("Attivo", isOn: store.bind(\.filter.on))
                if f.on { SliderRow(label: "Frequenza", text: "\(num(f.fc, 0)) Hz", value: store.bind(\.filter.fc), range: 40...160, step: 5); Picker("Pendenza", selection: store.bind(\.filter.slope)) { ForEach(Slope.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented) }
                SliderRow(label: "Livello del sub", text: "\(num(f.gain)) dB", value: store.bind(\.filter.gain), range: -15...15, step: 0.5); SliderRow(label: "Ritardo del sub", text: "\(num(f.delay, 2)) ms", value: store.bind(\.filter.delay), range: 0...25, step: 0.25); Toggle("Fase invertita", isOn: store.bind(\.filter.invert))
            }
        }
    }
    private func setCount(_ n: Int) { store.selected = nil; store.edit { p in while p.subs.count > n { p.subs.removeLast() }; let b = p.room.bounds, c = [Pt(x: b.x1, y: b.y0), Pt(x: b.x0, y: b.y1), Pt(x: b.x1, y: b.y1), Pt(x: b.x0, y: b.y0)]; while p.subs.count < n { let q = c[p.subs.count % 4]; p.subs.append(Sub(x: q.x, y: q.y)) }; p.tidy() } }
}
struct BoxPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.box, x = Sim.freqs.map { Audio.excursion(p.woofer, b, $0) }.max() ?? 0, L = Audio.portLength(b)
        PanelForm {
            Section { BoxCurve(woofer: p.woofer, box: b).frame(height: 160) } footer: { Text("Risposta della cassa senza la stanza, da 10 a 200 Hz.") }
            Section("Risultato") {
                LabeledContent("Scende fino a", value: "\(num(Audio.f3(p.woofer, b))) Hz"); LabeledContent("Volume utile", value: "\(num(b.litres, 0)) litri")
                LabeledContent("Corsa del cono") { Text("\(num(x)) di \(num(p.woofer.xmax)) mm").foregroundStyle(x > p.woofer.xmax ? .orange : .secondary) }
                if b.reflex { LabeledContent("Lunghezza del tubo") { Text(L > 1 ? "\(num(L)) cm" : "Tubo troppo stretto").foregroundStyle(L > 1 ? Color.secondary : .orange) } }
            }
            Section("Cassa") {
                Picker("Tipo", selection: store.bind(\.box.reflex)) { Text("Chiusa").tag(false); Text("Reflex").tag(true) }.pickerStyle(.segmented)
                NumberRow(label: "Larghezza", unit: "cm", value: store.number(\.box.w, 15...120), digits: 1); NumberRow(label: "Altezza", unit: "cm", value: store.number(\.box.h, 15...150), digits: 1); NumberRow(label: "Profondità", unit: "cm", value: store.number(\.box.d, 15...120), digits: 1)
                NumberRow(label: "Spessore legno", unit: "cm", value: store.number(\.box.t, 0.9...5), digits: 1); NumberRow(label: "Litri occupati dentro", unit: "l", value: store.number(\.box.loss, 0...50), digits: 1)
                if b.reflex { NumberRow(label: "Accordo", unit: "Hz", value: store.number(\.box.fb, 12...60), digits: 1); NumberRow(label: "Diametro tubo", unit: "cm", value: store.number(\.box.port, 4...20), digits: 1) }
                NumberRow(label: "Potenza", unit: "W", value: store.number(\.box.watt, 5...3000), digits: 0)
            }
            Section { NavigationLink { WooferPanel() } label: { LabeledContent("Altoparlante") { Text(p.woofer.name).lineLimit(1) } } }
            Section { ForEach(Audio.panels(b), id: \.0) { q in LabeledContent("2 × \(q.0)", value: "\(num(q.1)) × \(num(q.2)) cm") } } header: { Text("Pannelli da tagliare") } footer: { Text("Spessore \(num(b.t * 10)) mm. Il foro dell'altoparlante è scritto sulla sua scheda.") }
        }
        .navigationTitle("La tua cassa").navigationBarTitleDisplayMode(.inline)
    }
}
struct BoxCurve: View {
    var woofer: Woofer, box: Box
    var body: some View {
        Canvas { x, s in
            let l = 28.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b; func X(_ f: Double) -> Double { l + W * log(f / 10) / log(20) }; func Y(_ d: Double) -> Double { let c: Double = max(-30, min(6, d)); return 6 + (H - 6) * ((6 - c) / 36) }
            for d in [0.0, -10, -20] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: s.width, y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text("\(Int(d))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for f in [20.0, 40, 80] { x.draw(Text("\(Int(f))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: s.height), anchor: .bottom) }; x.draw(Text("200 Hz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
            var p = Path(); for i in 0...120 { let f = 10 * pow(20, Double(i) / 120), q = CGPoint(x: X(f), y: Y(dB(Audio.response(woofer, box, f).abs))); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; x.stroke(p, with: .color(.blue), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
        }
        .accessibilityLabel(Text("Risposta della cassa"))
    }
}
struct WooferPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm {
            Section { TextField("Nome", text: store.bind(\.woofer.name)) }
            Section {
                NumberRow(label: "Fs", unit: "Hz", value: store.number(\.woofer.fs, 5...200), digits: 1); NumberRow(label: "Qts", unit: "", value: store.number(\.woofer.qts, 0.1...2)); NumberRow(label: "Qes", unit: "", value: store.number(\.woofer.qes, 0.1...3)); NumberRow(label: "Vas", unit: "l", value: store.number(\.woofer.vas, 1...1000), digits: 1)
                NumberRow(label: "Re", unit: "Ω", value: store.number(\.woofer.re, 0.5...20)); NumberRow(label: "Sd", unit: "cm²", value: store.number(\.woofer.sd, 20...2500), digits: 1); NumberRow(label: "Xmax", unit: "mm", value: store.number(\.woofer.xmax, 1...60), digits: 1)
            } header: { Text("Parametri") } footer: { Text("Sono i parametri di Thiele e Small, li trovi sulla scheda dell'altoparlante.") }
        }
        .navigationTitle("Altoparlante").navigationBarTitleDisplayMode(.inline)
    }
}

struct MeasurePanel: View {
    @Environment(Store.self) private var store
    @State private var meter = Meter()
    @State private var flatAlready = false
    var body: some View {
        let p = store.project
        PanelForm {
            Section { CurveView(full: true) }
            Section {
                switch meter.phase {
                case .running(let v): VStack(alignment: .leading, spacing: 10) { Label("Ascolto la stanza, resta in silenzio", systemImage: "waveform").symbolEffect(.variableColor.iterative); ProgressView(value: v) }.padding(.vertical, 4)
                default:
                    Button("Avvia la misura", systemImage: "mic.fill") { meter.start(play: true) }
                    if let u = Meter.file() { ShareLink("Manda il suono all'impianto", item: u); Button("Ascolta soltanto, per 20 secondi", systemImage: "ear") { meter.start(play: false) } }
                }
                if case .failed(let t) = meter.phase { Label(t, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } header: { Text("Misura vera") } footer: { Text("Collega l'impianto, metti il microfono dove tieni la testa e parti a volume medio. Sotto i 30 Hz è solo indicativa.") }
            if store.measured != nil { Section { Button("Cancella la misura", role: .destructive) { store.measured = nil; store.save(); meter.phase = .idle } } }
            Section {
                Button(store.measured == nil ? "Correggi dalla simulazione" : "Correggi dalla misura", systemImage: "wand.and.sparkles") { flatAlready = !store.correct() }.disabled(store.solution == nil)
                if flatAlready { Text("Non ci sono picchi da abbassare.").foregroundStyle(.secondary) }
                if !p.eq.isEmpty { Toggle("Correzione attiva", isOn: store.bind(\.eqOn)); ForEach(p.eq, id: \.self) { b in LabeledContent("\(num(b.f)) Hz") { Text("\(num(b.g)) dB, Q \(num(b.q))").monospacedDigit() } }; ShareLink("Esporta i filtri", item: export) }
            } header: { Text("Correzione") } footer: { Text("Abbassa solo i picchi. Esporta i filtri e caricali nel tuo equalizzatore.") }
            Section {
                if let r = store.referenceCurve { LabeledContent("A, salvata", value: "\(num(r.flat)) dB"); LabeledContent("B, adesso", value: "\(num(store.curve?.flat ?? 0)) dB"); Button("Scambia A e B", systemImage: "arrow.left.arrow.right") { store.swapReference() }; Button("Togli il confronto", role: .destructive) { store.dropReference() } }
                else { Button("Salva questa disposizione come A", systemImage: "square.and.arrow.down") { store.saveReference() }.disabled(store.curve == nil) }
            } header: { Text("Confronto") } footer: { Text("Salva, cambia qualcosa e guarda le due curve insieme.") }
        }
        .sensoryFeedback(.success, trigger: meter.phase == .done)
    }
    private var export: String { "Preamp: 0 dB\n" + store.project.eq.enumerated().map { "Filter \($0.offset + 1): ON PK Fc \($0.element.f) Hz Gain \($0.element.g) dB Q \($0.element.q)" }.joined(separator: "\n") }
}

struct CrossoverView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var part: String?
    var body: some View {
        let p = store.project.passive
        NavigationStack {
            GeometryReader { g in
                let wide = g.size.width > 700, l = wide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                l {
                    BoardStage(part: $part, passive: p).ignoresSafeArea(edges: wide ? .all : .top).frame(height: wide ? nil : g.size.height * 0.44)
                    form(p).frame(width: wide ? 380 : nil)
                }
            }
            .navigationTitle("Crossover").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Chiudi", systemImage: "xmark") { dismiss() } } }
        }
        .preferredColorScheme(.light).sensoryFeedback(.selection, trigger: part)
    }
    private func form(_ p: Passive) -> some View {
        ScrollViewReader { proxy in
            PanelForm {
                Section { FilterCurve(passive: p).frame(height: 150) } footer: { Text("Blu il woofer, arancio il tweeter.") }
                Section {
                    SliderRow(label: "Taglio", text: "\(num(p.fc, 0)) Hz", value: Binding(get: { log10(store.project.passive.fc) }, set: { v in store.edit("fc") { let f = pow(10, v); $0.passive.fc = f < 1000 ? (f / 10).rounded() * 10 : (f / 50).rounded() * 50 } }), range: log10(300)...log10(8000), step: 0.005)
                    Picker("Pendenza", selection: store.bind(\.passive.slope)) { ForEach(Slope.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                    Picker("Altoparlanti", selection: store.bind(\.passive.ohm)) { Text("4 Ω").tag(4.0); Text("6 Ω").tag(6.0); Text("8 Ω").tag(8.0) }.pickerStyle(.segmented)
                } footer: { Text(p.slope == .lr2 ? "Con 12 dB collega il tweeter con + e − scambiati." : "") }
                list("Woofer", Audio.parts(p, high: false)); list("Tweeter", Audio.parts(p, high: true))
                Section {} footer: { Text("Valori per altoparlanti ideali: prima di comprare i pezzi, controlla l'impedenza vera sulle loro schede.") }
            }
            .onChange(of: part) { _, n in if let n { withAnimation { proxy.scrollTo(n, anchor: .center) } } }
        }
    }
    private func list(_ t: String, _ ps: [Audio.Part]) -> some View {
        Section(t) { ForEach(ps) { q in
            Button { part = part == q.tag ? nil : q.tag } label: { HStack { Text(q.tag).fontWeight(.semibold).frame(width: 34, alignment: .leading); Text(q.coil ? "Bobina" : "Condensatore"); Spacer(); Text(q.text).monospacedDigit().foregroundStyle(Color.secondary) }.foregroundStyle(Color.primary).contentShape(.rect) }.buttonStyle(.plain)
                .listRowBackground(part == q.tag ? Color.yellow.opacity(0.25) : Color.white).id(q.tag)
        } }
    }
}
