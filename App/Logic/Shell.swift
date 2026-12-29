import Foundation

/// La stanza a cubetti e un valore per ognuno, muri compresi. La superficie dove il valore passa per una soglia è la bolla che si vede.
struct Field3 {
    var nx: Int, ny: Int, nz: Int, org: [Double], step: [Double], index: [Int32], v: [Float]
    /// Vertici (posizione e normale, sei numeri l'uno) e triangoli. Lo spazio di lavoro si riusa da un fotogramma all'altro.
    final class Desk { var work: [Float] = [], ids: [Int32] = [], v: [Float] = [], t: [Int32] = [] }
    /// `fine` 2 raddoppia i punti per lato: serve quando la bolla è piccola.
    func skin(_ level: Float, fine: Int = 1, _ d: Desk) -> (vertices: Int, indices: Int) {
        let cells: Int = (nx + 2) * (ny + 2) * (nz + 2) * fine * fine * fine
        if d.work.count < cells { d.work = [Float](repeating: 0, count: cells); d.ids = [Int32](repeating: -1, count: cells) }
        if d.v.isEmpty { d.v = [Float](repeating: 0, count: 6 * 12000); d.t = [Int32](repeating: 0, count: 6 * 12000) }
        for _ in 0..<4 {
            var n: Int32 = 0; let most = Int32(d.v.count / 6), k = sala_shell(index, Int32(nx), Int32(ny), Int32(nz), Int32(fine), org, step, v, level, &d.work, &d.ids, &d.v, most, &d.t, Int32(d.t.count), &n)
            if k >= 0 { return (Int(k), Int(n)) }; d.v = [Float](repeating: 0, count: d.v.count * 2); d.t = [Int32](repeating: 0, count: d.t.count * 2)
        }
        return (0, 0)
    }
}

/// Il fronte del suono che si allarga: per ogni punto, quanta strada fa il suono per arrivarci. Gira intorno ai mobili e si ferma ai muri.
struct Bubble {
    /// Un rimbalzo: strada dalla cassa specchiata dietro il muro, forza rispetto al diretto e da dove comincia a vedersi.
    struct Back { var field: Field3; var db: Double; var from: Double }
    var near: Field3, back: [Back]
    /// Metri dalla cassa più vicina a te, e quanta strada dura il film.
    var ear: Double, long: Double
}

