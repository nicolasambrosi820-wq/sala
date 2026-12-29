import Foundation

/// Un piano orizzontale della stanza all'altezza delle orecchie.
struct Slice { var nx: Int, ny: Int, sx: Double, sy: Double, x0: Double, y0: Double, z: Double; var map: [Int32]; var count: Int }
/// Il colpo che parte dalle casse e rimbalza: una pressione per cella e per istante.
struct Pulse { var slice: Slice; var frames: Int; var dt: Double; var data: [Float]; var peak: [Float] }
/// Una nota tenuta: ampiezza e fase in ogni punto, per tutte le frequenze.
struct Tones { var slice: Slice; var re: [Float]; var im: [Float]; var bins = Sim.nf
    /// Pressione in un punto qualsiasi, mescolando i quattro quadretti intorno. Dove c'è un muro vale il quadretto in cui sei.
    func db(_ p: Pt, _ f: Int) -> Double? {
        func cell(_ i: Int, _ j: Int) -> Int? { guard i >= 0, j >= 0, i < slice.nx, j < slice.ny else { return nil }; let c = Int(slice.map[j * slice.nx + i]); return c < 0 ? nil : c }
        let x = (p.x - slice.x0) / slice.sx, y = (p.y - slice.y0) / slice.sy; guard x >= 0, y >= 0, let own = cell(Int(x), Int(y)) else { return nil }
        let i = Int((x - 0.5).rounded(.down)), j = Int((y - 0.5).rounded(.down)), u = x - 0.5 - Double(i), v = y - 0.5 - Double(j); var a = 0.0, b = 0.0
        for (di, dj, g) in [(0, 0, (1 - u) * (1 - v)), (1, 0, u * (1 - v)), (0, 1, (1 - u) * v), (1, 1, u * v)] { let o = (cell(i + di, j + dj) ?? own) * bins + f; a += g * Double(re[o]); b += g * Double(im[o]) }
        return 10 * log10(max(1e-20, a * a + b * b))
    }
}
/// Un rimbalzo: da quale cassa, dove tocca, quanto ritarda e quanto è più debole del suono diretto.
struct Echo: Identifiable { var speaker: Int; var place: String; var wall: Int?; var along = 0.0; var top = false; var thing: FurnitureKind?; var from: SIMD3<Double>; var hit: SIMD3<Double>; var ms: Double; var db: Double; var calm = false
    /// Lì c'è già qualcosa di morbido, oppure è debole di suo: niente da fare.
    var fine: Bool { calm || db <= -10 }
    /// Da sistemare davvero. Il pavimento c'è in ogni stanza e l'orecchio ci è abituato: si può migliorare, ma non è un difetto. Vale per il controllo completo e per Onde.
    var dirty: Bool { !fine && ms > 0.3 && ms < 20 && place != L("Pavimento") }
    var id: String { "\(speaker)\(place)" } }

