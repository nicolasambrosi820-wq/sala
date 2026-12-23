import Foundation

/// Luce morbida della stanza: una lampada grande e l'aria intorno, calcolate sui mobili veri.
struct Shade { var w: Int; var h: Int; var v: [Float] }

enum Glow {
    /// I mobili come blocchi pieni. Quello che ha le gambe resta sollevato: sotto entra luce.
    static func blocks(_ p: Project) -> [Float] {
        var o: [Float] = []
        func put(_ x0: Double, _ y0: Double, _ z0: Double, _ x1: Double, _ y1: Double, _ z1: Double, _ full: Double = 1) { o += [x0, y0, z0, x1, y1, z1, full].map(Float.init) }
        /// Pezzo di un mobile girato di quarti: `u` di lato, `v` in profondità, dal centro.
        func part(_ f: Furniture, _ u0: Double, _ v0: Double, _ z0: Double, _ u1: Double, _ v1: Double, _ z1: Double, _ full: Double = 1) {
            let a = -Double(f.turns) * Double.pi / 2, c = cos(a), s = sin(a); func at(_ u: Double, _ v: Double) -> (Double, Double) { (f.x + u * c + v * s, f.y - u * s + v * c) }
            let p = at(u0, v0), q = at(u1, v1); put(min(p.0, q.0), min(p.1, q.1), f.z + z0, max(p.0, q.0), max(p.1, q.1), f.z + z1, full)
        }
        for f in p.room.furniture {
            let w = f.w / 2, d = f.d / 2, h = f.h
            switch f.kind {
            case .tappeto, .lampada, .quadro: break
            case .letto, .lettoDoppio: part(f, -w, -d, 0.12, w, d, 0.5); part(f, -w, -d, 0.1, w, -d + 0.07, 0.95)
            case .scrivania, .tavolo: part(f, -w, -d, h - 0.04, w, d, h); for a in [-1.0, 1] { for b in [-1.0, 1] { let x: Double = a * (w - 0.07), y: Double = b * (d - 0.07); part(f, x - 0.02, y - 0.02, 0, x + 0.02, y + 0.02, h) } }
            case .divano: part(f, -w, -d, 0.1, w, d, 0.42); part(f, -w, -d, 0.12, w, -d + 0.24, h + 0.05); part(f, -w, -d, 0.1, -w + 0.2, d, 0.6); part(f, w - 0.2, -d, 0.1, w, d, 0.6)
            case .poltrona: part(f, -w, -d, 0.12, w, d, 0.44); part(f, -w, -d, 0.12, w, -d + 0.2, h); part(f, -w, -d, 0.12, -w + 0.15, d, 0.58); part(f, w - 0.15, -d, 0.12, w, d, 0.58)
            case .mobileTV, .comodino: part(f, -w, -d, 0.12, w, d, h)
            case .pianta: part(f, -0.15, -0.15, 0, 0.15, 0.15, 0.3); part(f, -w * 0.8, -d * 0.8, 0.5, w * 0.8, d * 0.8, h, 0.3)
            case .tv, .armadio, .libreria: part(f, -w, -d, 0, w, d, h)
            }
        }
        func box(_ i: Item, _ q: Pt) {
            let b = p.body(i), z = p.base(i), r: Double = max(b.w, b.d) / 2 * 0.92; put(q.x - r, q.y - r, z, q.x + r, q.y + r, z + b.h)
            if case .speaker = i, p.support(i) == nil, z > 0.12 { put(q.x - 0.13, q.y - 0.13, 0, q.x + 0.13, q.y + 0.13, 0.024); put(q.x - 0.018, q.y - 0.018, 0, q.x + 0.018, q.y + 0.018, z) }
        }
        for k in p.speakers.indices { box(.speaker(k), p.speakers[k]) }
        for k in p.subs.indices { box(.sub(k), Pt(x: p.subs[k].x, y: p.subs[k].y)) }
        for e in p.extras where !e.ch.top { put(e.x - 0.09, e.y - 0.09, e.z - 0.14, e.x + 0.09, e.y + 0.09, e.z + 0.14) }
        return o
    }
    static func lamp(_ r: Room, _ side: (x: Double, y: Double)) -> [Float] {
        // In alto dalla parte da cui guardi: le ombre cadono verso i muri di fondo.
        let b = r.bounds, w = b.x1 - b.x0, l = b.y1 - b.y0, m = max(w, l); return [(b.x0 + b.x1) / 2 + side.x * m * 0.42, (b.y0 + b.y1) / 2 + side.y * m * 0.42, max(4.2, m * 0.95), max(2.4, m * 0.62), 0.58].map(Float.init)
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
    /// Dove due superfici si incontrano c'è sempre un po' d'ombra. `gap` dice i metri dal bordo più vicino.
    static func corner(_ s: Shade, _ gap: (Double, Double) -> Double) -> Shade { var o = s; for j in 0..<s.h { for i in 0..<s.w { let d = gap((Double(i) + 0.5) / Double(s.w), (Double(j) + 0.5) / Double(s.h)), t = max(0, 1 - d / 0.7); o.v[j * s.w + i] *= Float(1 - 0.17 * t * t) } }; return o }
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
