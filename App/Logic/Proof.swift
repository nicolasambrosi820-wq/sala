import Foundation

/// La taratura del microfono: di quanto sbaglia a ogni nota. Si legge dal file che danno i produttori.
struct MicCal: Codable, Equatable {
    var name: String, points: [Pt]
    /// Una riga per nota: frequenza e dB, separati da spazi, tab, virgole o punto e virgola. Il resto si salta.
    init?(name: String, text: String) {
        var o: [Pt] = []
        for r in text.split(whereSeparator: \.isNewline) {
            let line = r.trimmingCharacters(in: .whitespaces); guard let c = line.first, c.isNumber || c == "." else { continue }
            // Con spazi, tab o punto e virgola la virgola è quella dei decimali.
            let wide = line.contains { $0 == "\t" || $0 == " " || $0 == ";" } && !line.contains(", "), bits = line.split { wide ? $0 == "\t" || $0 == " " || $0 == ";" : $0 == "," || $0 == " " }
            let v = bits.prefix(2).compactMap { Double(wide ? $0.replacingOccurrences(of: ",", with: ".") : String($0)) }
            guard v.count == 2, v[0] > 1, v[0] < 100_000, abs(v[1]) < 60 else { continue }; o.append(Pt(x: v[0], y: v[1]))
        }
        o.sort { $0.x < $1.x }; guard o.count >= 5, o[0].x < 200, o[o.count - 1].x > 100 else { return nil }; self.name = name; points = o
    }
    /// Fuori dal file vale l'ultimo numero noto.
    func at(_ f: Double) -> Double {
        guard let k = points.firstIndex(where: { $0.x >= f }) else { return points.last?.y ?? 0 }; guard k > 0 else { return points[0].y }
        let a = points[k - 1], b = points[k]; return a.y + (b.y - a.y) * log(f / a.x) / log(max(1.000001, b.x / a.x))
    }
    func fix(_ d: [Double]) -> [Double] { zip(Audio.mf, d).map { $1 - at($0) } }
}

/// Una pagina della storia della stanza: com'era messa e quanto suonava bene quel giorno.
struct Leaf: Codable, Equatable, Identifiable {
    var id = UUID(), date: Date, score: Int
    /// Presa col microfono: la curva vera. Vuota se è solo il calcolo.
    var data: [Double]?
    /// Dove stavano casse, sub e chi ascolta: due pagine si confrontano solo se si sa cosa è cambiato.
    var spots: [Pt]
    /// Scarto fra le note in dB, dalla misura se c'è.
    var flat: Double
    /// La cosa fatta in quel momento, in parole.
    var say = ""
    init(date: Date, _ p: Project, score: Int, flat: Double, data: [Double]? = nil, say: String = "") {
        self.date = date; self.score = score; self.data = data; spots = p.spots; self.say = say; self.flat = data.map { Audio.flatness(Learn.onSim($0)) } ?? flat
    }
}
/// Due misure vere a confronto, prima e dopo lo spostamento.
struct Proof: Equatable {
    /// Quanti dB di scarto in meno: positivo vuol dire meglio.
    var gain: Double, before: Double, after: Double, moved: Double
    /// La nota che rimbombava di più prima, e di quanto è scesa.
    var note: (f: Double, down: Double)?
    static func == (a: Proof, b: Proof) -> Bool { a.gain == b.gain && a.before == b.before && a.moved == b.moved }
    /// Sotto mezzo dB due misure uguali possono già differire: non si canta vittoria.
    static let noise = 0.5
    private static func num(_ v: Double, _ d: Int = 1) -> String { String(format: "%.\(d)f", v).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }
    init?(_ a: Leaf, _ b: Leaf) {
        guard let x = a.data, let y = b.data, x.count == Audio.mf.count, y.count == x.count else { return nil }; before = a.flat; after = b.flat; gain = before - after
        moved = zip(a.spots, b.spots).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0; if a.spots.count != b.spots.count { moved = max(moved, 1) }
        let u = Learn.soft(Learn.onSim(x), 3), v = Learn.soft(Learn.onSim(y), 3), mu = Audio.level(Sim.freqs, u), mv = Audio.level(Sim.freqs, v)
        if let p = Sound(Learn.onSim(x)).peak, let k = Sim.freqs.firstIndex(where: { $0 >= p.f }) { note = (p.f, (u[k] - mu) - (v[k] - mv)) }
    }
    var say: String {
        let a = Proof.num(before), b = Proof.num(after); if abs(gain) < Self.noise { return L("Quasi uguale: la differenza sta dentro l'errore della misura.") }
        var t = gain > 0 ? L("Misurato: i bassi sono più regolari, lo scarto passa da \(a) a \(b) dB.") : L("Misurato: qui è andata peggio, lo scarto passa da \(a) a \(b) dB. Conviene tornare indietro.")
        if gain > 0, let n = note, n.down > 1 { t += " " + L("La nota che rimbombava, \(Proof.num(n.f, 0)) Hz, è scesa di \(Proof.num(n.down)) dB.") }; return t
    }
}
extension Project {
    /// Casse, sub e testa, sempre nello stesso ordine.
    var spots: [Pt] { speakers + subs.map { Pt(x: $0.x, y: $0.y) } + [ear] }
}
extension Take {
    /// Vale ancora solo se casse e sub sono dove erano quando è stata fatta. Quelle vecchie non lo dicono: si tengono buone.
    func holds(_ p: Project) -> Bool { guard let s = spots else { return true }; let now = p.speakers + p.subs.map { Pt(x: $0.x, y: $0.y) }; return s.count == now.count && zip(s, now).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 0.05 } }
}

