import SwiftUI

/// I disegni delle lezioni, tutti in un quadro di 340 per 240: lo stesso serve da copertina, fermo.
struct LessonArt {
    static let W = 340.0, H = 240.0
    static func stage(_ dark: Bool) -> Color { Color(uiColor: UIColor(hex: dark ? 0x1A1C20 : 0xEEF1F5)) }
    var lesson: Lesson, a: Double, pick: Int, t: Double, dark: Bool
    private var hz: Double { lesson == .onda ? 30 * pow(200, a) : 40 * pow(250, a) }
    private static func hue(_ h: UInt32, _ o: Double = 1) -> Color { Color(uiColor: UIColor(hex: h)).opacity(o) }
    func draw(_ whole: GraphicsContext, _ s: CGSize) {
        var c = whole; let k = min(s.width / Self.W, s.height / Self.H); c.translateBy(x: (s.width - Self.W * k) / 2, y: (s.height - Self.H * k) / 2); c.scaleBy(x: k, y: k)
        switch lesson { case .onda: wave(c); case .bassi: room(c); case .cassa: box(c); case .valvola: valve(c); case .puntina: groove(c) }
    }
    // MARK: Attrezzi
    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    private func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
    private func disc(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
    private func poly(_ l: [CGPoint], close: Bool = true) -> Path { var q = Path(); q.addLines(l); if close { q.closeSubpath() }; return q }
    /// Una superficie tonda o piegata: chiara da un lato, scura dall'altro.
    private func across(_ l: [UInt32], _ x0: Double, _ x1: Double) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: l.map { Self.hue($0) }), startPoint: p(x0, 0), endPoint: p(x1, 0)) }
    private func down(_ l: [UInt32], _ y0: Double, _ y1: Double) -> GraphicsContext.Shading { .linearGradient(Gradient(colors: l.map { Self.hue($0) }), startPoint: p(0, y0), endPoint: p(0, y1)) }
    private func pen(_ w: Double) -> StrokeStyle { StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
    private var ink: Color { dark ? Self.hue(0xE9ECF0) : Self.hue(0x24272C) }
    private var blue: Color { dark ? Self.hue(0x5AA2FF) : Self.hue(0x0A62DE) }
    private func say(_ c: GraphicsContext, _ s: String, _ x: Double, _ y: Double, _ on: Double = 0.75, _ at: UnitPoint = .center) { c.draw(Text(s).font(.system(size: 11, weight: .semibold)).foregroundStyle(ink.opacity(on)), at: p(x, y), anchor: at) }
    /// Un altoparlante tagliato a metà, visto di fianco. `d` è quanto è uscito il cono.
    private func driver(_ c: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ d: Double, _ on: Double = 1) {
        let back = x - r * 0.98
        for z in [-1.0, 1] { // cestello
            c.stroke(poly([p(x - 1, y + z * r * 1.10), p(x - r * 0.10, y + z * r * 1.02), p(x - r * 0.60, y + z * r * 0.50)], close: false), with: .color(Self.hue(0x7E848C)), style: pen(max(1.6, r * 0.07)))
        }
        // Magnete, polo e bobina di rame.
        c.fill(rect(back, y - r * 0.52, r * 0.40, r * 1.04, 2), with: down([0x5A5F67, 0x2A2D32, 0x17191C], y - r * 0.5, y + r * 0.5)); c.fill(rect(back + r * 0.40, y - r * 0.52, r * 0.07, r * 1.04, 1), with: down([0xDDE1E6, 0x8C929A], y - r * 0.5, y + r * 0.5)); c.fill(rect(back, y - r * 0.13, r * 0.62, r * 0.26, 1.5), with: down([0xE2E5E9, 0x8F959D], y - r * 0.13, y + r * 0.13))
        for z in [-1.0, 1] { for i in 0..<5 { c.fill(disc(back + r * 0.42 + Double(i) * r * 0.055 + d, y + z * r * 0.185, r * 0.030), with: .color(Self.hue(0xD07A3A))) } }
        for z in [-1.0, 1] { // cono, bordo di gomma e centratore
            c.fill(poly([p(x - r * 0.42 + d, y + z * r * 0.17), p(x - r * 0.10 + d, y + z * r * 0.80), p(x - r * 0.04 + d, y + z * r * 0.80), p(x - r * 0.34 + d, y + z * r * 0.17)]), with: down(z < 0 ? [0x4A4F57, 0x23262A] : [0x23262A, 0x50555E], y - r, y + r))
            var g = Path(); g.move(to: p(x - r * 0.07 + d, y + z * r * 0.80)); g.addQuadCurve(to: p(x - 1, y + z * r * 1.02), control: p(x + r * 0.16 + d * 0.5, y + z * r * 0.93)); c.stroke(g, with: .color(Self.hue(0x121315)), style: pen(max(1.8, r * 0.075)))
            var q = Path(); q.move(to: p(x - r * 0.42 + d, y + z * r * 0.19)); for j in 1...6 { q.addLine(to: p(x - r * 0.46 + d * (1 - Double(j) / 6) + (j % 2 == 0 ? r * 0.03 : -r * 0.03), y + z * (r * 0.19 + r * 0.33 * Double(j) / 6))) }; c.stroke(q, with: .color(Self.hue(0xC79A5B)), style: pen(1.2))
        }
        var cap = Path(); cap.move(to: p(x - r * 0.36 + d, y - r * 0.24)); cap.addQuadCurve(to: p(x - r * 0.36 + d, y + r * 0.24), control: p(x - r * 0.02 + d, y)); c.stroke(cap, with: .color(on > 0.1 ? blue : Self.hue(0x5A5F67)), style: pen(max(2, r * 0.08)))
    }
    private func scope(_ c: GraphicsContext, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ amp: Double, _ hue: Color, _ name: String, turns: Double = 2, speed: Double = 0.8) {
        c.fill(rect(x, y, w, h, 10), with: .color(ink.opacity(dark ? 0.08 : 0.055))); c.stroke(poly([p(x + 10, y + h / 2), p(x + w - 10, y + h / 2)], close: false), with: .color(ink.opacity(0.18)), style: pen(1)); var q = Path()
        for j in 0...80 { let u = Double(j) / 80, z = p(x + 10 + u * (w - 20), y + h / 2 - amp * sin(2 * .pi * (turns * u - speed * t))); j == 0 ? q.move(to: z) : q.addLine(to: z) }
        c.stroke(q, with: .color(hue), style: pen(2.4)); say(c, name, x + w / 2, y + h + 10)
    }
    // MARK: Le cinque lezioni
    private func wave(_ c: GraphicsContext) {
        // La membrana spinge, l'aria davanti si addensa e la zona fitta cammina. Un pezzetto è blu per seguirlo.
        let x0 = 62.0, L = Self.W - x0 - 12, turns = 1.1 + a * 6, k = 2 * .pi * turns / L, amp = min(11, L / turns / 7), w = 2 * Double.pi * 0.55, n = 52, rows = 10
        for j in 0..<rows { for i in 0...n { let r = x0 + L * (Double(i) + (j % 2 == 0 ? 0 : 0.5)) / Double(n + 1), x = r + amp * sin(w * t - k * (r - x0)), tight = -cos(w * t - k * (r - x0)), mine = i == n / 2 && j == 4; c.fill(disc(x, 24 + Double(j) * 11.5, mine ? 5.5 : 2.3), with: .color(mine ? blue : ink.opacity(0.30 + 0.28 * max(0, tight)))) } }
        c.fill(rect(8, 12, 12, 128, 4), with: across([0x9A6B43, 0x6E4629], 8, 20)); driver(c, x0 - 8, 76, 42, amp * sin(w * t) * 0.8)
        let y0 = 192.0; c.stroke(poly([p(x0, y0), p(x0 + L, y0)], close: false), with: .color(ink.opacity(0.2)), style: pen(1)); var q = Path(), under = Path()
        for i in 0...180 { let x = x0 + L * Double(i) / 180, y = y0 + 26 * cos(w * t - k * (x - x0)); i == 0 ? q.move(to: p(x, y)) : q.addLine(to: p(x, y)); if i == 0 { under.move(to: p(x, y0)) }; under.addLine(to: p(x, y)) }; under.addLine(to: p(x0 + L, y0)); under.closeSubpath()
        c.fill(under, with: .color(blue.opacity(0.12))); c.stroke(q, with: .color(blue), style: pen(2.6)); say(c, L10.tight, x0 - 6, y0 - 24, 0.6, .trailing); say(c, L10.loose, x0 - 6, y0 + 24, 0.6, .trailing)
        // Quanto è lunga, da un fronte al successivo.
        let l = L / turns; if l < L * 0.96 { let x = x0 + 4; c.stroke(poly([p(x, 232), p(x + l, 232)], close: false), with: .color(ink.opacity(0.55)), style: pen(1.6)); for e in [x, x + l] { c.stroke(poly([p(e, 228), p(e, 236)], close: false), with: .color(ink.opacity(0.55)), style: pen(1.6)) } }
    }
    private func room(_ c: GraphicsContext) {
        let n = pick + 1, x0 = 26.0, w = Self.W - 52, top = 16.0, h = 176.0, beat = cos(2 * .pi * 0.6 * t)
        // La pressione colora l'aria: blu dove spinge, arancio dove tira.
        let air: [Color] = (0...48).map { i in let v: Double = cos(Double(n) * .pi * Double(i) / 48) * beat; return (v > 0 ? blue : Self.hue(0xE8823A)).opacity(0.04 + 0.36 * abs(v)) }; c.fill(rect(x0, top, w, h), with: .linearGradient(Gradient(colors: air), startPoint: p(x0, 0), endPoint: p(x0 + w, 0)))
        for x in [x0 - 12, x0 + w] { c.fill(rect(x, top - 10, 12, h + 20), with: across([0xCFC8BC, 0xB5AD9F], x, x + 12)) }; c.fill(rect(x0 - 12, top - 10, w + 24, 10), with: .color(Self.hue(0xD8D2C7))); c.fill(rect(x0 - 12, top + h, w + 24, 12), with: down([0xB07C4E, 0x8A5C38], top + h, top + h + 12))
        // La cassa contro il muro.
        c.fill(rect(x0 + 5, top + h - 74, 30, 74, 3), with: across([0x7B4F30, 0x5C3820], x0, x0 + 34)); c.fill(rect(x0 + 32, top + h - 74, 4, 74, 1.5), with: .color(Self.hue(0x1B1C1F)))
        var up = Path(), dn = Path(), now = Path(); let mid = top + 62, q = 44.0
        for i in 0...140 { let u = Double(i) / 140, v = q * cos(Double(n) * .pi * u), x = x0 + w * u; let l = [p(x, mid - v), p(x, mid + v), p(x, mid - v * beat)]; if i == 0 { up.move(to: l[0]); dn.move(to: l[1]); now.move(to: l[2]) } else { up.addLine(to: l[0]); dn.addLine(to: l[1]); now.addLine(to: l[2]) } }
        c.stroke(up, with: .color(ink.opacity(0.22)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 4])); c.stroke(dn, with: .color(ink.opacity(0.22)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 4])); c.stroke(now, with: .color(blue), style: pen(2.8))
        // Tu, in piedi: l'alone intorno alla testa è quanto senti forte.
        let v = Physics.swell(n, a), x = min(x0 + w - 12, max(x0 + 48, x0 + w * a)), g = top + h, e = v > 0.8 ? Self.hue(0xD0451F) : v < 0.25 ? Self.hue(0x8A9099) : Self.hue(0x2F9A5C); for r in [20.0, 30] { c.stroke(disc(x, g - 92, 9 + r * v), with: .color(e.opacity(0.5)), lineWidth: 2) }
        c.fill(rect(x - 11, g - 78, 22, 44, 10), with: across([0x3C4654, 0x232A34], x - 11, x + 11)); c.fill(rect(x - 9, g - 42, 8, 42, 3), with: .color(Self.hue(0x5B6472))); c.fill(rect(x + 1, g - 42, 8, 42, 3), with: .color(Self.hue(0x4A525F))); c.fill(disc(x, g - 92, 10), with: .radialGradient(Gradient(colors: [Self.hue(0xE3B08C), Self.hue(0xBE8562)]), center: p(x - 3, g - 95), startRadius: 1, endRadius: 13))
        // Sotto, la stessa cosa detta con una riga: dove è forte e dove sparisce.
        let loud: [Color] = (0...48).map { i in let z: Double = Physics.swell(n, Double(i) / 48); return Self.hue(0xD0451F, 0.10 + 0.75 * z * z) }; c.fill(rect(x0, 216, w, 10, 5), with: .linearGradient(Gradient(colors: loud), startPoint: p(x0, 0), endPoint: p(x0 + w, 0))); c.fill(poly([p(x0 + w * a - 6, 236), p(x0 + w * a + 6, 236), p(x0 + w * a, 227)]), with: .color(ink))
    }
    private func box(_ c: GraphicsContext) {
        let f = hz, wo = Physics.woofer(f), rate = 1.2 + a * 5, swing = sin(2 * .pi * rate * t), x = 26.0, y = 10.0, w = 112.0, h = 220.0, front = x + w
        // Il mobile aperto di lato: legno, lana dentro, e il tubo dell'accordo.
        c.fill(rect(x, y, w, h, 5), with: down([0xA36F45, 0x7C4F2F], y, y + h)); c.fill(rect(x + 9, y + 9, w - 18, h - 18, 2), with: .color(Self.hue(dark ? 0x2A2521 : 0x3B322B)))
        c.drawLayer { l in l.clip(to: rect(x + 9, y + 9, w - 18, h - 18)); for i in 0..<46 { let v = Double(i) / 45; l.fill(disc(x + 13 + 4 * sin(Double(i) * 2.4), y + 10 + v * (h - 20), 8 + 2.5 * sin(Double(i) * 1.7)), with: .color(Self.hue(i % 2 == 0 ? 0xCFC7B8 : 0xBDB4A3))) } }
        c.fill(rect(front - 9, y, 9, h, 2), with: across([0x8A5A36, 0xB98050], front - 9, front)); for z in [y + h - 34, y + h - 18] { c.fill(rect(front - 46, z, 46, 3, 1.5), with: .color(Self.hue(0x111214))) }; c.fill(rect(front - 9, y + h - 31, 9.5, 13), with: .color(Self.hue(dark ? 0x2A2521 : 0x3B322B)))
        // Il filtro che divide la nota.
        c.fill(rect(x + 16, y + 92, 24, 34, 2), with: .color(Self.hue(0x2F6B4F))); for i in 0..<2 { c.fill(disc(x + 28, y + 101 + Double(i) * 16, 6.5), with: .color(Self.hue(0xC47A3C))); c.fill(disc(x + 28, y + 101 + Double(i) * 16, 2.6), with: .color(Self.hue(0x2F6B4F))) }
        let big = min(9, 1.2 + 5 * Physics.travel(f).squareRoot()) * wo * swing, small = 2.2 * (1 - wo) * swing, wy = y + 142.0, ty = y + 44.0
        for (cy, on) in [(ty, 1 - wo), (wy, wo)] { c.stroke(poly([p(x + 40, y + 104), p(x + 52, cy)], close: false), with: .color(blue.opacity(0.15 + 0.85 * on)), style: pen(1 + 2.4 * on)) }
        for (cy, r, on) in [(wy, 46.0, wo), (ty, 16.0, 1 - wo)] { let gap = 40 - a * 27, move = (t * 46).truncatingRemainder(dividingBy: gap); for i in 0..<Int(170 / gap) { let R = r * 0.7 + Double(i) * gap + move, k = on * max(0, 1 - R / 190); guard k > 0.03 else { continue }; var q = Path(); q.addArc(center: p(front - r * 0.25, cy), radius: R, startAngle: .degrees(-40), endAngle: .degrees(40), clockwise: false); if R > r * 0.45 { c.stroke(q, with: .color(blue.opacity(k * 0.85)), style: pen(r > 20 ? 3 : 2)) } } }
        driver(c, front, wy, 46, big, wo)
        // Quello piccolo: una cupola di seta davanti al suo magnete.
        c.fill(rect(front - 34, ty - 14, 22, 28, 3), with: down([0x5A5F67, 0x17191C], ty - 14, ty + 14)); c.fill(rect(front - 12, ty - 19, 11, 38, 2), with: down([0xDDE1E6, 0x8C929A], ty - 19, ty + 19)); var dome = Path(); dome.move(to: p(front - 2 + small, ty - 10)); dome.addQuadCurve(to: p(front - 2 + small, ty + 10), control: p(front + 13 + small, ty)); dome.closeSubpath(); c.fill(dome, with: .color(wo < 0.9 ? blue : Self.hue(0x4A4F57)))
        say(c, "\(Int((100 * (1 - wo)).rounded()))%", Self.W - 10, ty, 0.35 + 0.6 * (1 - wo), .trailing); say(c, "\(Int((100 * wo).rounded()))%", Self.W - 10, wy, 0.35 + 0.6 * wo, .trailing)
    }
    private func valve(_ c: GraphicsContext) {
        let grid = -3 + a * 2.4, i = Physics.triode(grid).mA, x = 92.0, warm = Self.hue(0xFF9A3C)
        var glass = Path(); glass.move(to: p(x - 58, 206)); glass.addLine(to: p(x - 58, 74)); glass.addCurve(to: p(x, 8), control1: p(x - 58, 34), control2: p(x - 30, 22)); glass.addCurve(to: p(x + 58, 74), control1: p(x + 30, 22), control2: p(x + 58, 34)); glass.addLine(to: p(x + 58, 206)); glass.closeSubpath()
        c.fill(glass, with: .color(dark ? Self.hue(0x24201C) : Self.hue(0x2C2823))); c.fill(glass, with: .radialGradient(Gradient(colors: [warm.opacity(0.50), warm.opacity(0)]), center: p(x, 186), startRadius: 4, endRadius: 110))
        // In cima la macchia a specchio che tiene il vuoto.
        c.drawLayer { l in l.clip(to: glass); l.fill(rect(x - 60, 0, 120, 40), with: down([0xC9CDD3, 0x6A6F77, 0x2C2823], 6, 40)) }
        c.fill(rect(x - 62, 204, 124, 26, 5), with: across([0x111214, 0x3A3D43, 0x111214], x - 62, x + 62)); for j in 0..<5 { c.fill(rect(x - 44 + Double(j) * 20, 229, 7, 11, 2), with: across([0xE9D29A, 0xA57F35], x - 44 + Double(j) * 20, x - 37 + Double(j) * 20)) }
        // Sopra la placca, in mezzo la griglia, sotto il filo caldo.
        c.fill(rect(x - 44, 62, 88, 14, 3), with: down([0x9AA0A8, 0x4E535A], 62, 76)); for z in [-1.0, 1] { c.fill(rect(x + z * 41 - 3, 62, 6, 34, 2), with: .color(Self.hue(0x5D626A))) }
        let open = 3 + a * 7; for k in -3...3 { let r = (13 - open) / 2; c.fill(disc(x + Double(k) * 13, 128, max(1.6, r)), with: .radialGradient(Gradient(colors: [Self.hue(0x9CC6FF), Self.hue(0x1F62C4)]), center: p(x + Double(k) * 13 - 1, 126.5), startRadius: 0.4, endRadius: 5)) }
        c.fill(rect(x - 34, 182, 68, 10, 5), with: down([0xFFE3B0, 0xFF9A3C, 0xC9541A], 182, 192))
        let n = Int(5 + i * 30); for k in 0..<n { let u = (t * 0.5 + Double(k) * 0.618).truncatingRemainder(dividingBy: 1), z = Double((k * 37) % 71) / 70 - 0.5; c.fill(disc(x + z * 62 * (0.85 + u * 0.3), 178 - u * 98, 2.5), with: .color(Self.hue(0xFFD9A0, 0.95 - u * 0.25))) }
        // Quelli fermati dalla griglia tornano indietro.
        for k in 0..<Int(10 * (1 - a)) { let u = abs((t * 0.7 + Double(k) * 0.37).truncatingRemainder(dividingBy: 1) * 2 - 1), z = Double((k * 23) % 31) / 30 - 0.5; c.fill(disc(x + z * 60, 178 - (1 - u) * 34, 2.2), with: .color(Self.hue(0xFFD9A0, 0.45))) }
        c.stroke(glass, with: .color(Color.white.opacity(dark ? 0.35 : 0.65)), style: pen(2)); var shine = Path(); shine.move(to: p(x - 46, 190)); shine.addLine(to: p(x - 46, 82)); shine.addQuadCurve(to: p(x - 32, 46), control: p(x - 46, 58)); c.stroke(shine, with: .color(Color.white.opacity(0.28)), style: pen(5))
        for (y, s) in [(69.0, L("Placca")), (128, L("Griglia")), (187, L("Filo caldo"))] { c.stroke(poly([p(x + 50, y), p(x + 72, y)], close: false), with: .color(Color.white.opacity(0)), style: pen(1)); c.stroke(poly([p(x + 60, y), p(x + 72, y)], close: false), with: .color(ink.opacity(0.4)), style: pen(1.2)); say(c, s, x + 76, y, 0.75, .leading) }
        scope(c, 238, 20, 94, 76, min(30, 3 + i * 27), warm, L("Esce")); scope(c, 238, 136, 94, 62, 4, blue, L("Entra"))
    }
    private func groove(_ c: GraphicsContext) {
        let l = pick == 2 ? 0.0 : 1.0, r = pick == 0 ? 0.0 : 1.0, m = sin(2 * .pi * 0.9 * t), d = Physics.stylus(l * m * 9, r * m * 9), x = 112 + d.side, y = 172 - d.up, g = 82.0, top = y - g + 8
        // Il disco tagliato: due pareti a 45 gradi, e quelle dietro che si allontanano.
        for q in stride(from: 5.0, through: 1, by: -1) { let z = q * 7, u = sin(2 * .pi * (0.9 * t - q * 0.11)), e = Physics.stylus(l * u * 9, r * u * 9), bx = 112 + e.side + z * 0.5, by = 172 - e.up - z, bt = by - g + 8, f = 0.14 + 0.05 * q; c.fill(poly([p(0, bt), p(bx - g, bt), p(bx, by + 8), p(bx + g, bt), p(224, bt), p(224, 240), p(0, 240)]), with: .color(Color(white: dark ? f + 0.10 : f))) }
        c.fill(poly([p(0, top), p(x - g, top), p(x, y + 8), p(x + g, top), p(224, top), p(224, 240), p(0, 240)]), with: down([0x3A3C42, 0x141518], 90, 240))
        for (on, z) in [(l, -1.0), (r, 1.0)] { c.stroke(poly([p(x + z * g, top), p(x + z * 5, y + 3)], close: false), with: .color(on > 0 ? blue : Color(white: 0.45)), style: pen(on > 0 ? 5 : 3)) }
        // La puntina: il diamante, e il braccetto che la porta su alla testina.
        c.stroke(poly([p(x, y - 74), p(x + 62, y - 130)], close: false), with: across([0xEEF1F4, 0x8C929A], x, x + 62), style: pen(11)); c.fill(rect(x + 40, y - 160, 74, 40, 6), with: down([0x4A4F57, 0x1B1D20], y - 160, y - 120)); c.fill(rect(x + 50, y - 150, 24, 8, 2), with: .color(blue))
        c.fill(poly([p(x - 15, y - 78), p(x + 15, y - 78), p(x + 12, y - 34), p(x - 12, y - 34)]), with: across([0xF3F6F9, 0x9AA3AD], x - 15, x + 15)); var tip = Path(); tip.move(to: p(x - 12, y - 34)); tip.addLine(to: p(x + 12, y - 34)); tip.addLine(to: p(x + 6.5, y - 6)); tip.addQuadCurve(to: p(x - 6.5, y - 6), control: p(x, y + 4)); tip.closeSubpath()
        c.fill(tip, with: across([0xE6FAFF, 0x9CD3E8, 0x4E93B5], x - 12, x + 12)); c.stroke(poly([p(x - 4, y - 33), p(x - 2, y - 6)], close: false), with: .color(Color.white.opacity(0.8)), style: pen(1.2))
        c.stroke(poly([p(x + d.side * 0.2, y - 6), p(x + d.side * 2.2, y - 6 - d.up * 2.2)], close: false), with: .color(Self.hue(0xE8823A, abs(m) * 0.9)), style: pen(3))
        scope(c, 238, 40, 94, 58, l * 17, l > 0 ? blue : ink.opacity(0.35), L("Sinistra"), turns: 1.6, speed: -0.9); scope(c, 238, 138, 94, 58, r * 17, r > 0 ? blue : ink.opacity(0.35), L("Destra"), turns: 1.6, speed: -0.9)
    }
    private enum L10 { static var tight: String { L("Fitta") }; static var loose: String { L("Rada") } }
}
