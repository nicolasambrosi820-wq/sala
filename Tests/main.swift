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
// Circuito completo contro le formule classiche.
do {
    let w = Woofer()
    for k in [BoxKind.chiusa, .reflex] { var b = Box(); b.kind = k; b.fb = 25
        let e = stride(from: 12.0, to: 200, by: 4).map { abs(dB(Enclosure.shape(w, b, $0).abs) - dB(Audio.response(w, b, $0).abs)) }.max()!
        check("circuito \(k.name)", e < (k == .chiusa ? 0.1 : 0.7), e) }
    let eta = 4 * Double.pi * Double.pi / pow(343, 3) * pow(w.fs, 3) * w.vas / 1000 / w.qes, half = 112.1 + 10 * log10(eta)
    let ref = Enclosure.spl(Cx(Enclosure.reference(w) * w.re.squareRoot())); check("sensibilità 1 W", abs(ref - half) < 0.3, (ref, half))
    var b = Box(); check("corsa uguale", abs(Enclosure.at(w, b, 25, volts: (b.watt * w.re).squareRoot()).mm - Audio.excursion(w, b, 25)) < 0.4, (Enclosure.at(w, b, 25, volts: (b.watt * w.re).squareRoot()).mm, Audio.excursion(w, b, 25)))
    b.kind = .passabanda; b.fb = 45; let bp = [20.0, 45, 60, 150].map { dB(Audio.response(w, b, $0).abs) }; check("passabanda ha una gobba", bp[1] > bp[0] && bp[2] > bp[3], bp)
    b.kind = .tromba; b.throat = 300; b.mouth = 6000; b.horn = 2.5; let h = [15.0, 30, 40, 60, 90, 120].map { dB(Audio.response(w, b, $0).abs) }; check("tromba guadagna", h.max()! > 3 && h[0] < h[2] - 8 && h.allSatisfy(\.isFinite), h); print("  limite tromba", Build.hornLimit(b), Build.hornLitres(b))
    // Conservazione dell'energia: la tromba non crea potenza. Potenza in gola = potenza in bocca.
    let q = Enclosure.horn(b, 60), S = 0.6, a = (S / Double.pi).squareRoot(), ka = 2 * Double.pi * 60 / 343 * a, rr = 1.18 * 343 / S * (ka * ka / 2 / (1 + ka * ka / 2)); check("tromba conserva energia", abs(q.z.re - rr * q.flow.abs * q.flow.abs) / q.z.re < 1e-6)
    let ps = Build.pieces(Box()), l = Build.layout(ps, copies: 2); let tot = ps.reduce(0) { $0 + $1.n } * 2
    func over(_ a: Build.Spot, _ b: Build.Spot) -> Bool { a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h }
    check("tagli", l.sheets.reduce(0) { $0 + $1.count } == tot && l.sheets.allSatisfy { s in s.allSatisfy { $0.x + $0.w <= 250.001 && $0.y + $0.h <= 125.001 } && !s.indices.contains { i in s.indices.contains { $0 != i && over(s[i], s[$0]) } } }, (l.sheets.count, tot)); print("  peso", Build.weight(Box()))
    check("volume a richiesta", abs(Build.sized(Box(), litres: 60).litres - 60) < 2, Build.sized(Box(), litres: 60).litres)
}
for k in BoxKind.allCases { var b = Box(); b.kind = k; b = Build.auto(b, Woofer()); print("  auto", k.name, b.w, b.h, b.d, "l", Int(b.litres), "fb", b.fb, "tubo", Int(Audio.portLength(b)), "f3", Int(Audio.f3(Woofer(), b))); check("auto \(k.name)", b.litres > 5 && b.w < 120 && b.h < 180) }
// Trattamento
do {
    var p = P; p.addTraps(); let n = p.room.panels.count; p.addReflections(); check("trappole e pannelli", n > 0 && p.room.panels.count > n, (n, p.room.panels.count)); check("meno rimbombo", p.room.reverb < P.room.reverb, (P.room.reverb, p.room.reverb))
    for q in p.room.panels where q.kind != .trappola { check("pannello nella parete", q.s > 0.29 && q.s < p.room.length(q.wall) - 0.29) }
    let t = Date(), f = P.fixes(s); print("  rimedi", Date().timeIntervalSince(t), "s"); for x in f { print("   ", x.name, x.flat, x.reverb) }; check("tutto insieme è il migliore o quasi", f.last!.flat <= f.map(\.flat).min()! + 0.8)
}
// Formati
for f in Format.allCases { var p = P; p.apply(f); let n = p.extras.count, ok = p.extras.filter { p.good($0) }.count; print("  ", f.rawValue, n, "in regola", ok, p.extras.map { "\($0.ch.rawValue) \(Int(p.measured($0)))" }.joined(separator: " ")); check("formato \(f.rawValue)", p.subs.count == f.subs && 2 + n == f.parts[0] + f.tops && p.extras.allSatisfy { p.room.contains($0.x, $0.y) }) }
do { var p = P; p.speakers = [Pt(x: 1.6, y: 0.4), Pt(x: 3.4, y: 0.4)]; p.room.poly = RoomShape.rettangolo.points(5, 6); p.room.furniture = []; p.ear = Pt(x: 2.5, y: 3.4); p.apply(.s724); check("stanza grande, tutto in regola", p.extras.allSatisfy { p.good($0) }, p.extras.map { Int(p.measured($0)) }); let l = p.extras.first { $0.ch == .sl }!; check("sinistra a sinistra", l.x < 2.5 && p.angle(Pt(x: l.x, y: l.y)) < 0 && p.speakers[0].x < p.speakers[1].x) }
// DSP: la cascata di biquad fa quello che promette la curva.
do {
    var p = Q; p.filter.slope = .lr4; let bs = DSP.biquads(p)
    func mag(_ c: [Double], _ f: Double) -> Double { let w = 2 * Double.pi * f / 48000, z1 = Cx(cos(w), -sin(w)), z2 = Cx(cos(2 * w), -sin(2 * w)); return ((Cx(c[0]) + z1 * c[1] + z2 * c[2]) / (Cx(1) + z1 * c[3] + z2 * c[4])).abs }
    let e = [30.0, 50, 80, 110, 150].map { f in abs(dB(bs.dropFirst().reduce(1) { $0 * mag($1.1, f) }) - dB(Audio.filter(.lr4, high: false, p.filter.fc, f).abs * p.eq.reduce(1) { $0 * Audio.bell($1, f) })) }.max()!; check("DSP", e < 0.1, e)
}
if let d = try? Data(contentsOf: URL(fileURLWithPath: "App/drivers.json")) {
    let all = try! JSONDecoder().decode([Driver].self, from: d), t = Date(); check("catalogo", all.count > 2000 && Set(all.map(\.id)).count == all.count, all.count)
    for w in [Wish(), Wish(litres: 120, low: 22, maxInch: 18), Wish(sub: false, litres: 15, low: 50, maxInch: 7, amp: 80)] { let r = Chooser.pick(all, w, prices: [:], gain: Chooser.roomGain(P, s)); check("scelta", r.count > 10); for x in r.prefix(5) { print("   ", x.driver.name, x.driver.inches, x.box.kind, Int(x.box.litres), "l f3", Int(x.f3), "dB", Int(x.db), x.limit) } }; print("  tempo", Date().timeIntervalSince(t))
}
// Ascolto: il filtro segue la curva della stanza e la convoluzione non sposta niente.
do {
    let c = P.curve(s), d = c.sum.map { $0 - c.mean }, h = Audio.impulse(Sim.freqs, d, 48000); func mag(_ f: Double) -> Double { var r = 0.0, i = 0.0; for (k, v) in h.enumerated() { let w = 2 * Double.pi * f * Double(k) / 48000; r += v * cos(w); i -= v * sin(w) }; return dB(hypot(r, i)) }
    func want(_ f: Double) -> Double { let k = Sim.freqs.firstIndex { $0 >= f }!; return max(-18, min(15, d[k])) }
    let e = stride(from: 12, to: 82, by: 5).map { abs(mag(Sim.freqs[$0]) - want(Sim.freqs[$0])) }.max()!; print("  ", stride(from: 12, to: 82, by: 5).map { "\(Int(Sim.freqs[$0])):\(Int(want(Sim.freqs[$0])))/\(Int(mag(Sim.freqs[$0]).rounded()))" }); check("ascolto segue la curva", e < 1.6, e); check("sopra i 200 Hz intatto", abs(mag(1000)) < 0.1 && abs(mag(400)) < 0.2, mag(1000)); check("impulso causale", h.prefix(200).map(abs).max()! > 0.5)
    let l = Audio.loop(48000), t = Date(), o = Audio.convolve(l, l, h); print("  convoluzione", Date().timeIntervalSince(t), "s per", l.count / 48000); var one = [Double](repeating: 0, count: 64); one[3] = 1; let q = Audio.convolve(l, l, one); check("ritardo puro", (100..<l.count).allSatisfy { abs(q.0[$0] - l[$0 - 3]) < 1e-4 && abs(q.1[$0] - l[$0 - 3]) < 1e-4 } && o.0.allSatisfy(\.isFinite) && l.map(abs).max()! < 1)
}
if let d = try? Data(contentsOf: URL(fileURLWithPath: "App/drivers.json")) { let all = try! JSONDecoder().decode([Driver].self, from: d); for t in Template.all { var p = P; let ok = t.apply(&p, all), b = t.sub ? p.box : p.mainBox, w = t.sub ? p.woofer : p.mainWoofer, L = Audio.portLength(b); let air = t.kind == .reflex ? (0...40).map { Enclosure.at(w, b, 15 * pow(8, Double($0) / 40), volts: (b.watt * w.re).squareRoot()).air }.max()! : 0; print("  ", t.name, b.w, b.h, b.d, Int(b.litres), "l fb", b.fb, "tubo", b.port, Int(L), "f3", Int(Audio.f3(w, b)), "aria", Int(air), "watt", b.watt); check("pronto \(t.name)", ok && b.w < 80 && b.h < 130 && b.d < 80 && (t.kind != .reflex || (L > 3 && L < b.d + b.h * 0.7 && air < 24)) && all.contains { $0.name == t.tweeter || t.tweeter.isEmpty }) } }
do { var p = P; p.apply(.s51); p.subs.append(Sub(x: 0.3, y: 2.7)); check("nome formato", p.formatName == "5.2"); p.room.poly = RoomShape.elle.points(4, 3); p.room.walls = p.room.poly.map { _ in .muro }; p.room.panels = [AcousticPanel(kind: .spesso, wall: 5, s: 9), AcousticPanel(kind: .spesso, wall: 9, s: 1)]; p.tidy(); check("pannelli nei muri", p.room.panels.count == 1 && p.room.panels[0].s < p.room.length(5)); check("riordino con surround", clean(p)) }
print(bad == 0 ? "TUTTO BENE" : "\(bad) ERRORI"); exit(bad == 0 ? 0 : 1)
