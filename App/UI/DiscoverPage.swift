import SwiftUI

/// Le lezioni: un disegno che si muove, una cosa sola da toccare, una frase che cambia.
struct DiscoverPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let done = Notebook.shared.book.feats
        PanelForm { Section { ForEach(Officina.allCases) { o in MoreRow(title: o.title, detail: o.say, icon: o.icon) { store.panel = nil; store.bench = o } } } header: { Text(L("Con le mani")) }; Section { ForEach(Caso.allCases) { c in MoreRow(title: c.name, detail: c.hint, icon: Notebook.shared.book.feats.contains("difetto." + c.rawValue) ? "checkmark.circle" : "ear") { store.panel = nil; store.play(c) } } } header: { Text(L("Indovina il difetto")) } footer: { Text(L("Una stanza suona male per una cosa sola. Trovala.")) }; Section { MoreRow(title: L("500 € da spendere bene"), detail: L("Il miglior impianto con quei soldi"), icon: "eurosign.circle") { store.panel = .fivehundred } }; Section { ForEach(Lesson.allCases) { l in NavigationLink { LessonPage(lesson: l) } label: { IconRow(title: l.title, detail: done.contains("lezione." + l.rawValue) ? L("Già vista") : L("Un minuto"), icon: l.icon) } } } header: { Text(L("Lezioni")) } footer: { Text(L("Tocca e trascina: si capisce provando.")).font(.footnote).foregroundStyle(Theme.soft) } }
    }
}
struct LessonPage: View {
    @State var lesson: Lesson
    @State private var a = 0.5
    @State private var b = 0.5
    @State private var pick = 0
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Page(title: lesson.title) {
            Section {
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still)) { t in Canvas { c, s in draw(c, s, still ? 0.35 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)) } }
                    .frame(height: 210).background(Theme.ink.opacity(0.04), in: .rect(cornerRadius: 18)).contentShape(.rect)
                    .overlay { if lesson == .bassi { GeometryReader { g in Color.clear.contentShape(.rect).gesture(DragGesture(minimumDistance: 0).onChanged { a = min(1, max(0, ($0.location.x - 24) / max(1, g.size.width - 48))) }) } } }
                    .accessibilityElement().accessibilityLabel(Text(lesson.say))
                Text(lesson.say).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }.listRowSeparator(.hidden)
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Text(ask).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink); Spacer(); Text(value).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) }
                    if lesson == .bassi || lesson == .puntina { Picker(ask, selection: $pick) { ForEach(0..<3, id: \.self) { Text(names[$0]).tag($0) } }.pickerStyle(.segmented).labelsHidden() }
                    if lesson != .puntina { Slider(value: $a).tint(Theme.blue).accessibilityLabel(Text(ask)).accessibilityValue(Text(value)) }
                    Text(result).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity).animation(.sala, value: result)
                }.padding(.vertical, 4)
            }
            Section { MainButton(title: lesson.next?.title ?? L("Finito"), icon: lesson.next == nil ? "checkmark" : "arrow.right") { if let n = lesson.next { withAnimation(.sala) { lesson = n; a = 0.5; pick = 0 } } else { dismiss() } } }
        }.sensoryFeedback(.selection, trigger: result).onAppear { seen() }.onChange(of: lesson) { seen() }
    }
    private func seen() { Notebook.shared.edit { $0.feats.insert("lezione." + lesson.rawValue) } }
    private var hz: Double { lesson == .onda ? 30 * pow(200, a) : 40 * pow(250, a) }
    private var grid: Double { -3 + a * 2.4 }
    private var names: [String] { lesson == .bassi ? [L("Bassa"), L("Media"), L("Alta")] : [L("Sinistra"), L("Tutte e due"), L("Destra")] }
    private var ask: String { switch lesson { case .onda: L("Cambia la nota"); case .bassi: L("Spostati nella stanza"); case .cassa: L("Cambia la nota"); case .valvola: L("Apri il rubinetto"); case .puntina: L("Chi suona?") } }
    private var value: String { switch lesson { case .onda, .cassa: "\(num(hz, 0)) Hz"; case .bassi: "\(num(Physics.mode(pick + 1, 4), 0)) Hz"; case .valvola: "\(num(grid, 1)) V"; case .puntina: "" } }
    private var result: String {
        switch lesson {
        case .onda: let m = Physics.length(hz); return L("Quest'onda è lunga \(m >= 1 ? num(m, 1) + " m" : num(m * 100, 0) + " cm"): \(Physics.like(m)).")
        case .bassi: let v = Physics.swell(pick + 1, a); return v > 0.8 ? L("Qui rimbomba: la nota si gonfia.") : v < 0.25 ? L("Qui la nota sparisce.") : L("Qui la nota è giusta.")
        case .cassa: let w = Physics.woofer(hz); return w > 0.9 ? L("Lavora il cono grande, e più scendi più si muove.") : w < 0.1 ? L("Lavora solo quello piccolo, con movimenti che non vedi.") : L("Qui se la dividono: il filtro passa la nota dall'uno all'altro.")
        case .valvola: let t = Physics.triode(grid); return t.mA < 0.35 ? L("Rubinetto quasi chiuso: passa pochissima corrente.") : L("Passano \(num(t.mA, 1)) mA. Un volt sulla griglia ne sposta circa \(num(abs(Physics.triode(grid + 0.1).volts - Physics.triode(grid - 0.1).volts) / 0.2, 0)) all'uscita.")
        case .puntina: return pick == 1 ? L("Stessa musica a destra e a sinistra: la puntina va solo di lato.") : pick == 0 ? L("Lavora una parete sola: la puntina va in diagonale.") : L("Lavora l'altra parete: diagonale dalla parte opposta.")
        }
    }
    // MARK: Disegni
    private func draw(_ c: GraphicsContext, _ s: CGSize, _ t: Double) {
        let W = s.width, H = s.height, ink = Theme.ink, blue = Theme.blue
        func line(_ p: Path, _ k: Color, _ w: Double = 2) { c.stroke(p, with: .color(k), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
        func dot(_ x: Double, _ y: Double, _ r: Double, _ k: Color) { c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(k)) }
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ k: Color) { c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(k)) }
        switch lesson {
        case .onda:
            // Pezzetti d'aria: ognuno va avanti e indietro, la zona fitta cammina. Uno è colorato per seguirlo.
            let turns = 1.2 + a * 6, amp = min(13, W / turns / 7), n = 46, rows = 7, w = 2 * Double.pi * 0.55
            for j in 0..<rows { for i in 0...n { let x0 = 20 + (W - 40) * Double(i) / Double(n), k = 2 * .pi * turns / (W - 40), x = x0 + amp * sin(w * t - k * x0), mine = i == n / 2 && j == rows / 2; dot(x, 26 + Double(j) * 14, mine ? 5 : 2.4, mine ? blue : ink.opacity(0.42)) } }
            var p = Path(); for i in 0...160 { let x = 20 + (W - 40) * Double(i) / 160, k = 2 * .pi * turns / (W - 40), y = H - 48 + 26 * cos(w * t - k * x); if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) } }; line(p, blue, 2.5)
        case .bassi:
            let n = pick + 1, x0 = 24.0, w = W - 48, mid = H * 0.44, q = 62.0; box(x0 - 8, 22, 6, H - 62, 2, ink.opacity(0.7)); box(x0 + w + 2, 22, 6, H - 62, 2, ink.opacity(0.7)); box(x0 - 8, H - 42, w + 16, 4, 2, ink.opacity(0.25))
            var up = Path(), dn = Path(), now = Path(); for i in 0...140 { let u = Double(i) / 140, v = q * cos(Double(n) * .pi * u), x = x0 + w * u; for (z, y) in [(0, mid - v), (1, mid + v), (2, mid - v * cos(2 * .pi * 0.6 * t))] { let g = CGPoint(x: x, y: y); if z == 0 { i == 0 ? up.move(to: g) : up.addLine(to: g) } else if z == 1 { i == 0 ? dn.move(to: g) : dn.addLine(to: g) } else { i == 0 ? now.move(to: g) : now.addLine(to: g) } } }
            line(up, blue.opacity(0.25), 1.5); line(dn, blue.opacity(0.25), 1.5); line(now, blue, 2.5)
            // Tu: la testa si allarga dove la nota è forte.
            let v = Physics.swell(n, a), x = x0 + w * a, k = v > 0.8 ? Theme.bad : v < 0.25 ? Theme.soft : Theme.good; for r in [18.0, 27] { c.stroke(Path(ellipseIn: CGRect(x: x - r * v, y: mid - r * v, width: 2 * r * v, height: 2 * r * v)), with: .color(k.opacity(0.35)), lineWidth: 2) }; dot(x, mid, 11, k); box(x - 9, mid + 14, 18, 36, 8, k)
        case .cassa:
            let f = hz, wo = Physics.woofer(f), x = W * 0.30, bw = 96.0, top = 14.0, bh = H - 28, rate = 1.2 + a * 5, swing = sin(2 * .pi * rate * t); box(x - bw / 2, top, bw, bh, 10, ink.opacity(0.82))
            let big = min(9, 1.2 + 5 * Physics.travel(f).squareRoot()) * wo * swing, small = 2.0 * (1 - wo) * swing
            for (cy, r, d, on) in [(top + bh * 0.64, 36.0, big, wo), (top + bh * 0.22, 14.0, small, 1 - wo)] { dot(x, cy, r + 3, Color.white.opacity(0.16)); let z = r * (1 + d * 0.012); dot(x, cy, z, Color(white: 0.42)); dot(x + d * 0.35, cy, z * 0.42, on > 0.1 ? blue : Color(white: 0.6))
                // Le onde che escono: fitte se la nota è alta.
                let gap = 46 - a * 34, move = (t * 46).truncatingRemainder(dividingBy: gap); for i in 0..<Int(W * 0.5 / gap) { let R = r + 12 + Double(i) * gap + move, k = on * max(0, 1 - R / (W * 0.62)); guard k > 0.03 else { continue }; var p = Path(); p.addArc(center: CGPoint(x: x, y: cy), radius: R, startAngle: .degrees(-34), endAngle: .degrees(34), clockwise: false); if R > bw / 2 + 4 { line(p, blue.opacity(k * 0.8)) } } }
        case .valvola:
            let x = W * 0.40, y = H / 2, i = Physics.triode(grid).mA, warm = Theme.ember; c.stroke(Path(roundedRect: CGRect(x: x - 62, y: 12, width: 124, height: H - 24), cornerRadius: 56), with: .color(ink.opacity(0.35)), lineWidth: 2)
            box(x - 40, 34, 80, 6, 3, ink.opacity(0.75)); box(x - 26, H - 46, 52, 7, 3.5, warm); c.fill(Path(ellipseIn: CGRect(x: x - 48, y: H - 68, width: 96, height: 46)), with: .radialGradient(Gradient(colors: [warm.opacity(0.35), warm.opacity(0)]), center: CGPoint(x: x, y: H - 45), startRadius: 2, endRadius: 46))
            let open = 3 + a * 6; for k in -4...4 { box(x + Double(k) * 10 - (10 - open) / 2, y + 12, 10 - open, 4, 2, blue) }
            let n = Int(4 + i * 26); for k in 0..<n { let u = (t * 0.55 + Double(k) * 0.618).truncatingRemainder(dividingBy: 1), z = Double((k * 37) % 71) / 70 - 0.5; dot(x + z * 66 * (0.75 + u * 0.3), H - 52 - u * (H - 98), 2.4, warm) }
            for (yy, m, k, name) in [(H * 0.28, 24.0, warm, L("Esce")), (H * 0.74, 4.0, blue, L("Entra"))] { var p = Path(); let g = m > 9 ? min(24, i * 26) : m; for j in 0...60 { let u = Double(j) / 60, q = CGPoint(x: W * 0.68 + u * W * 0.26, y: yy + g * sin(2 * .pi * (2 * u - t * 0.8))); j == 0 ? p.move(to: q) : p.addLine(to: q) }; line(p, k, 2.5); c.draw(Text(name).font(.caption.weight(.semibold)).foregroundStyle(Theme.soft), at: CGPoint(x: W * 0.81, y: yy + 38)) }
        case .puntina:
            let l = pick == 2 ? 0.0 : 1.0, r = pick == 0 ? 0.0 : 1.0, m = sin(2 * .pi * 0.9 * t), d = Physics.stylus(l * m * 9, r * m * 9), x = W * 0.33 + d.side, y = H * 0.66 - d.up, g = 74.0
            // Il solco di fronte: due pareti a 45 gradi che si muovono da sole.
            var p = Path(); p.move(to: CGPoint(x: 8, y: y - g + 6)); p.addLine(to: CGPoint(x: x - g, y: y - g + 6)); p.addLine(to: CGPoint(x: x, y: y + 6)); p.addLine(to: CGPoint(x: x + g, y: y - g + 6)); p.addLine(to: CGPoint(x: W * 0.62, y: y - g + 6)); p.addLine(to: CGPoint(x: W * 0.62, y: H - 8)); p.addLine(to: CGPoint(x: 8, y: H - 8)); p.closeSubpath(); c.fill(p, with: .color(ink.opacity(0.82)))
            for (on, z) in [(l, -1.0), (r, 1.0)] { var q = Path(); q.move(to: CGPoint(x: x + z * g, y: y - g + 6)); q.addLine(to: CGPoint(x: x + z * 4, y: y + 2)); line(q, on > 0 ? blue : Theme.soft.opacity(0.5), 4) }
            var n = Path(); n.move(to: CGPoint(x: x - 17, y: y - 60)); n.addLine(to: CGPoint(x: x + 17, y: y - 60)); n.addLine(to: CGPoint(x: x + 8, y: y - 14)); n.addQuadCurve(to: CGPoint(x: x - 8, y: y - 14), control: CGPoint(x: x, y: y - 2)); n.closeSubpath(); c.fill(n, with: .color(Theme.ember))
            for (k, on, yy) in [(L("Sinistra"), l, H * 0.30), (L("Destra"), r, H * 0.72)] { var q = Path(); for j in 0...60 { let u = Double(j) / 60, z = CGPoint(x: W * 0.68 + u * W * 0.27, y: yy + on * 15 * sin(2 * .pi * (1.6 * u + 0.9 * t))); j == 0 ? q.move(to: z) : q.addLine(to: z) }; line(q, on > 0 ? blue : Theme.soft.opacity(0.5), 2.5); c.draw(Text(k).font(.caption.weight(.semibold)).foregroundStyle(Theme.soft), at: CGPoint(x: W * 0.815, y: yy + 28)) }
        }
    }
}