extension Wave {
    static func frame(_ g: Sim.Grid, _ v: [Float]) -> Field3 { Field3(nx: g.nx, ny: g.ny, nz: g.nz, org: [g.x0, g.y0], step: [g.sx, g.sy, g.sz], index: g.index, v: v) }
    private static func spot(_ g: Sim.Grid, _ q: Int) -> SIMD3<Double> { let X = g.nx + 2, Y = g.ny + 2, p = g.pos(q % X, (q / X) % Y, q / (X * Y)); return SIMD3(p.0, p.1, p.2) }
    private static func size(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
    /// La strada più corta nell'aria. Dove la cassa si vede è una linea dritta, dietro un mobile gira l'angolo.
    static func reach(_ g: Sim.Grid, _ sources: [SIMD3<Double>]) -> [Float] {
        let n = g.index.count, X = g.nx + 2, Y = g.ny + 2, half: Double = min(g.sx, min(g.sy, g.sz)) * 0.5; var o = [Float](repeating: .infinity, count: n)
        func air(_ p: SIMD3<Double>) -> Bool {
            let i = Int(((p.x - g.x0) / g.sx).rounded(.down)) + 1, j = Int(((p.y - g.y0) / g.sy).rounded(.down)) + 1, k = Int((p.z / g.sz).rounded(.down)) + 1
            guard i > 0, j > 0, k > 0, i <= g.nx, j <= g.ny, k <= g.nz else { return false }; return g.index[i + X * (j + Y * k)] >= 0
        }
        // Una cassa può stare dentro un mobile, per esempio in una libreria: conta solo quello che si incontra dopo esserne usciti.
        func sees(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
            let w = b - a, l = size(w), m = Int(l / half); var out = air(a); guard m > 1 else { return true }
            for k in 1..<m { let free = air(a + w * (Double(k) / Double(m))); if free { out = true } else if out { return false } }; return out
        }
        for q in g.cells { let p = spot(g, q); for s in sources { let l = size(p - s); if Float(l) < o[q], sees(s, p) { o[q] = Float(l) } } }
        if !g.cells.contains(where: { o[$0].isFinite }), let s = sources.first, let q = g.cells.min(by: { size(spot(g, $0) - s) < size(spot(g, $1) - s) }) { o[q] = Float(size(spot(g, q) - s)) }
        // Il resto si allarga dai punti già raggiunti, a giri: bastano pochi perché le ombre sono piccole.
        var hop: [(Int, Float)] = []; for a in -1...1 { for b in -1...1 { for c in -1...1 where (a, b, c) != (0, 0, 0) { let w = SIMD3(Double(a) * g.sx, Double(b) * g.sy, Double(c) * g.sz); hop.append((a + X * (b + Y * c), Float(size(w)))) } } }
        let dark = g.cells.filter { !o[$0].isFinite }
        for turn in 0..<80 where !dark.isEmpty {
            var moved = false; let list = turn % 2 == 0 ? dark : dark.reversed()
            for q in list { var best = o[q]; for (d, l) in hop where g.index[q + d] >= 0 { let v = o[q + d] + l; if v < best - 1e-4 { best = v } }; if best < o[q] { o[q] = best; moved = true } }
            if !moved { break }
        }
        return padded(g, o)
    }
    /// Il valore entra di un passo nei muri e nei mobili, così la superficie arriva a toccarli.
    static func padded(_ g: Sim.Grid, _ raw: [Float]) -> [Float] {
        var o = raw; let X = g.nx + 2, Y = g.ny + 2, Z = g.nz + 2; for q in o.indices where g.index[q] < 0 { o[q] = .nan }
        for _ in 0..<3 { let a = o
            for k in 0..<Z { for j in 0..<Y { for i in 0..<X { let q = i + X * (j + Y * k); guard a[q].isNaN else { continue }; var s: Float = 0, c: Float = 0
                func take(_ ok: Bool, _ r: Int) { if ok, !a[r].isNaN, a[r].isFinite { s += a[r]; c += 1 } }
                take(i > 0, q - 1); take(i + 1 < X, q + 1); take(j > 0, q - X); take(j + 1 < Y, q + X); take(k > 0, q - X * Y); take(k + 1 < Z, q + X * Y); if c > 0 { o[q] = s / c }
            } } } }
        return o.map { $0.isFinite ? $0 : 1e3 }
    }
    static func bubble(_ g: Sim.Grid, _ sources: [SIMD3<Double>], _ images: [(at: [SIMD3<Double>], db: Double, from: Double)], ear: SIMD3<Double>, seen: ((Int, SIMD3<Double>, SIMD3<Double>) -> Bool)? = nil) -> Bubble? {
        guard g.cells.count > 20, !sources.isEmpty else { return nil }; let all = g.index.indices.map { spot(g, $0) }
        let back = images.enumerated().map { k, m -> Bubble.Back in
            let v = all.map { c -> Float in Float(m.at.map { size(c - $0) }.min() ?? 1e3) }; var f = frame(g, v)
            // In una L il muro corto non può rimandare il suono nel braccio che non vede.
            if let seen { for q in f.index.indices where f.index[q] >= 0 && !m.at.contains(where: { seen(k, $0, all[q]) }) { f.index[q] = -1 } }
            return Bubble.Back(field: f, db: m.db, from: m.from)
        }
        // La strada fino a te si legge dallo stesso campo: se in mezzo c'è un mobile, è quella che gli gira intorno.
        let v = reach(g, sources), straight = sources.map { size(ear - $0) }.min() ?? 1, mine = g.cells[g.near(ear.x, ear.y, ear.z)], way = max(straight, Double(v[mine]) - size(ear - spot(g, mine)))
        let most = g.cells.reduce(Float(0)) { max($0, v[$1] < 900 ? v[$1] : 0) }
        return Bubble(near: frame(g, v), back: back, ear: way, long: max(Double(most) * 1.15, way + 1))
    }
    /// Quello della stanza: tutte le casse insieme, e i tre posti da cui il suono torna più forte. Gli stessi della vista Rimbalzi.
    static func bubble(_ p: Project) -> Bubble? {
        let ear = SIMD3(p.ear.x, p.ear.y, p.earZ), s = p.speakers.indices.flatMap { p.drivers($0).map(\.at) }
        var places: [String: [Echo]] = [:]; for e in echoes(p) where e.thing == nil { places[e.place, default: []].append(e) }
        let best = places.values.sorted { a, b in let x = a.map(\.db).max() ?? -99, y = b.map(\.db).max() ?? -99; return x != y ? x > y : a[0].place < b[0].place }.prefix(3)
        let images = best.map { l -> (at: [SIMD3<Double>], db: Double, from: Double) in
            // La cassa specchiata sta dritta oltre il punto toccato, alla stessa distanza che il suono ha già fatto.
            let at = l.map { e -> SIMD3<Double> in let a = size(e.hit - e.from), b = max(1e-6, size(ear - e.hit)); return ear + (e.hit - ear) * ((a + b) / b) }
            return (at, l.map(\.db).max() ?? -20, zip(l, at).map { e, m in size(m - e.from) / 2 }.min() ?? 0)
        }
        let r = p.room, walls = best.map { $0.first?.wall }, plain = r.poly.count <= 4
        return bubble(Sim.grid(r), s, images, ear: ear, seen: plain ? nil : { k, from, to in
            guard let w = walls[k] else { return true }; let a = r.poly[w], b = r.poly[r.next(w)], ux: Double = to.x - from.x, uy: Double = to.y - from.y, vx: Double = b.x - a.x, vy: Double = b.y - a.y, det: Double = ux * vy - uy * vx
            guard abs(det) > 1e-9 else { return false }; let t: Double = ((a.x - from.x) * uy - (a.y - from.y) * ux) / det; return t > -0.02 && t < 1.02
        })
    }
    /// Una nota in tutta la stanza, con gli stessi decibel della mappa all'altezza delle orecchie.
    static func cloud(_ p: Project, _ hz: Double, zero: Double) -> Field3? {
        let g = Sim.grid(p.room); guard g.cells.count > 20 else { return nil }; let mix = NoteMap.blend(hz), used = Array(Set(mix.map(\.0))).sorted()
        guard let r = play(p, g, g.cells.indices.map { Sim.Ear($0) }, used.map { Sim.freqs[$0] }) else { return nil }
        let n = used.count, w = mix.map { m in (used.firstIndex(of: m.0) ?? 0, m.1) }; var v = [Float](repeating: 0, count: g.index.count)
        for (c, q) in g.cells.enumerated() { var s = 0.0; for (f, k) in w { let a = Double(r.re[c * n + f]), b = Double(r.im[c * n + f]); s += k * 10 * log10(max(1e-20, a * a + b * b)) }; v[q] = Float(s - zero) }
        return frame(g, padded(g, v))
    }
}

extension Beam {
    /// Il palloncino di una cassa: lungo dove manda tanto suono, corto dove ne manda poco. Si ferma a muri, pavimento e soffitto. Attorno all'origine, come nella scena: x, altezza, y.
    static func balloon(_ p: Project, _ n: Int, _ hz: Double) -> (at: SIMD3<Double>, v: [SIMD3<Double>], normals: [SIMD3<Double>], t: [Int32]) {
        let all = p.drivers(n), mine = all.filter { $0.whole || $0.high == (hz >= split) }, use = mine.isEmpty ? all : mine, mid = use.reduce(SIMD3<Double>.zero) { $0 + $1.at } / Double(use.count)
        let s = Pt(x: mid.x, y: mid.y), y: Double = mid.z, cone = Beam.cone(p), far: Double = min(3.4, max(1.8, hypot(p.ear.x - s.x, p.ear.y - s.y) * 1.15)), aim: Double = Beam.toward(p, n)
        let U = 64, V = 32, top: Double = p.room.height(s.x, s.y), curve = (0...180).map { d -> Double in let l: Double = max(1e-4, Beam.spread(hz, Double(d) * .pi / 180, cone)); return max(0, min(1, 1 + 20 * log10(l) / 18)) }
        let walls = (0..<U).map { i -> Double in let a: Double = aim + Double(i) / Double(U) * 2 * .pi; return max(0.02, p.ray(s, (sin(a), cos(a))) - 0.02) }
        var v: [SIMD3<Double>] = []
        for j in 0...V { let up: Double = Double(j) / Double(V) * .pi - .pi / 2, flat: Double = max(1e-6, cos(up)), rise: Double = sin(up)
            for i in 0..<U {
                let a: Double = Double(i) / Double(U) * 2 * .pi, off: Double = acos(max(-1, min(1, cos(a) * flat))) * 180 / .pi, k = min(179, Int(off)), loud: Double = curve[k] + (curve[k + 1] - curve[k]) * (off - Double(k))
                var r: Double = far * (0.12 + 0.88 * loud); r = min(r, walls[i] / flat); if rise < -1e-6 { r = min(r, max(0.02, y - 0.01) / -rise) } else if rise > 1e-6 { r = min(r, max(0.02, top - y - 0.01) / rise) }
                // Sotto un soffitto inclinato o ribassato il raggio si ferma prima.
                let dx: Double = sin(aim + a) * flat, dy: Double = cos(aim + a) * flat; if rise > 0 { for _ in 0..<24 where y + rise * r > p.room.height(s.x + dx * r, s.y + dy * r) { r *= 0.92 } }
                v.append(SIMD3(dx, rise, dy) * r)
            } }
        var t: [Int32] = [], m = [SIMD3<Double>](repeating: .zero, count: v.count)
        func face(_ a: Int, _ b: Int, _ c: Int) { let p = v[b] - v[a], q = v[c] - v[a], w = SIMD3(p.y * q.z - p.z * q.y, p.z * q.x - p.x * q.z, p.x * q.y - p.y * q.x); for k in [a, b, c] { m[k] += w }; t += [Int32(a), Int32(b), Int32(c)] }
        for j in 0..<V { for i in 0..<U { let a = j * U + i, b = j * U + (i + 1) % U, c = a + U, d = b + U; face(a, b, c); face(b, d, c) } }
        let out = zip(m, v).map { q, w -> SIMD3<Double> in let l = (q * q).sum().squareRoot(); guard l > 1e-9 else { return SIMD3(0, w.y < 0 ? -1 : 1, 0) }; return q / l }
        return (SIMD3(s.x, y, s.y), v, out, t)
    }
}

/// Un altoparlante sul frontale della cassa: dove sta, quanto è largo, se fa gli alti o suona tutto.
struct Driver3 { var at: SIMD3<Double>; var r: Double; var high: Bool; var whole: Bool }
extension Beam {
    /// Sopra questa nota si considera che suoni il tweeter. È una convenzione: il taglio vero cambia da cassa a cassa.
    static let split = 2500.0
}
extension Project {
    /// I coni della cassa `n` nella stanza, girati come lei. Se il modello non li dice, un cono solo a poco più di metà altezza.
    func drivers(_ n: Int) -> [Driver3] {
        let m = speaker, s = speakers[n], a: Double = yaw(n), w: Double = m.w / 1000, h: Double = m.h / 1000, deep: Double = m.d / 2000 + 0.006, z: Double = base(.speaker(n))
        let list = m.cones.isEmpty ? [Cone(mm: 165, y: 0.6)] : m.cones, small = list.map(\.mm).min() ?? 25, mixed = (list.map(\.mm).max() ?? 25) > small * 1.6
        return list.map { c in
            let side: Double = ((c.x ?? 0.5) - 0.5) * w, whole = c.kind == .coax || c.kind == .panel || !mixed
            return Driver3(at: SIMD3(s.x + cos(a) * side + sin(a) * deep, s.y - sin(a) * side + cos(a) * deep, z + max(0.02, min(0.98, c.y)) * h), r: max(0.012, min(c.mm / 2000, w * 0.48)), high: !whole && c.mm <= max(40, small * 1.2), whole: whole)
        }
    }
}
extension Field3 {
    /// Il volume dove il valore supera `level`, chiuso contro muri e mobili: la superficie passa per lo zero. `flip` prende quello che sta sotto.
    func solid(_ level: Float, flip: Bool = false) -> Field3 {
        var o = self; for q in v.indices { let d: Float = flip ? level - v[q] : v[q] - level; o.v[q] = index[q] < 0 && d > 0 ? -d : d }; return o
    }
}