/// Il divano intero: come arrivano i bassi a chi siede a sinistra, al centro e a destra.
struct Sofa: Equatable {
    struct Seat: Identifiable, Equatable { var id: Int, at: Pt, points: Int, plain: String }
    var seats: [Seat]
    /// Conta tutti, e un po' di più chi sta peggio: un posto ottimo non ne paga uno pessimo.
    var mean: Double { let v = seats.map { Double($0.points) }; return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) * 0.7 + v.min()! * 0.3 }
    init?(_ p: Project, stop: () -> Bool = { false }) {
        var o: [Seat] = []; for (i, q) in p.places.enumerated() { if stop() { return nil }; var t = p; t.ear = q; guard let s = Sim.solve(t) else { return nil }; let c = t.curve(s); o.append(Seat(id: i, at: q, points: Score.bass(c.sum, c.flat), plain: Sound(c.sum).plainRough)) }
        guard o.count > 1 else { return nil }; seats = o
    }
}
extension Project {
    /// I posti del divano: uno ogni 60 cm, al massimo quattro, da sinistra a destra di chi è seduto.
    var places: [Pt] {
        guard car == nil, let f = room.furniture.first(where: { ($0.kind == .divano || $0.kind == .letto || $0.kind == .lettoDoppio) && hypot($0.x - ear.x, $0.y - ear.y) < 1.1 }) else { return [] }
        let inside = f.w - (f.kind == .divano ? 0.4 : 0.2), n = min(4, max(1, Int(inside / 0.6))); guard n > 1 else { return [] }
        // Lungo il mobile; davanti e dietro si resta dove è la testa adesso.
        let a = -Double(f.turns) * .pi / 2, ahead = (sin(a), cos(a)), side = (-ahead.1, ahead.0), deep = (ear.x - f.x) * ahead.0 + (ear.y - f.y) * ahead.1, step = inside / Double(n)
        return (0..<n).map { k in let s = (Double(k) + 0.5 - Double(n) / 2) * step; return Pt(x: f.x + ahead.0 * deep + side.0 * s, y: f.y + ahead.1 * deep + side.1 * s) }.filter { room.contains($0.x, $0.y) }
    }
    /// Fra le mosse gratis già trovate, quella che migliora il divano senza togliere niente a nessun posto. Vuota se resta meglio così.
    func forAll(_ f: [Fix], now: Score, stop: () -> Bool = { false }) -> (fix: Fix, before: Sofa, after: Sofa)? {
        guard let a = Sofa(self, stop: stop) else { return nil }; var best: (Fix, Sofa)?
        for q in f where !q.buy && Score(q).exact > now.exact - 1 { if stop() { return nil }; guard let b = Sofa(q.project, stop: stop), b.seats.count == a.seats.count, zip(a.seats, b.seats).allSatisfy({ $1.points >= $0.points }), b.mean > (best?.1.mean ?? a.mean + 2) else { continue }; best = (q, b) }
        return best.map { ($0.0, a, $0.1) }
    }
}