enum Wave {
    static func slice(_ g: Sim.Grid, _ z: Double) -> (Slice, [Sim.Ear]) {
        let l = g.layer(z); return (Slice(nx: g.nx, ny: g.ny, sx: g.sx, sy: g.sy, x0: g.x0, y0: g.y0, z: z, map: l.map, count: l.ears.count), l.ears)
    }
    private static func sources(_ p: Project, _ g: Sim.Grid) -> [[(Int32, Float)]] { p.speakers.indices.map { g.spread(p.speakers[$0].x, p.speakers[$0].y, p.base(.speaker($0)) + p.speaker.h / 1000 * 0.6) } }
    /// Il film della pressione: tutte le sorgenti insieme, la cella più vicina a ogni punto.
    static func movie(_ g: Sim.Grid, _ src: [[(Int32, Float)]], _ rec: [Int32], every: Int, frames: Int, _ out: inout [Float]) -> Double {
        let s = src.flatMap(g.fed); return sala_movie(Int32(g.cells.count), g.nb, g.K, g.loss, Int32(g.odd.count), g.odd, g.oddW, g.sides, Int32(s.count), s.map(\.0), s.map(\.1), Int32(rec.count), rec, Int32(every), Int32(frames), &out)
    }
    /// Circa 45 millisecondi di suono vero.
    static func pulse(_ p: Project, seconds: Double = 0.045) -> Pulse? {
        let g = Sim.grid(p.room); guard g.cells.count > 20 else { return nil }; let (s, rec) = slice(g, p.earZ), src = sources(p, g); guard !rec.isEmpty else { return nil }
        let step = g.dt, every = max(1, Int((0.00035 / step).rounded())), frames = min(260, Int(seconds / (step * Double(every)))); var out = [Float](repeating: 0, count: frames * rec.count)
        let dt = movie(g, src, rec.map { $0.c[1] }, every: every, frames: frames, &out); guard dt > 0 else { return nil }
        let peak = (0..<frames).map { f -> Float in var m: Float = 0; for i in (f * rec.count)..<((f + 1) * rec.count) { m = max(m, abs(out[i])) }; return m }
        return Pulse(slice: s, frames: frames, dt: dt, data: out, peak: peak)
    }
    /// Casse e sub insieme, col crossover e i livelli impostati.
    static func tones(_ p: Project, frequencies: [Double] = Sim.freqs, overlay: LFOverlay? = nil) -> Tones? {
        let g = Sim.grid(p.room,overlay:overlay); guard g.cells.count > 20 else { return nil }; let (s, rec) = slice(g, p.earZ); guard !rec.isEmpty, let r = play(p, g, rec, frequencies) else { return nil }
        return Tones(slice: s, re: r.re, im: r.im, bins: frequencies.count)
    }
    /// Le stesse casse, ascoltate da qualsiasi punto della stanza.
    static func play(_ p: Project, _ g: Sim.Grid, _ rec: [Sim.Ear], _ frequencies: [Double]) -> (re: [Float], im: [Float])? {
        let count = frequencies.count; var re = [Float](repeating: 0, count: rec.count * count), im = re
        func add(_ src: [(Int32, Float)], _ gain: [Cx]) -> Bool {
            guard let r = Sim.run(g, from: src, to: rec, frequencies: frequencies) else { return false }
            for c in rec.indices { for f in 0..<count { let o = c * count + f, a = Double(r.re[o]), b = Double(r.im[o]), q = gain[f]; re[o] += Float(a * q.re - b * q.im); im[o] += Float(a * q.im + b * q.re) } }; return true
        }
        let cut = p.filter.on && !p.subs.isEmpty, x = p.filter, sr = p.subResponse()
        let main = frequencies.map { f -> Cx in let r = Audio.rolloff(p.speaker, f, p.low) * 0.5.squareRoot(); return cut ? r * Audio.filter(x.slope, high: true, x.fc, f) : r }
        for q in sources(p, g) where !add(q, main) { return nil }
        func subGain(_ f: Double) -> Cx {
            let k = Sim.freqs.firstIndex { $0 >= f } ?? Sim.nf-1
            guard k > 0 else { return sr[0] }
            let t = (f-Sim.freqs[k-1])/(Sim.freqs[k]-Sim.freqs[k-1])
            return sr[k-1]*(1-t) + sr[k]*t
        }
        let low = frequencies.indices.map { i -> Cx in let f = frequencies[i]; var r = subGain(f); if cut { r = r * Audio.filter(x.slope, high: false, x.fc, f) }; if p.subModel == nil { r = r * Reach.gain(p.woofer, p.box, f) }; let k: Double = pow(10, x.gain / 20) * (x.invert ? -1 : 1), a: Double = -2 * Double.pi * f * x.delay / 1000; return r * Cx(k * cos(a), k * sin(a)) }
        for n in p.subs.indices where !add(g.spread(p.subs[n].x, p.subs[n].y, p.base(.sub(n)) + p.subLook.h / 2000), low) { return nil }
        // Anche l'equalizzatore, se è acceso: la mappa mostra quello che senti davvero.
        if p.eqOn, !p.eq.isEmpty { let k = frequencies.map { f in Float(p.eq.reduce(1.0) { $0 * Audio.bell($1, f) }) }; for c in rec.indices { for f in 0..<count { re[c * count + f] *= k[f]; im[c * count + f] *= k[f] } } }
        return (re, im)
    }
    /// Quanto resta una nota bassa prima di sparire, in secondi per 60 dB.
    static func decay(_ p: Project) -> [(hz: Double, s: Double)] {
        let g = Sim.grid(p.room); guard g.cells.count > 20 else { return [] }; let src = sources(p, g); guard let rec = ContinuousEar(g,p) else { return [] }
        let every = max(1, Int(0.0009 / g.dt))
        var previous = [Int:Double](), stable = [Int:Double]()
        for duration in [1.0, 2.0, 4.0, 7.0, 10.0] {
            let frames = Int(duration / (g.dt * Double(every)))
            var out = [Float](repeating: 0, count: frames)
            let dt = rec.trace(g,src,every:every,into:&out)
            guard dt > 0 else { return [] }
            for hz in [40,63,125] where stable[hz] == nil {
                let f = Double(hz)
                var v = out.map(Double.init); for _ in 0..<2 { let w = 2 * Double.pi * f * dt, al = sin(w) / (2 * 1.41), a0 = 1 + al, b0 = al / a0, a1 = -2 * cos(w) / a0, a2 = (1 - al) / a0; var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0; for i in v.indices { let x = v[i], y = b0 * x - b0 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; v[i] = y } }
                let fit = DecayAudit.fit(v.map { $0*$0 }, dt: dt, hz: hz)
                guard let estimate = fit.t20 ?? fit.t30, estimate < duration * 1.4 else {
                    previous[hz] = nil; continue
                }
                if let old = previous[hz], abs(old-estimate) <= 0.035*estimate { stable[hz] = estimate }
                previous[hz] = estimate
            }
            if stable.count == 3 { break }
        }
        // L'assenza di una banda indica una coda insufficiente o non lineare.
        return [40,63,125].compactMap { hz in stable[hz].map { (Double(hz),$0) } }
    }
    /// Primi rimbalzi su muri, pavimento e soffitto, con le sorgenti specchiate.
    static func echoes(_ p: Project) -> [Echo] {
        let r = p.room, ear = SIMD3(p.ear.x, p.ear.y, p.earZ), pads = r.resolved(r.pads(\.hush), r.veils); var o: [Echo] = []
        func len(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
        // Mobili come scatole: riflettono, assorbono e fanno ombra. Di tavoli e scrivanie conta solo il piano.
        struct Block { var k: FurnitureKind; var raked = false; var lo: SIMD3<Double>; var hi: SIMD3<Double> }
        let blocks = r.furniture.filter { $0.kind != .tappeto && !$0.kind.sparse && $0.kind != .sedia && !$0.kind.airy }.map { f -> Block in let (a, b) = p.half(.furniture(f.id)), z1 = f.z + (f.kind == .stufa ? min(f.h, 1.16) : f.kind == .divano || f.kind == .poltrona ? min(f.h, 0.45) : f.h), z0 = f.raked != true && (f.kind == .tavolo || f.kind == .scrivania) ? z1 - 0.04 : f.z; return Block(k: f.kind, raked: f.raked == true, lo: SIMD3(f.x - a, f.y - b, z0), hi: SIMD3(f.x + a, f.y + b, z1)) }
        func inside(_ q: SIMD3<Double>, _ b: Block) -> Bool { q.x > b.lo.x && q.x < b.hi.x && q.y > b.lo.y && q.y < b.hi.y && q.z > b.lo.z && q.z < b.hi.z }
        var live = blocks
        /// Il tratto passa dentro un mobile? Si accorcia un po' ai capi: toccarlo non è attraversarlo.
        func blocked(_ a: SIMD3<Double>, _ c: SIMD3<Double>) -> Bool {
            let v = c - a; return live.contains { b in if inside(a, b) || inside(c, b) { return true }; var t0 = 0.004, t1 = 0.996
                for i in 0..<3 { if abs(v[i]) < 1e-9 { if a[i] <= b.lo[i] || a[i] >= b.hi[i] { return false } } else { let p = (b.lo[i] - a[i]) / v[i], q = (b.hi[i] - a[i]) / v[i]; t0 = max(t0, min(p, q)); t1 = min(t1, max(p, q)) } }
                return t1 - t0 > 0.006 }
        }
        func soak(_ k: FurnitureKind, _ top: Bool) -> Double { switch k { case .divano, .poltrona, .pouf: 0.6; case .letto, .lettoDoppio: 0.55; case .libreria: top ? 0.1 : 0.4; default: 0.08 } }
        func clear(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool { !blocked(a, b) && (1..<20).allSatisfy { let t = Double($0) / 20 * 0.98 + 0.01, q = a + (b - a) * t; return r.contains(q.x, q.y) } }
        // Un rimbalzo non è un punto: è una macchia larga una ventina di centimetri. Se un mobile o uno spigolo ne copre metà, ne torna metà.
        let turn = r.poly.indices.reduce(0.0) { $0 + r.poly[$1].x * r.poly[r.next($1)].y - r.poly[r.next($1)].x * r.poly[$1].y } >= 0 ? 1.0 : -1.0
        // Il centro conta più del bordo.
        let patch: [(Double, Double, Double)] = (-4...4).flatMap { a in (-2...2).map { b in let x = Double(a) * 0.05, y = Double(b) * 0.1; return (x, y, (cos(x * 4 * .pi) + 1) * (cos(y * 4 * .pi) + 1)) } }, whole = patch.reduce(0) { $0 + $1.2 }
        func seen(_ s: SIMD3<Double>, _ hit: SIMD3<Double>, _ u: SIMD3<Double>, _ v: SIMD3<Double>, on: (SIMD3<Double>) -> Bool = { _ in true }, _ soft: (SIMD3<Double>) -> Double) -> (part: Double, alpha: Double) {
            // Anche la cassa è larga una ventina di centimetri: dietro uno spigolo sparisce poco alla volta.
            let w = hit - s, l = max(0.01, (w.x * w.x + w.y * w.y).squareRoot()), across = SIMD3(-w.y / l, w.x / l, 0)
            // Il lato destro della cassa va col lato destro della macchia: se no la stessa stanza allo specchio dava un altro voto.
            let wide = (across * (u + v)).sum() < 0 ? -across : across
            // Contano solo i mobili che stanno in mezzo. Se non ce ne sono e la stanza è convessa basta sapere se il punto è dentro.
            let all = live, lo = pointwiseMin(pointwiseMin(s, ear), hit) - 0.35, hi = pointwiseMax(pointwiseMax(s, ear), hit) + 0.35; live = all.filter { b in (0..<3).allSatisfy { b.lo[$0] < hi[$0] && b.hi[$0] > lo[$0] } }; defer { live = all }; let open = live.isEmpty && convex
            var ok = 0.0, a = 0.0; for (x, y, k) in patch { let q = hit + u * x + v * y, from = s + wide * (x * 0.5); if on(q), open ? r.contains(q.x, q.y) && r.contains(from.x, from.y) : clear(from, q) && clear(q, ear) { ok += k; a += soft(q) * k } }; return (ok / whole, ok > 0 ? a / ok : 0)
        }
        let convex = r.poly.indices.allSatisfy { i in let a = r.poly[i], b = r.poly[r.next(i)], c = r.poly[r.next(r.next(i))]; return ((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)) * turn >= -1e-9 }
        for n in p.speakers.indices {
            let s = SIMD3(p.speakers[n].x, p.speakers[n].y, p.base(.speaker(n)) + p.speaker.h / 1000 * 0.8), direct = len(s - ear); live = blocks.filter { !inside(s, $0) && !inside(ear, $0) }
            func push(_ name: String, _ hit: SIMD3<Double>, _ alpha: Double, _ wall: Int? = nil, _ along: Double = 0, calm: Bool = false) {
                // Le casse mandano voci e alti in avanti: quello che va dietro o di lato parte già più debole.
                let d = len(hit - s) + len(ear - hit), u = hit - s, w = ear - s, turn = (u * w).sum() / max(1e-6, len(u) * len(w)), aim = p.speaker.beam(turn); o.append(Echo(speaker: n, place: name, wall: wall, along: along, from: s, hit: hit, ms: (d - direct) / r.soundSpeed * 1000, db: 20 * log10(direct / d) + 10 * log10(max(0.001, 1 - alpha)) + aim, calm: calm)) }
            for i in r.poly.indices {
                let a = r.poly[i], b = r.poly[r.next(i)], l = r.length(i), nx = (b.y - a.y) / l, ny = -(b.x - a.x) / l, d = (s.x - a.x) * nx + (s.y - a.y) * ny, e = (ear.x - a.x) * nx + (ear.y - a.y) * ny
                guard d * e > 0.0001 else { continue }; if p.flush == true, abs(d) < p.speaker.d / 1000 + 0.15 { continue } 
                // La parete in cui sono incassate non fa rimbalzi.
                let t = d / (d + e), hit = SIMD3(s.x + (ear.x - s.x) * t - 2 * d * nx * (1 - t), s.y + (ear.y - s.y) * t - 2 * d * ny * (1 - t), s.z + (ear.z - s.z) * t), v = Sim.along(hit.x, hit.y, a, b)
                // La sorgente specchiata sta a -d: il punto sul muro è a distanza zero dalla parete.
                guard v >= 0, v <= l, hit.z >= 0, hit.z <= r.height(hit.x, hit.y) else { continue }; let base = r.walls.indices.contains(i) ? r.walls[i] : .muro; if base == .aperto { continue }
                let pull = SIMD3(hit.x + nx * 0.03 * (d > 0 ? 1 : -1), hit.y + ny * 0.03 * (d > 0 ? 1 : -1), hit.z), mine = pads.filter { $0.wall == i }
                let g = seen(s, pull, SIMD3((b.x - a.x) / l, (b.y - a.y) / l, 0), SIMD3(0, 0, 1)) { q in guard q.z > 0, q.z < r.height(q.x, q.y) else { return 1 }; let v = Sim.along(q.x, q.y, a, b); return mine.reduce(r.mid(.wall(i))) { v >= $1.s0 && v <= $1.s1 && q.z >= $1.z0 && q.z <= $1.z1 ? $1.a : $0 } }
                guard g.part > 0.1 else { continue }; push(L("Parete \(i + 1)"), hit, g.alpha, i, min(l, max(0, v)), calm: g.alpha >= 0.5); o[o.count - 1].db += 20 * log10(g.part)
            }
            for b in live {
                for i in 0..<3 { for up in i == 2 ? [true] : [true, false] {
                    let plane = up ? b.hi[i] : b.lo[i], d = (s[i] - plane) * (up ? 1 : -1), e = (ear[i] - plane) * (up ? 1 : -1); guard d > 0.02, e > 0.02 else { continue }
                    let t = d / (d + e); var hit = s + (ear - s) * t; hit[i] = plane; let u = (i + 1) % 3, w = (i + 2) % 3; var fade = 1.0
                    if i == 2 {
                        // Il bordo di un piano non spegne il rimbalzo di colpo: a filo ne resta metà, poi cala. La larghezza è la zona di Fresnel a 2 kHz.
                        let a1 = len(hit - s), a2 = len(ear - hit), slant = max(0.2, (d + e) / max(0.01, a1 + a2)), zone = (0.17 * a1 * a2 / max(0.01, a1 + a2)).squareRoot(), v = ear - s, flat = max(1e-6, (v[u] * v[u] + v[w] * v[w]).squareRoot())
                        for q in [u, w] { let k = abs(v[q]) / flat, wide = 0.35 * zone * (1 + (1 / slant - 1) * k); for m in [hit[q] - b.lo[q], b.hi[q] - hit[q]] { fade *= 1 / (1 + exp(-m / max(0.01, wide))) } }
                        if b.raked { fade *= 0.25 }; guard fade > 0.1 else { continue }; for q in [u, w] { hit[q] = min(b.hi[q] - 0.001, max(b.lo[q] + 0.001, hit[q])) }
                    } else {
                        guard hit[u] > b.lo[u] - 0.2, hit[u] < b.hi[u] + 0.2, hit[w] > b.lo[w] - 0.2, hit[w] < b.hi[w] + 0.2 else { continue }; var eu = SIMD3<Double>.zero, ew = eu, off = hit; eu[u] = 1; ew[w] = 1; off[i] += up ? 0.004 : -0.004
                        // Una cassa a filo del fianco non ha più un rimbalzo a parte: suona insieme al mobile.
                        fade = seen(s, off, eu, ew, on: { $0[u] > b.lo[u] && $0[u] < b.hi[u] && $0[w] > b.lo[w] && $0[w] < b.hi[w] && r.contains($0.x, $0.y) }) { _ in 0 }.part * min(1, (min(d, e) - 0.02) / 0.25)
                        guard fade > 0.1 else { continue }; push(b.k.name, hit, soak(b.k, false)); o[o.count - 1].db += 20 * log10(fade); o[o.count - 1].thing = b.k; continue
                    }
                    var off = hit; off[i] += up ? 0.004 : -0.004; guard r.contains(off.x, off.y), clear(s, off), clear(off, ear) else { continue }
                    push(b.k.name, hit, soak(b.k, i == 2)); o[o.count - 1].db += 20 * log10(fade); o[o.count - 1].thing = b.k; o[o.count - 1].top = i == 2
                } }
            }
            let t0 = s.z / (s.z + ear.z), f = SIMD3(s.x + (ear.x - s.x) * t0, s.y + (ear.y - s.y) * t0, 0), rug = r.furniture.contains { q in q.kind == .tappeto && { let (a, b) = p.half(.furniture(q.id)); return abs(q.x - f.x) < a && abs(q.y - f.y) < b }() }
            let g = seen(s, f + SIMD3(0, 0, 0.004), SIMD3(1, 0, 0), SIMD3(0, 1, 0)) { r.rug($0.x, $0.y) ? max(0.5, r.mid(.floor)) : r.mid(.floor) }; if g.part > 0.1 { push(L("Pavimento"), f, g.alpha, calm: rug || r.floor == .moquette); o[o.count - 1].db += 20 * log10(g.part) }
            // Soffitto: una falda alla volta. Anche quelle inclinate rimandano il suono, solo da un'altra parte.
            for (k, g) in r.slopes.enumerated() {
                let m = (1 + g.x * g.x + g.y * g.y).squareRoot(), n0 = SIMD3(g.x, g.y, -1.0) / m, d = (g.x * s.x + g.y * s.y + g.z - s.z) / m, e = (g.x * ear.x + g.y * ear.y + g.z - ear.z) / m; guard d > 0.02, e > 0.02 else { continue }
                let im = s - n0 * (2 * d), t = d / (d + e), c = im + (ear - im) * t; guard r.contains(c.x, c.y), r.slope(at: c.x, c.y) == k else { continue }
                let g = seen(s, c + n0 * 0.004, SIMD3(1, 0, g.x), SIMD3(0, 1, g.y)) { q in r.clouds.contains { let (a, b) = $0.half; return abs($0.x - q.x) <= a && abs($0.y - q.y) <= b } ? 0.9 : r.mid(.top) }
                if g.part > 0.1 { push(L("Soffitto"), c, g.alpha, calm: g.alpha >= 0.5); o[o.count - 1].db += 20 * log10(g.part) }
            }
        }
        return o.sorted { $0.db > $1.db }
    }
    /// Sotto comandano le onde e la forma della stanza, sopra i rimbalzi e i materiali.
    static func schroeder(_ r: Room) -> Double { 2000 * (r.reverb / max(1, r.volume)).squareRoot() }
}

/// Una nota in tutta la stanza: quanto è forte in ogni punto rispetto alla media, in dB.
struct NoteMap {
    var slice: Slice; var db: [Double]; var base = 0.0
    private var wave: Tones, mix: [(Int, Double)] = [], shift = 0.0
    /// Stessi decibel della curva: zero è il livello medio dove ascolti.
    func level(_ mean: Double) -> NoteMap { var m = self; m.shift = base - mean; m.db = db.map { $0 - shift + m.shift }; return m }
    /// La stessa scala della curva e del voto: zero è il volume medio dei bassi dove ascolti, non la media di tutta la stanza, che è gonfiata dai punti vicino alle casse e ai muri.
    init(_ w: Tones, _ hz: Double, from ear: Pt) {
        self.init(w, hz); let d = Sim.freqs.indices.compactMap { w.db(ear, $0) }; guard d.count == Sim.nf else { return }
        let k = Self.nearest(hz); self = level(Audio.mean(Sim.freqs, d) + Audio.rise(Sim.freqs, d)[k])
    }
    static func blend(_ hz: Double) -> [(Int, Double)] { let k = nearest(hz); return [(-2, 1.0), (-1, 4.0), (0, 6.0), (1, 4.0), (2, 1.0)].map { (max(0, min(Sim.nf - 1, k + $0.0)), $0.1 / 16) } }
    /// Il livello da togliere per avere gli stessi decibel in un altro punto della stanza.
    var zero: Double { base - shift }
    private static func nearest(_ hz: Double) -> Int { Sim.freqs.indices.min { abs(log(Sim.freqs[$0] / hz)) < abs(log(Sim.freqs[$1] / hz)) } ?? 0 }
    init(_ w: Tones, _ hz: Double) {
        slice = w.slice; wave = w; let k = Self.nearest(hz), near = max(0, k - 1)...min(Sim.nf - 1, k + 1)
        // Le note vicine contano come nella curva (1 4 6 4 1): così titolo, curva e pavimento danno lo stesso giudizio.
        let blend = Self.blend(hz)
        let e = (0..<w.slice.count).map { c -> Double in near.map { f in let o = c * Sim.nf + f, a = Double(w.re[o]), b = Double(w.im[o]); return a * a + b * b }.reduce(0, +) }, m = max(1e-20, e.reduce(0, +) / Double(max(1, e.count))), whole = 10 * log10(m / Double(near.count))
        mix = blend; base = whole
        db = (0..<w.slice.count).map { c -> Double in var v = 0.0; for (f, g) in blend { let o = c * Sim.nf + f, a = Double(w.re[o]), b = Double(w.im[o]); v += g * 10 * log10(max(1e-20, a * a + b * b)) }; return v - whole }
    }
    /// Il valore nel punto esatto, non quello del quadretto più vicino: in un buco stretto cinque centimetri sono tre decibel.
    func at(_ p: Pt) -> Double? { var v = 0.0; for (f, g) in mix { guard let d = wave.db(p, f) else { return nil }; v += g * d }; return v - base + shift }
    enum State { case boom, good, gone; var name: String { switch self { case .boom: L("rimbomba"); case .good: L("si sente bene"); case .gone: L("sparisce") } } }
    static func state(_ v: Double) -> State { v > 4 ? .boom : v < -5 ? .gone : .good }
}
extension Project {
    /// Il posto più vicino dove quella nota torna normale, detto dal punto di vista di chi ascolta.
    func fixSeat(_ m: NoteMap) -> (say: String, to: Pt)? {
        guard let here = m.at(ear), NoteMap.state(here) != .good else { return nil }; let f = front
        for r in stride(from: 0.2, through: 1.2, by: 0.1) {
            var best: (Double, Pt, Double)?
            for k in 0..<16 { let a = Double(k) * .pi / 8, q = Pt(x: ear.x + r * cos(a), y: ear.y + r * sin(a)); guard room.contains(q.x, q.y), fits(q.x, q.y, 0.2, 0.2), let v = m.at(q), abs(v) < 2.5 else { continue }; let along = abs((q.x - ear.x) * f.x + (q.y - ear.y) * f.y) / r; let cost = abs(v) - along * 1.5; if cost < best?.0 ?? .infinity { best = (cost, q, v) } }
            if let b = best {
                let go = (b.1.x - ear.x) * f.x + (b.1.y - ear.y) * f.y, side = -(b.1.x - ear.x) * f.y + (b.1.y - ear.y) * f.x, cm = Int((r * 10).rounded()) * 10
                return (L("Torna normale \(cm) cm ") + (abs(go) >= abs(side) ? (go > 0 ? L("più avanti") : L("più indietro")) : side > 0 ? L("più a destra") : L("più a sinistra")) + ".", b.1)
            }
        }
        return nil
    }
    /// Nome di casa di un rimbalzo, non il numero della parete.
    func placeName(_ e: Echo) -> String {
        if let k = e.thing { return e.top ? L("Piano: ") + k.name.lowercased() : k.name + L(", di lato") }
        guard let w = e.wall else { return e.place }
        let thing: String = room.openings.first { $0.wall == w && abs($0.s - e.along) < $0.w / 2 }.map { $0.kind == .finestra ? L("Vetrata") : L("Porta") } ?? (room.walls.indices.contains(w) && room.walls[w] == .vetro ? L("Vetrata") : L("Muro"))
        let a = angle(Pt(x: e.hit.x, y: e.hit.y)); return thing + (abs(a) < 25 ? L(" dietro le casse") : abs(a) > 140 ? L(" dietro di te") : a < 0 ? L(" a sinistra") : L(" a destra"))
    }
    /// Cosa mettere lì per calmarlo.
    func cure(_ e: Echo) -> (say: String, pad: Bool) {
        if let k = e.thing {
            let on = support(.speaker(e.speaker))?.kind == k
            if e.top { return (on ? L("Porta le casse a filo del bordo davanti, o alzale su piedini inclinati verso di te.") : L("Copri il piano con un panno spesso quando ascolti."), false) }; return (L("Spostalo di mezzo metro o appoggiaci qualcosa di morbido."), false)
        }
        guard let w = e.wall else { return e.place == L("Pavimento") ? (L("Un tappeto spesso davanti alle casse."), false) : (L("Un pannello a soffitto in quel punto."), room.ceiling.kind == .flat) }
        if placeName(e).hasPrefix(L("Vetrata")) { return (pane(e).map { room.openings[$0].curtain == .pesante ? L("Chiudi la tenda quando ascolti.") : L("Una tenda pesante da chiudere quando ascolti.") } ?? L("Una tenda pesante da chiudere quando ascolti."), false) }; if placeName(e).hasPrefix(L("Porta")) { return (L("Chiudi la porta o lasciala del tutto aperta."), false) }
        let half = PanelKind.spesso.size.w / 2; return e.along > half && e.along < room.length(w) - half ? (L("Un pannello o una libreria in quel punto."), true) : (L("Una libreria o una tenda in quell'angolo."), false)
    }
    /// La finestra su cui tocca questo rimbalzo.
    func pane(_ e: Echo) -> Int? { guard let w = e.wall else { return nil }; return room.openings.firstIndex { $0.wall == w && $0.kind == .finestra && abs($0.s - e.along) < $0.w / 2 } }
    /// Tenda pesante e chiusa su quella finestra.
    mutating func drape(_ e: Echo) { if let k = pane(e) { room.openings[k].curtain = .pesante; room.openings[k].closed = true } }
    mutating func pad(_ e: Echo) { guard let w = e.wall else { if e.place == L("Soffitto") { cloud(e.hit.x, e.hit.y) }; return }; room.panels.append(AcousticPanel(kind: .spesso, wall: w, s: e.along, z: max(0.62, e.hit.z))); tidy() }
}

/// Le cose che un appassionato controlla con le orecchie, qui coi numeri.
struct Exam {
    /// A posto, si può migliorare (manca poco), da sistemare (si sente).
    enum Level: Int, Comparable { case good, near, bad; static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }; var name: String { switch self { case .good: L("A posto"); case .near: L("Si può migliorare"); case .bad: L("Da sistemare") } } }
    struct Item: Identifiable { var id: String; var icon: String; var title: String; var value: String; var level: Level; var tip: String; var ok: Bool { level == .good }
        /// La mossa della schermata Suono lo sistema: niente consigli in più da qui.
        var byMove = false
        /// Quanto pesa sul voto la voce a cui appartiene.
        var weight: Double { switch id { case "scena", "centro": 12; case "risonanze", "simmetria", "testa": 22; case "volume": 15; default: 20 } }
        init(id: String, icon: String, title: String, value: String, ok: Bool, near: Bool = false, tip: String) { self.id = id; self.icon = icon; self.title = title; self.value = value; self.level = ok ? .good : near ? .near : .bad; self.tip = tip }
    }
    /// Il controllo parte dalla stessa soluzione della mossa consigliata, così non dicono mai due cose opposte. `rest`: la ricerca è finita e non c'è più niente da spostare.
    static func items(_ p: Project, _ s: Solution?, _ decay: [(hz: Double, s: Double)], move: Project?, rest: Bool = false) -> [Item] {
        let here = items(p, s, decay), then = move.map { items($0, nil, []) } ?? [], place: Set = ["scena", "centro", "tweeter", "dietro", "lati", "testa"]
        return here.map { i in
            guard !i.ok else { return i }; var i = i
            if move != nil {
                if i.id == "simmetria" { i.tip = L("Dipende da dove stanno casse e divano: ricontrollala dopo la mossa consigliata."); return i }
                guard let z = then.first(where: { $0.id == i.id }) else { return i }
                if z.ok { i.byMove = true; i.tip = L("Lo sistemi con la mossa consigliata: da \(i.value) a \(z.value).") }
                else if z.value != i.value { i.byMove = true; i.tip = z.level < i.level || i.id == "rimbalzi" && z.value.count >= i.value.count && z.value > i.value ? L("Con la mossa consigliata migliora: da \(i.value) a \(z.value).") : L("Con la mossa consigliata passa da \(i.value) a \(z.value): tutto insieme suona meglio così.") }
                else if place.contains(i.id) { i.tip += " " + L("La mossa consigliata lo lascia com'è: il resto conta di più.") }
            } else if rest, place.contains(i.id) || i.id == "simmetria" { i.tip = L("Ho provato gli altri posti: nel complesso qui suona meglio.") }
            return i
        }.sorted { $0.level != $1.level ? $0.level > $1.level : $0.weight != $1.weight ? $0.weight > $1.weight : $0.id < $1.id }
    }
    static func items(_ p: Project, _ s: Solution?, _ decay: [(hz: Double, s: Double)]) -> [Item] {
        var o: [Item] = []; guard !p.speakers.isEmpty else { return o }; let pair = p.speakers.count > 1; func n0(_ v: Double) -> String { String(Int(v.rounded())) }; func n1(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }
        // Scena
        if pair { let open = abs(p.angle(p.speakers[0])) + abs(p.angle(p.speakers[1])), off = p.offCenter * 100
        o.append(Item(id: "scena", icon: "person.wave.2.fill", title: L("Scena sonora"), value: n0(open) + "°", ok: open >= 48 && open <= 66, near: open >= 45 && open <= 69, tip: open < 48 ? L("Casse troppo vicine tra loro o tu troppo lontano: la musica resta stretta in mezzo. Allargale o vieni avanti.") : open > 66 ? L("Casse troppo larghe: al centro può restare un vuoto. Avvicinale o vai indietro.") : L("Angolo giusto: scena larga e voce al centro.")))
        o.append(Item(id: "centro", icon: "scope", title: L("Voce al centro"), value: n0(off) + " cm", ok: off < 8, near: off < 12, tip: off < 8 ? L("Sei alla stessa distanza dalle due casse.") : L("Una cassa è più vicina di ") + n0(off) + L(" cm: la voce si sposta da quella parte. Spostati di lato o ritarda quella cassa di ") + n1(off / 34.3) + " ms.")) }
        let dz = p.lift * 100, tilt = p.steep
        o.append(Item(id: "tweeter", icon: "arrow.up.and.down", title: L("Altezza dei tweeter"), value: (dz > 0 ? "+" : "") + n0(dz) + " cm", ok: tilt < 8, near: tilt < 11, tip: tilt < 8 ? L("Puntano alle orecchie.") : L("Sono ") + (dz > 0 ? L("sopra") : L("sotto")) + L(" le orecchie: gli alti si perdono. ") + (dz > 0 ? L("Abbassale o inclinale in giù.") : L("Alzale o inclinale in su."))))
        // Aria intorno, muro dietro la testa, note che la stanza ripete
        let air = p.airAround, need = p.airNeed; func cm(_ v: Double) -> String { v > 1.15 ? "> 115 cm" : n0(v * 100) + " cm" }
        if need.back > 0 {
            o.append(Item(id: "dietro", icon: "arrow.up.to.line", title: L("Spazio dietro le casse"), value: cm(air.back), ok: air.back > need.back - 0.06, near: air.back > need.back * 0.6, tip: (air.back > need.back - 0.06 ? L("C'è aria a sufficienza: la scena ha profondità.") : L("Troppo vicine al muro: portale ad almeno \(cm(need.back)), la scena si apre.")) + " " + L("A questa distanza il muro indebolisce le note intorno a \(n0(p.backNull)) Hz.")))
            o.append(Item(id: "lati", icon: "arrow.left.to.line", title: L("Spazio ai lati"), value: cm(air.side), ok: air.side > need.side - 0.06, near: air.side > need.side * 0.6, tip: air.side > need.side - 0.06 ? L("Il muro di lato è abbastanza lontano.") : L("Il muro di lato è vicino e rafforza i bassi di quella cassa. Meglio almeno \(cm(need.side)).")))
        }
        let head = p.behindHead; o.append(Item(id: "testa", icon: "person.and.background.dotted", title: L("Muro dietro di te"), value: cm(head), ok: head > 0.5, near: head > 0.35, tip: head > 0.5 ? L("Sei abbastanza lontano dal muro alle spalle.") : L("Con la testa vicino al muro i bassi si gonfiano e l'eco arriva subito. Vieni avanti di almeno \(cm(0.6 - head)) o metti un pannello dietro di te.")))
        if p.room.poly.count == 4 {
            let m = p.modes, near = m.prefix(4).first { $0.here > 0.93 && $0.hz < 90 }, lost = m.prefix(4).first { $0.here < 0.12 && $0.hz < 90 }, list = m.prefix(4).map { n0($0.hz) }.joined(separator: ", ")
            o.append(Item(id: "risonanze", icon: "ruler", title: L("Risonanze della stanza"), value: m.first.map { n0($0.hz) + " Hz" } ?? "", ok: near == nil && lost == nil, near: true, tip: L("Dalle misure della stanza le note più rinforzate sono a \(list) Hz.") + " " + (near.map { L("Dove siedi quella a \(n0($0.hz)) Hz arriva al massimo.") } ?? lost.map { L("Dove siedi quella a \(n0($0.hz)) Hz quasi sparisce.") } ?? L("Dove siedi nessuna è al massimo e nessuna sparisce."))))
        }
        // Rimbalzi
        let bad = Wave.echoes(p).first { $0.dirty }
        o.append(Item(id: "rimbalzi", icon: "arrow.triangle.branch", title: L("Primi rimbalzi"), value: bad.map { n0($0.db) + " dB" } ?? L("Deboli"), ok: bad == nil, near: (bad?.db ?? 0) <= -8, tip: bad.map { p.placeName($0) + L(": arriva dopo ") + n1($0.ms) + L(" ms. Sopra i -10 dB sporca voci e strumenti. ") + p.cure($0).say } ?? L("Arrivano già attenuati.")))
        // Simmetria
        if let s, pair {
            let two = p.speakers.indices.prefix(2).map { s.tone(s.spot(min(1 + $0, s.layers.count - 1), p.speakers[$0])) }, d = Learn.soft((0..<Sim.nf).map { dB(two[0][$0].abs) - dB(two[1][$0].abs) }, 8), k = Sim.freqs.indices.filter { Sim.freqs[$0] > 80 }, m = k.map { abs(d[$0]) }.reduce(0, +) / Double(max(1, k.count))
            o.append(Item(id: "simmetria", icon: "arrow.left.and.right", title: L("Simmetria"), value: n1(m) + " dB", ok: m < 3.5, near: m < 5, tip: m < 3.5 ? L("Sinistra e destra suonano simili tra 80 e 200 Hz.") : L("Sinistra e destra suonano diverse tra 80 e 200 Hz: di solito una è più vicina a un muro o a un angolo. Cerca la stessa distanza dai lati.")))
        }
        // Note che restano
        if let w = decay.max(by: { $0.s < $1.s }) { o.append(Item(id: "note", icon: "timer", title: L("Quanto resta il basso"), value: n1(w.s) + " s", ok: w.s < 0.8, near: w.s < 1.2, tip: w.s < 0.8 ? L("Le note basse si fermano in fretta.") : L("Intorno a ") + n0(w.hz) + L(" Hz le note restano a lungo e coprono le successive. Servono trappole negli angoli."))) }
        let rt = p.room.reverb; o.append(Item(id: "rimbombo", icon: "waveform.path", title: L("Eco su voci e alti"), value: n1(rt) + " s", ok: rt >= 0.25 && rt <= 0.6, near: rt >= 0.2 && rt <= 0.8, tip: rt > 0.6 ? L("Stanza viva: tende pesanti, tappeto, libreria e pannelli la calmano. Punta a 0,3-0,5.") : rt < 0.25 ? L("Stanza molto spenta: togli un po' di materiale morbido.") : L("Giusto per la musica.")))
        let enough = p.amp.model == nil || p.amp.channels >= p.channelsNeeded, top = p.level(p.farthest), goal = p.format.parts[0] > 2 ? 100.0 : 95; o.append(Item(id: "volume", icon: "speaker.wave.3.fill", title: L("Volume pulito"), value: n0(top) + " dB", ok: enough && top.rounded() >= goal, near: enough && top.rounded() >= goal - 3, tip: !enough ? p.ampSay : top.rounded() >= goal ? L("I picchi passano senza che l'ampli tagli, secondo watt e sensibilità scritti in Amplificatore.") : L("Sui picchi l'ampli può tagliare: servono casse più efficienti, più watt o stare più vicino. Controlla i dati in Amplificatore.")))
        return o
    }
}
