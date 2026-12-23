import Foundation
var bad = 0
func check(_ n: String, _ ok: Bool, _ v: Any = "") { print(ok ? "ok  " : "ERR ", n, v); if !ok { bad += 1 } }

// Stanza vuota 4x3x3: i primi picchi devono cadere sui modi teorici.
var r = Room(); r.furniture = []
let g = Sim.grid(r), src = g.near(0.2, 0.2, 0.2), rec = g.near(3.8, 2.8, 2.8)
let a = Sim.run(g, from: src, to: [Int32(rec)])!, b = Sim.run(g, from: rec, to: [Int32(src)])!
let d = (0..<Sim.nf).map { dB(Double(hypot(a.re[$0], a.im[$0]))) }, e = (0..<Sim.nf).map { dB(Double(hypot(b.re[$0], b.im[$0]))) }
let pk = (1..<(Sim.nf - 1)).filter { d[$0] > d[$0 - 1] && d[$0] > d[$0 + 1] }.map { Sim.freqs[$0] }
check("primo modo 42.9 Hz", abs(pk[0] - 42.9) < 1.2, pk.prefix(3)); check("secondo modo 57.2 Hz", abs(pk[1] - 57.2) < 1.6)
check("reciprocità", zip(d, e).allSatisfy { abs($0 - $1) < 0.05 })

for s in Slope.allCases { for h in [false, true] {
    let p = Passive(slope: s, fc: 2500, ohm: 8), q = Audio.parts(p, high: h)
    let w = stride(from: 200.0, to: 20000, by: 150).map { abs(dB(Audio.ladder(q, 8, $0)) - dB(Audio.filter(s, high: h, 2500, $0).abs)) }.max()!
    check("rete \(s.name) \(h ? "tweeter" : "woofer")", w < 0.05, w)
    check("sigle uniche", Set((Audio.parts(p, high: false) + Audio.parts(p, high: true)).map(\.tag)).count == q.count * 2)
} }
let P = Project(), t0 = Date(), s = Sim.solve(P)!; print("calcolo", Date().timeIntervalSince(t0), "s")
let c = P.curve(s); check("curva finita", c.sum.allSatisfy(\.isFinite), c.flat)
let H = P.heat(s, moving: 0); var Q = P; Q.subs[0].x = H.best!.x; Q.subs[0].y = H.best!.y; check("posto migliore", Q.curve(s).flat <= c.flat + 0.3, Q.curve(s).flat)
let t1 = Date(); Q.filter = Q.aligned(s); check("allineamento", Q.curve(s).flat <= c.flat, Q.curve(s).flat)
let t2 = Date(), O = P.optimized(s, moving: 0); check("posto + allineamento", O.curve(s).flat <= Q.curve(s).flat + 0.3 && !O.collides(.sub(0), O.subs[0].x, O.subs[0].y), (O.curve(s).flat, O.subs[0], O.filter.gain, O.filter.delay)); print("cerco", Date().timeIntervalSince(t2), "s"); print("allineo", Date().timeIntervalSince(t1), "s")
Q.eq = Audio.autoEQ(Sim.freqs, Q.curve(s).sum, 20, 160); Q.eqOn = true; check("EQ solo tagli", Q.eq.allSatisfy { $0.g < 0 }, Q.curve(s).flat)

for k in RoomShape.allCases { var p = P; p.room.poly = k.points(4, 3); p.room.walls = p.room.poly.map { _ in .muro }; p.tidy(); check("forma \(k.name)", Room.valid(p.room.poly) && p.room.furniture.allSatisfy { let h = p.half(.furniture($0.id)); return p.fits($0.x, $0.y, h.0, h.1) } && Sim.grid(p.room).cells.count > 500) }
for k in CeilingKind.allCases { var p = P; p.room.ceiling.kind = k; p.tidy(); check("soffitto \(k.name)", Sim.solve(p) != nil) }

func clean(_ p: Project) -> Bool { !p.items.contains { let q = p.position($0)!; return p.collides($0, q.x, q.y) } }
check("partenza senza incastri", clean(P))
do { var p = P; for k in [FurnitureKind.libreria, .scrivania, .armadio, .tappeto] { p.add(k); check("aggiungo \(k.name)", clean(p), p.room.furniture.last!) }; p.speakers = p.speakers.map { _ in Pt(x: 2, y: 1.5) }; p.subs[0].x = 1.5; p.subs[0].y = 0.3; p.tidy(); check("riordino", clean(p)) }

// Misura finta: stanza con una risonanza a 50 Hz.
let fs = 48000.0, x = Audio.sweep(fs); var y = [Float](repeating: 0, count: Int(fs * 7))
let A = pow(10, 8.0 / 40), w0 = 2 * Double.pi * 50 / fs, al = sin(w0) / 8, a0 = 1 + al / A, B = [(1 + al * A) / a0, -2 * cos(w0) / a0, (1 - al * A) / a0], C = [-2 * cos(w0) / a0, (1 - al / A) / a0]
var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
for i in x.indices { let v = Double(x[i]), o = B[0] * v + B[1] * x1 + B[2] * x2 - C[0] * y1 - C[1] * y2; x2 = x1; x1 = v; y2 = y1; y1 = o; y[i + 30000] = Float(o * 0.1) }
let m = Audio.analyse(y, x, fs); func at(_ f: Double) -> Double { m[Audio.mf.indices.min { abs(Audio.mf[$0] - f) < abs(Audio.mf[$1] - f) }!] }
check("misura: +8 dB a 50 Hz", abs(at(50) - at(1000) - 8) < 0.8, at(50) - at(1000))
let J = try! JSONDecoder().decode(Project.self, from: JSONEncoder().encode(Q)); check("salvataggio", J == Q)
print(bad == 0 ? "TUTTO BENE" : "\(bad) ERRORI"); exit(bad == 0 ? 0 : 1)
