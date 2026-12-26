import Foundation
/// Il motore contro la fisica che si sa risolvere con carta e penna. Uso: bash Strumenti/prova-linux.sh fisica
/// 1. campo libero, 2. una sola parete, 3. stanza rettangolare con pareti che assorbono, 4. riverbero contro Sabine ed Eyring.
func / (a: Cx, k: Double) -> Cx { Cx(a.re / k, a.im / k) }
func - (a: Cx, b: Cx) -> Cx { Cx(a.re - b.re, a.im - b.im) }
func csqrt(_ z: Cx) -> Cx { let r = z.abs, a = ((r + z.re) / 2).squareRoot(), b = ((r - z.re) / 2).squareRoot(); return Cx(a, z.im < 0 ? -b : b) }
func cexp(_ z: Cx) -> Cx { let e = exp(z.re); return Cx(e * cos(z.im), e * sin(z.im)) }
/// Un asse: autovalori con parete impedente ai due capi (Morse). phi = cos(qx) + (jkb0/q) sin(qx)
struct Axis1 { var L: Double, b0: Double, b1: Double
    func modes(_ k: Double, _ n: Int) -> [Cx] { // q^2
        // x = q^2. F = q sin(qL) (1 + ...) : phi'(L) + jk b1 phi(L) = 0 con phi'=-q sin + jkb0 cos
        func F(_ q: Cx) -> Cx { let (s, c) = sc(q * L); let j0 = Cx(0, k * b0), j1 = Cx(0, k * b1); let qs = q * s; let sq = q.abs < 1e-9 ? Cx(L) : s / q
            return (j0 + j1) * c - qs + j0 * j1 * sq }
        return (0..<n).map { m in
            var q = m == 0 ? csqrt(Cx(0, k * (b0 + b1) / L)) : { let q0 = Double(m) * .pi / L; return Cx(q0) + Cx(0, k * (b0 + b1)) / (q0 * L) }()
            for _ in 0..<30 { let h = 1e-6, f = F(q), d = (F(q + Cx(h)) - F(q - Cx(h))) / (2 * h); let s = f / d; q = q - s; if s.abs < 1e-11 { break } }
            return q }
    }
    func sc(_ z: Cx) -> (Cx, Cx) { let a = cexp(Cx(-z.im, z.re)), b = cexp(Cx(z.im, -z.re)); let d = a - b; return (Cx(d.im / 2, -d.re / 2), (a + b) / 2) }
    func phi(_ q: Cx, _ k: Double, _ x: Double) -> Cx { let (s, c) = sc(q * x); let sq = q.abs < 1e-9 ? Cx(x) : s / q; return c + Cx(0, k * b0) * sq }
    func norm(_ q: Cx, _ k: Double) -> Cx { var s = Cx(0); let n = 200; for i in 0...n { let p = phi(q, k, L * Double(i) / Double(n)); s = s + p * p * (i == 0 || i == n ? 1 : i % 2 == 1 ? 4 : 2) }; return s * (L / Double(n) / 3) }
    /// Funzione di Green in 1D: -G'' - g2 G = delta, g2 = kx^2
    func green(_ kx: Cx, _ k: Double, _ x: Double, _ x0: Double) -> Cx { // esponenziali scalati
        let a = min(x, x0), b = max(x, x0); let g = Cx(-kx.im, kx.re), G = g.re < 0 ? g * -1 : g // e^{-G x} decade o oscilla
        let r0 = (G - Cx(0, k * b0)) / (G + Cx(0, k * b0)), r1 = (G - Cx(0, k * b1)) / (G + Cx(0, k * b1))
        let u = cexp(G * -(b - a)) * (Cx(1) + r0 * cexp(G * (-2 * a))) * (Cx(1) + r1 * cexp(G * (-2 * (L - b)))); return u / (G * 2 * (Cx(1) - r0 * r1 * cexp(G * (-2 * L)))) }
}
/// Pressione riferita a 1 m in campo libero, stanza W,D,H con ammettenze ai sei lati.
func exact(_ dim: [Double], _ b: [Double], _ f: Double, _ s: [Double], _ r: [Double]) -> Cx {
    let k = 2 * Double.pi * f / 343, ax = (0..<3).map { Axis1(L: dim[$0], b0: b[2 * $0], b1: b[2 * $0 + 1]) }
    // chiusa sull'asse dove sono piu' lontani
    let c = (0..<3).max { abs(s[$0] - r[$0]) < abs(s[$1] - r[$1]) }!, o = (0..<3).filter { $0 != c }, far = max(0.3, abs(s[c] - r[c])), kmax = k + 14 / far
    let m = o.map { a -> [(Cx, Cx)] in let n = Int(kmax * dim[a] / .pi) + 2; return ax[a].modes(k, n).map { q in (q * q, ax[a].phi(q, k, s[a]) * ax[a].phi(q, k, r[a]) / ax[a].norm(q, k)) } }
    var sum = Cx(0); for u in m[0] { for v in m[1] { let g2 = Cx(k * k) - u.0 - v.0; sum = sum + u.1 * v.1 * ax[c].green(csqrt(g2), k, s[c], r[c]) } }
    return sum * (4 * .pi)
}
func pct(_ v: [Double], _ p: Double) -> Double { let s = v.sorted(); return s.isEmpty ? .nan : s[min(s.count - 1, Int(Double(s.count) * p))] }
func f2(_ v: Double) -> String { String(format: "%.2f", v) }

