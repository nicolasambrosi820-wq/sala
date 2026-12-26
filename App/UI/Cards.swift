import SwiftUI

/// La nota sotto il dito: si scorre la curva, la frase e il pavimento la seguono.
struct NoteCard: View {
    @Environment(Store.self) private var store
    @State private var sliding = false
    var body: some View {
        let m = store.picked, v = value, s = NoteMap.state(v), go = m.flatMap { store.project.fixSeat($0) }
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Text("\(num(store.hz, 0)) Hz").font(.system(size: 34, weight: .semibold)).monospacedDigit().contentTransition(.numericText())
                Text(word(s)).font(.system(size: 20, weight: .semibold)).foregroundStyle(tone(s)).lineLimit(1)
                Spacer(minLength: 0)
                if let g = go, s != .good, !sliding { Button(L("Spostami")) { withAnimation { store.edit { $0.ear = $0.placed(.ear, g.to); $0.tidy() } } }.font(.system(size: 15, weight: .semibold)).buttonStyle(.plain).foregroundStyle(Theme.ember).transition(.opacity) }
            }
            Text(say(s, go?.say)).font(.system(size: 16)).foregroundStyle(Theme.soft).lineLimit(2, reservesSpace: true).padding(.top, 2)
            NoteCurve(curve: line, at: spot, value: v, tone: tone(s)).frame(height: 96).padding(.top, 8).background { GeometryReader { g in Color.clear.onAppear { width = Double(g.size.width) }.onChange(of: Double(g.size.width)) { _, n in width = n } } }.contentShape(.rect).gesture(slide).accessibilityElement(children: .ignore).accessibilityLabel(Text(L("Nota"))).accessibilityValue(Text("\(num(store.hz, 0)) Hz, \(word(s))")).accessibilityAdjustableAction { d in store.hz = min(200, max(20, store.hz * (d == .increment ? 1.06 : 0.943))) }
            HStack { Text(L("Bassi profondi")); Spacer(); Text(L("Voce")) }.font(.system(size: 14)).foregroundStyle(Theme.soft).padding(.top, 4)
        }
        .padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 14).sensoryFeedback(.selection, trigger: s)
    }
    private var spot: Double { log(store.hz / 20) / log(10) }
    private var slide: some Gesture { DragGesture(minimumDistance: 0).onChanged { g in sliding = true; let w = max(1, width), t = min(1, max(0, (Double(g.location.x) - 8) / (w - 16))); store.hz = 20 * pow(10, t) }.onEnded { _ in withAnimation { sliding = false } } }
    @State private var width = 330.0
    /// La curva dove ascolti, addolcita: 81 punti da 20 a 200 Hz.
    private var line: [Double] { guard let c = store.curve else { return [] }; let d = Learn.soft(c.level, 2); return (0...80).map { k in Self.at(d, 20 * pow(10, Double(k) / 80)) - c.mean } }
    private static func at(_ d: [Double], _ f: Double) -> Double { let q = Sim.freqs; guard let k = q.firstIndex(where: { $0 >= f }) else { return d.last ?? 0 }; if k == 0 { return d[0] }; let t = (f - q[k - 1]) / (q[k] - q[k - 1]); return d[k - 1] + (d[k] - d[k - 1]) * t }
    private var value: Double { guard let c = store.curve else { return 0 }; return Self.at(Learn.soft(c.level, 2), store.hz) - c.mean }
    private func word(_ s: NoteMap.State) -> String { store.curve == nil ? "" : s.name.replacingOccurrences(of: L("si sente bene"), with: L("suona bene")) }
    private func tone(_ s: NoteMap.State) -> Color { switch s { case .boom: Color(uiColor: Theme.pair(0xD0451B, 0xFF8A5E)); case .gone: Color(uiColor: Theme.pair(0x1D66D6, 0x6FA8FF)); case .good: Color(uiColor: Theme.pair(0x1C8A4C, 0x5BD08A)) } }
    private func say(_ s: NoteMap.State, _ go: String?) -> String {
        if store.curve == nil { return L("Ascolto la stanza.") }; switch s { case .good: return L("Qui non devi toccare niente."); case .boom: return L("Sei in un punto forte. ") + (go ?? L("Prova a staccare casse e sub dai muri.")); case .gone: return L("Dove sei si cancella. ") + (go ?? L("Prova il sub in un altro angolo.")) }
    }
}
/// Una linea sola che si scalda sulle punte e si raffredda nei buchi.
struct NoteCurve: View {
    var curve: [Double], at: Double, value: Double, tone: Color
    var body: some View {
        GeometryReader { g in
            let W = Double(g.size.width), H = Double(g.size.height)
            Canvas { x, s in
                func X(_ t: Double) -> Double { 8 + t * (W - 16) }; func Y(_ d: Double) -> Double { H * 0.5 - 12 * tanh(d / 12) * H / 36 }
                if curve.count > 1 {
                    var p = Path(); for (i, d) in curve.enumerated() { let q = CGPoint(x: X(Double(i) / Double(curve.count - 1)), y: Y(d)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
                    let hot = Color(uiColor: Theme.pair(0xFF7A4D, 0xFF8A5E)), mid = Color(uiColor: Theme.pair(0x97A1AD, 0x8A93A0)), cold = Color(uiColor: Theme.pair(0x4C93FF, 0x6FA8FF))
                    x.stroke(p, with: .linearGradient(Gradient(stops: [.init(color: hot, location: 0), .init(color: mid, location: 0.36), .init(color: mid, location: 0.56), .init(color: cold, location: 1)]), startPoint: CGPoint(x: 0, y: H * 0.04), endPoint: CGPoint(x: 0, y: H * 0.94)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                }
                let c = CGPoint(x: X(at), y: Y(value)); func disc(_ r: Double) -> Path { Path(ellipseIn: CGRect(x: Double(c.x) - r, y: Double(c.y) - r, width: r * 2, height: r * 2)) }
                x.fill(disc(13), with: .color(.white)); x.fill(disc(6.5), with: .color(tone))
            }
        }
    }
}
/// La cassa che hai toccato: quanto è lontana dal muro e due cose da fare.
struct ItemCard: View {
    let item: Item
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var size
    private var slim: Bool { size == .compact }
    private var sub: Bool { if case .sub = item { true } else { false } }
    var body: some View {
        let p = store.project
        VStack(alignment: .leading, spacing: slim ? 6 : 14) {
            Text(name(p)).font(.system(size: slim ? 24 : 28, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 4) {
                Text(store.wall(item)).font(.system(size: 17)).lineLimit(1).minimumScaleFactor(0.75); Spacer(minLength: 4); key("minus", -0.05)
                Text("\(num(store.gap(item) * 100, 0)) cm").font(.system(size: 20, weight: .semibold)).monospacedDigit().contentTransition(.numericText()).frame(width: 82); key("plus", 0.05)
            }
            if case .speaker = item, p.airNeed.back - p.airAround.back > 0.06 { Text(L("Meglio almeno \(Int((p.airNeed.back * 20).rounded()) * 5) cm: più profondità e voci più pulite.")).font(.system(size: 15)).foregroundStyle(Theme.ember).fixedSize(horizontal: false, vertical: true) }
            if case .speaker = item, p.steep > 9 {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.and.down").font(.system(size: 15, weight: .semibold)); Text(L("Tweeter \(num(abs(p.lift) * 100, 0)) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie")).font(.system(size: 16, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 4)
                    if let q = p.level { Button(L("Sistema")) { withAnimation { store.edit { $0 = q } } }.font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink).buttonStyle(.plain).frame(minHeight: 44).contentShape(.rect) }
                }.foregroundStyle(Theme.ember)
            }
            SeatMenu(item: item) { HStack { Text(L("Dove sta")).font(.system(size: 17)); Spacer(); Text(SeatMenu<EmptyView>.now(item, p)).font(.system(size: 17, weight: .semibold)); Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.soft) }.foregroundStyle(Color.primary).frame(minHeight: 44).contentShape(.rect) }
            if sub, let f = p.support(item) { Text(L("Mettici sotto dei piedini di gomma, così \(f.kind == .libreria || f.kind == .scrivania ? "la" : "il") \(f.kind.name.lowercased()) non vibra.")).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
            if case .speaker = item {
                AimRow()
                Button { store.bestPlace() } label: { HStack(spacing: 10) { Image(systemName: "scope").font(.system(size: 18)); VStack(alignment: .leading, spacing: 1) { Text(store.placing ? L("Provo tutta la stanza") : L("Trova il posto migliore")).font(.system(size: 17, weight: .semibold)); if let t = store.spot { Text(t).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }; Spacer(); if store.placing { ProgressView() } else { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.soft) } }.foregroundStyle(Theme.ink).frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).disabled(store.placing)
            }
            HStack(spacing: 10) { wide(L("Cambia modello"), false) { store.panel = model }; wide(L("Altro"), false) { store.panel = more } }
        }.padding(.horizontal, slim ? 20 : 24).padding(.top, slim ? 0 : 20).padding(.bottom, slim ? 8 : 16)
    }
    private var model: Panel { switch item { case .sub: .pickSub; case .extra(let c): c == "c" ? .format : .pickSurround; default: .pickSpeaker } }
    private var more: Panel { switch item { case .sub: .sub; case .extra: .format; default: .speakers } }
    private func name(_ p: Project) -> String { if sub { return p.subModel?.label ?? L("Il tuo sub") }; if case .extra(let c) = item { return Channel(rawValue: c)?.name ?? L("Cassa") }; return p.speaker.label }
    private func key(_ i: String, _ d: Double) -> some View { Button { withAnimation(.snappy) { store.nudge(item, d) } } label: { Image(systemName: i).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.primary).frame(width: 44, height: 44).background(Circle().fill(Theme.quiet)).contentShape(.circle) }.buttonStyle(.plain).buttonRepeatBehavior(.enabled).accessibilityLabel(Text(d < 0 ? L("Più vicina") : L("Più lontana"))) }
    private func wide(_ t: String, _ main: Bool, _ f: @escaping () -> Void) -> some View { Button(action: f) { Text(t).font(.system(size: 17, weight: .semibold)).foregroundStyle(main ? Theme.onInk : Theme.ink).frame(maxWidth: .infinity, minHeight: 50).background(RoundedRectangle(cornerRadius: 14).fill(main ? Theme.ink : Theme.quiet)).contentShape(.rect) }.buttonStyle(.plain) }
}
/// Dove sta la cassa: a terra o su uno dei mobili, dentro o sopra. Vale per tutte, surround e centrale compresi.
struct SeatMenu<Face: View>: View {
    var item: Item
    @ViewBuilder var label: () -> Face
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, near = p.room.furniture.filter { f in f.kind.flat && (f.kind == .libreria || p.seats(item, on: f).contains { $0.fits }) }
        if p.restKey(item) != nil, !near.isEmpty {
            Menu {
                Button(SeatMenu.ground(item, p), systemImage: "arrow.down.to.line") { withAnimation { store.edit { $0.seat(item, nil) } } }
                ForEach(near) { f in
                    Section(f.kind.name) {
                        ForEach(p.seats(item, on: f).filter(\.fits), id: \.name) { s in Button(s.name) { withAnimation { store.edit { $0.seat(item, s.rest) } } } }
                        if f.kind == .libreria, !p.seats(item, on: f).contains(where: { $0.fits && $0.rest.level == 0 }) { Button(L("Adatta la libreria e mettila dentro"), systemImage: "wand.and.sparkles") { withAnimation { store.edit { $0.adapt(f.id, to: item) } } } }
                    }
                }
            } label: { label() }.buttonStyle(.plain).accessibilityLabel(Text(L("Dove appoggiarla")))
        }
    }
    static func ground(_ i: Item, _ p: Project) -> String { switch i { case .sub: L("A terra"); case .speaker: p.speaker.form == "f" ? L("A terra") : L("Su uno stand"); case .extra(let c): c == "c" || p.surround.mount == .piedistallo ? L("Su uno stand") : L("Alla parete"); default: L("A terra") } }
    static func now(_ i: Item, _ p: Project) -> String { p.support(i).map { L("Su: \($0.kind.name.lowercased())") } ?? ground(i, p) }
}
/// Come girare le casse: dritte, verso di te o con l'angolo che vuoi.
struct AimRow: View {
    @Environment(\.horizontalSizeClass) private var size
    @Environment(Store.self) private var store
    var body: some View {
        let a = store.project.aim ?? .verso
        VStack(alignment: .leading, spacing: 8) {
            Picker(L("Come sono girate"), selection: Binding(get: { a }, set: { v in withAnimation { store.edit { $0.aim = v } } })) { ForEach(Aim.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
            if a == .angolo { HStack { Text(L("Quanto")).font(.system(size: 17)); Spacer(); ValuePill(label: L("Angolo"), text: "\(num(store.project.aimAngle ?? 15, 0))°", step: 5, tick: 1, range: 0...60, value: Binding(get: { store.project.aimAngle ?? 15 }, set: { v in store.edit("angolo") { $0.aimAngle = v } })) } }
            else if size != .compact { Text(a.info).font(.system(size: 15)).foregroundStyle(Theme.soft) }
        }
    }
}
