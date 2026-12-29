import Foundation

struct Cx {
    var re: Double, im: Double
    init(_ r: Double, _ i: Double = 0) { re = r; im = i }
    static func * (a: Cx, b: Cx) -> Cx { Cx(a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re) }
    static func * (a: Cx, k: Double) -> Cx { Cx(a.re * k, a.im * k) }
    static func + (a: Cx, b: Cx) -> Cx { Cx(a.re + b.re, a.im + b.im) }
    static func / (a: Cx, b: Cx) -> Cx { let d = b.re * b.re + b.im * b.im; return Cx((a.re * b.re + a.im * b.im) / d, (a.im * b.re - a.re * b.im) / d) }
    var abs: Double { hypot(re, im) }
}
func dB(_ x: Double) -> Double { 20 * log10(max(x, 1e-9)) }

/// Risultato della simulazione: come si sentirebbe, dal punto d'ascolto, una cassa messa in ogni cella.
struct Solution {
    var re: [Float], im: [Float], layers: [[Int32]], nx: Int, ny: Int, sx: Double, sy: Double, x0: Double, y0: Double
    /// La stessa stanza ascoltata un po' più in là: due punti in diagonale, a circa 20 cm.
    var around: [Solution] = []
    func cell(_ layer: Int, _ p: Pt) -> Int {
        let i0 = (p.x - x0) / sx - 0.5, j0 = (p.y - y0) / sy - 0.5
        let q = Int(j0.rounded()) * nx + Int(i0.rounded())
        if i0 > -0.5, j0 > -0.5, Int(i0.rounded()) < nx, Int(j0.rounded()) < ny, layers[layer][q] >= 0 { return Int(layers[layer][q]) }
        var best = 0, bd = Double.infinity
        for j in 0..<ny { for i in 0..<nx { let r = layers[layer][j * nx + i]; if r >= 0 { let d = (Double(i) - i0) * (Double(i) - i0) + (Double(j) - j0) * (Double(j) - j0); if d < bd { bd = d; best = Int(r) } } } }
        return best
    }
    /// Il punto esatto, non la cella più vicina: i sedici posti intorno coi loro pesi.
    func spot(_ layer: Int, _ p: Pt) -> [(Int, Double)] {
        let map = layers[layer], u = (p.x - x0) / sx - 0.5, v = (p.y - y0) / sy - 0.5, c = cell(layer, p); guard let q = map.firstIndex(of: Int32(c)) else { return [(c, 1)] }
        func at(_ i: Int, _ j: Int) -> Int? { i >= 0 && j >= 0 && i < nx && j < ny && map[j * nx + i] >= 0 ? j * nx + i : nil }
        let across = Cubic.around(q, u - Double(q % nx)) { at($0 % nx + ($1 ? 1 : -1), $0 / nx) }
        return across.flatMap { a in Cubic.around(a.0, v - Double(q / nx)) { at($0 % nx, $0 / nx + ($1 ? 1 : -1)) }.map { (Int(map[$0.0]), $0.1 * a.1) } }
    }
    /// Come suona da lì una sorgente, nota per nota.
    func tone(_ spot: [(Int, Double)]) -> [Cx] {
        var a = [Double](repeating: 0, count: Sim.nf), b = a; for (c, w) in spot { let o = c * Sim.nf; for i in 0..<Sim.nf { a[i] += Double(re[o + i]) * w; b[i] += Double(im[o + i]) * w } }
        return zip(a, b).map { Cx($0, $1) }
    }
    func value(_ cell: Int, _ f: Int) -> Cx { let o = cell * Sim.nf + f; return Cx(Double(re[o]), Double(im[o])) }
}

/// Interpolazione cubica tra celle vicine. Dove manca il vicino c'è un muro, e un muro specchia.
enum Cubic {
    static func around(_ c: Int, _ offset: Double, _ next: (Int, Bool) -> Int?) -> [(Int, Double)] {
        let up = offset >= 0, t = min(0.5, abs(offset)), back = next(c, !up) ?? c, one = next(c, up), a = one ?? c, b = one.map { next($0, up) ?? $0 } ?? back
        return [(back, -t * (t - 1) * (t - 2) / 6), (c, (t + 1) * (t - 1) * (t - 2) / 2), (a, -(t + 1) * t * (t - 2) / 2), (b, (t + 1) * t * (t - 1) / 6)]
    }
}
enum Sim {
    static let nf = 96
    static let freqs: [Double] = (0..<nf).map { 16 * pow(200 / 16, Double($0) / Double(nf - 1)) }
    /// Dal coefficiente da manuale a quanto cede il muro. In camera riverberante il suono arriva da tutte le direzioni: vale la formula di Paris, qui girata al contrario.
    /// Oltre 0,95 è un'apertura: il suono esce e non torna.
    static func admittance(_ a: Double) -> Double {
        if a >= 0.95 { return 1 }; let a = max(0, a); if a < 1e-4 { return a / 8 }
        func paris(_ y: Double) -> Double { 8 * y * (1 + y / (1 + y) - 2 * y * log(1 + 1 / y)) }
        var lo = 0.0, hi = 0.64; for _ in 0..<40 { let m = (lo + hi) / 2; if paris(m) < a { lo = m } else { hi = m } }; return (lo + hi) / 2
    }

