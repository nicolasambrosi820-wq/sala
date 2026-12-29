import Foundation

/// Luce morbida della stanza: una lampada grande e l'aria intorno, calcolate sui mobili veri.
struct Shade { var w: Int; var h: Int; var v: [Float] }

enum Glow {
    /// I mobili come blocchi pieni. Quello che ha le gambe resta sollevato: sotto entra luce.
    static func blocks(_ p: Project, _ want: (Item) -> Bool = { _ in true }) -> [Float] {
        var o: [Float] = []
        func put(_ x0: Double, _ y0: Double, _ z0: Double, _ x1: Double, _ y1: Double, _ z1: Double, _ full: Double = 1) { o += [x0, y0, z0, x1, y1, z1, full].map(Float.init) }
        /// Pezzo di un mobile girato di quarti: `u` di lato, `v` in profondità, dal centro.
        func part(_ f: Furniture, _ u0: Double, _ v0: Double, _ z0: Double, _ u1: Double, _ v1: Double, _ z1: Double, _ full: Double = 1) {
            let a = -Double(f.turns) * Double.pi / 2, c = cos(a), s = sin(a); func at(_ u: Double, _ v: Double) -> (Double, Double) { (f.x + u * c + v * s, f.y - u * s + v * c) }
            let p = at(u0, v0), q = at(u1, v1); put(min(p.0, q.0), min(p.1, q.1), f.z + z0, max(p.0, q.0), max(p.1, q.1), f.z + z1, full)
        }
        for f in p.room.furniture where want(.furniture(f.id)) {
            let w = f.w / 2, d = f.d / 2, h = f.h
            switch f.kind {
            case .tappeto, .lampada, .quadro, .specchio, .applique: break
            case .termosifone, .mensola: part(f, -w, -d, 0, w, d, h)
            case .camino: part(f, -w * 0.94, -d, 0, w * 0.94, d * 0.86, h - 0.06); part(f, -w, -d, h - 0.06, w, d, h)
            case .piantana: part(f, -0.13, -0.13, 0, 0.13, 0.13, 0.03); part(f, -0.015, -0.015, 0, 0.015, 0.015, h); part(f, -w * 0.8, -d * 0.8, h - 0.26, w * 0.8, d * 0.8, h, 0.5)
            case .scala: for i in 0..<5 { let a = Double(i) / 5, z = h * (a + 0.2); part(f, -w + 2 * w * a, -d, z - 0.16, -w + 2 * w * (a + 0.2), d, z, 0.7) }
            case .letto, .lettoDoppio: part(f, -w, -d, 0.12, w, d, 0.5); part(f, -w, -d, 0.1, w, -d + 0.07, 0.95)
            case .scrivania, .tavolo: part(f, -w, -d, h - 0.04, w, d, h); for a in [-1.0, 1] { for b in [-1.0, 1] { let x: Double = a * (w - 0.07), y: Double = b * (d - 0.07); part(f, x - 0.02, y - 0.02, 0, x + 0.02, y + 0.02, h) } }
            case .divano: part(f, -w, -d, 0.1, w, d, 0.42); part(f, -w, -d, 0.12, w, -d + 0.24, h + 0.05); part(f, -w, -d, 0.1, -w + 0.2, d, 0.6); part(f, w - 0.2, -d, 0.1, w, d, 0.6)
            case .poltrona: part(f, -w, -d, 0.12, w, d, 0.44); part(f, -w, -d, 0.12, w, -d + 0.2, h); part(f, -w, -d, 0.12, -w + 0.15, d, 0.58); part(f, w - 0.15, -d, 0.12, w, d, 0.58)
            case .mobileTV, .comodino: part(f, -w, -d, 0.12, w, d, h)
            case .rack: part(f, -w, -d, 0.05, w, d, h); if f.racks.last != .vuoto { part(f, -w * 0.72, -d * 0.76, h, w * 0.72, d * 0.76, h + 0.09) }
            case .pianta: part(f, -0.15, -0.15, 0, 0.15, 0.15, 0.3); part(f, -w * 0.8, -d * 0.8, 0.5, w * 0.8, d * 0.8, h, 0.3)
            case .sedia: part(f, -w, -d + 0.05, 0.41, w, d, 0.48); part(f, -w, -d, 0.62, w, -d + 0.05, h); for a in [-1.0, 1] { for b in [-1.0, 1] { let x: Double = a * (w - 0.05), y: Double = b * (d - 0.06); part(f, x - 0.015, y - 0.015, 0, x + 0.015, y + 0.015, 0.41) } }
            case .pouf: part(f, -w, -d, 0.11, w, d, h)
            case .stufa: part(f, -w * 0.9, -d * 0.9, 0, w * 0.9, d * 0.9, min(h, 1.16)); part(f, -0.07, -0.15, 1.16, 0.07, -0.01, max(1.17, h))
            case .tv: part(f, -w + 0.07, -d, -0.05, w - 0.07, d, h - 0.13) // appesa vicina al muro: l'ombra esce solo sotto, non tutto intorno
            case .armadio, .libreria, .pianoforte, .combo: part(f, -w, -d, 0, w, d, h)
            case .coda: part(f, -w, -d, h - 0.36, w, d, h)
            case .batteria: part(f, -0.28, -0.1, 0, 0.28, 0.35, 0.56); part(f, -w * 0.9, -d * 0.9, 0.5, w * 0.9, d * 0.7, h * 0.7, 0.4)
            case .elettronica, .tastiera: part(f, -w, -d, h - 0.3, w, d, h, 0.5)
            case .chitarra: part(f, -w * 0.8, -d * 0.3, 0.1, w * 0.8, d * 0.3, 0.6)
            }
        }
        func box(_ i: Item, _ q: Pt) {
            let b = p.body(i), z = p.base(i), r: Double = max(b.w, b.d) / 2 * 0.92; put(q.x - r, q.y - r, z, q.x + r, q.y + r, z + b.h)
            if case .speaker = i, p.flush != true, p.support(i) == nil, z > 0.12 { put(q.x - 0.13, q.y - 0.13, 0, q.x + 0.13, q.y + 0.13, 0.024); put(q.x - 0.018, q.y - 0.018, 0, q.x + 0.018, q.y + 0.018, z) }
        }
        for k in p.speakers.indices where want(.speaker(k)) { box(.speaker(k), p.speakers[k]) }
        for k in p.subs.indices where want(.sub(k)) { box(.sub(k), Pt(x: p.subs[k].x, y: p.subs[k].y)) }
        // Trappole e pannelli fanno ombra come tutto il resto.
        for q in p.room.panels where want(.ear) && p.room.poly.indices.contains(q.wall) {
            let r = p.room, a = r.poly[q.wall], b = r.poly[r.next(q.wall)], k = q.size, l = max(0.01, r.length(q.wall)), ex = (b.x - a.x) / l, ey = (b.y - a.y) / l
            if q.kind.corner { continue } // sta nell'angolo: lì l'ombra c'è già
            let area = r.poly.indices.reduce(0.0) { let u = r.poly[$1], v = r.poly[r.next($1)]; return $0 + u.x * v.y - v.x * u.y } > 0 ? 1.0 : -1.0, s = min(max(k.w / 2, q.s), max(k.w / 2, l - k.w / 2)), x0 = a.x + ex * (s - k.w / 2), y0 = a.y + ey * (s - k.w / 2), x1 = a.x + ex * (s + k.w / 2) - ey * area * k.d, y1 = a.y + ey * (s + k.w / 2) + ex * area * k.d
            put(min(x0, x1), min(y0, y1), q.z - k.h / 2, max(x0, x1), max(y0, y1), q.z + k.h / 2)
        }
        for e in p.extras where !e.ch.top && want(.extra(e.id)) { put(e.x - 0.09, e.y - 0.09, e.z - 0.14, e.x + 0.09, e.y + 0.09, e.z + 0.14) }
        return o
    }
    /// Verso il sole, dalla finestra più grande: alto quanto basta per stendersi sul pavimento, un po' di lato verso il centro della stanza.
    static func sun(_ r: Room, _ front: (x: Double, y: Double)? = nil) -> (dir: [Float], win: [Float])? {
        let c = r.poly.reduce((0.0, 0.0)) { ($0.0 + $1.x / Double(r.poly.count), $0.1 + $1.y / Double(r.poly.count)) }, area = r.poly.indices.reduce(0.0) { let a = r.poly[$1], b = r.poly[r.next($1)]; return $0 + a.x * b.y - b.x * a.y }, sg = area > 0 ? 1.0 : -1.0
        var all: [(o: Opening, p: Pt, e: (Double, Double), n: (Double, Double))] = []
        for o in r.openings where o.kind == .finestra && r.poly.indices.contains(o.wall) { let a = r.poly[o.wall], b = r.poly[r.next(o.wall)], l = max(0.01, r.length(o.wall)), ex = (b.x - a.x) / l, ey = (b.y - a.y) / l; all.append((o, Pt(x: a.x + ex * o.s, y: a.y + ey * o.s), (ex, ey), (ey * sg, -ex * sg))) }
        guard let m = all.max(by: { $0.o.w * $0.o.h < $1.o.w * $1.o.h }) else { return nil }
        // Il sole si stende verso le casse, dove il pavimento è libero: verso il divano finirebbe nascosto dietro.
        let ahead: Double = front.map { $0.x * m.e.0 + $0.y * m.e.1 } ?? 0, inner: Double = (c.0 - m.p.x) * m.e.0 + (c.1 - m.p.y) * m.e.1
        let side: Double = abs(ahead) > 0.3 ? (ahead > 0 ? -1 : 1) : inner >= 0 ? -1 : 1, k: Double = 0.5 * side, x = m.n.0 + m.e.0 * k, y = m.n.1 + m.e.1 * k, z = 0.86, l = (x * x + y * y + z * z).squareRoot(), d = (x / l, y / l, z / l); var w: [Float] = []
        for q in all where q.n.0 * d.0 + q.n.1 * d.1 > 0.15 { let shut = q.o.curtain != nil && q.o.closed, pass = !shut ? 1.0 : q.o.curtain == .pesante ? 0.03 : q.o.curtain == .media ? 0.12 : 0.3; w += [q.p.x, q.p.y, q.e.0, q.e.1, q.o.z, q.o.w, q.o.h, pass, q.o.curtain != nil && !shut ? 0.8 : 1].map(Float.init) }
        return w.isEmpty ? nil : ([d.0, d.1, d.2].map(Float.init), w)
    }
    static func rays(_ b: (x0: Double, y0: Double, x1: Double, y1: Double), _ nu: Int, _ nv: Int, _ box: [Float], _ s: (dir: [Float], win: [Float])) -> Shade {
        var out = [Float](repeating: 0, count: nu * nv); sala_sun([Float(b.x0), Float(b.y0), 0], [Float(b.x1 - b.x0), 0, 0], [0, Float(b.y1 - b.y0), 0], Int32(nu), Int32(nv), box, Int32(box.count / 7), s.win, Int32(s.win.count / 9), s.dir, &out); return Shade(w: nu, h: nv, v: blur(out, nu, nv))
    }
    /// L'ombra di quello che si muove sopra quella, già pronta, di tutto il resto.
    static func over(_ a: Shade, _ m: Shade) -> Shade {
        var o = a; let kx = Float(m.w) / Float(a.w), ky = Float(m.h) / Float(a.h)
        for j in 0..<a.h { let y = max(0, (Float(j) + 0.5) * ky - 0.5), j0 = min(m.h - 1, Int(y)), j1 = min(m.h - 1, j0 + 1), t = y - Float(j0)
            for i in 0..<a.w { let x = max(0, (Float(i) + 0.5) * kx - 0.5), i0 = min(m.w - 1, Int(x)), i1 = min(m.w - 1, i0 + 1), s = x - Float(i0), p = m.v[j0 * m.w + i0] * (1 - s) + m.v[j0 * m.w + i1] * s, q = m.v[j1 * m.w + i0] * (1 - s) + m.v[j1 * m.w + i1] * s; o.v[j * a.w + i] *= p * (1 - t) + q * t } }
        return o
    }
    /// La luce entra dall'alto, da sopra il muro di fondo a destra: è lontana e un po' larga, così i bordi delle ombre restano morbidi.
    static func lamp(_ r: Room, _ side: (x: Double, y: Double)) -> [Float] {
        let b = r.bounds, l = max(0.01, hypot(side.x, side.y)), far = 14.0, flat = far / tan(63 * .pi / 180); return [(b.x0 + b.x1) / 2 + side.x / l * flat, (b.y0 + b.y1) / 2 + side.y / l * flat, far, 2.0, 0.62, 0, 0, 2.0, 0].map(Float.init)
    }
    /// Di giorno le ombre nascono dalla finestra più luminosa: la lampada è grande come il vetro, così vicino sono nette e lontano si sciolgono.
    static func pane(_ r: Room) -> (lamp: [Float], out: (x: Double, y: Double), wall: Int)? {
        let area: Double = r.poly.indices.reduce(0.0) { let a = r.poly[$1], b = r.poly[r.next($1)]; return $0 + a.x * b.y - b.x * a.y }, sg: Double = area > 0 ? 1 : -1
        let all: [Opening] = r.openings.filter { $0.kind == .finestra && r.poly.indices.contains($0.wall) && !($0.closed && $0.curtain == .pesante) }
        guard let o = all.max(by: { $0.w * $0.h < $1.w * $1.h }) else { return nil }
        let a = r.poly[o.wall], b = r.poly[r.next(o.wall)], l: Double = max(0.01, r.length(o.wall)), ex: Double = (b.x - a.x) / l, ey: Double = (b.y - a.y) / l, nx: Double = ey * sg, ny: Double = -ex * sg
        // Un palmo oltre il vetro: il muro della finestra non deve coprirla.
        let x: Double = a.x + ex * o.s + nx * 0.2, y: Double = a.y + ey * o.s + ny * 0.2, wide: Double = max(0.8, o.w)
        let v: [Double] = [x, y, o.z + o.h / 2, ex * wide, 0.5, ey * wide, 0, 0, o.h]
        return (v.map(Float.init), (nx, ny), o.wall)
    }
    /// I muri dalla parte della luce fanno ombra anche loro. Quelli storti sono fatti di tanti pezzi piccoli.
    static func walls(_ r: Room, _ side: (x: Double, y: Double), but: Int? = nil) -> [Float] {
        let area = r.poly.indices.reduce(0.0) { let a = r.poly[$1], b = r.poly[r.next($1)]; return $0 + a.x * b.y - b.x * a.y }, sg = area > 0 ? 1.0 : -1.0, th = 0.12; var o: [Float] = []
        for i in r.poly.indices {
            let a = r.poly[i], b = r.poly[r.next(i)], l = r.length(i); guard l > 0.05, !r.walls.indices.contains(i) || r.walls[i].look != .open else { continue }; let ex = (b.x - a.x) / l, ey = (b.y - a.y) / l, nx = ey * sg, ny = -ex * sg; if let but { if i == but { continue } } else if nx * side.x + ny * side.y <= 0.62 * hypot(side.x, side.y) { continue }
            let n = abs(ex) < 0.02 || abs(ey) < 0.02 ? 1 : max(1, Int(l / 0.2))
            for k in 0..<n { let s0 = l * Double(k) / Double(n), s1 = l * Double(k + 1) / Double(n), p = [(a.x + ex * s0, a.y + ey * s0), (a.x + ex * s1, a.y + ey * s1), (a.x + ex * s0 + nx * th, a.y + ey * s0 + ny * th), (a.x + ex * s1 + nx * th, a.y + ey * s1 + ny * th)], h = min(r.height(a.x + ex * (s0 + s1) / 2 - nx * 0.01, a.y + ey * (s0 + s1) / 2 - ny * 0.01), r.ceiling.high); o += [p.map(\.0).min()!, p.map(\.1).min()!, 0, p.map(\.0).max()!, p.map(\.1).max()!, h, 1].map(Float.init) }
        }
        return o
    }
    /// Una superficie piana divisa in `nu` per `nv` punti. Lavora a strisce, una per ogni nucleo.
    static func plane(_ o: SIMD3<Double>, _ u: SIMD3<Double>, _ v: SIMD3<Double>, _ n: SIMD3<Double>, _ nu: Int, _ nv: Int, _ box: [Float], _ lamp: [Float], _ rays: Int) -> Shade {
        let parts = min(nv, 12); var out = [Float](repeating: 1, count: nu * nv); func f(_ q: SIMD3<Double>) -> [Float] { [Float(q.x), Float(q.y), Float(q.z)] }
        out.withUnsafeMutableBufferPointer { b in
            guard let base = b.baseAddress else { return }; let safe = Hold(base)
            DispatchQueue.concurrentPerform(iterations: parts) { k in
                let j0 = nv * k / parts, j1 = nv * (k + 1) / parts; guard j1 > j0 else { return }; let a = Double(j0) / Double(nv), c = Double(j1 - j0) / Double(nv)
                sala_light(f(o + v * a), f(u), f(v * c), f(n), Int32(nu), Int32(j1 - j0), box, Int32(box.count / 7), lamp, Int32(rays), Int32(rays), safe.p + j0 * nu)
            }
        }
        return Shade(w: nu, h: nv, v: blur(blur(out, nu, nv), nu, nv))
    }
    private struct Hold: @unchecked Sendable { let p: UnsafeMutablePointer<Float>; init(_ p: UnsafeMutablePointer<Float>) { self.p = p } }
    /// Toglie la grana dei raggi senza allargare le ombre.
    private static func blur(_ v: [Float], _ w: Int, _ h: Int) -> [Float] {
        var a = v, b = v; for j in 0..<h { for i in 0..<w { let l = v[j * w + max(0, i - 1)], c = v[j * w + i], r = v[j * w + min(w - 1, i + 1)], ll = v[j * w + max(0, i - 2)], rr = v[j * w + min(w - 1, i + 2)]; let near: Float = l + r + c; a[j * w + i] = (ll + rr + near * 2) / 8 } }
        for j in 0..<h { let j1 = max(0, j - 1) * w, j2 = max(0, j - 2) * w, j3 = min(h - 1, j + 1) * w, j4 = min(h - 1, j + 2) * w; for i in 0..<w { let near: Float = a[j1 + i] + a[j3 + i] + a[j * w + i]; b[j * w + i] = (a[j2 + i] + a[j4 + i] + near * 2) / 8 } }
        return b
    }
    /// Un muro prende meno luce verso gli angoli e verso il pavimento: sfuma largo, non solo a filo. Dietro le tende e sotto il davanzale è più scuro.
    static func wall(_ s: Shade, _ L: Double, _ tall: Double, _ holes: [Opening] = [], dim: Bool = false) -> Shade {
        var o = s; let drapes = holes.filter { $0.kind == .finestra && $0.curtain != nil }, sills = holes.filter { $0.kind == .finestra && $0.z > 0.15 }
        for j in 0..<s.h { for i in 0..<s.w {
            let u = (Double(i) + 0.5) / Double(s.w), x = u * L, y = (Double(j) + 0.5) / Double(s.h) * tall, d = min(u, 1 - u) * L, a = max(0, 1 - d / 1.25), near = max(0, 1 - d / 0.16), b = max(0, 1 - y / 0.45), e = max(0, 1 - y / 0.12); var k = (1 - 0.22 * a * a) * (1 - 0.13 * near * near) * (1 - 0.09 * b * b) * (1 - 0.12 * e * e)
            // La parete controluce si spegne verso il basso, e di più nell'angolo.
            if dim { let g = max(0, 1 - y / 1.5); k *= (1 - 0.1 * g) * (1 - 0.12 * a * a * g) } else { let g = max(0, 1 - y / 1.3); k *= 1 - 0.1 * a * a * g }
            for q in drapes { let wide = q.w + 0.52, span = q.closed ? wide / 2 : min(0.5, wide * 0.27), top = q.z + q.h + 0.16; for e in [-1.0, 1] { let c = q.s + e * (wide / 2 - span / 2), dx = max(0, abs(x - c) - span / 2), dy = max(0, y - top), t = max(0, 1 - hypot(dx, dy) / 0.34); k *= 1 - 0.18 * t * t } }
            for q in sills where y < q.z { let dx = max(0, abs(x - q.s) - q.w / 2), t = max(0, 1 - hypot(dx * 1.4, (q.z - y)) / 0.8); k *= 1 - 0.13 * t }
            o.v[j * s.w + i] *= Float(k)
        } }; return o
    }
    /// Il chiarore della finestra sul pavimento, a metri quadri di vetro: forte lì davanti, poi si spegne piano verso il fondo.
    static func sky(_ r: Room, _ b: (x0: Double, y0: Double, x1: Double, y1: Double), _ nu: Int, _ nv: Int) -> Shade {
        let sg = r.poly.indices.reduce(0.0) { let a = r.poly[$1], b = r.poly[r.next($1)]; return $0 + a.x * b.y - b.x * a.y } > 0 ? 1.0 : -1.0; var out = [Float](repeating: 0, count: nu * nv), win: [(x: Double, y: Double, z: Double, nx: Double, ny: Double, a: Double)] = []
        for o in r.openings where o.kind == .finestra && r.poly.indices.contains(o.wall) {
            let a = r.poly[o.wall], e = r.poly[r.next(o.wall)], l = max(0.01, r.length(o.wall)), ex = (e.x - a.x) / l, ey = (e.y - a.y) / l, pass = o.curtain == nil || !o.closed ? 1.0 : o.curtain == .pesante ? 0.04 : o.curtain == .media ? 0.14 : 0.45
            for k in [-0.3, 0, 0.3] { win.append((a.x + ex * (o.s + k * o.w), a.y + ey * (o.s + k * o.w), o.z + o.h * 0.5, -ey * sg, ex * sg, pass * min(1.6, o.w * o.h / 2) / 3)) }
        }
        for j in 0..<nv { for i in 0..<nu {
            let x = b.x0 + (b.x1 - b.x0) * (Double(i) + 0.5) / Double(nu), y = b.y0 + (b.y1 - b.y0) * (Double(j) + 0.5) / Double(nv); var t = 0.0
            for w in win { let dx = x - w.x, dy = y - w.y, d = max(0, dx * w.nx + dy * w.ny), q = dx * dx + dy * dy + w.z * w.z; t += w.a * w.z * d / (q * q) * 6.6 }
            out[j * nu + i] = Float(min(1, pow(t, 0.9)))
        } }
        return Shade(w: nu, h: nv, v: out)
    }
    /// Dove due superfici si incontrano c'è sempre un po' d'ombra. `gap` dice i metri dal bordo più vicino.
    static func corner(_ s: Shade, _ gap: (Double, Double) -> Double) -> Shade { var o = s; for j in 0..<s.h { for i in 0..<s.w { let d = gap((Double(i) + 0.5) / Double(s.w), (Double(j) + 0.5) / Double(s.h)), t = max(0, 1 - d / 0.5); let q = max(0, 1 - d / 0.085); o.v[j * s.w + i] *= Float((1 - 0.14 * t * t) * (1 - 0.3 * q * q)) } }; return o }
}
extension NoteMap {
    /// Mappa liscia sul pavimento, da angolo ad angolo: positivo rimbomba, negativo sparisce.
    func smooth(_ b: (x0: Double, y0: Double, x1: Double, y1: Double), _ N: Int = 72) -> [Double] {
        let nx = slice.nx, ny = slice.ny; var g = (0..<(nx * ny)).map { slice.map[$0] >= 0 ? db[Int(slice.map[$0])] : Double.nan }
        // Le celle fuori dalla stanza prendono il valore del vicino, così il bordo non si sporca.
        for _ in 0..<6 { let q = g; for j in 0..<ny { for i in 0..<nx where q[j * nx + i].isNaN { var s = 0.0, n = 0.0; for (a, c) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { let x = i + a, y = j + c; if x >= 0, y >= 0, x < nx, y < ny, !q[y * nx + x].isNaN { s += q[y * nx + x]; n += 1 } }; if n > 0 { g[j * nx + i] = s / n } } } }
        func at(_ i: Int, _ j: Int) -> Double { let v = g[max(0, min(ny - 1, j)) * nx + max(0, min(nx - 1, i))]; return v.isNaN ? 0 : v }
        return (0..<(N * N)).map { k in
            let x = b.x0 + (b.x1 - b.x0) * (Double(k % N) + 0.5) / Double(N), y = b.y0 + (b.y1 - b.y0) * (Double(k / N) + 0.5) / Double(N), u = (x - slice.x0) / slice.sx - 0.5, v = (y - slice.y0) / slice.sy - 0.5, i = Int(floor(u)), j = Int(floor(v)), a = u - floor(u), c = v - floor(v), top = at(i, j) + (at(i + 1, j) - at(i, j)) * a, low = at(i, j + 1) + (at(i + 1, j + 1) - at(i, j + 1)) * a; return top + (low - top) * c
        }
    }
}