extension Trust {
    /// Di quanto si sposta il voto, nove volte su dieci, se quello che hai scritto è un po' sbagliato: 240 stanze rifatte con misure, posizioni e casse diverse (Strumenti/margine.swift). Gli errori indipendenti si sommano in quadratura. Non comprende quanto il calcolo si scosta da una stanza vera.
    static func margin(_ p: Project) -> Int {
        let b: Double = margins["base"]!; var sum: Double = b * b; for k in ["stanza", "posto", "casse"] where !p.done.contains(k) { let m: Double = margins[k]!; sum += m * m - b * b }; return Int(sum.squareRoot().rounded(.up))
    }
    static let margins = ["base": 2.9, "stanza": 8.0, "posto": 16.1, "casse": 6.9]
}

/// Quello che vede la fotocamera camminando nella stanza, in metri, visto dall'alto: x a destra, y in basso. Da qui nasce la stanza dell'app.
struct Scan: Codable, Equatable {
    struct Wall: Codable, Equatable { var a: Pt, b: Pt, h: Double }
    struct Hole: Codable, Equatable { var kind: Opening.Kind, at: Pt, w: Double, h: Double, z: Double, open = false }
    struct Thing: Codable, Equatable { var kind: FurnitureKind, at: Pt, w: Double, d: Double, h: Double, z: Double, angle: Double }
    var walls: [Wall], holes: [Hole] = [], things: [Thing] = []