    struct Grid {
        var nx = 0, ny = 0, nz = 0, sx = 0.0, sy = 0.0, sz = 0.0, x0 = 0.0, y0 = 0.0
        var nb: [Int32] = [], K: [Float] = [], loss: [Float] = [], index: [Int32] = [], cells: [Int] = []
        /// Le celle tagliate da un mobile, da un muro interno o da un soffitto ribassato: quanto cambiano i loro sei scambi e quanta aria tengono. Così ogni cosa conta per la misura vera, non arrotondata alla cella.
        var odd: [Int32] = [], oddW: [Float] = [], air: [Float] = []
        /// La stessa spinta in una cella con meno aria fa più pressione.
        func fed(_ s: [(Int32, Float)]) -> [(Int32, Float)] { air.isEmpty ? s : s.map { ($0.0, $0.1 / air[Int($0.0)]) } }
        func id(_ i: Int, _ j: Int, _ k: Int) -> Int { i + (nx + 2) * (j + (ny + 2) * k) }
        func pos(_ i: Int, _ j: Int, _ k: Int) -> (Double, Double, Double) { (x0 + (Double(i) - 0.5) * sx, y0 + (Double(j) - 0.5) * sy, (Double(k) - 0.5) * sz) }
        func near(_ x: Double, _ y: Double, _ z: Double) -> Int {
            let i = Int(((x - x0) / sx + 0.5).rounded()), j = Int(((y - y0) / sy + 0.5).rounded()), k = Int((z / sz + 0.5).rounded()); if i > 0, j > 0, k > 0, i <= nx, j <= ny, k <= nz, index[id(i, j, k)] >= 0 { return Int(index[id(i, j, k)]) }
            var b = 0, bd = Double.infinity; let X = nx + 2, Y = ny + 2
            for (m, q) in cells.enumerated() { let p = pos(q % X, (q / X) % Y, q / (X * Y)); let d = (p.0 - x) * (p.0 - x) + (p.1 - y) * (p.1 - y) + (p.2 - z) * (p.2 - z); if d < bd { bd = d; b = m } }
            return b
        }
        // The C integrator uses c=343. Scale all three spatial steps together
        // to preserve the Courant number at the physical propagation time.
        var speed = 343.0, stretch = [1.0,1.0,1.0]
        var sides: [Double] { let k = 343 / speed; return [sx * k * stretch[0], sy * k * stretch[1], sz * k * stretch[2]] }
        var dt: Double { sala_dt(sides) }
        private func link(_ m: Int, _ s: Int) -> Int? { let o = nb[m * 6 + s]; return Int(o) < cells.count ? Int(o) : nil }
        private func offset(_ m: Int, _ x: Double, _ y: Double, _ z: Double) -> (Double, Double, Double) { let q = cells[m], X = nx + 2, Y = ny + 2, p = pos(q % X, (q / X) % Y, q / (X * Y)); return ((x - p.0) / sx, (y - p.1) / sy, (z - p.2) / sz) }
        /// Una sorgente o un orecchio nel punto esatto: 64 celle coi loro pesi. Seguendo i vicini non attraversa mai un piano o un mobile.
        func spread(_ x: Double, _ y: Double, _ z: Double) -> [(Int32, Float)] {
            let m = near(x, y, z), d = offset(m, x, y, z)
            return Cubic.around(m, d.0) { link($0, $1 ? 0 : 1) }.flatMap { a in Cubic.around(a.0, d.1) { link($0, $1 ? 2 : 3) }.flatMap { b in Cubic.around(b.0, d.2) { link($0, $1 ? 4 : 5) }.map { (Int32($0.0), Float($0.1 * b.1 * a.1)) } } }
        }
        /// Un piano orizzontale alla quota esatta: per ogni posto quattro celle in colonna.
        func layer(_ z: Double, only: [Pt]? = nil) -> (map: [Int32], ears: [Ear]) {
            let k = max(1, min(nz, Int((z / sz + 0.5).rounded()))); var map = [Int32](repeating: -1, count: nx * ny), o: [Ear] = []
            for j in 1...ny { for i in 1...nx { let m = index[id(i, j, k)]; if m >= 0, only.map({ v in let p = pos(i, j, k); return v.contains { abs($0.x - p.0) < sx * 3.2 && abs($0.y - p.1) < sy * 3.2 } }) ?? true { map[(j - 1) * nx + i - 1] = Int32(o.count); o.append(Ear(Cubic.around(Int(m), z / sz + 0.5 - Double(k)) { link($0, $1 ? 4 : 5) })) } } }
            return (map, o)
        }
    }
    /// Un punto d'ascolto: quattro celle e i loro pesi.
    struct Ear { var c: [Int32], w: [Float]; init(_ v: [(Int, Double)]) { c = v.map { Int32($0.0) }; w = v.map { Float($0.1) } }; init(_ m: Int) { c = [Int32](repeating: Int32(m), count: 4); w = [1, 0, 0, 0] } }
    static func grid(_ r: Room, fine: Double = 1, overlay: LFOverlay? = nil) -> Grid {
        // I rientri di porte e finestre fanno parte della stanza: l'aria arriva fino al vetro.
        let turn = r.poly.indices.reduce(0.0) { let a = r.poly[$1], c = r.poly[r.next($1)]; return $0 + a.x * c.y - c.x * a.y } > 0 ? 1.0 : -1.0
        let nooks = r.openings.compactMap { o -> Nook? in guard let d = o.deep, d > 0.02, r.poly.indices.contains(o.wall), r.length(o.wall) > 0.05 else { return nil }; let a = r.poly[o.wall], c = r.poly[r.next(o.wall)], l = r.length(o.wall), e = Pt(x: (c.x - a.x) / l, y: (c.y - a.y) / l); return Nook(wall: o.wall, a: a, e: e, n: Pt(x: e.y * turn, y: -e.x * turn), s0: o.s - o.w / 2, s1: o.s + o.w / 2, z0: o.z < 0.03 ? 0 : o.z, z1: o.z + o.h, deep: d, back: o.alpha) }
        var b = r.bounds; for q in nooks { for s in [q.s0, q.s1] { let x = q.a.x + q.e.x * s + q.n.x * q.deep, y = q.a.y + q.e.y * s + q.n.y * q.deep; b = (min(b.x0, x), min(b.y0, y), max(b.x1, x), max(b.y1, y)) } }
        let H = r.ceiling.kind == .flat ? r.ceiling.high : max(r.ceiling.high, r.ceiling.low), W = b.x1 - b.x0, D = b.y1 - b.y0
        // Ogni asse ha il suo passo: la stanza è lunga esattamente quanto quella vera.
        let dx = max(0.125, cbrt(W * D * H / 45000)) / fine
        var g = Grid(); g.speed = r.soundSpeed; g.nx = max(2, Int((W / dx).rounded())); g.ny = max(2, Int((D / dx).rounded())); g.nz = max(2, Int((H / dx).rounded()))
        // Una L, una nicchia o un ribassamento devono cadere sul bordo di una cella: altrimenti la griglia li sposta di mezza cella.
        g.nx = snug(g.nx, W, r.poly.indices.map { i in let a = r.poly[i], c = r.poly[r.next(i)]; return (a.x - b.x0, abs(a.x - c.x) < 0.01 ? abs(a.y - c.y) : 0) } + nooks.map { ($0.a.x + $0.n.x * $0.deep - b.x0, abs($0.n.x) > 0.99 ? $0.s1 - $0.s0 : 0) })
        g.ny = snug(g.ny, D, r.poly.indices.map { i in let a = r.poly[i], c = r.poly[r.next(i)]; return (a.y - b.y0, abs(a.y - c.y) < 0.01 ? abs(a.x - c.x) : 0) } + nooks.map { ($0.a.y + $0.n.y * $0.deep - b.y0, abs($0.n.y) > 0.99 ? $0.s1 - $0.s0 : 0) })
        if r.ceiling.kind == .flat, let v = r.drops { g.nz = snug(g.nz, H, [(H, 2)] + v.map { ($0.z, 1) }) }
        g.x0 = b.x0; g.y0 = b.y0
        g.sx = W / Double(g.nx); g.sy = D / Double(g.ny); g.sz = H / Double(g.nz)
        let X = g.nx + 2, Y = g.ny + 2, Z = g.nz + 2
        // Ogni mobile al suo posto e col suo materiale: pannelli, imbottiture, piani.
        let things = r.things, shells = things.filter { if case .shell = $0.stuff { true } else { false } }, foams = things.compactMap { t -> (Thing, Double)? in if case .foam(let v) = t.stuff { (t, v) } else { nil } }, plates = things.filter { $0.stuff == .plate }
        // Un punto esattamente sul muro sta dentro, da qualunque lato lo si guardi: così la stanza specchiata è la stessa.
        func inside(_ x: Double, _ y: Double) -> Bool { r.contains(x, y) || r.poly.indices.contains { segment(x, y, r.poly[$0], r.poly[r.next($0)]) < 1e-6 } }
        var shut = [Int32](repeating: -1, count: X * Y * Z)
        g.index = [Int32](repeating: -1, count: X * Y * Z)
        for k in 1...g.nz { for j in 1...g.ny { for i in 1...g.nx {
            let p = g.pos(i, j, k); guard inside(p.0, p.1) ? p.2 <= r.height(p.0, p.1) : nooks.contains(where: { $0.holds(p.0, p.1, p.2) }) else { continue }
            if let t = shells.firstIndex(where: { $0.holds(p.0, p.1, p.2) }) { shut[g.id(i, j, k)] = Int32(t); continue }
            g.index[g.id(i, j, k)] = Int32(g.cells.count); g.cells.append(g.id(i, j, k))
        } } }
        if let o = overlay { g.stretch = o.stretch }
        let M = g.cells.count, dt = g.dt, lam = g.sides.map { 343 * dt / $0 }, step = [1, -1, X, -X, X * Y, -X * Y]
        func soak(_ s: Face) -> Double { admittance(r.soaked(s)) }
        let skins = shells.map { t -> Double in if case .shell(let a) = t.stuff { admittance(a) } else { 0.03 } }, rugs = r.furniture.contains { $0.kind == .tappeto }
        let wall = r.poly.indices.map { soak(.wall($0)) }, pads = r.resolved(r.pads(\.low), r.holes).map { ($0.wall, $0.s0, $0.s1, $0.z0, $0.z1, admittance($0.a)) }, bf = soak(.floor), bc = soak(.top)
        // Un muro o un soffitto obliquo sulla griglia è una scaletta, più lunga del vero: ogni gradino conta per quanto guarda da quella parte.
        let lean = r.poly.indices.map { i -> Pt in let a = r.poly[i], b = r.poly[r.next(i)], q = max(1e-9, hypot(b.x - a.x, b.y - a.y)); return Pt(x: (b.x - a.x) / q, y: (b.y - a.y) / q) }, slopes = r.slopes
        func tilt(_ x: Double, _ y: Double) -> SIMD3<Double> { let v = slopes[min(slopes.count - 1, r.slope(at: x, y))], q = (v.x * v.x + v.y * v.y + 1).squareRoot(); return SIMD3(v.x / q, v.y / q, 1 / q) }
        g.nb = [Int32](repeating: Int32(M), count: M * 6); g.K = [Float](repeating: 0, count: M); g.loss = [Float](repeating: 0, count: M)
        var size = [SIMD3<Double>](repeating: SIMD3(1, 1, 1), count: M), rub = [SIMD3<Double>](repeating: .zero, count: M); let side = SIMD3(g.sx, g.sy, g.sz), from = SIMD3(g.x0, g.y0, 0), most = [g.nx, g.ny, g.nz]
        for t in shells {
            let lo = SIMD3(t.x0, t.y0, t.z0), hi = SIMD3(t.x1, t.y1, t.z1); func cells(_ v: SIMD3<Double>, _ i: Int) -> Double { let q: Double = v[i] - from[i]; return q / side[i] }
            let a: [Int] = (0..<3).map { (i: Int) -> Int in let q: Double = cells(lo, i) + 0.5; return max(1, Int(q.rounded(.down)) + 1) }, b: [Int] = (0..<3).map { (i: Int) -> Int in let q: Double = cells(hi, i) + 0.5; return min(most[i], Int(q.rounded(.up)) - 1) }
            guard (0..<3).allSatisfy({ a[$0] <= b[$0] }) else { continue }
            for d in 0..<3 { let u = (d + 1) % 3, w = (d + 2) % 3; let before: Double = cells(lo, d) - Double(a[d] - 1), after: Double = Double(b[d]) - cells(hi, d), ends: [(Int, Double)] = [(a[d] - 1, before), (b[d] + 1, after)]; for (at, more) in ends where at >= 1 && at <= most[d] {
                for p in a[u]...b[u] { for q in a[w]...b[w] { var c = [0, 0, 0]; c[d] = at; c[u] = p; c[w] = q; let m = g.index[g.id(c[0], c[1], c[2])]; if m >= 0 { size[Int(m)][d] += more } } }
            } }
        }
        for m in 0..<M {
            let q = g.cells[m], k = q / (X * Y), j = (q / X) % Y, i = q % X, p = g.pos(i, j, k), nook = nooks.isEmpty || inside(p.0, p.1) ? nil : nooks.first { $0.holds(p.0, p.1, p.2) }; var n = 0.0, l = 0.0
            if r.drops != nil, g.index[q + step[4]] < 0, nook == nil, let z = r.lowered(p.0, p.1) { size[m].z += (z - p.2) / g.sz - 0.5 }
            for s in 0..<6 {
                let L = lam[s / 2]
                let o = g.index[q + step[s]]
                // Tra questa cella e quella sopra o sotto c'è un piano: l'onda non passa.
                if o >= 0, s >= 4, plates.contains(where: { t in let z = (t.z0 + t.z1) / 2; return p.0 > t.x0 && p.0 < t.x1 && p.1 > t.y0 && p.1 < t.y1 && (s == 4 ? z > p.2 && z <= p.2 + g.sz : z <= p.2 && z > p.2 - g.sz) }) { rub[m].z += L * 0.03 / 2; continue }
                if o >= 0 { g.nb[m * 6 + s] = o; n += L * L; continue }
                var be = 0.03; let t = shut[q + step[s]]
                if t >= 0 { be = skins[Int(t)] } else if s == 5, k == 1 { be = rugs && r.rug(p.0, p.1) ? bf + 0.015 : bf } else if let q = nook { // nel rientro: in fondo il vetro o la porta, di lato il muro
                    be = wall[q.wall]; if s < 4 { let c = g.pos(i + (s == 0 ? 1 : s == 1 ? -1 : 0), j + (s == 2 ? 1 : s == 3 ? -1 : 0), k), t = q.along(c.0, c.1); if t > q.s0, t < q.s1, q.out(c.0, c.1) > 0 { be = admittance(q.back) }; be *= abs(s < 2 ? (t > q.s0 && t < q.s1 ? q.n.x : q.e.x) : (t > q.s0 && t < q.s1 ? q.n.y : q.e.y)) }
                } else if s == 4 { be = bc * tilt(p.0, p.1).z } else if s < 4 {
                    let ni = i + (s == 0 ? 1 : s == 1 ? -1 : 0), nj = j + (s == 2 ? 1 : s == 3 ? -1 : 0), c = g.pos(ni, nj, k)
                    if inside(c.0, c.1) { be = p.2 > r.height(c.0, c.1) ? r.lowered(c.0, c.1) != nil ? bc : bc * abs(s < 2 ? tilt(c.0, c.1).x : tilt(c.0, c.1).y) : 0.03 } else {
                        var best = Double.infinity, off = 0.0
                        let fx = (p.0 + c.0) / 2, fy = (p.1 + c.1) / 2 // la parete che questa faccia tocca, non quella più vicina al centro: negli angoli cambia
                        for w in r.poly.indices { let e = segment(fx, fy, r.poly[w], r.poly[r.next(w)]); if e < best - 1e-9 { best = e; be = wall[w]; if !pads.isEmpty { let t = along(p.0, p.1, r.poly[w], r.poly[r.next(w)]); for q in pads where q.0 == w && t >= q.1 && t <= q.2 && p.2 >= q.3 && p.2 <= q.4 { be = q.5 } }; let n = lean[w]; let face = abs(s < 2 ? n.y : n.x); be *= face; if face > 0.999 { off = segment(p.0, p.1, r.poly[w], r.poly[r.next(w)]) / side[s / 2] - 0.5 } else { off = 0 } } }; if abs(off) <= 0.5 { size[m][s / 2] += off }
                    }
                }
                if s < 4, let q = nook, q.out(p.0, p.1) + 0.5 * side[s / 2] > q.deep - 0.5 * side[s / 2], (s == 0 ? q.n.x : s == 1 ? -q.n.x : s == 2 ? q.n.y : -q.n.y) > 0.999 { size[m][s / 2] += (q.deep - q.out(p.0, p.1)) / side[s / 2] - 0.5 }
                let factor = t >= 0 || be >= 1 ? 1.0 : (overlay?.loss ?? 1)*(overlay?.groups[s/2] ?? 1)
                rub[m][s / 2] += L * max(0,be*factor) / 2
            }
            // Dentro l'imbottitura l'aria sfrega nei pori: resistenza diviso densità, per la parte di cella che occupa.
            for (t, v) in foams { let f = t.share(p.0, p.1, p.2, g.sx, g.sy, g.sz); if f > 0 { l += f * v / Thing.air * dt / 2 } }
            g.K[m] = Float(n); g.loss[m] = Float(l)
        }
        var any = false; for m in 0..<M { size[m] = simd_clamp3(size[m], 0.5, 1.8); let e = size[m]; g.loss[m] += Float(rub[m].x / e.x + rub[m].y / e.y + rub[m].z / e.z); if abs(e.x - 1) + abs(e.y - 1) + abs(e.z - 1) > 0.002 { any = true } }
        guard any else { return g }
        g.air = size.map { Float($0.x * $0.y * $0.z) }
        // Quanto è larga la faccia tra due celle: quella della più piccola. Lo scambio è lo stesso visto dai due lati, così l'energia non nasce dal nulla.
        func face(_ e: SIMD3<Double>, _ d: Int) -> Double { e[(d + 1) % 3] * e[(d + 2) % 3] }
        for m in 0..<M {
            var w = [Float](repeating: 0, count: 6), odd = false; let e = size[m], v = e.x * e.y * e.z
            for s in 0..<6 { let o = Int(g.nb[m * 6 + s]); guard o < M else { continue }; let d = s / 2, x = min(face(e, d), face(size[o], d)) / v - 1; if abs(x) > 0.001 { w[s] = Float(lam[d] * lam[d] * x); odd = true } }
            if odd { g.odd.append(Int32(m)); g.oddW += w }
        }
        return g
    }
    static func simd_clamp3(_ v: SIMD3<Double>, _ a: Double, _ b: Double) -> SIMD3<Double> { v.clamped(lowerBound: SIMD3(repeating: a), upperBound: SIMD3(repeating: b)) }
    /// Il rientro di una porta o di una finestra, fuori dalla pianta.
    struct Nook { var wall: Int, a: Pt, e: Pt, n: Pt, s0: Double, s1: Double, z0: Double, z1: Double, deep: Double, back: Double
        func along(_ x: Double, _ y: Double) -> Double { (x - a.x) * e.x + (y - a.y) * e.y }
        func out(_ x: Double, _ y: Double) -> Double { (x - a.x) * n.x + (y - a.y) * n.y }
        func holds(_ x: Double, _ y: Double, _ z: Double) -> Bool { let s = along(x, y), o = out(x, y); return s >= s0 && s <= s1 && o >= 0 && o <= deep && z >= z0 && z <= z1 }
    }
    /// Quante celle servono perché i muri interni cadano sul bordo di una cella. `at`: dove sta ogni muro e quanto è lungo.
    static func snug(_ n: Int, _ L: Double, _ at: [(Double, Double)]) -> Int {
        let v = at.filter { $0.1 > 0 && $0.0 > 0.001 && $0.0 < L - 0.001 }; guard !v.isEmpty else { return n }; let all = at.reduce(0) { $0 + $1.1 }
        func miss(_ m: Int) -> Double { let c = L / Double(m); return v.reduce(0) { $0 + abs(($1.0 / c).rounded() * c - $1.0) * $1.1 } / max(0.1, all) + 0.03 * (Double(m) / Double(n) - 1) }
        return (n...max(n, Int(Double(n) * 1.3))).min { miss($0) < miss($1) } ?? n
    }
    static func along(_ x: Double, _ y: Double, _ a: Pt, _ b: Pt) -> Double { let dx = b.x - a.x, dy = b.y - a.y, l = max(1e-9, hypot(dx, dy)); return ((x - a.x) * dx + (y - a.y) * dy) / l }
    static func segment(_ x: Double, _ y: Double, _ a: Pt, _ b: Pt) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l = max(1e-9, dx * dx + dy * dy), t = max(0, min(1, ((x - a.x) * dx + (y - a.y) * dy) / l)); return hypot(x - a.x - t * dx, y - a.y - t * dy)
    }
    static func run(_ g: Grid, from src: [(Int32, Float)], to rec: [Ear], frequencies: [Double] = Sim.freqs, seconds: Double = 1.2, stop: UnsafePointer<Int32>? = nil) -> (re: [Float], im: [Float])? {
        let freqs = frequencies, nf = frequencies.count
        guard nf > 0 else { return nil }
        var re = [Float](repeating: 0, count: rec.count * nf), im = re; let src = g.fed(src)
        let ok = sala_run(Int32(g.cells.count), g.nb, g.K, g.loss, Int32(g.odd.count), g.odd, g.oddW, g.sides, Int32(src.count), src.map(\.0), src.map(\.1), Int32(rec.count), rec.flatMap(\.c), rec.flatMap(\.w), Int32(nf), freqs, seconds, &re, &im, stop)
        return ok == 1 ? (re, im) : nil
    }
    /// Come sopra, ma con quattro ascoltatori insieme: costa poco più di uno.
    static func run(_ g: Grid, from src: [[(Int32, Float)]], to rec: [Ear], seconds: Double = 1.2, stop: UnsafePointer<Int32>? = nil) -> [(re: [Float], im: [Float])]? {
        let n = rec.count * nf, re = (0..<4).map { _ in UnsafeMutablePointer<Float>.allocate(capacity: n) }, im = (0..<4).map { _ in UnsafeMutablePointer<Float>.allocate(capacity: n) }; defer { (re + im).forEach { $0.deallocate() } }
        let a = re.map { Optional($0) }, b = im.map { Optional($0) }, s = src.flatMap(g.fed)
        guard sala_run4(Int32(g.cells.count), g.nb, g.K, g.loss, Int32(g.odd.count), g.odd, g.oddW, g.sides, Int32(src[0].count), s.map(\.0), s.map(\.1), Int32(rec.count), rec.flatMap(\.c), rec.flatMap(\.w), Int32(nf), freqs, seconds, a, b, stop) == 1 else { return nil }
        return (0..<4).map { (Array(UnsafeBufferPointer(start: re[$0], count: n)), Array(UnsafeBufferPointer(start: im[$0], count: n))) }
    }
    /// Gli ultimi calcoli fatti: i consigli tornano spesso sugli stessi posti, e anche annullare una mossa.
    private static var kept: [(key: String, value: Solution)] = []; private static let gate = NSLock()
    static func forget() { gate.lock(); kept = []; gate.unlock() }
    /// Quanto sono fini le celle: 1 nell'app. Solo le prove con migliaia di stanze lo abbassano.
    nonisolated(unsafe) static var detail = 1.0
    static func solve(_ p: Project, stop: UnsafePointer<Int32>? = nil) -> Solution? {
        // Al millimetro: spostando avanti e indietro i decimali non tornano mai identici.
        func mm(_ v: Double) -> Double { (v * 1000).rounded() / 1000 }; var r = p.room; for i in r.furniture.indices { r.furniture[i].x = mm(r.furniture[i].x); r.furniture[i].y = mm(r.furniture[i].y) }
        let key = "\(r)\(mm(p.ear.x)) \(mm(p.ear.y)) \(p.earZ)\(p.heights.map(mm))"; gate.lock()
        if let k = kept.firstIndex(where: { $0.key == key }) { let old = kept.remove(at: k); kept.append(old); gate.unlock(); return old.value }; gate.unlock()
        guard let v = tuned(p, stop) else { return nil }
        // Al massimo circa 60 MB, poi via i più vecchi.
        gate.lock(); kept.append((key, v)); var size = 0; for q in kept { size += q.value.re.count * 32 }; while size > 60_000_000, kept.count > 1 { size -= kept.removeFirst().value.re.count * 32 }; gate.unlock(); return v
    }
    /// Un pannello accordato lavora solo intorno alla sua nota: si calcola la stanza due volte, con quello che fa lì e con quello che fa altrove, e si uniscono.
    static func tuned(_ p: Project, _ stop: UnsafePointer<Int32>? = nil, fine: Double = detail, only: Bool = false) -> Solution? {
        let mine = p.room.panels.filter { $0.kind == .accordato && $0.force == nil }; guard let hz = mine.first.map({ $0.hz ?? 60 }) else { return work(p, fine: fine, only: only, stop: stop) }
        func with(_ f: Double) -> Project { var q = p; for i in q.room.panels.indices where q.room.panels[i].kind == .accordato { q.room.panels[i].force = q.room.panels[i].alpha(f) }; return q }
        guard var a = work(with(hz * 4), fine: fine, only: only, stop: stop), let b = work(with(hz), fine: fine, only: only, stop: stop), a.re.count == b.re.count else { return nil }
        func join(_ x: inout Solution, _ y: Solution) {
            let n = freqs.count, m = x.re.count / n; guard m * n == x.re.count else { return }
            for k in 0..<n { let q: Double = log2(freqs[k] / hz) / 0.45, w = Float(exp(-q * q)); for i in stride(from: k, to: m * n, by: n) { x.re[i] += (y.re[i] - x.re[i]) * w; x.im[i] += (y.im[i] - x.im[i]) * w } }
        }
        join(&a, b); for i in a.around.indices where b.around.indices.contains(i) { join(&a.around[i], b.around[i]) }; return a
    }
    /// `only`: servono solo i posti di casse e sub, non tutto il pavimento.
    static func work(_ p: Project, fine: Double = 1, only: Bool = false, stop: UnsafePointer<Int32>? = nil) -> Solution? {
        let g = grid(p.room, fine: fine); guard g.cells.count > 20 else { return nil }
        var rec: [Ear] = [], layers: [[Int32]] = []
        // Un piano per ogni quota: 0 il pavimento per i sub, poi le casse, poi i sub appoggiati.
        var done: [Int: [Int32]] = [:]
        for z in p.heights {
            let k = Int((z * 1000).rounded()); if let m = done[k] { layers.append(m); continue }
            let (m, ears) = g.layer(z, only: only ? p.speakers.indices.map { p.bassPoint($0).at } + p.subs.map { Pt(x: $0.x, y: $0.y) } : nil), map = m.map { $0 < 0 ? $0 : $0 + Int32(rec.count) }; rec += ears; done[k] = map; layers.append(map)
        }
        for i in layers.indices.dropFirst() where layers[i].allSatisfy({ $0 < 0 }) { layers[i] = layers[0] }
        guard !rec.isEmpty else { return nil }
        // Dove sei seduto e tre punti intorno a 20 cm. Chi cade fuori dalla stanza torna al centro.
        let seats = [Pt(x: 0, y: 0), Pt(x: 0, y: 0.2), Pt(x: 0.173, y: -0.1), Pt(x: -0.173, y: -0.1)].map { d -> Pt in let q = Pt(x: p.ear.x + d.x, y: p.ear.y + d.y); return p.room.contains(q.x, q.y) ? q : p.ear }
        guard let r = run(g, from: seats.map { g.spread($0.x, $0.y, p.earZ) }, to: rec, stop: stop) else { return nil }
        var all = r.map { Solution(re: $0.re, im: $0.im, layers: layers, nx: g.nx, ny: g.ny, sx: g.sx, sy: g.sy, x0: g.x0, y0: g.y0) }; var one = all.removeFirst(); one.around = all; return one
    }
}