// 1 e 2. Una stanza enorme ascoltata solo finché non torna il suono dalle altre pareti: è come stare all'aperto.
do {
    func scatola(_ x0: Mat) -> Room { var r = Room(); r.furniture = []; r.openings = []; r.panels = []; r.damp = 1; r.poly = [Pt(x: 0, y: 0), Pt(x: 12, y: 0), Pt(x: 12, y: 12), Pt(x: 0, y: 12)]; r.walls = [.muro, .muro, .muro, x0]; r.ceiling = Ceiling(); r.ceiling.high = 12; return r }
    /// Una parete che assorbe, formula esatta della sorgente immagine distesa lungo l'asse immaginario (Di e Gilbert). `v` lungo la normale, `h` di lato.
    func parete(_ f: Double, _ h: Double, _ z: Double, _ zs: Double, _ be: Double) -> Cx {
        let k = 2 * Double.pi * f / 343, r1 = hypot(h, z - zs), r2 = hypot(h, z + zs); func onda(_ r: Cx) -> Cx { cexp(Cx(-r.im * k, r.re * k)) / r }
        var o = onda(Cx(r1)) + onda(Cx(r2)); guard be > 0 else { return o }; let top = 30 / (k * be + k), n = 4000, dq = top / Double(n); var s = Cx(0)
        for i in 0...n { let q = Double(i) * dq, w = Cx(z + zs, q), v = onda(csqrt(Cx(h * h) + w * w)) * exp(-k * be * q); s = s + v * (i == 0 || i == n ? 1 : i % 2 == 1 ? 4 : 2) }
        o = o - s * (2 * k * be * dq / 3); return o
    }
    func senti(_ g: Sim.Grid, _ a: [Double], _ b: [Double]) -> [Double] {
        let sp = g.spread(b[0], b[1], b[2]), v = Sim.run(g, from: g.spread(a[0], a[1], a[2]), to: sp.map { Sim.Ear(Int($0.0)) }, seconds: 0.027)!
        return (0..<Sim.nf).map { i -> Double in var c = Cx(0); for (n, q) in sp.enumerated() { let o = n * Sim.nf + i; c = c + Cx(Double(v.re[o]), Double(v.im[o])) * Double(q.1) }; return dB(c.abs) }
    }
    let aperto = Sim.grid(scatola(.muro), fine: 2.4); var e: [Double] = []
    for b in [[7.0, 6, 6], [6.6, 6.7, 6.2], [7.3, 7.1, 6.4], [6.1, 4.4, 5.8], [7.5, 6.9, 7.1]] { let r = (pow(b[0] - 6, 2) + pow(b[1] - 6, 2) + pow(b[2] - 6, 2)).squareRoot(); for (i, v) in senti(aperto, [6, 6, 6], b).enumerated() where Sim.freqs[i] >= 20 { e.append(abs(v - dB(1 / r))) } }
    print("1. campo libero, celle da", f2(aperto.sx), "m: mediana", f2(pct(e, 0.5)), "95%", f2(pct(e, 0.95)), "max", f2(pct(e, 1)), "dB")
    for m in [Mat.muro, .legno, .trappola] { let g = Sim.grid(scatola(m), fine: 2.4), be = Sim.admittance(m.alpha); var e: [Double] = [], buca: [Double] = []
        for (a, b) in [([1.0, 6, 6], [1.6, 7.2, 6.1]), ([0.6, 6, 6], [2.0, 6.4, 6.3]), ([1.4, 6, 6], [1.0, 7.5, 6.6])] { let v = senti(g, a, b), h = hypot(a[1] - b[1], a[2] - b[2]); for i in 0..<Sim.nf where Sim.freqs[i] >= 20 { let t = parete(Sim.freqs[i], h, b[0], a[0], be).abs, d = abs(v[i] - dB(t)); if t * hypot(h, a[0] - b[0]) < 0.35 { buca.append(d) } else { e.append(d) } } }
        print("2. una parete \(m), assorbe", f2(m.alpha), ": mediana", f2(pct(e, 0.5)), "95%", f2(pct(e, 0.95)), "max", f2(pct(e, 1)), "dB", buca.isEmpty ? "" : "(nelle note cancellate fino a \(f2(pct(buca, 1))))") }
}
// 3. Stanze rettangolari
// Autotest della soluzione esatta: stanza enorme e muri assorbenti adattati ~ campo libero
do { let a = exact([4, 3.1, 2.7], [0.02,0.03,0.04,0.02,0.05,0.03], 77, [0.5, 0.7, 0.9], [3.1, 2.2, 1.1]), b = exact([4, 3.1, 2.7], [0.02,0.03,0.04,0.02,0.05,0.03], 77, [3.1, 2.2, 1.1], [0.5, 0.7, 0.9]); print("reciproca", a, b) }
let dims: [[Double]] = [[2.6, 3.1, 2.4], [3, 4, 2.7], [3.45, 4.62, 2.7], [4.1, 5.3, 2.55], [5, 7, 2.9], [6.3, 8.4, 3.1], [7, 9, 3.4]]
var E: [Double] = [], Es: [Double] = [], modesE: [Double] = [], n = 0
for d in dims {
    var r = Room(); r.furniture = []; r.openings = []; r.panels = []; r.damp = 1; r.poly = [Pt(x: 0, y: 0), Pt(x: d[0], y: 0), Pt(x: d[0], y: d[1]), Pt(x: 0, y: d[1])]; r.walls = [.gesso, .muro, .gesso, .muro]; r.floor = .parquet; r.ceiling = Ceiling(); r.ceiling.high = d[2]
    let g = Sim.grid(r); func be(_ m: Mat) -> Double { Sim.admittance(min(0.6, m.alpha)) }
    let b = [be(r.walls[3]), be(r.walls[1]), be(r.walls[0]), be(r.walls[2]), be(r.floor), be(r.top)]
    // modi del reticolo: formula esatta dello schema
    var worst = 0.0, dt = g.dt, lam = g.sides.map { pow(343 * dt / $0, 2) }
    for i in 0...12 { for j in 0...12 { for k in 0...6 where i + j + k > 0 { let f = 171.5 * (pow(Double(i) / d[0], 2) + pow(Double(j) / d[1], 2) + pow(Double(k) / d[2], 2)).squareRoot(); if f > 200 { continue }
        let s = lam[0] * pow(sin(Double(i) * .pi / 2 / Double(g.nx)), 2) + lam[1] * pow(sin(Double(j) * .pi / 2 / Double(g.ny)), 2) + lam[2] * pow(sin(Double(k) * .pi / 2 / Double(g.nz)), 2); let kk = 2 * Double.pi * f / 343, big = g.sides.max()!, t2 = pow(343 * dt, 2); let q = asin(s.squareRoot()) / .pi / dt * (1 + kk * kk * (big * big - t2) / 48); let e = (q / f - 1) * 100; modesE.append(abs(e)); worst = max(worst, abs(e)) } } }
    var x = UInt64(d[0] * 1000); func rnd() -> Double { x ^= x << 13; x ^= x >> 7; x ^= x << 17; return Double(x % 100000) / 100000 }
    var er: [Double] = [], es: [Double] = []
    for _ in 0..<4 {
        let a = [0.4 + rnd() * (d[0] - 0.8), 0.4 + rnd() * (d[1] * 0.3), 0.3 + rnd() * 0.8], e = [0.4 + rnd() * (d[0] - 0.8), d[1] * 0.55 + rnd() * (d[1] * 0.3), 1.1]
        let ca = g.near(a[0], a[1], a[2]), ce = g.near(e[0], e[1], e[2]), v = Sim.run(g, from: [(Int32(ce), 1)], to: [Sim.Ear(ca)])!, sp = g.spread(a[0], a[1], a[2]), hv = Sim.run(g, from: g.spread(e[0], e[1], e[2]), to: sp.map { Sim.Ear(Int($0.0)) })!
        func pos(_ m: Int) -> [Double] { let q = g.cells[m], X = g.nx + 2, Y = g.ny + 2, p = g.pos(q % X, (q / X) % Y, q / (X * Y)); return [p.0, p.1, p.2] }
        for i in stride(from: 6, to: Sim.nf, by: 3) { let f = Sim.freqs[i], now = dB(hypot(Double(v.re[i]), Double(v.im[i]))); er.append(abs(now - dB(exact(d, b, f, pos(ca), pos(ce)).abs))); let z = sp.indices.reduce(Cx(0)) { $0 + Cx(Double(hv.re[$1 * Sim.nf + i]), Double(hv.im[$1 * Sim.nf + i])) * Double(sp[$1].1) }; es.append(abs(dB(z.abs) - dB(exact(d, b, f, a, e).abs))) }
    }
    E += er; Es += es; print(d, "cella", f2(g.sx), "celle", g.cells.count, "| modi max", f2(worst), "% | livello, posizioni della cella: mediana", f2(pct(er, 0.5)), "95%", f2(pct(er, 0.95)), "| posizioni vere: mediana", f2(pct(es, 0.5)), "95%", f2(pct(es, 0.95)))
}
print("TOTALE modi: medio", f2(modesE.reduce(0, +) / Double(modesE.count)), "95%", f2(pct(modesE, 0.95)), "max", f2(modesE.max()!), "| oltre 1%:", modesE.filter { $0 > 1 }.count, "su", modesE.count)
print("TOTALE livelli: cella mediana", f2(pct(E, 0.5)), "95%", f2(pct(E, 0.95)), "entro 1 dB", f2(Double(E.filter { $0 <= 1 }.count) * 100 / Double(E.count)), "% | veri mediana", f2(pct(Es, 0.5)), "95%", f2(pct(Es, 0.95)), "entro 1 dB", f2(Double(Es.filter { $0 <= 1 }.count) * 100 / Double(Es.count)), "%")