    private static func turn(_ p: Pt, _ a: Double) -> Pt { Pt(x: p.x * cos(a) - p.y * sin(a), y: p.x * sin(a) + p.y * cos(a)) }
    /// I muri in fila uno dopo l'altro. Vuoto se restano buchi più larghi di un metro.
    private static func ring(_ w: [Wall]) -> [Pt]? {
        guard w.count >= 3 else { return nil }; var left = w, row = [left.removeFirst()]
        while !left.isEmpty {
            let e = row[row.count - 1].b, k = left.indices.min { min(gap(left[$0].a, e), gap(left[$0].b, e)) < min(gap(left[$1].a, e), gap(left[$1].b, e)) }!; var n = left.remove(at: k)
            if gap(n.b, e) < gap(n.a, e) { swap(&n.a, &n.b) }; if gap(n.a, e) > 1 { return nil }; row.append(n)
        }
        guard gap(row[row.count - 1].b, row[0].a) < 1 else { return nil }
        // Pezzi dello stesso muro diventano uno solo, poi gli angoli stanno dove i muri si incontrano davvero.
        func dir(_ q: Wall) -> Double { atan2(q.b.y - q.a.y, q.b.x - q.a.x) }; func bend(_ a: Wall, _ b: Wall) -> Double { abs(sin(dir(a) - dir(b))) }
        var k = 0; while row.count > 3, k < row.count { let n = (k + 1) % row.count; if bend(row[k], row[n]) < 0.12, cos(dir(row[k]) - dir(row[n])) > 0 { row[k].b = row[n].b; row.remove(at: n); if n < k { k -= 1 } } else { k += 1 } }
        return row.indices.map { i in
            let p = row[(i + row.count - 1) % row.count], q = row[i], r = (p.b.x - p.a.x, p.b.y - p.a.y), s = (q.b.x - q.a.x, q.b.y - q.a.y), det = r.0 * s.1 - r.1 * s.0, mid = Pt(x: (p.b.x + q.a.x) / 2, y: (p.b.y + q.a.y) / 2)
            guard abs(det) > 0.05 * hypot(r.0, r.1) * hypot(s.0, s.1) else { return mid }; let t = ((q.a.x - p.a.x) * s.1 - (q.a.y - p.a.y) * s.0) / det, x = Pt(x: p.a.x + r.0 * t, y: p.a.y + r.1 * t); return gap(x, mid) < 1.2 ? x : mid
        }
    }
    private static func gap(_ a: Pt, _ b: Pt) -> Double { hypot(a.x - b.x, a.y - b.y) }
    /// La stanza dritta, col muro della TV davanti. `exact` è falso se i muri non si chiudevano e si è usato il rettangolo intorno.
    func plan() -> (plan: Recipe.Plan, exact: Bool)? {
        let good = walls.filter { Self.gap($0.a, $0.b) > 0.25 }; guard good.count >= 2, let long = good.max(by: { Self.gap($0.a, $0.b) < Self.gap($1.a, $1.b) }) else { return nil }
        func nearest(_ q: Pt) -> Wall? { good.min { off(q, $0) < off(q, $1) } }
        func off(_ q: Pt, _ w: Wall) -> Double { let l = max(1e-6, Self.gap(w.a, w.b)), t = min(1, max(0, ((q.x - w.a.x) * (w.b.x - w.a.x) + (q.y - w.a.y) * (w.b.y - w.a.y)) / (l * l))); return hypot(w.a.x + (w.b.x - w.a.x) * t - q.x, w.a.y + (w.b.y - w.a.y) * t - q.y) }
        let c = Pt(x: good.reduce(0) { $0 + $1.a.x + $1.b.x } / Double(good.count * 2), y: good.reduce(0) { $0 + $1.a.y + $1.b.y } / Double(good.count * 2))
        // Il muro davanti è quello della TV; senza TV quello di fronte al divano; se no il più lungo.
        let tv = things.first { $0.kind == .tv } ?? things.first { $0.kind == .mobileTV }, sofa = things.first { $0.kind == .divano }
        let face = tv.flatMap { nearest($0.at) } ?? sofa.flatMap { s in good.max { off(s.at, $0) < off(s.at, $1) } } ?? long
        // Lungo il muro davanti x cresce e la stanza sta sotto.
        var a = -atan2(face.b.y - face.a.y, face.b.x - face.a.x); if Self.turn(c, a).y < Self.turn(face.a, a).y { a += .pi }
        var w = good.map { Wall(a: Self.turn($0.a, a), b: Self.turn($0.b, a), h: $0.h) }
        // Un muro quasi dritto è un muro dritto: la fotocamera sbaglia di qualche grado.
        for i in w.indices { let dx = abs(w[i].a.x - w[i].b.x), dy = abs(w[i].a.y - w[i].b.y); if dy < dx * 0.09 { let y = (w[i].a.y + w[i].b.y) / 2; w[i].a.y = y; w[i].b.y = y } else if dx < dy * 0.09 { let x = (w[i].a.x + w[i].b.x) / 2; w[i].a.x = x; w[i].b.x = x } }
        let xs = w.flatMap { [$0.a.x, $0.b.x] }, ys = w.flatMap { [$0.a.y, $0.b.y] }, x0 = xs.min()!, x1 = xs.max()!, y0 = ys.min()!, y1 = ys.max()!; guard x1 - x0 > 1.2, y1 - y0 > 1.2, x1 - x0 < 25, y1 - y0 < 25 else { return nil }
        var poly = Self.ring(w), exact = true; if let q = poly { let s = q.indices.reduce(0.0) { let n = q[($1 + 1) % q.count]; return $0 + q[$1].x * n.y - n.x * q[$1].y }; if s < 0 { poly = q.reversed() } }
        if poly.map({ !Room.valid($0) || $0.count > 16 }) ?? true { exact = false; poly = [Pt(x: x0, y: y0), Pt(x: x1, y: y0), Pt(x: x1, y: y1), Pt(x: x0, y: y1)] }
        var v = poly!; let mx = v.map(\.x).min()!, my = v.map(\.y).min()!; func home(_ p: Pt) -> Pt { let q = Self.turn(p, a); return Pt(x: q.x - mx, y: q.y - my) }; v = v.map { Pt(x: $0.x - mx, y: $0.y - my) }
        // Si comincia dall'angolo davanti a sinistra, come in tutta l'app.
        let first = v.indices.min { v[$0].x + v[$0].y * 1.001 < v[$1].x + v[$1].y * 1.001 }!; v = Array(v[first...] + v[..<first]); guard Room.valid(v) else { return nil }
        let hs = good.map(\.h).filter { $0 > 1.8 }.sorted(), h = min(6, max(1.9, hs.isEmpty ? 2.7 : hs[hs.count / 2])); var r = Room(); r.poly = v; r.walls = v.map { _ in .muro }; r.ceiling = Ceiling(kind: .flat, high: h, low: min(1.6, h)); r.panels = []; r.clouds = []; r.floor = .parquet
        func along(_ q: Pt) -> (k: Int, s: Double, off: Double, long: Double) {
            v.indices.map { i -> (k: Int, s: Double, off: Double, long: Double) in let a = v[i], b = v[(i + 1) % v.count], l = max(1e-6, Self.gap(a, b)), t = ((q.x - a.x) * (b.x - a.x) + (q.y - a.y) * (b.y - a.y)) / l, c = min(l, max(0, t)); return (i, c, hypot(a.x + (b.x - a.x) * c / l - q.x, a.y + (b.y - a.y) * c / l - q.y), l) }.min { $0.off < $1.off }!
        }
        r.openings = holes.prefix(16).compactMap { o in
            let q = along(home(o.at)); guard q.off < 0.6, q.long > 0.6 else { return nil }; let wide = min(q.long - 0.1, max(0.4, o.w)); var p = Opening(kind: o.kind, wall: q.k, s: min(q.long - wide / 2 - 0.02, max(wide / 2 + 0.02, q.s)), w: wide, h: min(h - 0.05, max(0.4, o.h)), z: o.kind == .finestra ? max(0, o.z) : 0); p.z = min(p.z, max(0, h - p.h - 0.02)); p.open = o.open; return p
        }
        let screen = tv.map { home($0.at) }
        r.furniture = things.prefix(40).compactMap { t in
            let p = home(t.at); guard p.x > -0.3, p.y > -0.3, p.x < x1 - x0 + 0.3, p.y < y1 - y0 + 0.3 else { return nil }; var f = Furniture(kind: t.kind, x: p.x, y: p.y); let q = along(p)
            // Con che lato guarda la stanza: chi sta contro un muro gli dà le spalle, un divano in mezzo guarda la TV.
            let face: Double; if q.off < max(t.d, 0.3) * 0.9 + 0.25 { let a = v[q.k], b = v[(q.k + 1) % v.count]; face = atan2(b.y - a.y, b.x - a.x) + .pi / 2 } else if t.kind == .divano || t.kind == .poltrona, let s = screen { face = atan2(s.y - p.y, s.x - p.x) } else { face = t.angle + a }
            let quarter: Double = Double.pi / 2, spin: Int = Int(((face - quarter) / quarter).rounded()); f.turns = (spin % 4 + 4) % 4
            let z = t.kind.size; func near(_ v: Double, _ b: Double) -> Double { min(max(v, b * 0.4), b * 3) }; f.w = near(t.w, z.w); if !t.kind.hung { f.d = near(t.d, z.d) }; f.h = min(h - 0.02, near(t.h, z.h)); if t.kind.hung { f.z = max(0, min(h - f.h, t.z)) }; return f
        }
        let ear = r.furniture.first { $0.kind == .divano }.map { Pt(x: $0.x, y: $0.y) }; return (Recipe.Plan(room: r, speakers: [], ear: ear), exact)
    }
}

/// Dal disegno alla stanza vera vista dalla fotocamera: due angoli dello stesso muro, toccati sul pavimento, bastano.
struct Pose: Equatable {
    var o: Pt, turn: Double, drift: Double
    /// `a` e `b` sono gli angoli nel disegno, `p` e `q` gli stessi angoli visti dalla fotocamera (x a destra, y verso di te).
    init?(_ a: Pt, _ b: Pt, seen p: Pt, _ q: Pt) {
        let l = hypot(b.x - a.x, b.y - a.y), m = hypot(q.x - p.x, q.y - p.y); guard l > 0.8, m > 0.8 else { return nil }
        turn = atan2(q.y - p.y, q.x - p.x) - atan2(b.y - a.y, b.x - a.x); drift = m - l; o = Pt(x: 0, y: 0); let c = place(Pt(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)); o = Pt(x: (p.x + q.x) / 2 - c.x, y: (p.y + q.y) / 2 - c.y)
    }
    func place(_ v: Pt) -> Pt { Pt(x: v.x * cos(turn) - v.y * sin(turn) + o.x, y: v.x * sin(turn) + v.y * cos(turn) + o.y) }
}