// MARK: cassa e filtri

enum Audio {
    static func poly(_ c: [Double], _ w: Double) -> Cx { var r = Cx(0), p = Cx(1); for k in c { r = r + p * k; p = p * Cx(0, w) }; return r }
    private static func reflexDen(_ d: Woofer, _ b: Box) -> [Double] {
        let ws = 2 * Double.pi * d.fs, wb = 2 * Double.pi * b.fb, a = d.vas / b.litres, ql = 7.0
        return [ws * ws * wb * wb, ws * wb * wb / d.qts + ws * ws * wb / ql, ws * ws * (1 + a) + wb * wb + ws * wb / (d.qts * ql), ws / d.qts + wb / ql, 1]
    }
    static func response(_ one: Woofer, _ b: Box, _ f: Double) -> Cx {
        let d = b.single ? one : one.times(b.count)
        if b.single { return Enclosure.shape(d, b, f) }
        let w = 2 * Double.pi * f, ws = 2 * Double.pi * d.fs
        if b.reflex { return Cx(w * w * w * w) / poly(reflexDen(d, b), w) }
        let k = (1 + d.vas / b.litres).squareRoot(), wc = ws * k; return Cx(-w * w) / poly([wc * wc, wc / (d.qts * k), 1], w)
    }
    static func excursion(_ one: Woofer, _ b: Box, _ f: Double) -> Double {
        let d = one.times(b.count)
        if b.single { return Enclosure.at(one, b, f, volts: (b.watt * d.re).squareRoot()).mm }
        let w = 2 * Double.pi * f, ws = 2 * Double.pi * d.fs, sd = d.sd / 1e4, cms = d.vas / 1000 / (1.18 * 343 * 343 * sd * sd), mms = 1 / (ws * ws * cms), bl = (ws * mms * d.re / d.qes).squareRoot(), F = bl * (2 * b.watt * d.re).squareRoot() / d.re
        if b.reflex { let wb = 2 * Double.pi * b.fb; return 1000 * F / mms * (poly([wb * wb, wb / 7, 1], w) / poly(reflexDen(d, b), w)).abs }
        let k = (1 + d.vas / b.litres).squareRoot(), wc = ws * k; return 1000 * F / mms / poly([wc * wc, wc / (d.qts * k), 1], w).abs
    }
    static func f3(_ d: Woofer, _ b: Box) -> Double {
        // Labirinto: la risposta ha piccole onde sopra la nota, conta la prima volta che supera -3.
        if b.kind == .labirinto { var f = 10.0; while f < 300 { if dB(response(d, b, f).abs) > -3 { return f }; f += 0.25 }; return 300 }
        // Passabanda e tromba: 3 dB sotto il massimo, dal lato basso.
        if b.kind == .passabanda || b.kind == .tromba { let v = (0...160).map { i -> (Double, Double) in let f = 12 * pow(20, Double(i) / 160); return (f, dB(response(d, b, f).abs)) }, m = v.map(\.1).max() ?? 0; return v.first { $0.1 > m - 3 }?.0 ?? 0 }
        var f = 300.0; while f > 5 { if dB(response(d, b, f).abs) < -3 { return f }; f -= 0.25 }; return 5 }
    static func portLength(_ b: Box) -> Double { // Formula dell'area, con la correzione ai due capi: svasato 0,732 diametri, feritoia lungo il fondo di più.
        let v = b.kind == .passabanda ? b.litres * (1 - b.rear) : b.litres, a = b.mouthArea, raw: Double = 30000 * a / (b.fb * b.fb * v), d: Double = b.slotted ? (4 * a / .pi).squareRoot() : b.port; return raw - (b.slotted ? 0.85 : 0.732) * d }
static func panels(_ b: Box) -> [(String, Double, Double)] { Build.pieces(b).map { ($0.name, $0.w, $0.h) } }