// 4. Decadimento del motore contro Sabine/Eyring: stanza vuota, stesso assorbimento ovunque, piu' punti.
for d in [[4.1, 5.3, 2.65], [5.2, 7.1, 3.0]] { for m in [Mat.gesso, .parquet, .moquette, .muro] {
  var r = Room(); r.furniture = []; r.openings = []; r.poly = [Pt(x: 0, y: 0), Pt(x: d[0], y: 0), Pt(x: d[0], y: d[1]), Pt(x: 0, y: d[1])]; r.walls = [m, m, m, m]; r.floor = m; r.top = m; r.ceiling = Ceiling(); r.ceiling.high = d[2]
  let g = Sim.grid(r), ev = 2, fr = Int(3.5 / (g.dt * 2)), V = d[0]*d[1]*d[2], Sf = 2*(d[0]*d[1]+d[0]*d[2]+d[1]*d[2]), a = m.alpha
  let ears = [(0.7, 0.9, 1.1), (3.1, 3.7, 1.6), (2.2, 4.4, 0.6), (1.3, 2.9, 2.1)].map { Int32(g.near($0.0, $0.1, $0.2)) }; var out = [Float](repeating: 0, count: fr * 4)
  let dt = Wave.movie(g, [g.spread(0.5, 0.45, 0.35)], ears, every: ev, frames: fr, &out); var t60: [String] = []
  for f in [63.0, 125, 200] { var E = [Double](repeating: 0, count: fr + 1)
    for e in 0..<4 { var v = (0..<fr).map { Double(out[$0 * 4 + e]) }; for _ in 0..<3 { let w = 2 * Double.pi * f * dt, al = sin(w) / (2 * 1.41), a0 = 1 + al, b0 = al / a0, a1 = -2 * cos(w) / a0, a2 = (1 - al) / a0; var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0; for i in v.indices { let x = v[i], y = b0 * x - b0 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; v[i] = y } }; for i in 0..<fr { E[i] += v[i] * v[i] } }
    for i in (0..<fr).reversed() { E[i] += E[i + 1] }; func at(_ q: Double) -> Double { Double(E.firstIndex { 10 * log10(max(1e-30, $0) / E[0]) < q } ?? fr) * dt }; t60.append(f2((at(-25) - at(-5)) * 3)) }
  print(d, m, "alfa", a, "| motore 63/125/200:", t60, "| Sabine", f2(0.161 * V / (Sf * a)), "Eyring", f2(-0.161 * V / (Sf * log(1 - a)))) } }