    /// Come cala una cassa in basso: 12 dB per ottava se è chiusa, 24 se ha il tubo reflex. Al limite dichiarato è a -3 dB.
    static func rolloff(_ m: SpeakerModel, _ f: Double, _ k: Double = 1, knee: Double? = nil) -> Cx {
        let w = 2 * Double.pi * f, c = 2 * Double.pi * (knee ?? m.knee) * k; func two(_ q: Double) -> Cx { Cx(-w * w) / poly([c * c, c / q, 1], w) }
        return m.order == 4 ? two(0.5412) * two(1.3066) : two(0.7071)
    }
    static func filter(_ s: Slope, high: Bool, _ fc: Double, _ f: Double) -> Cx {
        let w = f / fc, one = (high ? Cx(0, w) : Cx(1)) / Cx(1, w)
        func two(_ q: Double) -> Cx { (high ? Cx(-w * w) : Cx(1)) / Cx(1 - w * w, w / q) }
        switch s { case .bw1: return one; case .lr2: return two(0.5); case .bw3: return one * two(1); case .lr4: let b = two(0.5.squareRoot()); return b * b }
    }
    struct Part: Identifiable, Hashable { var tag: String; var coil: Bool; var value: Double; var series: Bool; var id: String { tag } ; var text: String { value.formatted(.number.precision(.fractionLength(0...(value < 10 ? 2 : 1))).locale(Lingua.locale)) + (coil ? " mH" : " µF") } }
    /// Componenti dal lato ampli. Numerazione unica tra woofer e tweeter.
    static func parts(_ p: Passive, high: Bool) -> [Part] {
        let k: [Double]
        switch (p.slope, high) {
        case (.bw1, _): k = [1]
        case (.lr2, false): k = [2, 0.5]; case (.lr2, true): k = [0.5, 2]
        case (.bw3, false): k = [1.5, 4.0 / 3, 0.5]; case (.bw3, true): k = [2.0 / 3, 0.75, 2]
        case (.lr4, false): k = [1.8856, 1.5910, 0.9428, 0.3536]; case (.lr4, true): k = [0.5303, 0.6285, 1.0607, 2.8284]
        }
        let w = 2 * Double.pi * p.fc; var nl = 0, nc = 0
        if high { for i in k.indices { if i % 2 == 0 { nl += 1 } else { nc += 1 } } }
        return k.enumerated().map { i, g in
            let coil = (i % 2 == 0) != high; if coil { nl += 1 } else { nc += 1 }
            return Part(tag: coil ? "L\(nl)" : "C\(nc)", coil: coil, value: coil ? 1000 * g * p.ohm / w : 1e6 * g / (w * p.ohm), series: i % 2 == 0)
        }
    }
    /// Risposta della rete costruita davvero con quei componenti.
    static func ladder(_ ps: [Part], _ ohm: Double, _ f: Double) -> Double {
        let w = 2 * Double.pi * f; var v = Cx(1), i = Cx(1 / ohm)
        for p in ps.reversed() { let z = p.coil ? Cx(0, w * p.value / 1000) : Cx(0, -1e6 / (w * p.value)); if p.series { v = v + i * z } else { i = i + v / z } }
        return 1 / v.abs
    }
    static func bell(_ e: Band, _ f: Double) -> Double { let A = pow(10, e.g / 40), w = f / e.f; return (Cx(1 - w * w, w * A / e.q) / Cx(1 - w * w, w / (A * e.q))).abs }
    /// Abbassa solo i picchi.
    static func autoEQ(_ f: [Double], _ db: [Double], _ f0: Double = 20, _ f1: Double = 180) -> [Band] {
        let idx = f.indices.filter { f[$0] >= f0 && f[$0] <= f1 }; guard idx.count > 4 else { return [] }
        var cur = db, out: [Band] = []; let s = idx.map { db[$0] }.sorted(), target = s[Int(Double(s.count) * 0.45)]
        for _ in 0..<5 {
            guard let p = idx.filter({ i in !out.contains { abs(log2(f[i] / $0.f)) < 0.2 } }).max(by: { cur[$0] < cur[$1] }) else { break }
            let ex = cur[p] - target; if ex < 2.5 { break }
            var a = p, b = p; while a > idx.first!, cur[a] - target > ex / 2 { a -= 1 }; while b < idx.last!, cur[b] - target > ex / 2 { b += 1 }
            let e = Band(f: (f[p] * 10).rounded() / 10, g: (-min(12, ex) * 2).rounded() / 2, q: (max(1, min(10, f[p] / max(1, f[b] - f[a]))) * 10).rounded() / 10)
            out.append(e); for i in idx { cur[i] += dB(bell(e, f[i])) }
        }
        return out.sorted { $0.f < $1.f }
    }
    /// Scarto in dB dalla media tra 25 e 120 Hz.
    static func flatness(_ d: [Double]) -> Double {
        var v: [Double] = []; for i in 1..<(Sim.nf - 1) where Sim.freqs[i] >= 25 && Sim.freqs[i] <= 120 { v.append((d[i - 1] + d[i] * 2 + d[i + 1]) / 4) }
        let m = v.reduce(0, +) / Double(v.count); return (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count)).squareRoot()
    }
    /// Livello medio tra 60 e 160 Hz: lì microfono e casse sono affidabili, serve a sovrapporre misura e calcolo.
    static func level(_ f: [Double], _ d: [Double]) -> Double { var s = 0.0, n = 0.0; for i in f.indices.dropFirst() where f[i] >= 60 && f[i] <= 160 { let w = log(f[i] / f[i - 1]); s += d[i] * w; n += w }; return n > 0 ? s / n : 0 }
    static func mean(_ f: [Double], _ d: [Double]) -> Double { let v = zip(f, d).filter { $0.0 > 25 && $0.0 < 150 }.map(\.1); return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count) }

    /// Di quanto una stanza normale alza le note sopra i 100 Hz rispetto ai bassi: lì il suono si accumula ovunque e non è un rimbombo.
    /// Si prende dalla media larga un'ottava, così un picco stretto resta un picco. Sotto i 100 Hz è zero.
    static func rise(_ f: [Double], _ d: [Double]) -> [Double] {
        func wide(_ hz: Double) -> Double { let v = zip(f, d).filter { $0.0 >= hz / 1.42 && $0.0 <= hz * 1.42 }.map { pow(10, $0.1 / 10) }; return v.isEmpty ? 0 : 10 * log10(max(1e-20, v.reduce(0, +) / Double(v.count))) }
        let a = mean(f, d); return f.map { hz in hz <= 100 ? 0 : min(1, (hz - 100) / 30) * max(0, wide(min(hz, 141)) - a) }
    }

    // MARK: misura
    static let mf: [Double] = (0..<160).map { 20 * pow(1000, Double($0) / 159) }
    static func sweep(_ fs: Double, _ T: Double = 5) -> [Float] {
        let n = Int(fs * T), L = log(20000 / 15.0)
        return (0..<n).map { i in let t = Double(i) / fs, fade = min(1, t / 0.05, (T - t) / 0.02); return Float(0.5 * fade * sin(2 * .pi * 15 * T / L * (exp(t * L / T) - 1))) }
    }
    static func analyse(_ rec: [Float], _ x: [Float], _ fs: Double, decay: ((DecayAudit?) -> Void)? = nil) -> [Double] {
        var n = 1; while n < rec.count + x.count { n <<= 1 }
        var a = [Double](repeating: 0, count: n), b = a, c = a, d = a
        for i in rec.indices { a[i] = Double(rec[i]) }; for i in x.indices { c[i] = Double(x[i]) }
        sala_fft(&a, &b, Int32(n), 0); sala_fft(&c, &d, Int32(n), 0)
        var mx = 0.0; for i in 0..<n { mx = max(mx, c[i] * c[i] + d[i] * d[i]) }
        for i in 0..<n { let q = c[i] * c[i] + d[i] * d[i] + mx * 1e-6, r = (a[i] * c[i] + b[i] * d[i]) / q, m = (b[i] * c[i] - a[i] * d[i]) / q; a[i] = r; b[i] = m }
        sala_fft(&a, &b, Int32(n), 1)
        var pk = 0; for i in 0..<n where abs(a[i]) > abs(a[pk]) { pk = i }
        decay?(DecayAudit.read(a, peak: pk, rate: fs))
        var N = 1; while Double(N) < fs * 0.7 { N <<= 1 }
        var r = [Double](repeating: 0, count: N), m = r; let pre = Int(fs * 0.005)
        for i in 0..<N { let u = Double(i) / Double(N), w = i < pre ? 0.5 - 0.5 * cos(.pi * Double(i) / Double(pre)) : u > 0.6 ? 0.5 + 0.5 * cos(.pi * (u - 0.6) / 0.4) : 1; r[i] = a[(pk - pre + i + n) % n] * w }
        sala_fft(&r, &m, Int32(N), 0)
        return mf.map { f in
            let o = f < 200 ? 24.0 : 6.0, lo = max(1, Int(f * pow(2, -0.5 / o) * Double(N) / fs)), hi = min(N / 2, max(lo, Int((f * pow(2, 0.5 / o) * Double(N) / fs).rounded(.up)))); guard lo <= hi else { return -120 }
            var s = 0.0; for i in lo...hi { s += r[i] * r[i] + m[i] * m[i] }; return 10 * log10(s / Double(hi - lo + 1) + 1e-20)
        }
    }
}

struct Curve { var sum: [Double]; var sub: [Double]; var main: [Double]
    /// La somma a circa 20 cm da dove sei seduto, per capire se il risultato regge quando ti muovi.
    var side: [[Double]] = []
    var flat: Double { Audio.flatness(sum) }; var mean: Double { Audio.mean(Sim.freqs, sum) }
    /// La curva come la senti: senza l'aumento che ogni stanza dà sopra i 100 Hz.
    var level: [Double] { zip(sum, Audio.rise(Sim.freqs, sum)).map { $0 - $1 } } }

extension Project {
    /// Quote da simulare, nell'ordine usato da `layer`.
    var heights: [Double] { [subLook.h / 2000] + speakers.indices.map { bassPoint($0).z } + subs.indices.map { base(.sub($0)) + subLook.h / 2000 } }
    func subSpot(_ s: Solution, _ n: Int) -> [(Int, Double)] { let l = 1 + speakers.count + n; return s.spot(l < s.layers.count && base(.sub(n)) > 0.01 ? l : 0, Pt(x: subs[n].x, y: subs[n].y)) }
    /// Tutte le casse insieme in un punto della soluzione, con i loro pesi. Così spostare una cassa di un centimetro cambia il calcolo di un centimetro.
    func speakerSpot(_ s: Solution) -> [(Int, Double)] { speakers.indices.flatMap { speakerSpot(s, $0) } }
    func speakerSpot(_ s: Solution, _ n: Int) -> [(Int, Double)] { s.spot(min(1 + n, s.layers.count - 1), bassPoint(n).at) }
    /// Da dove escono i bassi della cassa: a metà tra i suoi woofer, sul frontale e non al centro del mobile. Senza coni noti, un po' sopra la metà.
    func bassPoint(_ n: Int) -> (at: Pt, z: Double) {
        let m = speaker, s = speakers[n], h: Double = m.h / 1000
        let big = m.cones.filter { c in if let k = c.kind { return k == .coax || k == .panel }; return c.mm > 60 }
        let top: Double = big.map { $0.mm }.max() ?? 0, low = big.filter { $0.mm > top * 0.9 }
        var up = 0.6, side = 0.0
        if !low.isEmpty {
            let count = Double(low.count); var ys = 0.0, xs = 0.0
            for c in low { ys += c.y; xs += c.x ?? 0.5 }
            up = max(0.02, min(0.98, ys / count)); side = (xs / count - 0.5) * m.w / 1000
        }
        let a: Double = yaw(n), deep: Double = m.d / 2000, co: Double = cos(a), si: Double = sin(a)
        let x: Double = s.x + co * side + si * deep, y: Double = s.y - si * side + co * deep
        return (room.contains(x, y) ? Pt(x: x, y: y) : s, base(.speaker(n)) + up * h)
    }
    /// Da dove escono voci e alti: il tweeter, sul frontale. È il punto da cui partono i primi rimbalzi.
    func treblePoint(_ n: Int) -> SIMD3<Double> {
        let s = speakers[n], all = drivers(n), pick = all.filter { $0.high }, list = pick.isEmpty ? all.filter { $0.whole } : pick
        guard !list.isEmpty else { return SIMD3(s.x, s.y, base(.speaker(n)) + speaker.h / 1000 * 0.8) }
        var c = SIMD3<Double>(0, 0, 0); for d in list { c += d.at }; c /= Double(list.count)
        return room.contains(c.x, c.y) ? c : SIMD3(s.x, s.y, c.z)
    }
    /// La stessa quota di riferimento di sempre, per riconoscere le misure già fatte.
    var markHeights: [Double] { [subLook.h / 2000] + speakers.indices.map { base(.speaker($0)) + speaker.h / 1000 * 0.6 } + subs.indices.map { base(.sub($0)) + subLook.h / 2000 } }
    func subResponse() -> [Cx] {
        Sim.freqs.map { f in guard let m = subModel else { return Audio.response(woofer, box, f) }; return m.order == 4 ? Audio.filter(.lr4, high: true, m.f3 * 0.88, f) : Audio.filter(.lr2, high: true, m.f3 * 0.8, f) }
    }
    /// Parte fissa: casse, con crossover. Il fattore del sub è separato per provare in fretta tante posizioni.
    /// Quello che fanno cassa, taglio, sub ed equalizzatore a ogni nota: non dipende da dove si ascolta.
    func gains(split: Bool? = nil) -> (main: [Cx], sub: [Cx], eq: [Double]) {
        // Senza sub le casse suonano intere: tagliarle toglierebbe i bassi e basta.
        let cut = filter.on && (split ?? !subs.isEmpty), sr = subResponse(), x = filter, knee = speaker.knee; var main: [Cx] = [], gain: [Cx] = [], eqv: [Double] = []
        for (i, f) in Sim.freqs.enumerated() {
            let w = 2 * Double.pi * f; var m = Audio.rolloff(speaker, f, low, knee: knee) * 0.5.squareRoot(); if cut { m = m * Audio.filter(x.slope, high: true, x.fc, f) }
            var g = sr[i]; if cut { g = g * Audio.filter(x.slope, high: false, x.fc, f) }
            if subModel == nil { g = g * Reach.gain(woofer, box, f) }
            let k = pow(10, x.gain / 20) * (x.invert ? -1 : 1), ph = -w * x.delay / 1000; g = g * Cx(k * cos(ph), k * sin(ph))
            main.append(m); gain.append(g); eqv.append(eqOn ? eq.reduce(1) { $0 * Audio.bell($1, f) } : 1)
        }
        return (main, gain, eqv)
    }
    func parts(_ s: Solution, split: Bool? = nil) -> (main: [Cx], gain: [Cx], eq: [Double]) {
        let g = gains(split: split); return (zip(s.tone(speakerSpot(s)), g.main).map { $0 * $1 }, g.sub, g.eq)
    }
    func curve(_ s: Solution) -> Curve {
        let g = gains(), a = speakerSpot(s), c = subs.indices.flatMap { subSpot(s, $0) }, A = s.tone(a), C = s.tone(c); var out = Curve(sum: [], sub: [], main: [])
        for i in 0..<Sim.nf { let m = A[i] * g.main[i], b = C[i] * g.sub[i]; out.sub.append(dB(b.abs * g.eq[i])); out.main.append(dB(m.abs * g.eq[i])); out.sum.append(dB((b + m).abs * g.eq[i])) }
        // Stesse celle, stessi guadagni: cambia solo dove si ascolta.
        out.side = s.around.map { t in let A = t.tone(a), C = t.tone(c); return (0..<Sim.nf).map { i in dB((A[i] * g.main[i] + C[i] * g.sub[i]).abs * g.eq[i]) } }
        return out
    }
    struct Heat { var v: [Double?]; var nx: Int; var ny: Int; var best: Pt?; var bestFlat: Double }
    /// Per ogni punto del pavimento, quanto verrebbero regolari i bassi col sub lì.
    func heat(_ s: Solution, moving n: Int) -> Heat { scan(s, moving: n).0 }
    private func scan(_ s: Solution, moving n: Int) -> (Heat, [(Double, Pt)]) {
        let p = parts(s, split: true), others = s.tone(subs.indices.filter { $0 != n }.flatMap { subSpot(s, $0) }), m = subLook, h = max(m.w, m.d) / 2000
        let base = (0..<Sim.nf).map { i in p.main[i] + others[i] * p.gain[i] }
        var sc = [Double?](repeating: nil, count: s.nx * s.ny), good: [(Double, Pt)] = []; let probe = subs.indices.contains(n) ? Item.sub(n) : nil
        for q in sc.indices {
            let r = Int(s.layers[0][q]); if r < 0 { continue }
            let f = Audio.flatness((0..<Sim.nf).map { dB((base[$0] + s.value(r, $0) * p.gain[$0]).abs * p.eq[$0]) }); sc[q] = f
            let x = s.x0 + (Double(q % s.nx) + 0.5) * s.sx, y = s.y0 + (Double(q / s.nx) + 0.5) * s.sy
            let wall = room.poly.indices.map { Sim.segment(x, y, room.poly[$0], room.poly[room.next($0)]) }.min() ?? 0
            if wall < h + 0.35, !doorway(x, y, h) || hypot(x - (subs.indices.contains(n) ? subs[n].x : -9), y - (subs.indices.contains(n) ? subs[n].y : -9)) < 0.02, !(cantSpots ?? []).contains(where: { hypot($0.x - x, $0.y - y) < 0.8 }), fits(x, y, h, h), hypot(x - ear.x, y - ear.y) > 0.5, !(probe.map { collides($0, x, y) } ?? blocked(x, y, h)) { good.append((f, Pt(x: x, y: y))) }
        }
        let z = sc.compactMap { $0 }.sorted(); good.sort { $0.0 < $1.0 }; guard let lo = z.first else { return (Heat(v: sc, nx: s.nx, ny: s.ny, best: nil, bestFlat: 0), []) }
        let hi = z[min(z.count - 1, Int(Double(z.count) * 0.9))]
        return (Heat(v: sc.map { $0.map { max(0, min(1, 1 - ($0 - lo) / max(0.01, hi - lo))) } }, nx: s.nx, ny: s.ny, best: good.first?.1, bestFlat: good.first?.0 ?? 0), good)
    }
    /// Un colpo solo: prova i posti buoni lungo i muri e per ognuno sceglie livello, ritardo e fase.
    func optimized(_ s: Solution, moving n: Int) -> Project {
        var p = self; p.rests["sub\(n)"] = nil; if p.subs.isEmpty { p.subs.append(Sub(x: ear.x, y: room.bounds.y0)); p.tidy() }; let n = min(n, p.subs.count - 1)
        // Posti distinti, non dieci celle una accanto all'altra.
        var spots: [Pt] = []; for inv in [false, true] { var q = p; q.filter.invert = inv; for d in [0.0, 6, 12] { q.filter.delay = d; var k = 0; for g in q.scan(s, moving: n).1 where k < 5 && !spots.contains(where: { hypot($0.x - g.1.x, $0.y - g.1.y) < 0.4 }) { spots.append(g.1); k += 1 } } }
        p = subs.isEmpty ? p : self; var best = p, bf = Double.infinity; best.filter = p.aligned(s); bf = best.curve(s).placementCost
        for q in spots { var t = p; t.rests["sub\(n)"] = nil; t.move(.sub(n), to: q); t.filter = t.aligned(s); let far = subs.indices.contains(n) ? hypot(subs[n].x - q.x, subs[n].y - q.y) * 0.25 : 0, v = t.curve(s).placementCost + far; if v < bf - 0.05 { bf = v; best = t } }
        return best
    }
    /// Davanti a una porta non si mette niente: deve potersi aprire.
    func doorway(_ x: Double, _ y: Double, _ h: Double) -> Bool { room.openings.contains { o in
        guard o.kind != .finestra, room.poly.indices.contains(o.wall) else { return false }; let c = room.onWall(o.wall, o.s), a = room.poly[o.wall], b = room.poly[room.next(o.wall)], l = max(0.01, hypot(b.x - a.x, b.y - a.y)), tx = (b.x - a.x) / l, ty = (b.y - a.y) / l
        return abs((x - c.x) * tx + (y - c.y) * ty) < o.w / 2 + h && abs((x - c.x) * ty - (y - c.y) * tx) < 0.7 + h } }
    /// Una mossa non può finire davanti a una porta. Se una cosa ci sta già adesso, può restarci.
    func blocksDoor(_ t: Project) -> Bool {
        func bad(_ a: Pt, _ b: Pt, _ h: Double) -> Bool { hypot(a.x - b.x, a.y - b.y) > 0.02 && t.doorway(b.x, b.y, h) && !doorway(a.x, a.y, h - 0.04) }
        return zip(speakers, t.speakers).enumerated().contains { let h = t.half(.speaker($0.offset)); return bad($0.element.0, $0.element.1, min(h.0, h.1)) } || room.furniture.contains { f in guard f.kind == .divano || f.kind == .poltrona, let k = t.room.furniture.first(where: { $0.id == f.id }) else { return false }; return bad(Pt(x: f.x, y: f.y), Pt(x: k.x, y: k.y), f.d / 2) } || t.subs.indices.contains { n in
            // Il sub nuovo o spostato: né davanti a una porta né dentro un mobile.
            let q = Pt(x: t.subs[n].x, y: t.subs[n].y), h = t.half(.sub(n)), old = subs.indices.contains(n) ? Pt(x: subs[n].x, y: subs[n].y) : nil; if let old, hypot(old.x - q.x, old.y - q.y) < 0.02 { return false }
            if t.support(.sub(n)) != nil { return false }; if t.doorway(q.x, q.y, min(h.0, h.1)), old.map({ !doorway($0.x, $0.y, min(h.0, h.1)) }) ?? true { return true }
            return t.collides(.sub(n), q.x, q.y)
        }
    }
    private func blocked(_ x: Double, _ y: Double, _ h: Double) -> Bool {
        room.furniture.contains { f in if f.kind == .tappeto || f.kind.airy { return false }; let (a, b) = half(.furniture(f.id)); return abs(x - f.x) < a + h && abs(y - f.y) < b + h } || speakers.contains { hypot($0.x - x, $0.y - y) < h + 0.16 }
    }
    /// Livello, ritardo e fase del sub più regolari.
    func aligned(_ s: Solution) -> SubFilter {
        var p = self; p.eqOn = false; var best = p.filter, bf = Double.infinity
        // Qui si guarda solo dove sei seduto: i punti intorno servono al voto, non all'allineamento. Casse e sub si calcolano una volta, poi cambiano solo livello, ritardo e fase.
        p.filter.gain = 0; p.filter.delay = 0; p.filter.invert = false; let g = p.gains(), A = zip(s.tone(speakerSpot(s)), g.main).map { $0 * $1 }, C = zip(s.tone(subs.indices.flatMap { subSpot(s, $0) }), g.sub).map { $0 * $1 }
        // |casse + sub|² si scrive con tre numeri per nota: cambiando livello e fase non si rifanno seni e coseni. La regolarità guarda solo da 25 a 120 Hz.
        let band = Sim.freqs.indices.filter { Sim.freqs[$0] >= 25 && Sim.freqs[$0] <= 120 }, lo = band[0] - 1, n = band.count + 2, a2 = (0..<n).map { pow(A[lo + $0].abs, 2) }, c2 = (0..<n).map { pow(C[lo + $0].abs, 2) }
        let X = (0..<n).map { i in A[lo + i].re * C[lo + i].re + A[lo + i].im * C[lo + i].im }, Y = (0..<n).map { i in A[lo + i].im * C[lo + i].re - A[lo + i].re * C[lo + i].im }; var d = [Double](repeating: 0, count: n), r = d
        func turn(_ delay: Double) { for i in 0..<n { let ph = -2 * Double.pi * Sim.freqs[lo + i] * delay / 1000; r[i] = 2 * (X[i] * cos(ph) + Y[i] * sin(ph)) } }
        func attempt(_ f: SubFilter) {
            let k = pow(10, f.gain / 20) * (f.invert ? -1 : 1); for i in 0..<n { d[i] = 10 * log10(max(1e-18, a2[i] + c2[i] * k * k + r[i] * k)) }
            var m = 0.0, q = 0.0; for i in 1..<(n - 1) { let v = (d[i - 1] + d[i] * 2 + d[i + 1]) / 4; m += v; q += v * v }; m /= Double(n - 2)
            let v = max(0, q / Double(n - 2) - m * m).squareRoot() + abs(f.gain) * 0.05 + f.delay * 0.02; if v < bf - 1e-9 { bf = v; best = f }
        }
        for t in stride(from: 0.0, through: 20, by: 1) { turn(t); for inv in [false, true] { for g in stride(from: -9.0, through: 9, by: 3) { var f = filter; f.invert = inv; f.delay = t; f.gain = g; attempt(f) } } }
        let c = best; for t in stride(from: max(0, c.delay - 1), through: c.delay + 1, by: 0.25) { turn(t); for g in stride(from: c.gain - 2, through: c.gain + 2, by: 1) { var f = c; f.delay = t; f.gain = g; attempt(f) } }
        return best
    }
}
