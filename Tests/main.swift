import Foundation
var bad = 0
func num1(_ v: Double) -> Double { (v * 100).rounded() / 100 }
func check(_ n: String, _ ok: Bool, _ v: Any = "") { print(ok ? "ok  " : "ERR ", n, v); if !ok { bad += 1 } }

// Stanza vuota 4x3x3: i primi picchi devono cadere sui modi teorici.
var r = Room(); r.furniture = []
let g = Sim.grid(r), src = g.near(0.2, 0.2, 0.2), rec = g.near(3.8, 2.8, 2.8), one = { (m: Int) in [(Int32(m), Float(1))] }
let a = Sim.run(g, from: one(src), to: [Sim.Ear(rec)])!, b = Sim.run(g, from: one(rec), to: [Sim.Ear(src)])!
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
do { // aria intorno alle casse: attaccate al muro il voto scende, e la mossa le porta avanti
    var p = Project.start; p.resize(5, 5.2, 2.7); p.speaker = Catalog.speakers.first { $0.form == "f" && $0.h > 1000 } ?? p.speaker; p.speakerZ = 0; p.subs = []; let d = p.body(.speaker(0)).d / 2
    p.speakers = [Pt(x: 1.4, y: 0.65 + d), Pt(x: 3.6, y: 0.65 + d)]; p.ear = Pt(x: 2.5, y: 3.4); p.tidy(); let far = p.cramped; p.speakers = [Pt(x: 1.4, y: 0.04 + d), Pt(x: 3.6, y: 0.04 + d)]; p.tidy(); let a = p.airAround; check("aria intorno", far < 0.05 && p.cramped > 0.5 && a.back < 0.15, (far, p.cramped, a))
    let s = Sim.solve(p)!, now = Score(p, p.curve(s)), f = p.choose(p.fixes(s), now: now); check("non le lascia attaccate al muro", f.map { $0.project.airAround.back > 0.3 } ?? false, (now.total, f?.act ?? "nessuna", f?.project.airAround.back ?? -1))
    print("  esame", Exam.items(p, s, []).map { "\($0.title): \($0.value) \($0.ok)" }, p.modes.map { Int($0.hz) })
}
do { // stanza scritta da un'IA: testo intorno, numeri come testo, pezzi sbagliati
    let t = """
    Sure! ```json
    {"width": 4.2, "depth": "5,0 m", "height": 2.7, "floor": "wood", "wallColor": "#E8E2D6", "openings": [{"type":"window","wall":"right","center":2.0,"width":1.4,"height":1.3,"sill":0.9,"curtain":"heavy"},{"type":"door","wall":"back","center":0.7,"width":0.8,"height":2.1},{"type":"door","wall":"nowhere","center":1}],
    "furniture": [{"type":"sofa","x":2.1,"y":3.9,"width":2.2,"depth":0.95,"height":0.8,"faces":"front"},{"type":"tv unit","x":2.1,"y":0.25,"width":1.8,"depth":0.4,"height":0.5,"faces":"back"},{"type":"tv","x":2.1,"y":0.04,"width":1.4,"height":0.8,"elevation":0.8,"faces":"back"},{"type":"dragon","x":1,"y":1},{"type":"wardrobe","x":3.9,"y":4.2,"width":1.2,"depth":0.6,"height":2.2,"faces":"left"}],
    "speakers":[{"x":3.3,"y":0.45},{"x":0.9,"y":0.45}],"seat":{"x":2.1,"y":3.8}}
    ``` Hope it helps
    """
    if let q = Recipe.read(t) {
        check("ricetta letta", q.size.w == 4.2 && q.size.d == 5 && q.room.furniture.count == 4 && q.room.openings.count == 2 && q.speakers.first?.x == 0.9 && q.room.furniture[0].turns == 2 && q.room.furniture[3].turns == 1, (q.size, q.room.furniture.count, q.room.openings.count))
        let z = q.scaled(4.62 / 4.2).size; check("una misura vera aggiusta le altre", abs(z.w - 4.62) < 0.001 && abs(z.d - 5.5) < 0.001, z)
        var p = Project.fresh; p.adopt(q); check("stanza adottata", Room.valid(p.room.poly) && p.look.y < -0.9 && p.wrong == nil && p.speakers.allSatisfy { p.room.contains($0.x, $0.y) }, (p.look, p.wrong as Any, p.speakers, p.ear)); check("ricetta calcolabile", Sim.solve(p) != nil)
    } else { check("ricetta letta", false) }
    check("ricetta rotta", Recipe.read("ciao") == nil && Recipe.read("{}") == nil && Recipe.read("{\"width\": 500, \"depth\": 2}") == nil && Recipe.read("} {") == nil && Recipe.names.count == FurnitureKind.allCases.count)
}
do { // la mappa delle note e il voto devono dire la stessa cosa
    do { var p = Project.start; p.eqOn = true; p.eq = [Band(f: 47, g: -8, q: 5), Band(f: 98, g: -6, q: 6)]; p.tidy()
        let s = Sim.solve(p)!, c = p.curve(s), w = Wave.tones(p)!, hz = Sim.freqs.filter { $0 >= 30 && $0 <= 120 }, v = hz.map { NoteMap(w, $0, from: p.ear).at(p.ear)! }, old = hz.map { NoteMap(w, $0).at(p.ear)! }
        let k = hz.map { h in Sim.freqs.firstIndex(of: h)! }, near = k.map { j -> Double in let e = (j - 1...j + 1).map { pow(10, (c.sum[$0] - c.mean) / 10) }; return 10 * log10(e.reduce(0, +) / 3) }, off = zip(v, near).map { abs($0 - $1) }.reduce(0, +) / Double(v.count)
        print("  stanza di partenza: voto", Score(p, c).total, "note", zip(hz, v).map { "\(Int($0)):\(Int($1.rounded()))" }, "prima", old.map { Int($0.rounded()) }, "scarto", off); check("mappa e curva d'accordo", off < 2.5, off)
    }
}
do { // labirinto: energia, nota giusta, cono più fermo sulla nota, pezzi che tornano
    let w = Woofer(); var b = Box(); b.kind = .labirinto; b = Build.auto(b, w); let m = b.maze, S = m.area / 1e4, a = (S / Double.pi).squareRoot(), ka = 2 * Double.pi * 50 / 343 * a, rr = 1.18 * 343 / S * (ka * ka / 2 / (1 + ka * ka / 2)), q = Enclosure.duct(b, 50, loss: 0)
    check("labirinto conserva energia", abs(q.z.re - rr * q.flow.abs * q.flow.abs) / q.z.re < 1e-6, q)
    let top = stride(from: 10.0, through: 70, by: 0.25).max { Enclosure.duct(b, $0).flow.abs < Enclosure.duct(b, $1).flow.abs }!; check("labirinto suona alla sua nota", abs(top - m.note) < m.note * 0.06, (top, m.note))
    let e = Enclosure.duct(b, 1, loss: 0); check("a frequenza bassissima il condotto non aggiunge niente", abs(e.flow.abs - 1) < 0.01)
    let quiet = stride(from: m.note * 0.6, through: m.note * 1.8, by: 0.25).min { Audio.excursion(w, b, $0) < Audio.excursion(w, b, $1) }!; check("cono più fermo vicino alla nota", abs(quiet - m.note) < m.note * 0.35, (quiet, m.note))
    var v = b; v.kind = .chiusa; print("  labirinto", b.w, b.h, b.d, "canali", b.channels, "lungo", m.long, "nota", m.note, [20.0, 25, 30, 40, 60, 80, 100, 150, 200].map { (dB(Audio.response(w, b, $0).abs) * 10).rounded() / 10 }, "chiusa", [20.0, 30, 60].map { (dB(Audio.response(w, v, $0).abs) * 10).rounded() / 10 })
    let ps = Build.pieces(b); check("setti", ps.contains { $0.n == b.channels - 1 && abs($0.h - (b.h - 2 * b.t - m.deep)) < 0.01 }); check("nove piedi, 31 Hz", abs(343 / (4 * 2.743) - 31.3) < 0.1)
}
// Trattamento
do {
    var p = P; p.addTraps(); let n = p.room.panels.count; p.addReflections(); check("trappole e pannelli", n > 0 && p.room.panels.count > n, (n, p.room.panels.count)); check("meno rimbombo", p.room.reverb < P.room.reverb, (P.room.reverb, p.room.reverb))
    for q in p.room.panels where q.kind != .trappola { check("pannello nella parete", q.s > 0.29 && q.s < p.room.length(q.wall) - 0.29) }
    let t = Date(), f = P.fixes(s); print("  rimedi", Date().timeIntervalSince(t), "s"); for x in f { print("   ", x.name, x.flat, x.reverb) }; check("tutto insieme è il migliore o quasi", f.last!.flat <= f.map(\.flat).min()! + 0.8)
}
// Formati
for f in Format.allCases { var p = P; p.apply(f); let n = p.extras.count, ok = p.extras.filter { p.good($0) }.count; print("  ", f.rawValue, n, "in regola", ok, p.extras.map { "\($0.ch.rawValue) \(Int(p.measured($0)))" }.joined(separator: " ")); check("formato \(f.rawValue)", p.subs.count == f.subs && p.speakers.count + n == f.parts[0] + f.tops && p.extras.allSatisfy { p.room.contains($0.x, $0.y) }) }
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
// Appoggi
do {
    var p = P; let tv = p.room.furniture[1]; let q = p.drop(.speaker(0), at: Pt(x: tv.x - 0.4, y: tv.y)); p.move(.speaker(0), to: q); check("cassa sul mobile TV", p.support(.speaker(0))?.id == tv.id && abs(p.base(.speaker(0)) - 0.45) < 0.001, q)
    let before = p.speakers[0]; p.move(.furniture(tv.id), to: Pt(x: tv.x + 0.3, y: tv.y)); check("il mobile porta la cassa", abs(p.speakers[0].x - before.x - 0.3) < 1e-6)
    let out = p.drop(.speaker(0), at: Pt(x: 0.5, y: 1.8)); p.move(.speaker(0), to: out); check("giù dal mobile", p.support(.speaker(0)) == nil)
    let id = UUID(); p.add(.libreria, id: id); let f = p.room.furniture.last!; check("vani", f.bays.count == 5 && abs(f.bays.last!.y + f.bays.last!.free - (1.9 - 0.022)) < 0.03, f.bays.map { ($0.y, $0.free) }); check("sub grande non ci sta", !p.seats(.sub(0), on: f).contains { $0.fits && $0.rest.level >= 0 })
    p.adapt(id, to: .sub(0)); let g = p.room.furniture.first { $0.id == id }!; check("libreria adattata", p.support(.sub(0))?.id == id && p.rests["sub0"]?.level == 0 && g.bays[0].free >= p.subLook.h / 1000 + 0.03 && g.w > p.subLook.w / 1000 + 0.1, (g.w, g.d, g.h, g.low, p.base(.sub(0)))); check("adattata senza incastri", clean(p), p.items.filter { let q = p.position($0)!; return p.collides($0, q.x, q.y) })
    let s2 = Sim.solve(p)!; check("curva con sub dentro", p.curve(s2).sum.allSatisfy(\.isFinite), p.curve(s2).flat); let o = p.optimized(s2, moving: 0); check("ottimizzo da dentro", o.curve(s2).flat <= p.curve(s2).flat + 0.5)
    p.room.openings = [Opening(wall: 3, s: 1, open: true), Opening(kind: .finestra, wall: 1, s: 1.5, w: 1.2, h: 1.2, z: 0.9)]; p.tidy(); let s3 = Sim.solve(p)!; let k = Sim.freqs.firstIndex { $0 > 42 }!; check("porta aperta cambia i bassi", abs(p.curve(s3).sum[k] - p.curve(s2).sum[k]) > 0.5, (p.curve(s2).sum[k], p.curve(s3).sum[k]))
    var old = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(Furniture(kind: .libreria, x: 1, y: 1))) as! [String: Any]; for k in ["w", "d", "h", "z", "shelves", "low"] { old[k] = nil }; let r = try! JSONDecoder().decode(Furniture.self, from: JSONSerialization.data(withJSONObject: old)); check("mobili dei progetti vecchi", r.h == 1.9 && r.shelves == 5)
    var d = P; d.add(.scrivania); let desk = d.room.furniture.last!; let under = d.seats(.sub(0), on: desk).first { $0.rest.level == -2 }!; check("sub sotto la scrivania", under.fits); d.seat(.sub(0), under.rest); check("sotto, a terra", d.base(.sub(0)) == 0 && d.support(.sub(0)) != nil)
}
// Centrale fantasma e film
do {
    var p = P; p.apply(.s51); let tv = p.room.furniture[1], c = p.extras.first { $0.ch == .c }!; print("  centrale", c); p.phantom = true; p.arrange(); check("fantasma 4.1", p.formatName == "4.1" && p.extras.count == 2 && p.channelsNeeded == 4 && !p.extras.contains { $0.ch == .c })
    _ = tv; p.add(.tv); p.tidy(); let s = p.screen!; check("TV davanti", s.angle > 20 && s.angle < 50 && abs(p.angle(Pt(x: s.tv.x, y: s.tv.y))) < 10 && abs(s.inches - 55.6) < 1, (s.meters, s.angle, s.inches)); check("tabella film", p.setup.count == 5 && p.setup[0].trim == 0 && p.setup.allSatisfy { $0.delay >= -0.001 && $0.meters > 0.3 }, p.setup.map { "\($0.name) \($0.meters) \($0.trim)" })
    p.surround.bipole = true; p.arrange(); check("bipolari di fianco", p.target(.sl).best == 100 && p.extras.allSatisfy { p.good($0) }); check("schermo per 30 gradi", abs(Project.inches(Project.screenWidth(2.5, angle: 30)) - 60.5) < 1)
}
do { var p = P; p.room.furniture = []; p.room.poly = RoomShape.rettangolo.points(4, 3); let id = UUID(); p.add(.libreria, id: id); p.move(.furniture(id), to: Pt(x: 1.6, y: 0.16)); p.add(.tv); let t = p.room.furniture.last!; check("TV sul muro, di fianco alla libreria", abs(t.y - t.d / 2) < 0.01 && clean(p), (t.x, t.y)); p.tidy(); check("resta sul muro", abs(p.room.furniture.last!.y - t.d / 2) < 0.01) }
// Senza sub: casse intere e rimedi sensati
do {
    var p = P; p.subs = []; p.filter.on = true; let a = p.curve(s); var q = p; q.filter.on = false; check("senza sub niente taglio", zip(a.sum, q.curve(s).sum).allSatisfy { abs($0 - $1) < 1e-9 }); let k = Sim.freqs.firstIndex { $0 > 60 }!; print("  a 60 Hz sotto la media di", a.mean - a.sum[k], "scarto", a.flat)
    let f = p.fixes(s); print("  ", f.map { "\($0.name) \($0.flat) \($0.project.subs.count)" }); let add = f.first { $0.id == "posto" }!; check("rimedi senza sub", add.name == "Aggiungi un sub" && add.project.subs.count == 1 && Set(f.map(\.name)).count == f.count && (f.first { $0.id == "due" }.map { $0.flat < add.flat && $0.project.subs.count == 2 } ?? true))
}
// Fori, condotti, DSP
do {
    let w = Woofer(); var b = Box(); b = Build.auto(b, w); print("  chiusa", b.w, b.h, b.d, b.litres, Reach.closed(w, b)); let before = Audio.f3(w, b); b.reach = 20; let after = (0...300).map { 10 + Double($0) * 0.2 }.first { dB((Audio.response(w, b, $0) * Reach.gain(w, b, $0)).abs) > -3 }!; check("DSP scende dove chiedi", abs(after - 20) < 0.6 && before > 30, (before, after)); print("  spinta", Reach.boost(w, b), "watt utili", Reach.useful(w, b)); for r in Reach.table(w, b) { print("   ", r.hz, "Hz", r.db, r.limit, Int(r.watt), "W") }
    let t = Reach.table(w, b); check("più in basso, meno forte", zip(t, t.dropFirst()).allSatisfy { $0.db <= $1.db + 0.01 } && t.allSatisfy { $0.watt <= b.watt * 1.02 })
    var p = P; p.box = b; let q = DSP.biquads(p).first { $0.0.hasPrefix("Discesa") }!.1; func mag(_ c: [Double], _ f: Double) -> Double { let w = 2 * Double.pi * f / 48000, z1 = Cx(cos(w), -sin(w)), z2 = Cx(cos(2 * w), -sin(2 * w)); return ((Cx(c[0]) + z1 * c[1] + z2 * c[2]) / (Cx(1) + z1 * c[3] + z2 * c[4])).abs }
    check("filtro esportato uguale", [15.0, 25, 40, 80].allSatisfy { abs(dB(mag(q, $0)) - dB(Reach.gain(w, b, $0).abs)) < 0.05 }, dB(mag(q, 20)))
    for slot in [false, true] { var r = Box(kind: .reflex); r = Build.auto(r, w); r.slotted = slot; if slot { r.slot = 4 }; let pl = Build.portPlan(r); print("  reflex", r.w, r.h, r.d, "area", r.mouthArea, pl); check("condotto \(slot)", pl.length > 5)
        for d in Build.drawings(r, w, main: false) { for c in d.cuts { check("foro \(d.name) \(c.id)", c.x - c.w / 2 > -0.01 && c.x + c.w / 2 < d.w + 0.01 && c.y - c.h / 2 > -0.01 && c.y + c.h / 2 < d.h + 0.01, (c.x, c.y, c.w, d.w, d.h)) } }
        let f = Build.drawings(r, w, main: false)[0].cuts; let s = f.first { $0.id == "svasatura" }!, q = f.last!; check("cono e condotto separati", s.y - s.h / 2 > q.y + q.h / 2, (s.y - s.h / 2, q.y + q.h / 2)) }
}
do {
    let c = Car(), b = Build.sized(Box(), litres: 30), w = Woofer(); print("  auto: ginocchio", c.knee, "spinta a 25 Hz", c.boost(25), "scende a", c.depth(w, b)); check("abitacolo spinge", c.boost(20) > 12 && c.boost(200) < 1); var n = c; n.sub = false; check("senza sub scende meno", n.depth(w, b) > c.depth(w, b) + 10, (n.depth(w, b), c.depth(w, b))); let z = Car.wiring(600); check("cavi", z.mm2 >= 16 && z.fuse >= z.amps, z)
    if let d = try? Data(contentsOf: URL(fileURLWithPath: "App/drivers.json")) { let all = try! JSONDecoder().decode([Driver].self, from: d); let t = Date(), s = Chooser.carSub(all, c, litres: 30, amp: 400, prices: [:]), r = Chooser.carDoor(all, c, prices: [:]); print("  tempo auto", Date().timeIntervalSince(t)); check("consigli auto", s.count > 5 && r.count > 3, (s.count, r.count)); for x in s.prefix(4) { print("   ", x.driver.name, x.driver.inches, x.box.kind, Int(x.box.litres), Int(x.f3), Int(x.db)) }; for x in r.prefix(5) { print("   porta", x.driver.name, x.driver.depth ?? 0, Int(x.f3), Int(x.db)) } }
}
// Foto finta: stanza 4,2 x 2,7 vista da una fotocamera girata e inclinata.
for (yaw, pitch, known) in [(0.25, 0.12, true), (0.25, 0.12, false), (0.0, 0.05, true), (-0.35, 0.2, true)] {
    let W = 4.2, HH = 2.7, f = 3000.0, C = (1.8, 3.9, 1.55); func shot(_ x: Double, _ y: Double, _ z: Double) -> Pt { let d = (x - C.0, y - C.1, z - C.2), x1 = d.0 * cos(yaw) + d.1 * sin(yaw), z1 = d.0 * sin(yaw) * -1 * -1 - d.1 * cos(yaw), y1 = -d.2; let y2 = y1 * cos(pitch) - z1 * sin(pitch), z2 = y1 * sin(pitch) + z1 * cos(pitch); return Pt(x: 2016 + f * x1 / z2, y: 1512 + f * y2 / z2) }
    let r = PhotoRoom(corners: [shot(0, 0, HH), shot(W, 0, HH), shot(W, 0, 0), shot(0, 0, 0)], size: (4032, 3024), focal: known ? f : nil, height: HH)
    let q = r?.floor(shot(1.2, 1.1, 0)), v = r?.wall(shot(3, 0, 1)), b = r?.project(1.2, 1.1, 0), t = shot(1.2, 1.1, 0); print("  foto", r?.width ?? 0, r?.camera ?? (0, 0, 0), q ?? Pt(x: 0, y: 0)); check("foto \(yaw) \(known)", r != nil && abs(r!.width - W) < 0.02 && abs(r!.camera.y - 3.9) < 0.03 && abs(q!.x - 1.2) < 0.02 && abs(q!.y - 1.1) < 0.02 && abs(v!.x - 3) < 0.02 && abs(v!.y - 1) < 0.02 && hypot(b!.x - t.x, b!.y - t.y) < 3)
}
do { var p = Project.start; p.apply(.s714); p.tidy(); let c = p.extras.first { $0.ch == .c }!; print("  centrale", c.x, c.y, c.z); check("centrale sul mobile TV", abs(c.x - 1.9) < 0.05 && c.y < 0.3 && abs(c.z - 0.585) < 0.01 && p.extras.filter { p.good($0) }.count >= 7, p.extras.map { "\($0.ch) \(Int(p.measured($0)))" }) }
do { let p = Project.start; print("  inizio", p.room.furniture.map { "\($0.kind) \(num1($0.x)) \(num1($0.y)) \($0.turns)" }, p.speakers, p.subs, p.ear); check("stanza di partenza", abs(p.ear.x - 1.9) < 0.05 && abs(p.speakers[0].x - 0.6) < 0.1 && p.room.furniture.count == 4 && p.room.furniture[3].turns == 2) }
do { var a = Project(); a.tidy(); var b = a; b.subs[0].x = 2; b.subs[0].y = 3; b.tidy(); b.filter.gain = -4; b.filter.delay = 6; let s = b.steps(from: a); print("  passi:", s.map { $0.what + ": " + $0.how }); check("passi da fare", s.count == 2 && s[0].how.contains("cm dal muro") && a.steps(from: a).isEmpty) }
do { let t = try! String(contentsOfFile: "App/casse.txt", encoding: .utf8), m = Catalog.parse(t); var bad = 0; for q in m { for c in q.cones { let r = min(c.mm, min(q.w, q.h) * 0.95 / 1.13) / 2, x = (c.x ?? 0.5) * q.w, y = c.y * q.h; if x - r < -2 || x + r > q.w + 2 || y - r < -2 || y + r > q.h + 2 { bad += 1; print("  fuori:", q.full) } }; for i in q.cones.indices { for j in q.cones.indices where j > i { let a = q.cones[i], b = q.cones[j], d = hypot(((a.x ?? 0.5) - (b.x ?? 0.5)) * q.w, (a.y - b.y) * q.h); if d < (min(a.mm, q.w) + min(b.mm, q.w)) / 2 - 1 { bad += 1; print("  sovrapposti:", q.full) } } } }; check("catalogo casse", m.count > 450 && bad == 0 && Set(m.map(\.id)).count == m.count, "\(m.count)") }
do { let m = Catalog.base[0], c = dB(Audio.rolloff(m, m.f3).abs), o = dB(Audio.rolloff(m, m.f3 / 2).abs); check("reflex cala di 24 dB", abs(c + 3) < 0.1 && abs(o + 24) < 1 && dB(Audio.rolloff(m, 200).abs) > -0.1, (c, o)) }
// L'onda viaggia alla velocità del suono, i rimbalzi toccano davvero i muri.
do {
    var p = Project(); p.subs = []; p.room.poly = [Pt(x: 0, y: 0), Pt(x: 4.36, y: 0), Pt(x: 4.36, y: 7.15), Pt(x: 0, y: 7.15)]; p.room.furniture = []; p.speakers = [Pt(x: 0.4, y: 0.4), Pt(x: 0.4, y: 0.4)]; p.ear = Pt(x: 1.3, y: 3.4); do { let g = Sim.grid(p.room); p.ear = Pt(x: (floor(1.3 / g.sx) + 0.5) * g.sx, y: (floor(3.4 / g.sy) + 0.5) * g.sy) } // al centro di una cella: la mappa si legge lì
    let v = Wave.pulse(p)!; func arrive(_ d: Double) -> Double { let i = Int((0.45 - v.slice.x0) / v.slice.sx), j = Int((0.4 + d - v.slice.y0) / v.slice.sy), c = Int(v.slice.map[j * v.slice.nx + i]); let mx = (0..<v.frames).map { abs(v.data[$0 * v.slice.count + c]) }.max()!; return Double((0..<v.frames).first { abs(v.data[$0 * v.slice.count + c]) > mx * 0.5 }!) * v.dt }
    let speed = 2 / (arrive(3) - arrive(1)); check("onda in orario", abs(speed - 343) < 35, speed); p.speakers = [Pt(x: 0.4, y: 0.4), Pt(x: 2.2, y: 0.4)]
    let e = Wave.echoes(p); check("rimbalzi sui muri", e.count >= 10 && e.allSatisfy { q in guard q.place.hasPrefix("Parete"), let i = Int(q.place.dropFirst(7)) else { return q.ms > 0 }; return q.ms > 0 && Sim.segment(q.hit.x, q.hit.y, p.room.poly[i - 1], p.room.poly[p.room.next(i - 1)]) < 1e-6 }, e.count)
    let w = Wave.tones(p)!, c = p.curve(Sim.solve(p)!), k = Int(w.slice.map[Int((p.ear.y - w.slice.y0) / w.slice.sy) * w.slice.nx + Int((p.ear.x - w.slice.x0) / w.slice.sx)]); let d = (0..<Sim.nf).map { abs(dB(Double(hypot(w.re[k * Sim.nf + $0], w.im[k * Sim.nf + $0]))) - c.sum[$0]) }.reduce(0, +) / Double(Sim.nf); check("onda uguale alla curva", d < 1, d)
    var tried = 0, better = 0; for hz in [35.0, 45, 55, 65, 80, 100] { let m = NoteMap(w, hz); if let g = p.fixSeat(m) { tried += 1; if abs(m.at(g.to)!) < abs(m.at(p.ear)!) { better += 1 }; print("  ", hz, m.at(p.ear)!, g.say) } }; check("spostarsi serve", tried > 0 && tried == better, (tried, better))
    print("  ", e.map { p.placeName($0) }); var z = p; let bad = e.first { p.cure($0).pad }!; z.pad(bad); check("pannello calma il rimbalzo", Wave.echoes(z).first { $0.wall == bad.wall && $0.speaker == bad.speaker }!.db < bad.db - 2)
    // Mobili: il tavolo riflette, un armadio in mezzo fa ombra, il divano assorbe.
    var f = p; f.room.furniture = [Furniture(kind: .tavolo, x: 1.0, y: 1.4)]; let g = Wave.echoes(f); print("  ", g.map { (f.placeName($0), Int($0.db)) }); check("il tavolo riflette", g.contains { $0.thing == .tavolo && $0.top })
    f.room.furniture = [Furniture(kind: .lettoDoppio, x: 1.0, y: 1.6)]; let bed = Wave.echoes(f); check("il letto copre il pavimento e assorbe", !bed.contains { $0.place == "Pavimento" && $0.speaker == 0 } && bed.filter { $0.thing == .lettoDoppio }.allSatisfy { $0.db < -4 }, bed.map { (f.placeName($0), Int($0.db)) })
    var sh = p; let before = Wave.echoes(sh).filter { $0.wall == 1 && $0.speaker == 1 }.count, h = Wave.echoes(sh).first { $0.wall == 1 && $0.speaker == 1 }; if let h { sh.room.furniture = [Furniture(kind: .armadio, x: h.hit.x - 0.8, y: h.hit.y)]; check("l'armadio fa ombra", before == 1 && !Wave.echoes(sh).contains { $0.wall == 1 && $0.speaker == 1 }) } else { check("l'armadio fa ombra", false) }
    var q = p; q.addTraps(); let a = Wave.decay(p)[0].s, b = Wave.decay(q)[0].s; check("trappole accorciano le note", b < a * 0.7, (a, b)); check("esame completo", Exam.items(p, Sim.solve(p), Wave.decay(p)).count >= 10)
}
// Morbidi della 11: tappeto, tende e pannelli a soffitto calmano davvero, e l'avviso sparisce.
do {
    var p = Project(); p.subs = []; p.room.poly = [Pt(x: 0, y: 0), Pt(x: 4.36, y: 0), Pt(x: 4.36, y: 5), Pt(x: 0, y: 5)]; p.room.furniture = []; p.speakers = [Pt(x: 1.2, y: 0.5), Pt(x: 3.1, y: 0.5)]; p.ear = Pt(x: 2.15, y: 2.6)
    let f = Wave.echoes(p).first { $0.place == "Pavimento" }!; check("pavimento nudo avvisa", !f.fine, f.db); p.room.furniture = [Furniture(kind: .tappeto, x: f.hit.x, y: f.hit.y)]; p.room.furniture[0].w = 4; p.room.furniture[0].d = 2; let g = Wave.echoes(p).filter { $0.place == "Pavimento" }; check("tappeto a posto", g.count == 2 && g.allSatisfy { $0.fine && $0.db < f.db - 2 }, g.map(\.db))
    let c = Wave.echoes(p).first { $0.place == "Soffitto" }!, rt = p.room.reverb; check("soffitto curabile", p.cure(c).pad); p.addClouds(); let d = Wave.echoes(p).filter { $0.place == "Soffitto" }; check("pannelli a soffitto", (1...2).contains(p.room.clouds.count) && d.allSatisfy(\.fine) && p.room.reverb < rt, (p.room.clouds.count, d.map(\.db)))
    let w = Wave.echoes(p).first { $0.wall == 1 }!; p.room.openings = [Opening(kind: .finestra, wall: 1, s: w.along, w: 1.6, h: 1.8, z: 0.4)]; let bare = Wave.echoes(p).first { $0.wall == 1 && $0.speaker == w.speaker }!; p.drape(bare); let soft = Wave.echoes(p).first { $0.wall == 1 && $0.speaker == w.speaker }!; check("tenda pesante", soft.fine && soft.db < bare.db - 3, (bare.db, soft.db)); p.room.openings[0].closed = false; check("tenda aperta non aiuta", abs(Wave.echoes(p).first { $0.wall == 1 && $0.speaker == w.speaker }!.db - bare.db) < 0.01)
    for k in [FurnitureKind.quadro, .quadro, .lampada] { p.add(k) }; p.tidy(); let l = p.room.furniture.last!, q = p.room.furniture.filter { $0.kind == .quadro }; check("lampada al soffitto", abs(l.z + l.h - p.room.ceiling.high) < 1e-6, (l.z, l.h)); check("quadri al muro", q.allSatisfy { let (a, b) = p.half(.furniture($0.id)); return min($0.x - a, $0.y - b, 4.36 - a - $0.x, 5 - b - $0.y) < 0.01 } && hypot(q[0].x - q[1].x, q[0].y - q[1].y) > 0.3, q.map { ($0.x, $0.y, $0.turns) })
    let old = try! JSONDecoder().decode(Opening.self, from: Data("{\"id\":\"\(UUID().uuidString)\",\"kind\":\"finestra\",\"wall\":0,\"s\":1,\"w\":1,\"h\":1,\"z\":1,\"open\":false}".utf8)); check("finestre vecchie si aprono", old.curtain == nil)
}
// Domande iniziali: con qualsiasi misura tutto resta dentro la stanza.
var domande = 0
for w in [1.8, 2.5, 3.4, 6, 10] { for d in [1.8, 3, 5.5, 12] {
    var p = Project.fresh; p.subs = [Sub(x: 0.4, y: 1.35, turns: 1)]; p.resize(w, d, 2.5); let b = p.room.bounds; if abs(b.x1 - w) > 1e-9 || abs(b.y1 - d) > 1e-9 { domande += 1 }
    for q in p.speakers + [p.ear] + p.subs.map({ Pt(x: $0.x, y: $0.y) }) where !(q.x > 0 && q.x < w && q.y > 0 && q.y < d) { domande += 1; print("fuori", w, d, q) }
    if hypot(p.speakers[0].x - p.speakers[1].x, p.speakers[0].y - p.speakers[1].y) < 0.5 { domande += 1; print("casse vicine", w, d, p.speakers) }
} }
check("domande iniziali, stanza di ogni misura", domande == 0, domande)
do { var p = Project.fresh; for w in [2.0, 9, 3, 4.4] { p.resize(w, 5, 2.6) }; check("misure avanti e indietro", abs(p.ear.x - 2.2) < 0.5, p.ear.x) }
// Ampli: watt giusti per il carico e verdetto coerente.
do {
    let l = Amps.parse((try? String(contentsOfFile: "App/ampli.txt", encoding: .utf8)) ?? ""); check("ampli", l.count > 60 && Set(l.map(\.id)).count == l.count, l.count)
    check("ampli sensati", l.allSatisfy { $0.w8 >= 10 && $0.w8 <= 500 && ($0.w4 == 0 || $0.w4 >= $0.w8 * 0.9) && $0.w > 100 && $0.h > 40 && $0.d > 90 })
    var p = Project.start; p.amp.ohm = 4; p.pick(l.first { $0.name == "PM6007" }!); check("watt a 4 ohm", p.amp.watt == 60); p.sens = 80; let no = p.ampOK; p.sens = 95; check("verdetto ampli", !no && p.ampOK, p.ampSay)
}
// Test film: potenza costante, elicottero dove le casse lo permettono davvero.
do {
    var p = Project(); p.room.poly = [Pt(x: 0, y: 0), Pt(x: 5, y: 0), Pt(x: 5, y: 6), Pt(x: 0, y: 6)]; p.room.furniture = []; p.ear = Pt(x: 2.5, y: 3.4); p.speakers = [Pt(x: 1.2, y: 0.6), Pt(x: 3.8, y: 0.6)]; p.tidy(); let st = Rig(p); var ok = true, front = true, last: [Double]?, jump = 0.0
    for i in 0..<720 { let g = st.gains(Double(i) / 2 - 180, 35); if abs(g.map { $0 * $0 }.reduce(0, +) - 1) > 1e-6 { ok = false }; if let l = last { jump = max(jump, zip(l, g).map { abs($0 - $1) }.max()!) }; last = g; if st.heard(g, far: 2).y > 3.4 { front = false } }
    check("stereo: potenza costante e senza salti", ok && jump < 0.05, jump); check("stereo: resta davanti", front && st.missing(.elicottero) != nil)
    p.apply(.s714); p.tidy(); let at = Rig(p); var seen = Set<Int>(), behind = false; for i in 0..<72 { let g = at.gains(Double(i) * 5 - 180, 35); if let m = g.indices.max(by: { g[$0] < g[$1] }) { seen.insert(m) }; if at.heard(g, far: 2).y > 4.5 { behind = true } }; check("atmos: gira davvero intorno", behind && seen.count >= 4 && at.missing(.elicottero) == nil, seen.count)
    for s in FilmScene.allCases { let f = Foley.make(s, 8000); check("suono \(s.name)", f.main.count == Int(s.seconds * 8000) && f.main.allSatisfy { $0.isFinite && abs($0) <= 0.71 } && f.low.map(abs).max()! > 0.7) }
}
do { var c = Car(); let a = Cabin.bubble(c)!; c.sub = !c.sub; check("onda in auto", a.back.count == 3 && a.ear > 0.3 && a.ear < a.long && Cabin.bubble(c) != nil, a.ear) }
// Guida iniziale: un passo alla volta, chi ha già fatto non la rivede.
do { var p = Project(); check("guida parte dalla stanza", p.nextStep(measured: false)?.id == "stanza"); p.room.poly[1].x = 5; check("guida poi casse", p.nextStep(measured: false)?.id == "casse"); p.done = ["casse", "posto", "consigli"]; check("guida poi misura", p.nextStep(measured: false)?.id == "misura" && p.nextStep(measured: true) == nil); p.car = Car(); check("niente guida in auto", p.nextStep(measured: false) == nil) }
// Auto vere: tabella completa e abitacolo sensato.
do {
    check("catalogo auto", CarSpec.all.count == 56 && Set(CarSpec.all.map(\.id)).count == 56 && CarSpec.all.allSatisfy { $0.size.l > 3.4 && $0.size.l < 5 && $0.size.base > 2.2 && $0.front >= 130 }, CarSpec.all.count)
    var ok = true; for s in CarSpec.all { var c = Car(); c.pick(s); let q = c.curve(Woofer(), Build.sized(Box(), litres: 30)); if !q.sum.allSatisfy(\.isFinite) || c.boost(25) < 5 || c.boost(25) > 20 { ok = false; print("  strana", s.id, c.boost(25)) }; c.sub = false; if !c.curve(Woofer(), Box()).sum.allSatisfy(\.isFinite) { ok = false } }; check("tutte le auto si calcolano", ok)
}
// Materiali: sei bande credibili e coerenti coi due numeri usati dal motore.
do {
    check("sei bande", Mat.allCases.allSatisfy { m in m.bands.count == 6 && m.bands.allSatisfy { $0 >= 0 && $0 <= 1 } && (m == .quadrotti ? m.alpha < m.bands[0] : m.alpha == m.bands[0]) && m.mid == m.bands[2] && m.most >= m.alpha } && Curtain.allCases.allSatisfy { $0.bands.count == 6 })
    check("tappeto più spesso assorbe di più", zip(Furniture.piles, Furniture.piles.dropFirst()).allSatisfy { a, b in Pile.bands(b)[2] > Pile.bands(a)[2] && Pile.bands(b)[3] >= Pile.bands(a)[3] })
    check("correzione entro il credibile", Mat.allCases.allSatisfy { m in [0.5, 1, 3, 13].allSatisfy { m.soaked($0) <= max(m.most, m.alpha) + 1e-9 } } && Mat.muro.soaked(1) == Mat.muro.alpha)
    var p = Project.start; let e = p.room.echoes; check("eco sulle sei bande", e.count == 6 && e.allSatisfy { $0 > 0.05 && $0 < 8 } && abs(e[2] - p.room.reverb) < 1e-12, e)
    p.add(.divano); if let k = p.room.furniture.firstIndex(where: { $0.kind == .divano }) { let a = p.room.furniture[k].soak(2); p.room.furniture[k].hide = true; let b = p.room.furniture[k].soak(2); p.room.furniture[k].hide = nil; p.room.furniture[k].thick = 250; let c = p.room.furniture[k].soak(1); p.room.furniture[k].thick = 80; let d = p.room.furniture[k].soak(1); check("divano: pelle meno, imbottitura spessa di più", b < a && c > d, (a, b, c, d)); let j = try! JSONEncoder().encode(p.room.furniture[k]); check("spessore salvato", try! JSONDecoder().decode(Furniture.self, from: j) == p.room.furniture[k]) }
    var r = Room(); r.walls = [.muro, .gesso, .vetro, .muro]; check("muri incerti", r.unsure == [0, 1, 3]); var a = r, b = r; a.knocked(0, hollow: true, same: true); b.knocked(0, hollow: false, same: false)
    check("nocche", a.walls == [.gesso, .gesso, .vetro, .gesso] && b.walls == [.muro, .gesso, .vetro, .gesso] && a.unsure.isEmpty, (a.walls, b.walls))
}
// Trattamento scelto coi calcoli: mai sotto la ricetta fissa oltre i punti a cui si rinuncia per ingombrare meno, e tipi diversi in stanze diverse.
do {
    var kinds = Set<String>(), worse = 0
    for (w, d, h) in [(3.0, 3.6, 2.7), (4.2, 5.5, 2.7), (5.5, 7.0, 3.0)] {
        var p = Project.start; p.resize(w, d, h); p.room.panels = []; p.tidy(); guard let s = Sim.solve(p), let b = p.bassTreated(s) else { continue }
        var v = p; v.addTraps(); let q = Sim.solve(v)!; if !v.subs.isEmpty { v.filter = v.aligned(q) }; if Score(b.p, b.p.curve(b.s)).exact < Score(v, v.curve(q)).exact - Project.spare - 0.5 { worse += 1 }
        kinds.insert(Set(b.p.added(to: p).map { $0.pad.kind.rawValue + $0.pad.measure }).sorted().joined()); let r = p.reflectionsTreated(s); check("pannelli scelti provandoli", r.tried > 4 && r.p.room.panels.count > 0, r.tried)
    }
    check("trattamento mai peggio", worse == 0, worse); check("trattamento diverso da stanza a stanza", kinds.count > 1, kinds)
    var p = Project.start; p.room.panels = [AcousticPanel(kind: .accordato, wall: 0, s: 1)]; p.room.panels[0].hz = 50; let a = Sim.solve(p)!; p.room.panels[0].hz = 90; let b = Sim.solve(p)!; check("la nota del pannello accordato conta", zip(a.re, b.re).contains { abs($0 - $1) > 1e-6 })
}
// Ampli e casse, budget, prova prima di comprare, puntina, misure ripetute.
do {
    var p = Project.start; p.speaker = Catalog.speakers.first { $0.db != nil && $0.ohm != nil && $0.form == "s" && !$0.active }!; p.pick(Amps.all.max { $0.w4 < $1.w4 }!); let good = p.ampVerdict!; p.sens = 80; p.pick(Amps.all.min { $0.w8 < $1.w8 }!); let bad = p.ampVerdict!
    check("ampli: potente meglio di minuscolo", good.level.rawValue > bad.level.rawValue && !good.why.isEmpty, (good.level, bad.level)); p.speaker = Catalog.speakers.first { $0.active }!; check("casse attive: niente ampli", p.ampVerdict?.level == .bad)
    let t = Date(), m = Project.start.matches(Spend(), prices: [:]); print("  budget", Date().timeIntervalSince(t), "s", m.map { "\($0.speaker.full) + \($0.amp?.full ?? "-") \($0.score)" }); check("tre abbinamenti di marche diverse", m.count == 3 && Set(m.map(\.speaker.brand)).count == 3 && m.allSatisfy { $0.speaker.active || $0.project.ampVerdict?.level == .good })
    check("budget: nessuna marca da migliaia di euro", m.allSatisfy { Tier.of($0.speaker.full) == 1 && ($0.amp.map { Tier.of($0.full) == 1 } ?? true) }); check("fasce", Tier.of("Pass Labs INT-25") == 3 && Tier.of("KEF Q150") == 1 && Tier.of("KEF R3") == 2 && Tier.of("KEF Reference 1 Meta") == 3)
    let dear = [m[0].speaker.id: 5000.0], n = Project.start.matches(Spend(), prices: dear); check("troppo caro esce", !n.contains { $0.speaker.id == m[0].speaker.id })
    let s = Project.start, c = s.curve(Sim.solve(s)!), l = s.trials(c); print("  prove", l.map { "\($0.name) \($0.say) \($0.gain) \($0.after)" }); check("prova prima di comprare", l.count > 3 && l.allSatisfy { $0.after < $0.before } && l.map(\.gain) == l.map(\.gain).sorted(by: >), l.count); check("due modelli a confronto", s.duel(m[0].speaker) != nil)
    check("sporgenza della puntina", abs(Arm.overhang(230) - 18.05) < 0.05 && abs(Arm.offset(230) - 23.97) < 0.05, (Arm.overhang(230), Arm.offset(230))); check("cinque passi per la puntina", Arm.steps(weight: 1.8, long: 230).count == 5)
    let base = Audio.mf.map { 70 + 6 * sin(log($0) * 4) }; func run(_ k: Double) -> [Double] { Audio.mf.indices.map { base[$0] + k + (Audio.mf[$0] < 50 ? 6 * k : 0.2 * k) } }
    let q = Repeat([run(-1), run(0.2), run(1)], calibrated: false)!; check("misure ripetute: dice dove fidarsi", q.good.map { $0.lowerBound > 40 && $0.lowerBound < 70 && $0.upperBound > 8000 && $0.upperBound <= 10000 } ?? false, q.say); check("misure in disaccordo", Repeat([run(0), Audio.mf.indices.map { base[$0] + 15 * sin(Double($0) * 1.7) }], calibrated: true)!.good == nil)
}
// Impara da un punto e prevede meglio un altro punto.
do {
    var t = Project(); t.subs = []; t.room.poly = [Pt(x: 0, y: 0), Pt(x: 4.36, y: 0), Pt(x: 4.36, y: 7.15), Pt(x: 0, y: 7.15)]; t.room.furniture = []; t.speakers = [Pt(x: 0.4, y: 0.4), Pt(x: 2.2, y: 0.4)]
    func take(_ e: Pt, _ k: Double) -> Take { var q = t; q.room.damp = 6; q.low = 1.15; q.ear = e; let c = q.curve(Sim.solve(q)!).sum; return Take(ear: e, z: t.earZ, data: Audio.mf.map { f in c[min(95, Sim.freqs.firstIndex { $0 >= f } ?? 95)] + 1.2 * sin(log(f) * 9 + k) + 20 }) }
    let a = take(Pt(x: 1.2, y: 1.8), 0.3), b = take(Pt(x: 1.4, y: 3.6), 1.7), r = Learn.fit(t, [a])!; var q = t; q.ear = b.ear; let e0 = Learn.error(q, Sim.solve(q)!, b); q.room.damp = r.damp; q.low = r.low; let e1 = Learn.error(q, Sim.solve(q)!, b); q.room.damp = 6; q.low = 1.15; let floor = Learn.error(q, Sim.solve(q)!, b); check("impara e vale altrove", r.after < r.before && e1 < e0 * 0.75 && e1 < floor + 0.4, (e0, e1, floor))
}
// Misura con ritardo di AirPlay e un po' di rumore: un picco a 60 Hz deve uscire giusto.
do {
    let fs = 48000.0, x = Audio.sweep(fs), A = pow(10, 12.0 / 40), w = 2 * Double.pi * 60 / fs, al = sin(w) / 8, a0 = 1 + al / A, c = -2 * cos(w) / a0; var z1 = 0.0, z2 = 0.0, rec = [Float](repeating: 0, count: Int(fs * 10)); let d = Int(2.8 * fs)
    for i in rec.indices { let v = i >= d && i - d < x.count ? Double(x[i - d]) : 0, y = (1 + al * A) / a0 * v + z1; z1 = c * v - c * y + z2; z2 = (1 - al * A) / a0 * v - (1 - al / A) / a0 * y; rec[i] = Float(y * 0.3 + 0.0005 * Double.random(in: -1...1)) }
    let m = Audio.analyse(rec, x, fs); func at(_ f: Double) -> Double { m[Audio.mf.indices.min { abs(Audio.mf[$0] - f) < abs(Audio.mf[$1] - f) }!] }
    check("misura con airplay", abs(at(60) - at(180) - 12) < 1 && abs(at(25) - at(180)) < 1, (at(60) - at(180), at(25) - at(180)))
}
// Ogni altoparlante, ogni cassa: i fori devono starci e non toccarsi.
if let d = try? Data(contentsOf: URL(fileURLWithPath: "App/drivers.json")) {
    let all = try! JSONDecoder().decode([Driver].self, from: d).filter { $0.woofer != nil }; var out = 0, hit = 0, port = 0, total = 0
    for q in all { let w = q.woofer!; for k in BoxKind.allCases { for m in [false, true] {
        var b = Box(kind: k); b.hole = q.hole ?? 0; b.rim = q.out ?? 0; b.depth = q.depth ?? 0; b = Build.auto(b, w, main: m); total += 1; if !Build.problems(b, w, main: m).isEmpty { port += 1 }
        let p = Build.drawings(b, w, main: m); for r in p { for c in r.cuts where c.x - c.w / 2 < -0.01 || c.x + c.w / 2 > r.w + 0.01 || c.y - c.h / 2 < -0.01 || c.y + c.h / 2 > r.h + 0.01 { out += 1 } }
        let cs = p[0].cuts.filter { $0.deep == 0 }; for i in cs.indices { for j in cs.indices where j > i { let a = cs[i], c = cs[j]; if hypot(a.x - c.x, a.y - c.y) < (a.w + c.w) / 2 { hit += 1 } } }
    } } }
    print("  casse provate", total, "fuori", out, "sovrapposti", hit, "condotti impossibili", port); check("fori di tutto il catalogo", out == 0 && hit == 0 && port < total / 200)
}
do { // la mossa: prima gratis, "Non posso" la toglie, il sub cambia posto
    var p = Project.start; p.resize(4.4, 4.6, 2.6); p.speakers = [Pt(x: 0.6, y: 0.5), Pt(x: 3.2, y: 0.5)]; p.subs = [Sub(x: 3.95, y: 0.5, turns: 0)]; p.ear = Pt(x: 1.9, y: 3.35); p.tidy(); let s = Sim.solve(p)!, f = p.fixes(s), a = p.choose(f, now: Score(p, p.curve(s)))
    let z0 = Score(p, p.curve(s)); check("prima mossa gratis, se si sente", a.map { m in Score(m).exact >= z0.exact + 0.5 && m.id != "tutto" && (!m.buy || !f.contains { !$0.buy && Score($0).exact >= z0.exact + 0.5 }) } ?? false, a?.act ?? "nessuna")
    if let a { p.cant = [a.id]; let b = p.choose(f, now: Score(p, p.curve(s))); check("Non posso passa oltre", b?.id != a.id, b?.act ?? "nessuna") }
    if let q = f.first(where: { $0.id == "posto" })?.project.subs.first { var t = Project.start; t.cantSpots = [Pt(x: q.x, y: q.y)]; let n = t.optimized(s, moving: 0).subs[0]; check("il sub cambia posto", hypot(n.x - q.x, n.y - q.y) >= 0.8 || hypot(n.x - t.subs[0].x, n.y - t.subs[0].y) < 0.05, (q, n)) }
    for q in f where q.id == "siediti" || q.id == "casse" { check("mossa valida \(q.id)", q.project.speakers.indices.allSatisfy { let c = q.project.speakers[$0], h = q.project.half(.speaker($0)); return q.project.fits(c.x, c.y, h.0, h.1) } && q.project.room.contains(q.project.ear.x, q.project.ear.y), q.act) }
    p = .start; p.pick(Amps.parse((try? String(contentsOfFile: "App/ampli.txt", encoding: .utf8)) ?? "")[0]); check("ampli sul mobile", p.ampHost != nil && p.ampFloor == nil && (p.cable(0) ?? 0) > 1, (p.cable(0) ?? 0, p.cable(1) ?? 0))
    do { var q = p; q.add(.rack); check("col rack un ampli solo", q.ampHost == nil && q.ampFloor == nil && q.cable(0) != nil); q.room.furniture[q.room.furniture.count - 1].gear = [.vinili, .vuoto, .cd, .giradischi]; check("rack senza ampli: torna sul mobile", q.racked == nil && q.ampHost != nil); let k = Item.furniture(q.room.furniture.last!.id), c = q.position(k)!; check("il rack trova posto", !q.collides(k, c.x, c.y)) }
    p.room.furniture.removeAll { $0.kind == .mobileTV }; check("ampli per terra", p.ampHost == nil && p.ampFloor != nil, p.ampFloor.map { "\($0.p) \($0.turns)" } ?? "")
}

// 13.1
do {
    var q = Project.start; check("casse verso di te", abs(q.yaw(0) - atan2(q.ear.x - q.speakers[0].x, q.ear.y - q.speakers[0].y)) < 1e-9, q.yaw(0)); q.aim = .dritte; let r = q.yaw(0) / (.pi / 2); check("casse dritte", abs(r - r.rounded()) < 1e-9 && abs(q.yaw(0) - q.yaw(1)) < 1e-9, q.yaw(0)); q.aim = .angolo; q.aimAngle = 20; check("casse ad angolo", abs(abs(q.yaw(0) - r * .pi / 2) - 20 * .pi / 180) < 1e-9 && (q.yaw(0) - r * .pi / 2) * (q.yaw(1) - r * .pi / 2) < 0, (q.yaw(0), q.yaw(1)))
    // Ampli: fra le due casse sul mobile della TV, non sul tavolo in mezzo alla sala.
    q = .start; q.pick(Amps.parse((try? String(contentsOfFile: "App/ampli.txt", encoding: .utf8)) ?? "")[0]); let tv = q.room.furniture.first { $0.kind == .mobileTV }!; q.add(.tavolo); for k in 0..<2 { if let s = q.seats(.speaker(k), on: tv).first(where: { $0.fits }) { q.seat(.speaker(k), s.rest) } }; q.tidy(); let host = q.ampHost; check("ampli col posto occupato", host != q.room.furniture.first { $0.kind == .tavolo }?.id, host == tv.id ? "mobile TV" : host == nil ? "terra" : "altro"); print("mobile", tv.w, "rests", q.rests.count, q.ampSlot(on: tv) as Any); q.amp.place = "terra"; check("ampli per terra scelto", q.ampHost == nil, "")
    // La TV davanti a un mobile alto resta sul suo muro.
    q = .start; q.room.furniture.removeAll { $0.kind == .tv || $0.kind == .mobileTV }; let b = q.room.bounds; var lib = Furniture(kind: .armadio, x: (b.x0 + b.x1) / 2, y: b.y0 + 0.3); lib.turns = 0; q.room.furniture.append(lib); q.add(.tv); let t = q.room.furniture.last!; print("tv", t.x, t.y, t.z, "armadio", lib.x, lib.y, lib.d)
    let to = q.placed(.furniture(t.id), Pt(x: lib.x, y: b.y0)); print("tv davanti a", to); check("TV davanti all'armadio", to.y > lib.y + lib.d / 2 || abs(to.y - b.y0) > 1, to)
}
do {
    let all = try! JSONDecoder().decode([Driver].self, from: Data(contentsOf: URL(fileURLWithPath: "App/drivers.json"))), p = Project.start
    for s in Style.allCases { for k in 0..<3 {
        let t0 = Date(), d = Designer.make(all, s, size: k, p, nil), dt = Date().timeIntervalSince(t0); check("progetto \(s.rawValue) \(k)", d.count >= 3, d.count)
        for q in d.prefix(2) { let b = q.pick.box, w = q.pick.driver.woofer!; let bad = Build.problems(b, w, main: s != .sub); check("costruibile", bad.isEmpty, bad); let c = Build.drawings(b, w, main: s != .sub)[0].cuts.filter { $0.deep == 0 }.sorted { $0.y < $1.y }; check("fori separati", zip(c, c.dropFirst()).allSatisfy { $0.id.hasPrefix("tubo") && $1.id.hasPrefix("tubo") || $0.y + $0.h / 2 < $1.y - $1.h / 2 + 0.01 }, c.map { "\($0.id) \($0.y) \($0.h)" })
            print(s.rawValue, k, q.pick.driver.name, q.words, "|", q.tweeter?.name ?? "-", Int(q.fc), "|", String(format: "%.0fx%.0fx%.0f cm %.0f l f3 %.0f Hz %.0f dB  fb %.0f tubo %.1fx%d", b.w, b.h, b.d, b.litres, q.pick.f3, q.pick.db, b.fb, b.port, b.ports), String(format: "%.2fs", dt)) } } }
    var q = Project.start; q.use(Designer.make(all, .torre, size: 1, q, nil)[0]); let n = q.mainBox.count, v = q.mainBox.litres; q.count(n == 2 ? 3 : 2, sub: false); check("cambio woofer", q.mainBox.count != n && q.mainBox.litres > v * (n == 2 ? 1.2 : 0.3), (v, q.mainBox.litres, q.mainBox.h)); check("coni in vista", q.mainLook.cones.count == q.mainBox.count + 1, q.mainLook.cones)
    // Due woofer uguali nel doppio del volume scendono come uno solo.
    var one = Box(kind: .reflex); one = Build.sized(one, litres: 20); var two = Build.sized(one, litres: 40); two.woofers = 2; let w = q.mainWoofer; check("due come uno", abs(Audio.f3(w, one) - Audio.f3(w, two)) < 1.5, (Audio.f3(w, one), Audio.f3(w, two))); check("due più forti", Enclosure.maxSPL(w, two, 40).db - Enclosure.maxSPL(w, one, 40).db > 4.5, Enclosure.maxSPL(w, two, 40).db - Enclosure.maxSPL(w, one, 40).db)
    let sun = Glow.sun(p.room); check("sole", sun != nil, ""); if let sun { let m = Glow.rays(p.room.bounds, 90, 90, Glow.blocks(p), sun); let lit = m.v.filter { $0 > 0.5 }.count; check("macchia di sole", lit > 40 && lit < 2500, lit) }
}

do { var q = Project.start; let s = Sim.solve(q)!; let f = q.bestSpeakers(s)!; print("posto casse", q.curve(s).flat, "->", f.flat, q.speakers, f.project.speakers); q = f.project; let g = q.bestSpeakers(s)!; check("posto casse stabile", g.flat <= f.flat + 0.3 && f.flat < Project.start.curve(s).flat + 1.5, (f.flat, g.flat)) }
do { // prima la disposizione, poi i bassi
    let cat = Catalog.parse((try? String(contentsOfFile: "App/casse.txt", encoding: .utf8)) ?? ""), torre = cat.first { $0.name == "RP-6000F" }!
    check("inizio a posto", Project.start.wrong == nil, Project.start.wrong as Any)
    var q = Project.start; q.speaker = torre; q.speakerZ = 0; q.subs = []; q.room.poly = RoomShape.rettangolo.points(4, 3); q.room.walls = q.room.poly.map { _ in .muro }; q.room.openings = []; q.tidy()
    if let k = q.room.furniture.firstIndex(where: { $0.kind == .divano }) { q.room.furniture[k].x = 2; q.room.furniture[k].y = 1.9 }; q.ear = Pt(x: 2, y: 1.75); q.speakers = [Pt(x: 0.6, y: 2.65), Pt(x: 3.4, y: 2.65)]
    check("casse dietro", q.wrong == .behind, q.wrong as Any); let t0 = Date(), s = Sim.solve(q)!, f = q.fixes(s), a = q.choose(f, now: Score(q, q.curve(s))); print("tempo consigli", Date().timeIntervalSince(t0))
    check("prima le casse davanti", a?.id == "assetto" && a?.project.wrong == nil && a?.buy == false, a.map { "\($0.act) \($0.say) \($0.project.speakers) io \($0.project.ear) \(String(describing: $0.project.wrong))" } ?? "niente")
    if let a { var n = a.project; let s2 = Sim.solve(n)!, g = n.fixes(s2), b = n.choose(g, now: Score(n, n.curve(s2))); check("torri: niente sub", b == nil || !["posto", "due"].contains(b!.id), b?.act ?? "nessuna"); check("a destra la destra", a.project.angle(a.project.speakers[0]) * a.project.angle(a.project.speakers[1]) < 0); n.speaker = cat.first { $0.name == "Oberon 1" }!; n.speakerZ = 0.6; n.cant = ["posto"]; let c = n.choose(n.fixes(s2), now: Score(n, n.curve(s2))); check("no al sub vale ovunque", c == nil || !["posto", "due"].contains(c!.id), c?.act ?? "nessuna") }
    q = .start; q.speakers = [Pt(x: q.ear.x - 0.5, y: q.ear.y - 0.8), Pt(x: q.ear.x + 0.5, y: q.ear.y - 0.8)]; check("troppo vicine", q.wrong == .near, q.wrong as Any)
    do { // surround sul mobile e ampli in libreria
        var m = Project.start; m.apply(.s51); let id = UUID(), e = m.extras.first { $0.ch == .sl }!; m.add(.libreria, id: id); let i = Item.extra(e.id), f = m.room.furniture.first { $0.id == id }!
        let top = m.seats(i, on: f).last { $0.fits }; if let t = top { m.seat(i, t.rest) }; let q = m.position(i)!, z = m.extras.first { $0.id == e.id }!.z, b = m.base(i)
        check("surround sul mobile", top != nil && m.support(i)?.id == id && abs(z - b - m.body(i).h / 2) < 0.01 && abs(q.x - f.x) < 1 && abs(q.y - f.y) < 1, "\(q) \(z) \(b)")
        let old = q; m.move(.furniture(id), to: Pt(x: f.x + 0.1, y: f.y)); check("si muove col mobile", abs(m.position(i)!.x - old.x - 0.1) < 0.01, m.position(i)!); m.arrange(); check("resta dove l'hai messa", m.support(i)?.id == id); m.apply(.stereo); check("tolta la surround", m.rests.isEmpty, m.rests)
        m.pick(Amps.parse((try? String(contentsOfFile: "App/ampli.txt", encoding: .utf8)) ?? "")[0]); let g = m.room.furniture.firstIndex { $0.id == id }!; m.room.furniture[g].w = 1.0; m.room.furniture[g].d = 0.45; m.room.furniture[g].shelves = 4; let inside = m.ampPlaces.filter { $0.level >= 0 }
        check("ampli in libreria", !inside.isEmpty, m.ampPlaces.map(\.name)); if let s = inside.first { m.amp.place = s.id; check("scelto il ripiano", m.ampSpot == s && (m.cable(0) ?? 0) > 0, m.ampSpot as Any) }
    }
    do { // sul mobile: restano lì se si può, se no giù sugli stand
        var m = Project.start; let v = m.look, id = UUID(); print("guardo", v, "ascolto", m.ear)
        for w in [2.4, 1.0] {
            m = .start; m.subs = []; m.room.furniture.removeAll { $0.kind.flat || $0.kind == .tv }; m.add(.mobileTV, id: id)
            guard let j = m.room.furniture.firstIndex(where: { $0.id == id }) else { check("mobile", false, "manca"); break }
            m.room.furniture[j].w = w; let far = m.room.poly.map { ($0.x - m.ear.x) * v.x + ($0.y - m.ear.y) * v.y }.max()! - 0.3; m.room.furniture[j].x = m.ear.x + v.x * far; m.room.furniture[j].y = m.ear.y + v.y * far; m.speaker = Catalog.first; let f = m.room.furniture[j]; m.speakers = [Pt(x: f.x - 0.2 * abs(v.y), y: f.y - 0.2 * abs(v.x)), Pt(x: f.x + 0.2 * abs(v.y), y: f.y + 0.2 * abs(v.x))]
            for n in 0...1 { m.rests["cassa\(n)"] = Rest(on: id, level: -1); m.speakers[n] = m.seated(.speaker(n), m.speakers[n], f, -1) }
            let s = Sim.solve(m)!, a = m.choose(m.fixes(s), now: Score(m, m.curve(s))), on = a?.project.support(.speaker(0)) != nil
            check("mobile largo \(w)", a?.id == "assetto" && a?.project.wrong == nil && on == (w > 2), a.map { "\($0.id) \($0.act) \($0.say) \($0.project.speakers) su mobile \(on) \(String(describing: m.wrong))" } ?? "niente")
        }
    }
}

do { // piattelli del tweeter: dentro il frontale, mai sopra un altro altoparlante
    let m = Catalog.parse(try! String(contentsOfFile: "App/casse.txt", encoding: .utf8)); var bad = 0
    for q in m where q.w <= q.h * 1.25 { for (i, c) in q.cones.enumerated() { guard let p = c.plate, c.kind != nil else { continue }; let x = (c.x ?? 0.5) * q.w, y = c.y * q.h; var wrong = q.look?.contains("cima") == true ? false : y + p / 2 > q.h + 1 || x + p / 2 > q.w + 1 || x - p / 2 < -1
        for (j, o) in q.cones.enumerated() where j != i && o.kind == nil { if hypot(x - (o.x ?? 0.5) * q.w, y - o.y * q.h) < p / 2 + o.mm * 0.565 - 3, p > c.mm * 1.12 { wrong = true } }; if wrong { bad += 1; print("  piattello:", q.full, Int(p), c.mm) } } }
    check("piattelli del tweeter", bad == 0, bad)
}
do { let p = Project.start, s = Sim.solve(p)!, k = Score(p, p.curve(s)); var q = p; q.speakers = q.speakers.map { Pt(x: $0.x, y: 3.7) }; let z = Score(q, q.curve(s)); check("punteggio", (1...100).contains(k.total) && z.total < k.total - 10 && p.climbs(p.fixes(s), from: k).contains { $0.gain > 0 }, (k.total, z.total)) }
do { var p = Project(); for k in [FurnitureKind.tavolo, .sedia, .pouf, .stufa] { p.add(k) }; let f = p.room.furniture, t = f.first { $0.kind == .tavolo }!, s = f.first { $0.kind == .sedia }!, st = f.first { $0.kind == .stufa }!
    check("sedia sotto il tavolo, stufa fino al soffitto", !p.collides(.furniture(s.id), t.x, t.y, against: [.furniture(t.id)]) && abs(st.h - p.room.ceiling.high) < 0.01 && f.allSatisfy { p.room.contains($0.x, $0.y) }, "\(st.h)") }
do { // porte e mobili: la cassa non entra nell'anta, e se è coperta lo dice
    var p = Project.start; p.room.openings.append(Opening(wall: 3, s: 0.7, w: 0.85)); let l = p.room.length(3), o = p.room.onWall(3, 0.7); p.speakers[0] = Pt(x: o.x + 0.3, y: o.y); p.tidy(); let q = p.speakers[0]
    check("fuori dalla porta", !p.jams(.speaker(0), q.x, q.y, 0.1, 0.1) && l > 1, "\(o) \(q)")
    var c = Project.start; let id = UUID(); c.add(.armadio, id: id); let k = c.room.furniture.firstIndex { $0.id == id }!, s = c.speakers[0]; c.room.furniture[k].w = 0.7; c.room.furniture[k].d = 0.4; c.room.furniture[k].x = (s.x + c.ear.x) / 2; c.room.furniture[k].y = (s.y + c.ear.y) / 2
    let z = Sim.solve(c)!, n = Score(c, c.curve(z)), b = Score(Project.start, Project.start.curve(Sim.solve(.start)!)); check("cassa coperta", Project.start.cover == nil && c.wrong == .covered && n.total < b.total - 15, "\(n.total) contro \(b.total) \(String(describing: c.wrong))")
    let f = c.choose(c.fixes(z), now: Score(c, c.curve(z))); check("la scopre", f?.id == "assetto" && f?.project.cover == nil, f?.act ?? "niente") }
do { // pannelli e sub: niente dentro i mobili
    var p = Project.start; let tv = p.room.furniture.first { $0.kind == .tv }!; p.room.panels = [AcousticPanel(kind: .spesso, wall: 0, s: tv.x, z: 1.2), AcousticPanel(kind: .spesso, wall: 0, s: tv.x + 0.5, z: 1.2)]; p.tidy()
    check("pannelli fuori dalla TV", p.room.panels.enumerated().allSatisfy { k, q in !p.taken(q, Array(p.room.panels[..<k])) }, p.room.panels.map { "\($0.s) \($0.z)" })
    var s = Project.start; let m = s.room.furniture.first { $0.kind == .mobileTV }!; s.subs = [Sub(x: m.x + 0.2, y: m.y + 0.5)]; s.tidy(); let h = s.half(.sub(0)), g = s.half(.furniture(m.id)), gap = max(abs(s.subs[0].x - m.x) - h.0 - g.0, abs(s.subs[0].y - m.y) - h.1 - g.1)
    check("sub staccato dal mobile", gap >= 0.049, gap) }
do { // un mobile girato verso il muro si volta, e l'ampli con lui
    for (x, y, giu, su) in [(2.0, 0.28, 2, 0), (2.0, 2.72, 0, 2), (0.28, 1.5, 1, 3), (3.72, 1.5, 3, 1)] { var p = Project.start; p.room.poly = [Pt(x: 0, y: 0), Pt(x: 4, y: 0), Pt(x: 4, y: 3), Pt(x: 0, y: 3)]; p.subs = []; p.speakers = [Pt(x: 1, y: 1.4), Pt(x: 3, y: 1.4)]; p.room.furniture = [Furniture(kind: .mobileTV, x: x, y: y, turns: giu)]; p.faceRoom(0); check("mobile verso la stanza \(giu)", p.room.furniture[0].turns == su, p.room.furniture[0].turns); p.faceRoom(0); check("resta cosi", p.room.furniture[0].turns == su) }
}
do { // tweeter all'altezza delle orecchie
    var p = Project.start; p.speakerZ = 0; p.tidy(); let z = Sim.solve(p)!, f = p.fixes(z).first { $0.id == "altezza" }, low = Score(p, p.curve(z))
    check("casse per terra", p.lift < -0.3 && f != nil && f!.buy && abs(f!.project.lift) < 0.06 && Score(f!).parts.first { $0.id == "scena" }!.points > low.parts.first { $0.id == "scena" }!.points, "\(low.total) \(f.map { Score($0).total } ?? 0) \(low.parts.map { [$0.id, String($0.points)] }) \(f.map { Score($0).parts.map { String($0.points) } } ?? []) \(p.lift) \(f?.act ?? "niente")")
    p.speakerZ = 1.4; p.tidy(); let h = p.level; check("casse troppo alte", p.lift > 0.3 && h != nil && abs(h!.lift) < 0.06 && h!.steps(from: p).contains { $0.id == "altezza" }, "\(p.lift)")
    p = h ?? p; check("a posto non dice niente", p.level == nil, p.steep) }
do { // pannelli di ogni tipo e misura
    check("lana più spessa, più bassi", Wool.alpha(63, 0.05) < Wool.alpha(63, 0.1) && Wool.alpha(63, 0.1) < Wool.alpha(63, 0.3), "")
    check("lana al massimo", (0...60).allSatisfy { let a = Wool.alpha(20 * pow(1000, Double($0) / 60), 0.1), g = Wool.alpha(20 * pow(1000, Double($0) / 60), 0.1, gap: 0.05); return a >= 0 && a <= 1 && g >= 0 && g <= 1 }, "")
    check("aria dietro aiuta in basso", Wool.alpha(100, 0.1, gap: 0.05) > Wool.alpha(100, 0.1) * 1.3, "")
    for k in PanelKind.allCases { var p = Project.start, q = AcousticPanel(kind: k, wall: 1, s: 1.5, z: 1.3); let bare = p.room.reverb; p.room.panels = [q]; p.tidy()
        check("pannello \(k)", p.room.reverb <= bare + 1e-9 && q.low >= 0 && q.low <= 1 && q.mid >= 0 && q.mid <= 1, (p.room.reverb, q.low, q.mid))
        q.w = 9; q.h = 9; p.room.panels = [q]; p.tidy(); if !k.corner, let r = p.room.panels.first { check("sta nel muro \(k)", r.size.w <= p.room.length(1) && r.size.h <= p.room.ceiling.high && r.s - r.size.w / 2 >= -1e-6 && r.z - r.size.h / 2 >= 0, r.size) } }
    let old = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","kind":"spesso","wall":1,"s":1.2,"z":1.1}"#; check("pannelli dei progetti vecchi", (try? JSONDecoder().decode(AcousticPanel.self, from: Data(old.utf8)))?.size.d == 0.1, "")
}
do { // camera anecoica: teoria nei casi limite
    let p = Project.start; for sl in Slope.allCases { var x = p.passive; x.slope = sl; let c = Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: x), r = c.measure(), back = c.curve(180, 0, zero: r.zero)
        check("in basso suona uguale dietro \(sl)", abs(back[0] - r.front[0]) < 1, back[0] - r.front[0]); check("in alto dietro quasi niente \(sl)", back[100] < r.front[100] - 15, back[100])
        check("di lato mai più forte sugli acuti \(sl)", r.side[18][108] < r.side[6][108] && r.side[6][108] < r.front[108] + 1, r.side[6][108]); check("numeri veri \(sl)", (r.front + r.window + r.power).allSatisfy(\.isFinite) && r.wide >= 20 && r.low > 20, (r.wide, r.low, r.ripple)) }
    var x = p.passive; x.slope = .lr4; let c = Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: x), r = c.measure(); check("gradino del mobile, circa 6 dB", { let d = Audio.response(p.mainWoofer, p.mainBox, 150).abs, i = Chamber.freqs.indices.min { abs(Chamber.freqs[$0] - 150) < abs(Chamber.freqs[$1] - 150) }!, s = r.front[i] - dB(d); return s < -2.5 && s > -7 }(), "")
}
do { // curve vere dei produttori
    let txt = "* prova\nHz dB fase\n" + (0...60).map { let f = 100 * pow(200, Double($0) / 60); return "\(f)\t\(88 + 3 * sin(log2(f)))\t-20" }.joined(separator: "\n"), t = Trace(txt, driver: "x")
    check("legge il file frd", t != nil && t!.f.count > 50 && abs(t!.level(1000) - (88 + 3 * sin(log2(1000)))) < 0.2, t?.f.count as Any); check("rifiuta un testo qualsiasi", Trace("ciao\n12 34\nboh", driver: "x") == nil, "")
    check("virgole italiane", Trace((1...20).map { "\($0 * 100),5;8\($0 % 10),2" }.joined(separator: "\n"), driver: "x")?.f.count == 20, "")
    let fs = [500.0, 1000, 2000], lp = { (f: Double) -> Double in -10 * log10(1 + (f / 1000) * (f / 1000)) }, m = Trace.minimum(fs.map(lp), at: fs, level: lp); check("fase minima di un filtro", zip(fs, m).allSatisfy { abs(atan2($1.im, $1.re) + atan($0 / 1000)) < 0.06 }, m.map { atan2($0.im, $0.re) })
    var p = Project.start; let c0 = Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: p.passive).measure(); p.passive.step = 4.5; let c1 = Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: p.passive).measure(), lo = { (r: Chamber.Report) -> Double in Chamber.Report.mean(r.front, 150, 250) - Chamber.Report.mean(r.front, 3000, 8000) }
    check("compensazione rialza i bassi", lo(c1) - lo(c0) > 2.5 && lo(c1) - lo(c0) < 4.6, lo(c1) - lo(c0)); let c2 = Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: p.passive, low: t, high: t).measure(); check("con le curve vere", c2.front.allSatisfy(\.isFinite) && c2.front != c1.front, "")
}
do { // studi famosi: devono stare in piedi da soli
    for q in Famous.allCases { let p = q.project; var t = p; t.tidy(); let dentro = (p.speakers + [p.ear]).allSatisfy { p.room.contains($0.x, $0.y) }, fermo = zip(p.speakers, t.speakers).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 0.06 } && hypot(p.ear.x - t.ear.x, p.ear.y - t.ear.y) < 0.06
        let c = Score(p, p.curve(Sim.solve(p)!)); check("studio \(q.rawValue)", dentro && fermo && p.wrong == nil && (50...97).contains(c.total), (c.total, c.parts.map { "\($0.id) \($0.points)" }, dentro, fermo, p.wrong as Any, t.speakers)) }
    var e = Project.start; e.embed(true); check("incassate a filo", e.flush == true && e.speakers.allSatisfy { abs($0.y - e.speaker.d / 2000) < 0.03 }, e.speakers); e.embed(false); check("libere di nuovo", e.flush == nil && e.airAround.back > 0, e.speakers)
    var g = Project.start; g.room.ceiling = Ceiling(kind: .slope, high: 3.2, low: 2.2); check("la mansarda rimanda il suono", Wave.echoes(g).contains { $0.place == L("Soffitto") }, "")
}
// 15.8: casse senza nome, nomi dei muri, grandezze, tweeter, controllo d'accordo con la mossa.
do {
    check("nome vuoto, nessun modello", " ".fileName.isEmpty && "".fileName.isEmpty && "B&W 685 S2".fileName == "B_W_685_S2")
    let p = Project.start, names = p.room.poly.indices.map { p.side($0) }; check("quattro muri, quattro nomi", Set(names).count == 4 && Set(Side.allCases.map(\.name)).count == 4 && Set(Side.allCases.map(\.from)).count == 4, names)
    check("il muro dietro è uno solo", !p.tape(.speaker(0)).isEmpty && p.tape(.speaker(0)).contains("dal muro dietro") && p.tape(.ear).contains("spalle") && !p.tape(.ear).contains("dietro"), (p.tape(.speaker(0)), p.tape(.ear)))
}
if let d = try? Data(contentsOf: URL(fileURLWithPath: "App/drivers.json")) {
    let all = try! JSONDecoder().decode([Driver].self, from: d)
    do {
        for (w, l) in [(3.9, 4.0), (6.0, 7.5)] { var p = Project.fresh; p.resize(w, l, 2.7); for s in Style.allCases {
            let f = (0...2).map { k in Designer.make(all, s, size: k, p, nil, take: 1).first?.pick.f3 ?? -1 }; check("\(s.rawValue) \(w): più grande scende di più", f[0] > 0 && f[1] <= f[0] + 0.01 && f[2] <= f[1] + 0.01, f) } }
    }
    do {
        let t = all.filter { $0.kind == "tweeter" && $0.out != nil && $0.hole != nil }; var out = 0
        for q in t { var p = Project(); p.fit(tweeter: q); let c = Build.drawings(p.mainBox, p.mainWoofer, main: true)[0].cuts, h = c.first { $0.id == "tweeter" }!, w = c.first { $0.id == "cono" }!; if h.w >= p.mainBox.dome.rim || h.y - p.mainBox.dome.rim / 2 < w.y + w.h / 2 - 0.01 || h.y + p.mainBox.dome.rim / 2 > p.mainBox.h + 0.01 || h.w < 2 { out += 1; print(q.name, h, w, p.mainBox.h) } }
        check("la piastra copre il foro e sta sul frontale", t.count > 50 && out == 0, (t.count, out))
    }
    do {
        let p = Project.fresh, r = Designer.make(all, .sub, size: 1, p, nil, take: 40), q = Designer.distinct(r); check("proposte diverse", (2...5).contains(q.count) && Set(q.map(\.why)).count == q.count && Set(q.map(\.design.id)).count == q.count, q.map { ($0.why, $0.design.pick.driver.name, $0.design.pick.f3, $0.design.pick.db) })
        var u = p; check("cassa mai toccata", u.untouched(.sub) && u.untouched(.scaffale)); u.use(r[0]); check("proposta accettata", !u.custom(.sub) && !u.untouched(.sub)); u.box.w += 3; check("ritoccata a mano", u.custom(.sub))
    }
}
do {
    // Il controllo, la mossa e i passi nella stessa stanza non si contraddicono mai.
    var stanze: [(String, Project)] = [("salotto", Project.start)]; for (w, l) in [(3.0, 4.5), (5.2, 4.0), (4.2, 6.0)] { var p = Project.fresh; p.ask = nil; p.resize(w, l, 2.7); stanze.append(("\(w)x\(l)", p)) }
    for (n, p) in stanze {
        guard let s = Sim.solve(p) else { continue }; let now = Score(p, p.curve(s)), hunt = Hunt(), f = p.fixes(s, hunt); guard let q = p.choose(f, now: now) else { continue }
        let a = Exam.items(p, s, []), b = Exam.items(q.project, nil, []), m = Exam.items(p, s, [], move: q.project), scena = b.first { $0.id == "scena" }!
        check("\(n): la mossa non rovina la scena", scena.level <= max(.near, a.first { $0.id == "scena" }!.level), (q.act, scena.value)); check("\(n): il voto sale", Score(q).total > now.total)
        // Se la mossa cambia una voce, il controllo parla della mossa e non dà un ordine suo.
        check("\(n): stesso consiglio", m.allSatisfy { i in guard !i.ok, let z = b.first(where: { $0.id == i.id }), z.value != i.value else { return true }; return i.byMove }); check("\(n): passi e minuti", !q.project.steps(from: p).isEmpty && hunt.tried > 0, q.project.steps(from: p).size)
        check("\(n): in ordine", zip(m, m.dropFirst()).allSatisfy { $0.level >= $1.level })
    }
    // Titolo, nota segnata, Onde e pavimento: stesso giudizio sulla stessa nota. Controllo e Onde: stessi rimbalzi.
    for (w, l) in [(3.4, 3.8), (6.0, 7.5)] { var p = Project.fresh; p.ask = nil; p.resize(w, l, 2.7); stanze.append(("\(w)x\(l)", p)) }
    for (n, p) in stanze {
        guard let sol = Sim.solve(p), let t = Wave.tones(p) else { check("\(n): onde calcolate", false); continue }; let c = p.curve(sol), s = Sound(c.sum), d = Learn.soft(c.level, 2)
        for (q, want) in [(s.peak, NoteMap.State.boom), (s.dip, .gone)] { guard let q else { continue }
            let k = Sim.freqs.indices.min { abs(Sim.freqs[$0] - q.f) < abs(Sim.freqs[$1] - q.f) }!, onde = NoteMap(t, q.f, from: p.ear).at(p.ear) ?? 0, terra = NoteMap(t, q.f).level(c.mean + c.sum[k] - c.level[k]).at(p.ear) ?? 0
            check("\(n): \(Int(q.f)) Hz, quattro viste d'accordo", [d[k] - c.mean, onde, terra].allSatisfy { NoteMap.state($0) == want }, (d[k] - c.mean, onde, terra)) }
        let dirty = Wave.echoes(p).contains { $0.dirty }, item = Exam.items(p, sol, []).first { $0.id == "rimbalzi" }!; check("\(n): stessi rimbalzi in Onde e nel controllo", item.ok != dirty, item.value)
    }
    do { // Stanza lunga col divano in fondo: prima la mossa allargava le casse contro i muri e il voto scendeva.
        var p = Project.fresh; p.ask = nil; p.resize(4.0, 7.8, 3.33); if let m = Catalog.speakers.first(where: { $0.full == "B&W 684" }) { p.speaker = m; p.speakerZ = 0; p.tidy() }
        let s = Sim.solve(p)!, a = Score(p, p.curve(s)), q = p.choose(p.fixes(s), now: a); check("stanza lunga: la mossa alza il voto", q.map { Score($0).total > a.total + 3 } == true, (a.total, q.map { Score($0).total } as Any, q?.act as Any, q?.say as Any))
    }
    let h = Hunt(); h.stop = true; let p = Project.start; check("ricerca fermata", p.fixes(Sim.solve(p)!, h).isEmpty)
}
// Il motore contro la soluzione esatta di una stanza rettangolare con pareti che assorbono (numeri calcolati da Strumenti/fisica.swift).
do {
    let d = [4.1, 5.3, 2.55]; var r = Room(); r.furniture = []; r.openings = []; r.panels = []; r.damp = 1; r.poly = [Pt(x: 0, y: 0), Pt(x: d[0], y: 0), Pt(x: d[0], y: d[1]), Pt(x: 0, y: d[1])]; r.walls = [.gesso, .muro, .gesso, .muro]; r.floor = .parquet; r.ceiling = Ceiling(); r.ceiling.high = d[2]
    let g = Sim.grid(r); var worst = 0.0
    for (a, e, vero) in [([0.9, 0.8, 0.9], [2.3, 3.6, 1.1], [8.46, 10.60, 6.26, 1.18, -7.42, -15.28, -19.12, -17.80, 0.88, 1.22]), ([3.3, 0.6, 0.4], [1.5, 4.1, 1.2], [9.93, 13.09, 10.59, 9.75, -4.07, -0.45, -6.56, -15.35, -4.44, -26.39])] {
        let sp = g.spread(a[0], a[1], a[2]), v = Sim.run(g, from: g.spread(e[0], e[1], e[2]), to: sp.map { Sim.Ear(Int($0.0)) })!
        for (k, t) in vero.enumerated() where t > -16 { let i = 12 + k * 9; var c = Cx(0); for (n, q) in sp.enumerated() { let o = n * Sim.nf + i; c = c + Cx(Double(v.re[o]), Double(v.im[o])) * Double(q.1) }; worst = max(worst, abs(dB(c.abs) - t)) }
    }
    check("motore uguale alla soluzione esatta entro 1 dB", worst < 1, worst)
}
// Le stanze casuali che una volta fallivano: numero della stanza nel generatore, sempre la stessa.
do {
    let vecchie = [47, 56, 89, 137, 143, 177, 213, 218, 273, 294, 601, 616, 721, 765, 830, 834, 856, 1065, 1683, 1714, 1785, 1889, 1890, 1936, 12673, 13237, 19614], lock = NSLock(); var guai: [String] = []
    DispatchQueue.concurrentPerform(iterations: vecchie.count) { k in let g = Prova.una(vecchie[k]).guai; lock.lock(); guai += g.map { "#\($0.n) \($0.tipo) \($0.quanto)" }; lock.unlock() }
    check("stanze che una volta fallivano", guai.isEmpty, guai)
}
// Riverbero: i mobili contano, come nelle case misurate davvero.
do { var p = Project.fresh; p.ask = nil; p.resize(3.6, 4.4, 2.7); p.room.furniture = []; let a = (p.room.reverb, p.room.rumble); p.add(.lettoDoppio); p.add(.armadio); let b = (p.room.reverb, p.room.rumble); check("i mobili asciugano la stanza", b.0 < a.0 * 0.75 && b.1 < a.1 * 0.6, (a, b)) }
/// Nove stanze vere arredate, misurate a 125-4000 Hz: Hoshi e altri, Applied Sciences 2021, 11, 2709. Mobili letti dalle foto, misure standard dell'app, niente ritocchi.
do {
    struct Caso { let n: String, v: Double, s: Double, a: Double, floor: Mat, things: [Furniture], holes: [(Opening.Kind, Double, Double, Curtain?)], t: [Double] }
    func F(_ k: FurnitureKind, _ w: Double? = nil, _ d: Double? = nil, _ h: Double? = nil, thick: Double? = nil) -> Furniture { var f = Furniture(kind: k, x: 1, y: 1); if let w { f.w = w }; if let d { f.d = d }; if let h { f.h = h }; f.thick = thick; return f }
    func N(_ n: Int, _ k: FurnitureKind) -> [Furniture] { (0..<n).map { _ in F(k) } }
    let P: (Opening.Kind, Double, Double, Curtain?) = (.porta, 0.8, 2.0, nil)
    let casi = [
     Caso(n: "Camera A", v: 42.4, s: 78.6, a: 18.8, floor: .moquette, things: [F(.lettoDoppio), F(.libreria, 1.8, 0.4, 2.1)], holes: [(.finestra, 2.6, 2.1, .leggera), P], t: [0.34, 0.35, 0.40, 0.39, 0.46, 0.44]),
     Caso(n: "Camera B", v: 42.3, s: 74.9, a: 16.6, floor: .moquette, things: [F(.lettoDoppio), F(.mobileTV, 3, 0.45, 0.7), F(.comodino), F(.sedia)], holes: [(.finestra, 1, 1.1, nil), P], t: [0.36, 0.42, 0.51, 0.48, 0.46, 0.44]),
     Caso(n: "Camera C", v: 66.3, s: 107.6, a: 27.6, floor: .parquet, things: [F(.letto, 1.4), F(.letto, 1.4), F(.tappeto, 5, 5, thick: 20), F(.mobileTV, 2.2, 0.4, 0.8)], holes: [(.finestra, 1.6, 2.1, .leggera), (.finestra, 0.5, 0.6, nil), P], t: [0.38, 0.44, 0.40, 0.38, 0.36, 0.37]),
     Caso(n: "Soggiorno A", v: 78.6, s: 128.9, a: 34.5, floor: .parquet, things: N(6, .sedia) + [F(.tavolo, 2.2, 0.9), F(.armadio, 2.4, 0.5, 2.2), F(.tappeto, 2.4, 2.4, thick: 3), F(.pianta)], holes: [(.finestra, 1, 1.4, nil), (.finestra, 1.8, 1.4, nil), P], t: [0.52, 0.62, 0.70, 0.67, 0.63, 0.67]),
     Caso(n: "Soggiorno B", v: 174.6, s: 233.6, a: 56.8, floor: .parquet, things: N(4, .sedia) + [F(.divano, 2.4), F(.poltrona), F(.pouf), F(.pouf), F(.tappeto, 3, 2.2, thick: 12), F(.tavolo, 2, 0.9), F(.pianta)], holes: [(.finestra, 2.4, 2.3, nil), (.finestra, 1.8, 2.3, nil), (.varco, 0.9, 2.1, nil)], t: [0.62, 0.64, 0.72, 0.84, 0.83, 0.80]),
     Caso(n: "Soggiorno C", v: 74, s: 117.1, a: 30.2, floor: .parquet, things: N(6, .sedia) + [F(.tavolo, 2.4, 1), F(.armadio, 1.2, 0.45, 2.1), F(.armadio, 1.2, 0.45, 2.1), F(.mobileTV, 1.2, 0.4, 0.8)], holes: [(.finestra, 0.6, 1.8, nil), (.finestra, 0.6, 1.8, nil), (.varco, 0.9, 2.1, nil)], t: [0.60, 0.67, 0.74, 0.76, 0.71, 0.67]),
     Caso(n: "Cameretta A", v: 30.9, s: 57.7, a: 11.7, floor: .parquet, things: N(6, .sedia) + [F(.tavolo, 2, 0.9), F(.mobileTV, 3, 0.4, 0.7)], holes: [(.finestra, 1.8, 2.1, nil), P], t: [0.52, 0.61, 0.67, 0.61, 0.59, 0.62]),
     Caso(n: "Cameretta B", v: 32.5, s: 60.9, a: 14.0, floor: .parquet, things: [F(.letto), F(.sedia), F(.mobileTV, 3.4, 0.45, 0.75)], holes: [(.finestra, 1, 1, nil), (.finestra, 1.7, 0.4, nil), P], t: [0.36, 0.47, 0.52, 0.54, 0.51, 0.53]),
     Caso(n: "Cameretta C", v: 30.1, s: 59.9, a: 12.5, floor: .parquet, things: N(6, .sedia) + [F(.tavolo, 2, 0.9), F(.libreria, 1.8, 0.4, 2.2)], holes: [(.finestra, 1.6, 1.1, .leggera), P], t: [0.52, 0.56, 0.60, 0.59, 0.61, 0.58])]
    var off: [Double] = []
    for c in casi {
        let h: Double = c.v / c.a, half: Double = (c.s - 2 * c.a) / h / 2, l: Double = half / 2 + sqrt(max(0, half * half / 4 - c.a)), w: Double = c.a / l
        var r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: l, y: 0), Pt(x: l, y: w), Pt(x: 0, y: w)]; r.ceiling.high = h; r.walls = Array(repeating: .gesso, count: 4); r.top = .gesso; r.floor = c.floor; r.furniture = c.things
        r.openings = c.holes.enumerated().map { i, o in var x = Opening(); x.kind = o.0; x.w = o.1; x.h = o.2; x.curtain = o.3; x.wall = i % 4; x.s = 0.3; return x }
        // Nelle misure non c'era nessuno seduto.
        let e: [Double] = (0..<6).map { k in let t = r.echo(k), g = k == 0 ? t : 1 / (1 / t - Bands.body[k] / (0.161 * r.volume)); return abs(g / c.t[k] - 1) * 100 }, m: Double = e.reduce(0, +) / 6
        off += e; check("stanza vera \(c.n)", m < 32, num1(m))
    }
    let m: Double = off.reduce(0, +) / Double(off.count); check("nove stanze vere arredate: eco entro il 20% in media", m < 20, num1(m))
}
// La sfida: stanza vuota, cliente e soldi
do {
    check("listino completo", Catalog.built.allSatisfy { $0.brand == "Generica" || Listino.all[$0.full] != nil } && Amps.built.allSatisfy { $0.brand == "Generico" || Listino.all[$0.full] != nil }, Listino.all.count)
    check("negozio", Articolo.all.count > 600 && Articolo.table.count == Articolo.all.count, Articolo.all.count)
    var g = Gara(seed: 7, chi: .vicini, budget: 2500); func a(_ i: String) -> Articolo { Articolo.table[i]! }
    check("stanza vuota", g.project.unsold == true && g.project.room.furniture.isEmpty && g.project.room.poly == Gara(seed: 7, chi: .vicini, budget: 2500).project.room.poly)
    check("senza mobile niente giradischi", g.buy(a("d.semplice")) == .rack && g.buys.isEmpty && g.project.room.furniture.isEmpty)
    for i in ["m.sacco", "r.basso", "d.planar3"] { let r = g.buy(a(i)); check("compra " + i, r == nil, r as Any) }
    check("troppo caro", g.buy(a("m.pelle")) == .soldi && g.left == 2500 - 45 - 60 - 1049, g.left as Any)
    let s = Articolo.all.first { $0.label == "Dali Spektor 2" }!, w = Articolo.all.first { $0.label == "WiiM Amp" }!; check("casse e ampli", g.buy(s) == nil && g.buy(w) == nil && g.project.unsold == nil)
    check("serve il cavo", g.missing == L("Manca il cavo per le casse."), g.missing ?? ""); _ = g.buy(a("x.cavo15")); check("serve il phono", g.missing != nil, g.missing ?? "")
    let e = g.spent; check("cambio giradischi", g.buy(a("d.semplice")) == nil && g.spent == e - 1049 + 150 && g.missing == nil, g.missing ?? "")
    let low = Gara.mark(g.project); _ = g.buy(a("x.stativi")); check("stativi", g.project.speakerZ == 0.6, (low, Gara.mark(g.project)))
    for (i, d) in [("x.tappeto", nil), ("x.tendoni", nil), ("x.spesso", Dove.lati), ("x.trappola", .angoliDietro)] as [(String, Dove?)] { let r = g.buy(a(i), dove: d); check("mette " + i, r == nil, r as Any) }
    check("pannelli", g.project.room.panels.count >= 3, g.project.room.panels.count); let n = g.buys.count; for b in g.buys { if let q = b.item, q.reparto == .stanza { g.giveBack(b.id) } }; check("resi", g.buys.count == n - 4 && g.project.room.panels.isEmpty && g.lost == 0)
    if let u = Articolo.all.first(where: { $0.reparto == .casse && g.used($0) != nil && g.fault($0) != nil && g.used($0)! < 300 && $0.price > 100 }) { check("usato rotto", g.buy(u, used: true) == nil && g.missing != nil); let b = g.buys.last!; check("riparato", g.fix(b.id, hand: true) && !g.buys.last!.broken); let p = g.lost; g.giveBack(b.id); check("usato reso a meno", g.lost == p + b.paid - b.paid * 4 / 5 + 30, g.lost) } else { check("usato", false) }
    let d = try! JSONDecoder().decode(Gara.self, from: JSONEncoder().encode(g)); check("sfida salvata", d == g)
    check("settimana", Gara.weekly(Date(timeIntervalSince1970: 1798800000)).project.room.poly == Gara.weekly(Date(timeIntervalSince1970: 1798800000 + 3600)).project.room.poly)
}
// La spesa migliore dell'app sta nelle regole
do {
    for (c, b) in (CommandLine.arguments.contains("tutte") ? [(Chi.studente, 300), (.audiofilo, 1000), (.audiofilo, 2500), (.audiofilo, 5000), (.audiofilo, 25000), (.audiofilo, 500), (.vicini, 300), (.famiglia, 500), (.famiglia, 1000)] : [(Chi.studente, 300), (.famiglia, 2500), (.audiofilo, 500), (.vicini, 300)]) as [(Chi, Int?)] {
        for s in [3] { var g = Gara(seed: s, chi: c, budget: b); let t = Date(); guard let q = Deep.run({ g.best() }) else { check("migliore \(c) \(b ?? 0)", false); print("niente", c, s); continue }
            let m = Int(q.mark.rounded()), no = q.gara.wants.filter { q.gara.met($0, mark: m) != true }; check("migliore \(c) \(b ?? 0) \(s): \(m), \(q.gara.spent) €, \(Int(Date().timeIntervalSince(t))) s", q.gara.missing == nil && (q.gara.left ?? 0) >= 0 && no.isEmpty, (q.gara.missing ?? "", no, q.gara.buys.compactMap { $0.item?.label })); print(c, b ?? 0, m, q.gara.spent, String(format: "%.1f s", Date().timeIntervalSince(t)), q.gara.buys.compactMap { $0.item?.label })
            var w = q.gara; w.strike(); let e = w.outcome(); check("imprevisto ed esito", w.event != nil && !e.worth.isEmpty && e.of >= w.chi.wants(s, b).count, (w.event as Any, e)); print(w.event!, e.mark, e.happy, e.of, e.worth.map { ($0.name, Int($0.points.rounded())) }); g.strike() } }
}
// Il valvolare costruito da te
do {
    for p in Progetto.allCases {
        let s = p.steps, c = p.parts.map(\.from); check("valvolare \(p): passi in ordine", Set(s).count == s.count && c == c.sorted() && Set(c).count == c.count && s.last == .taratura(p.map.fin.count - 1), c)
        let e = p.ends; check("valvolare \(p): ogni filo ha i suoi capi", Progetto.wires.allSatisfy { p.end($0.from) != nil && p.end($0.to) != nil } && Set(e.map(\.key)).count == e.count)
        for a in e { for b in e where a.key < b.key { let d = a.at - b.at; check("valvolare \(p): \(a.key) e \(b.key) non si toccano", (d.x * d.x + d.y * d.y).squareRoot() > 0.13, (d.x * d.x + d.y * d.y).squareRoot()) } }; check("valvolare \(p): capi dentro il telaio", e.allSatisfy { abs($0.at.x) < p.map.w / 2 - 0.16 && abs($0.at.y) < p.map.d / 2 - 0.04 })
        for (a, x) in p.map.fin.enumerated() { for (b, y) in p.map.fin.enumerated() where a < b { let d = x - y; for t in p.tubes { check("valvolare \(p): le \(t) ci stanno vicine", (d.x * d.x + d.y * d.y).squareRoot() / 10 > t.size.r * 2 + 0.004) } } }
        var j = Lavoro(p); func run(_ bad: Int?) { while let q = j.now, q != .accensione { if case .filo(let k) = q { j.pull(k, to: k == bad ? (Progetto.wires[k].to == "morsetto" ? "serbatoio" : "morsetto") : Progetto.wires[k].to, [SIMD3(0, 0, 0), SIMD3(1, 1, 0)]) } else { j.next() } } }
        for k in Progetto.wires.indices {
            j = Lavoro(p); run(k); let e = Progetto.wires[k].power; check("valvolare \(p): il filo \(k) sbagliato si sente", j.test(0.2) == .ok && j.test(1) == (e ? .salta : .muto) && j.test(0.5) == (e ? .salta : .ok)); j.fault(j.test(1)); check("valvolare \(p): si torna sotto", j.now == .giu && j.fixing); j.next(); check("valvolare: un filo giusto non si stacca", !j.cut(k == 0 ? 1 : 0) && j.now == .cerca); check("valvolare: quello sbagliato sì", j.cut(k) && j.now == .filo(k) && !j.soldered(k)); run(nil); check("valvolare \(p): riparato", j.now == .accensione && j.test(1) == .ok && j.wrong.isEmpty)
        }
        j.next(); for k in j.currents.indices { var n = 0; while !j.tuned(k), n < 200 { j.trim(k, by: j.currents[k] < 0.5 ? 0.02 : -0.02); n += 1 }; check("valvolare \(p): si tara", j.tuned(k)); j.next() }; check("valvolare \(p): finito", j.built && j.now == nil)
        j.done = .now; check("valvolare: nuovo non è stanco", !j.worn()); j.done = .now.addingTimeInterval(-100 * 86400); check("valvolare: dopo mesi sì", j.worn()); j.swap(); check("valvolare: si cambia la finale", j.now == .via(p.map.pic.count + p.map.fin.count - 1) && !j.mounted(.valvola(p.map.pic.count + p.map.fin.count - 1))); while j.now != nil { j.next() }; j.renew(); check("valvolare: dopo il cambio è a posto", !j.worn())
        for t in p.tubes { j.dress.tube = t; let m = j.model, r = Retro.of(m), g = m.mine; check("valvolare \(p) \(t): in casa", g?.plan == p && g?.dress == j.dress && m.mono == (p == .mono) && r?.lines == 1 && r?.seen == true && m.w8 > 0, m.full); var q = Ready.loft.project; q.pick(m); if p == .mono, !q.hasVolume { q.settle(.pre) }; check("valvolare \(p) \(t): pilota le casse", q.amp.watt == m.w8 && q.twin == (p == .mono) && q.level(q.farthest) > 80 && !q.jacks(.ampli).filter(\.live).isEmpty && (p != .mono || q.jacks(.gemello).contains { $0.key == "cassa1" })); let back = try? JSONDecoder().decode(Project.self, from: JSONEncoder().encode(q)); check("valvolare: resta salvato", back?.amp.model == m) }
    }
}
// I cavi attaccati a mano: ogni sbaglio ha il suo effetto, e solo quello.
struct Sorte: RandomNumberGenerator { var n: UInt64; mutating func next() -> UInt64 { n &+= 0x9E3779B97F4A7C15; var z = n; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) } }
do {
    var p = Project.start; p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck()
    if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.corrente, .ampli, .cassette, .giradischi, .cd, .spettro, .vu, .tuner] }
    if p.subs.isEmpty { p.subs = [Sub(x: 0.5, y: 0.5)] }; let f = p.room.furniture.first { $0.kind == .rack }!, good = p.wired(f), tips = p.tips(f)
    check("spinotti: ognuno ha la sua presa", good.count == tips.count && Set(good.values).count == tips.count, [good.count, Set(good.values).count, tips.count])
    check("spinotti: entrano tutti dove devono", tips.allSatisfy { t in good[t.id].map { p.fits(t, $0) && p.holes(f).contains($0) } ?? false })
    check("spinotti: tutto giusto non dà difetti", p.faults(f, good).isEmpty, p.faults(f, good).map(\.id))
    check("spinotti: la corrente non va in un ingresso", good["corrente.solo"]?.key == "ac", good["corrente.solo"] as Any)
    func after(_ c: (inout [String: Foro]) -> Void) -> [Fault.Kind] { var o = good; c(&o); return p.faults(f, o).map(\.kind) }
    func swap(_ o: inout [String: Foro], _ a: String, _ b: String) { let x = o[a]; o[a] = o[b]; o[b] = x }
    func both(_ o: inout [String: Foro], _ a: String, _ b: String, _ q: [String]) { for k in q { swap(&o, a + "." + k, b + "." + k) } }
    let rca = ["bianco", "rosso"], poli = ["piu", "meno"]
    check("spinotti: una cassa al contrario", after { swap(&$0, "cassa0.piu", "cassa0.meno") } == [.fase]); check("spinotti: due al contrario vanno d'accordo", after { swap(&$0, "cassa0.piu", "cassa0.meno"); swap(&$0, "cassa1.piu", "cassa1.meno") } == [.faseDoppia])
    check("spinotti: casse scambiate", after { both(&$0, "cassa0", "cassa1", poli) } == [.lati]); check("spinotti: fili mescolati", after { swap(&$0, "cassa0.meno", "cassa1.meno") } == [.ritorno, .ritorno])
    check("spinotti: senza massa ronza", after { $0["massa.solo"] = nil } == [.ronzio]); check("spinotti: senza corrente", after { $0["corrente.solo"] = nil } == [.spento]); check("spinotti: sub staccato", after { $0["sub.solo"] = nil } == [.muto])
    check("spinotti: giradischi e CD scambiati", after { both(&$0, "phono", "cd", rca) } == [.forte, .piano]); check("spinotti: due sorgenti di linea si scambiano senza danni", after { both(&$0, "cd", "tuner", rca) } == [])
    check("spinotti: bianco e rosso scambiati", after { swap(&$0, "cd.bianco", "cd.rosso") } == [.lati]); check("spinotti: uno staccato", after { $0["cd.rosso"] = nil } == [.meta]); check("spinotti: su un'uscita non suona", after { for k in [Spinotto.Part.bianco, .rosso] { $0["cd." + k.rawValue] = Foro(gear: .ampli, key: "out", part: k) } } == [.uscita])
    let g = (0..<40).compactMap { p.puzzle(f, $0) }; check("sfida cavi: c'è sempre un errore", g.count == 40 && g.allSatisfy { !p.faults(f, $0.placed).isEmpty }); check("sfida cavi: errori diversi", Set(g.flatMap { p.faults(f, $0.placed).map(\.kind) }).count >= 5); check("sfida cavi: si torna sempre a posto", p.puzzle(f, -7) != nil)
    // Con qualunque combinazione di apparecchi ogni spinotto trova posto, e le prese non si toccano.
    var bad: [String] = [], r = Sorte(n: 77); let pool: [Gear] = [.giradischi, .cd, .phono, .dac, .streamer, .tuner, .cassette, .bobine, .minidisc, .eq, .spettro, .vu, .cuffie, .corrente, .pre, .finale, .ampli]
    for n in 0..<400 {
        var q = p; let k = q.room.furniture.firstIndex { $0.kind == .rack }!, l = pool.shuffled(using: &r).prefix(8); q.room.furniture[k].gear = Array(l); let u = q.room.furniture[k], w = q.wired(u), t = q.tips(u)
        if w.count != t.count || Set(w.values).count != t.count { bad.append("\(n) posti \(w.count)/\(t.count) \(l.map(\.rawValue))") }; if !q.faults(u, w).isEmpty { bad.append("\(n) difetti \(q.faults(u, w).map(\.id)) \(l.map(\.rawValue))") }
        for g in l { let x = q.sockets(g).map(\.1.x).sorted(); if zip(x, x.dropFirst()).contains(where: { $1 - $0 < 0.0135 }) { bad.append("\(n) strette \(g.rawValue)") } }
    }
    check("spinotti: 400 impianti a caso, tutti collegabili", bad.isEmpty, bad.prefix(4))
    // Il retro vero: ogni ampli in tabella esiste, le prese stanno dentro il pannello e non si toccano, e i cavi trovano posto.
    bad = []; let full = Set(Amps.built.map(\.full)); for n in Retro.all.keys where !full.contains(n) { bad.append("non esiste " + n) }
    for m in Amps.built { guard let t = Retro.of(m), t.seen else { continue }; let w = m.w / 1000, h = m.h / 1000, j = t.jacks(w, h); if j.count != t.items.filter({ $0 != "!mc" }).count { bad.append("righe " + m.full) }; if Set(j.map(\.key)).count != j.count { bad.append("doppioni " + m.full) }
        let pts = j.flatMap { x in x.tips.map { (x.key, x.at + $0.by) } }; for (k, a) in pts { if abs(a.x) > w / 2 - 0.006 || a.y < 0.006 || a.y > h - 0.006 { bad.append("fuori \(m.full) \(k)") }; for (l, b) in pts where l > k { if hypot(a.x - b.x, a.y - b.y) < 0.0128 { bad.append("si toccano \(m.full) \(k) \(l)") } } }
        var q = p; q.pick(m); let u = q.room.furniture.first { $0.kind == .rack }!, c = q.wired(u); if !q.faults(u, c).isEmpty { bad.append("difetti \(m.full) \(q.faults(u, c).map(\.id))") }; if !(["cassa0.piu", "cassa1.meno"] + (t.lines > 1 ? ["cd.bianco"] : [])).allSatisfy({ c[$0] != nil }) { bad.append("cavi \(m.full)") } }
    check("retro veri: esistono, stanno dentro, non si toccano, si collegano", bad.isEmpty && Retro.all.count > 70, bad.prefix(8))
    // Chi va d'accordo con chi.
    func ids(_ n: String, _ g: [Gear], _ c: (inout Project) -> Void = { _ in }) -> [String] { var q = p; q.subs = []; q.pick(Amps.all.first { $0.name == n }!); let k = q.room.furniture.firstIndex { $0.kind == .rack }!; q.room.furniture[k].gear = g; c(&q); return q.accords.filter(\.bad).map(\.id) }
    check("intese: Hegel senza phono", ids("H95", [.ampli, .giradischi]) == ["phono"] && ids("H95", [.ampli, .giradischi, .phono]) == [], ids("H95", [.ampli, .giradischi]))
    check("intese: Yamaha con phono", ids("A-S501", [.ampli, .giradischi]) == []); check("intese: testina MC", ids("A-S501", [.ampli, .giradischi]) { $0.head = .mc } == ["mc"] && ids("A-S1200", [.ampli, .giradischi]) { $0.head = .mc } == [])
    check("intese: ingressi finiti", ids("Amp", [.ampli, .cd, .tuner]).contains("ingressi")); check("intese: niente uscita sub", ids("A-S201", [.ampli]) { $0.subs = [Sub(x: 0.5, y: 0.5)] } == ["sub"] && ids("A-S501", [.ampli]) { $0.subs = [Sub(x: 0.5, y: 0.5)] } == [])
    do { var q = p; q.pick(Amps.all.first { $0.name == "H95" }!); let k = q.room.furniture.firstIndex { $0.kind == .rack }!; q.room.furniture[k].change(.classico); q.room.furniture[k].gear = [.vinili, .ampli, .cd, .giradischi]; q.head = .mc; let yes = q.settle(.phono); check("intese: il pezzo che manca si aggiunge da solo", yes && q.accords.filter(\.bad).isEmpty && q.unit(.phono)?.mc == true, [q.room.furniture[k].racks.map(\.rawValue), q.accords.map(\.id)]) }
}
// Scopri: i numeri delle lezioni sono quelli veri.
do {
    check("lezioni: onda di 100 Hz lunga 3,43 m", abs(Physics.length(100) - 3.43) < 0.01); check("lezioni: primo modo di 4 m a 43 Hz", abs(Physics.mode(1, 4) - 42.9) < 0.1)
    check("lezioni: al muro forte, a metà niente", Physics.swell(1, 0) == 1 && Physics.swell(1, 0.5) < 1e-9 && Physics.swell(2, 0.5) > 0.999)
    check("lezioni: all'incrocio metà e metà", abs(Physics.woofer(2500) - 0.5) < 1e-9 && Physics.woofer(100) > 0.99 && Physics.woofer(10000) < 0.01); check("lezioni: un'ottava sotto, quattro volte il movimento", abs(Physics.travel(50) - 4) < 1e-9)
    // Con fattore 100 e resistenza interna di circa 62 kΩ, su 100 kΩ il guadagno viene 100 · 100 / 162 = 62.
    let g = abs(Physics.triode(-1.4).volts - Physics.triode(-1.6).volts) / 0.2, t = Physics.triode(-1.5); check("lezioni: la valvola guadagna come quella vera", g > 52 && g < 72 && t.mA > 0.4 && t.mA < 1.6, [g, t.volts, t.mA])
    check("lezioni: più griglia, più corrente", stride(from: -3.0, to: -0.6, by: 0.1).allSatisfy { Physics.triode($0 + 0.1).mA >= Physics.triode($0).mA }); let m = Physics.stylus(1, 1), l = Physics.stylus(1, 0); check("lezioni: mono solo di lato, un canale in diagonale", abs(m.up) < 1e-9 && abs(l.side - l.up) < 1e-9)
    var b = Taccuino(); b.feats = ["lezione.onda", "cavi"]; let r = (try? JSONEncoder().encode(b)).flatMap { try? JSONDecoder().decode(Taccuino.self, from: $0) }; check("traguardi: le cose fatte si salvano", r?.feats == b.feats && r?.goals.first { $0.id == "cavi" }?.done == true); check("traguardi: un taccuino vecchio si apre", (try? JSONDecoder().decode(Taccuino.self, from: Data("{}".utf8)))?.feats.isEmpty == true)
}
// Il banco: si finisce sempre, e il vetro non va mai prima del ferro.
do {
    var b = Banco(.monta), n = 0; while !b.ready, n < 20 { n += 1; let c = b.choices, ok = c.filter { $0.early(b.placed) == nil }; check("banco: tra le scelte una sola va bene", ok.count == 1 && Set(c).count == c.count, c); if let w = c.first(where: { $0 != ok[0] }) { check("banco: il pezzo sbagliato dice perché", b.take(w) != nil && b.held == nil) }; _ = b.take(ok[0]); b.settle() }
    check("banco: montato in sei mosse, in ordine", b.ready && n == 6 && b.placed == AmpPart.allCases); check("banco: la strada del segnale tocca tutti i pezzi", Set(AmpPart.path) == Set(AmpPart.allCases) && AmpPart.path.count == 6)
    var r = Banco(.restauro), k = 0; while !r.ready, k < 20 { k += 1; r.settle() }; check("banco: restauro in sei gesti", r.ready && k == 6, k); check("banco: ampli da smontare intero", Banco(.smonta).placed.count == 6)
}
// Taratura del microfono: i formati che si trovano in giro.
do {
    let a = MicCal(name: "a", text: "\"Sens Factor =-1.2dB\"\n20.0\t-3.0\n50\t-1.0\n100\t0\n1000\t0\n20000\t2"), b = MicCal(name: "b", text: "* note\n20,-3\n50,-1\n100,0\n1000,0\n20000,2\n"), c = MicCal(name: "c", text: "20,0;-3,0\n50,0;-1,0\n100,0;0\n1000,0;0\n20000,0;2,0"), d = MicCal(name: "d", text: "20, -3, 0\n50, -1, 0\n100, 0, 0\n1000, 0, 0\n20000, 2, 0")
    check("taratura: tab, virgole, punto e virgola", [a, b, c, d].allSatisfy { $0.map { abs($0.at(20) + 3) < 1e-9 && abs($0.at(10) + 3) < 1e-9 && $0.at(300) == 0 && abs($0.at(31.62) + 2) < 0.02 && $0.at(40000) == 2 } == true }, [a, b, c, d].map { $0?.points.count as Any })
    check("taratura: un testo qualsiasi non passa", MicCal(name: "x", text: "ciao\n1 2\n3 4") == nil); check("taratura: toglie l'errore", a.map { abs($0.fix([Double](repeating: 5, count: 160))[0] - 8) < 1e-9 } == true)
}
// Prima e dopo: la stessa curva non dà vittorie, una più piatta sì.
do {
    let p = Project.start; var q = p; q.speakers[0].x += 0.3; let bump = Audio.mf.map { 9 * exp(-pow(log2($0 / 50) * 5, 2)) }, half = bump.map { $0 / 3 }, d = Date(timeIntervalSince1970: 0)
    let a = Leaf(date: d, p, score: 50, flat: 0, data: bump), b = Leaf(date: d, q, score: 60, flat: 0, data: half), z = Proof(a, b)!, same = Proof(a, a)!
    check("prima e dopo", z.gain > 0.5 && abs(z.moved - 0.3) < 1e-9 && (z.note.map { abs($0.f - 50) < 4 && $0.down > 3 } ?? false), (z.gain, z.note as Any)); check("prima e dopo: uguale non è meglio", same.gain == 0 && same.say.contains("uguale")); check("prima e dopo: al contrario è peggio", Proof(b, a)!.gain < -0.5)
    let t = Take(ear: p.ear, z: 1, data: bump, spots: p.speakers + p.subs.map { Pt(x: $0.x, y: $0.y) }); check("misura scaduta se la cassa si sposta", t.holds(p) && !t.holds(q) && Take(ear: p.ear, z: 1, data: bump).holds(q))
}
// Il divano: posti in fila, simmetrici, dentro la stanza; la mossa per tutti non peggiora chi sta peggio.
do {
    let p = Project.start, v = p.places, s = Sim.solve(p)!, now = Score(p, p.curve(s)); check("posti del divano", v.count >= 2 && v.count <= 4 && zip(v, v.dropFirst()).allSatisfy { $0.x < $1.x && abs($0.y - $1.y) < 1e-9 && $1.x - $0.x > 0.45 } && v.allSatisfy { abs($0.y - p.ear.y) < 1e-9 }, v)
    if let r = p.forAll(p.fixes(s), now: now) { check("mossa per tutto il divano", r.after.mean > r.before.mean + 2 && Score(r.fix).exact > now.exact - 1 && !r.fix.buy, (r.before.seats.map(\.points), r.after.seats.map(\.points))) }
}
// La scansione: storta di 37 gradi, coi muri che non si toccano, torna dritta con la TV davanti.
do {
    let W = 4.2, D = 5.6, a = 0.65; func t(_ x: Double, _ y: Double) -> Pt { Pt(x: x * cos(a) - y * sin(a) + 7, y: x * sin(a) + y * cos(a) - 3) }
    func w(_ x: Double, _ y: Double, _ u: Double, _ v: Double) -> Scan.Wall { Scan.Wall(a: t(x, y), b: t(u, v), h: 2.7) }
    let z = Scan(walls: [w(W, 0.05, W - 0.04, D - 0.03), w(0.03, 0, W - 0.05, 0.02), w(0, D, 0.02, 0.06), w(W - 0.03, D, 0.04, D - 0.02)], holes: [Scan.Hole(kind: .finestra, at: t(W, 2), w: 1.2, h: 1.3, z: 0.9), Scan.Hole(kind: .porta, at: t(1, D), w: 0.8, h: 2.1, z: 0)], things: [Scan.Thing(kind: .tv, at: t(2, 0.05), w: 1.2, d: 0.06, h: 0.7, z: 0.9, angle: 0), Scan.Thing(kind: .divano, at: t(2.1, 3.4), w: 2, d: 0.9, h: 0.8, z: 0, angle: 0), Scan.Thing(kind: .libreria, at: t(0.17, 2), w: 0.9, d: 0.32, h: 1.9, z: 0, angle: 0)])
    let r = z.plan()!, b = r.plan.room.bounds, f = { (k: FurnitureKind) in r.plan.room.furniture.first { $0.kind == k }! }
    check("scansione: misure giuste", r.exact && abs(b.x1 - W) < 0.06 && abs(b.y1 - D) < 0.06 && abs(b.x0) < 1e-9 && r.plan.room.poly.count == 4 && hypot(r.plan.room.poly[0].x, r.plan.room.poly[0].y) < 0.06, r.plan.room.poly)
    check("scansione: porte e finestre sul muro giusto", r.plan.room.openings.count == 2 && r.plan.room.openings[0].wall == 1 && abs(r.plan.room.openings[0].s - 2) < 0.08 && r.plan.room.openings[1].wall == 2 && abs(r.plan.room.openings[1].s - (W - 1)) < 0.08, r.plan.room.openings.map { ($0.wall, $0.s) })
    check("scansione: ogni mobile guarda dalla parte giusta", f(.tv).turns == 0 && f(.divano).turns == 2 && f(.libreria).turns == 3 && abs(f(.divano).x - 2.1) < 0.06, r.plan.room.furniture.map { ($0.kind, $0.turns, $0.x, $0.y) })
    var p = Project.start; p.adopt(r.plan); check("scansione: la stanza si calcola", Sim.solve(p).map { Score(p, p.curve($0)).exact.isFinite } == true)
    let el = Scan(walls: [w(0, 0, 5, 0), w(5, 0, 5, 2.5), w(5, 2.5, 3, 2.5), w(3, 2.5, 3, 5), w(3, 5, 0, 5), w(0, 5, 0, 0)]).plan()!; check("scansione: stanza a L", el.exact && el.plan.room.poly.count == 6, el.plan.room.poly); let rotta = Scan(walls: [w(0, 0, 4, 0), w(4, 3, 0, 3)]).plan(); check("scansione: muri mancanti, resta il rettangolo", rotta?.exact == false && rotta?.plan.room.poly.count == 4)
}
// Il disegno sul pavimento vero: gli angoli tornano al loro posto.
do { let a = Pose(Pt(x: 0, y: 0), Pt(x: 4, y: 0), seen: Pt(x: 1, y: 2), Pt(x: 1, y: 6.1))!, c = a.place(Pt(x: 2, y: 1)); check("realtà aumentata: punto sul pavimento", abs(a.drift - 0.1) < 1e-9 && abs(c.x - 0) < 1e-9 && abs(c.y - 4.05) < 1e-9, c) }
// La cartella tra iPhone e iPad: nessuna modifica si perde e niente si cancella da solo.
do {
    typealias C = (String?, String?, String?, Sync); let v: [C] = [("a", "a", nil, .nothing), ("a", nil, nil, .push), (nil, "a", nil, .pull), ("a", "b", "a", .pull), ("b", "a", "a", .push), ("b", "c", "a", .both), ("a", "b", nil, .both), (nil, "a", "a", .nothing), (nil, "b", "a", .pull), ("a", nil, "a", .push)]
    check("cartella condivisa: dieci casi", v.allSatisfy { Sync.decide(here: $0.0, there: $0.1, last: $0.2) == $0.3 })
    var p = Project(); p.done = []; let tutto = Trust.margin(p); p.done = ["stanza", "posto", "casse"]; check("margine: più cose sai, più si stringe", Trust.margin(p) == 3 && tutto == 19, tutto)
}
// Le stanze dove il consiglio sbagliava: peggiorava il voto, metteva una cassa davanti alla porta o il sub in un mobile, o ne ignorava uno molto migliore.
for n in [988, 1986, 2084, 4301, 4415, 5102, 5418, 5932, 5980, 6010, 7348, 7819, 8347, 9026, 9121, 9948] {
    let (p, _) = Stanze.crea(n); let d = Sim.detail; Sim.detail = 0.5; defer { Sim.detail = d }
    guard let s = Sim.solve(p) else { check("stanza \(n): si calcola", false); continue }
    let now = Score(p, p.curve(s)), f = p.fixes(s); guard let q = p.choose(f, now: now) else { continue }
    let v = Score(q).exact, best = f.filter { !$0.buy }.map { Score($0).exact }.max() ?? 0
    check("stanza \(n): la mossa migliora", v > now.exact, "\(q.id) \(now.exact) -> \(v)"); check("stanza \(n): porta libera, niente dentro un mobile", !p.blocksDoor(q.project), q.id); check("stanza \(n): nessuna gratis molto migliore", v >= best - 3.01, "\(q.id) \(v) contro \(best)")
}
// Le manopole scritte nei passi: gli stessi numeri del progetto, tutte in un posto.
do {
    var a = Project(); a.tidy(); var b = a; let wide = b.room.bounds; for i in b.speakers.indices { b.speakers[i].y += 0.2 }; b.speakers[1].x = wide.x0 + wide.x1 - b.speakers[0].x; b.speakers[1].y = b.speakers[0].y; b.filter.gain = -4; b.filter.delay = 6; b.eqOn = true; b.eq = [Band(f: 50, g: -5, q: 3), Band(f: 82, g: -3, q: 4)]
    let s = b.steps(from: a); check("casse: un passo solo per due", s.filter { $0.id.hasPrefix("cass") }.count == 1, s.map(\.id))
    let r = s.first { $0.id == "regola" }?.knobs ?? [], e = s.first { $0.id == "eq" }?.knobs ?? []
    check("sub: volume e ritardo tra le manopole", r.contains { $0.value.contains("4") } && r.contains { $0.value.contains("6") }, r); check("equalizzatore: una manopola per filtro", e.count == 2, e)
    check("nessuna mossa, nessun passo", a.steps(from: a).isEmpty)
}
// L'impianto da comporre: ogni mobile tiene quello che dice, niente si perde cambiandolo, i cavi arrivano dove devono.
do {
    var f = Furniture(kind: .rack, x: 1, y: 1); f.gear = [.vinili, .ampli, .cd, .giradischi]
    for c in Cabinet.allCases { var q = f; let out = q.change(c), left = q.racks.filter { $0 != .vuoto }.count; check("mobile \(c): niente si perde", left + out.count == 4, (q.racks, out)); check("mobile \(c): ogni cosa al suo posto", q.racks.indices.allSatisfy { q.choices($0).contains(q.racks[$0]) }, q.racks); check("mobile \(c): il giradischi ci sta", q.racks.contains(.giradischi)) }
    var a = f; check("rack: giradischi in basso no", !a.swap(3, 0) && a.racks == f.racks); check("rack: due apparecchi si scambiano", a.swap(1, 2) && a.racks == [.vinili, .cd, .ampli, .giradischi], a.racks); var g = f; g.h *= 2; check("rack: più alto, più spazio", g.slots[1].free > f.slots[1].free * 1.9)
    let d = try! JSONDecoder().decode(Furniture.self, from: JSONEncoder().encode({ var q = f; q.change(.largo); return q }())); check("mobile: si salva", d.frame == .largo && d.racks.count == 4)
    var p = Project.start; p.add(.rack); let k = p.room.furniture.lastIndex { $0.kind == .rack }!; p.room.furniture[k].gear = [.vinili, .ampli, .cd, .giradischi]; if let m = Amps.all.first(where: { $0.h > 175 }) { p.pick(m); check("rack: ampli alto non ci sta", p.rackNotes(p.room.furniture[k]).contains { $0.id == 1 && $0.bad }, m.h) }
    if let m = Amps.all.first(where: { $0.h > 95 && $0.h < 160 && $0.w < 500 }) { p.pick(m); check("rack: ampli stretto scalda", p.rackNotes(p.room.furniture[k]).contains { $0.id == 1 && !$0.bad }, m.h) }
    let w = p.wires.map(\.id); check("cavi: giradischi, massa, lettore, casse", Set(["phono", "massa", "cd", "cassa0", "cassa1"]).isSubset(of: Set(w)), w); check("cavi: il sub solo se c'è", w.contains("sub") == !p.subs.isEmpty)
    var e = Project.start; e.room.furniture.removeAll { $0.kind == .rack }; e.bringDeck(); check("giradischi: arriva col suo rack", e.hasDeck && e.rack != nil)
    if let alto = Amps.all.first(where: { $0.h > 180 && $0.h < 230 && $0.w <= 530 && $0.d <= 480 }) { var a = Project.start; a.room.furniture.removeAll { $0.kind == .rack }; a.pick(alto); a.bringDeck(); check("rack nuovo: un ampli alto ci sta da subito", a.rack.map { !a.rackNotes($0).contains { $0.bad } } ?? false) }
}
// Gli apparecchi nuovi: entrano solo dove ci stanno, i cavi fanno il giro giusto, e i dorsi si leggono in ordine.
do {
    for c in Cabinet.allCases { var f = Furniture(kind: .rack, x: 1, y: 1); f.change(c); var p = Project.start; p.room.furniture.removeAll { $0.kind == .rack }; p.room.furniture.append(f); p.amp.model = nil
        for (n, _) in f.slots.enumerated() { for q in f.choices(n) where Gear.more.contains(q) { var r = p; r.put(q, rack: f.id, at: n); check("rack \(c) \(n): \(q) ci sta", !r.rackNotes(r.room.furniture.last!).contains { $0.bad }, r.rackNotes(r.room.furniture.last!)) } } }
    check("gruppi: ogni apparecchio una volta sola", Set(Gear.Group.allCases.flatMap(\.all)).count == Gear.allCases.count - 1 && Gear.Group.allCases.flatMap(\.all).count == Gear.allCases.count - 1)
    var p = Project.start; p.room.furniture.removeAll { $0.kind == .rack }; var f = Furniture(kind: .rack, x: 1, y: 1); f.change(.doppio); f.gear = [.vinili, .phono, .cassette, .giradischi, .nastri, .pre, .finale, .bobine]; p.room.furniture.append(f); if let m = Amps.all.first { p.pick(m) }
    let w = p.wires; func e(_ id: String) -> Wire? { w.first { $0.id == id } }
    check("cavi: il giradischi va nel pre phono", e("phono")?.to == .gear(.phono) && e("massa")?.to == .gear(.phono) && e("linea")?.to == .gear(.pre)); check("cavi: pre, finale, casse", e("pre")?.from == .gear(.pre) && e("pre")?.to == .gear(.finale) && e("cassa0")?.from == .gear(.finale)); check("cavi: la piastra entra nel pre", e("cassette")?.to == .gear(.pre)); check("cavi: nessun doppione", Set(w.map(\.id)).count == w.count, w.map(\.id))
    var u = p; u.put(.vinili, rack: f.id, at: 5); u.put(.phono, rack: f.id, at: 2); check("rack: le raccolte si ripetono, gli apparecchi no", u.room.furniture.last!.racks.filter { $0 == .vinili }.count == 2 && u.room.furniture.last!.racks.filter { $0 == .phono }.count == 1)
    var v = Project.start; v.bringDeck(); check("rack: porta la piastra", v.bring(.cassette) && v.room.furniture.contains { $0.racks.contains(.cassette) }); let d = try! JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p)); check("apparecchi: si salvano", d.room.furniture.last?.racks == f.racks)
    typealias W = Spines.Word
    // Tre dorsi letti di lato, uno col numero di catalogo, e un altro ripiano lontano.
    let l = [W(text: "Quartetto Lago", x: 0.1, y: 0.10, w: 0.12, h: 0.01), W(text: "Notte in cantina", x: 0.25, y: 0.101, w: 0.14, h: 0.01), W(text: "Marea - Onde lunghe", x: 0.1, y: 0.13, w: 0.2, h: 0.01), W(text: "Domenica", x: 0.1, y: 0.16, w: 0.1, h: 0.01), W(text: "SL 7204113", x: 0.24, y: 0.16, w: 0.05, h: 0.01), W(text: "Km 41", x: 0.7, y: 0.10, w: 0.06, h: 0.01), W(text: "-", x: 0.5, y: 0.5, w: 0.01, h: 0.01)]
    let r = Spines.group(l, .none); check("dorsi: quattro, ognuno col suo nome", r.count == 4 && r.contains { $0.artist == "Quartetto Lago" && $0.title == "Notte in cantina" } && r.contains { $0.artist == "Marea" && $0.title == "Onde lunghe" } && r.contains { $0.artist.isEmpty && $0.title == "Domenica" } && r.contains { $0.title == "Km 41" }, r)
    check("dorsi: foto girata a destra", Spines.back([0.1, 0.2, 0.3, 0.05], .right).enumerated().allSatisfy { abs($0.element - [0.2, 0.6, 0.05, 0.3][$0.offset]) < 1e-9 }); check("dorsi: foto girata a sinistra", Spines.back([0.1, 0.2, 0.3, 0.05], .left).enumerated().allSatisfy { abs($0.element - [0.75, 0.1, 0.05, 0.3][$0.offset]) < 1e-9 }); check("dorsi: niente scritte, niente dischi", Spines.group([], .left).isEmpty)
    do { var t = Taccuino(); t.records = [Record(title: "Zeta", artist: "Marea", plays: 1, last: .now), Record(title: "Alfa", artist: "Ambra", plays: 5, last: .distantPast.addingTimeInterval(9)), Record(title: "Però", plays: 0, loved: true, lent: "Un amico"), Record(title: "Nastro", media: .cassetta)]
        check("collezione: cerca senza accenti", t.pick(.vinile, "pero").map(\.title) == ["Però"]); check("collezione: in ordine", t.pick(.vinile, "", .titolo).map(\.title) == ["Alfa", "Però", "Zeta"] && t.pick(.vinile, "", .artista).map(\.title) == ["Alfa", "Zeta", "Però"] && t.pick(.vinile, "", .ascoltati).first?.title == "Alfa" && t.pick(.vinile).first?.title == "Però"); check("collezione: preferiti", t.pick(.vinile, "", .nuovi, loved: true).count == 1)
        check("collezione: la sorpresa non è in prestito", stride(from: 0.0, to: 1, by: 0.01).allSatisfy { let r = t.surprise(.vinile, roll: $0); return r != nil && r?.lent == nil }); check("collezione: l'elenco li ha tutti", t.records.allSatisfy { t.list.contains($0.title) }); let id = t.records[0].id; t.play(id, with: [], tubes: false); check("diario: un ascolto", t.diary.map(\.record) == [id])
        check("collezione: si salva", (try? JSONDecoder().decode(Taccuino.self, from: JSONEncoder().encode(t))) == t) }
    do { var f = Furniture(kind: .rack, x: 0, y: 0); f.gear = [.ampli, .piantina, .corrente, .giradischi]; check("accendere: ordine", f.sleepers == [.corrente, .giradischi, .ampli], f.sleepers); check("accendere: ampli troppo presto", f.early(.ampli, [.corrente]) && !f.early(.ampli, [.corrente, .cd, .giradischi]) && !f.early(.cd, [])) }
    do { var p = Project.start; p.bringDeck(); if let f = p.rack { let l = p.pluggable(f); check("cavi: tutti hanno una presa", !l.isEmpty && l.allSatisfy { w in p.goal(w, f).map { f.racks.contains($0.gear) } ?? false }) } }
    do { var e = Ear(); let fs = 48000.0; for _ in 0..<12 { e.hear((0..<2048).map { Float(0.2 * sin(2 * .pi * 1000 * Double($0) / fs)) }, fs) }; let k = e.bands.indices.max { e.bands[$0] < e.bands[$1] }!; check("orecchio: 1 kHz al suo posto", abs(log2(Ear.freq(k) / 1000)) < 0.25 && e.level > 0.9 && e.bands[0] < 0.4, "\(k) \(e.level) \(e.bands[0])"); for _ in 0..<60 { e.hear([Float](repeating: 0, count: 2048), fs) }; check("orecchio: silenzio fermo", e.level < 0.02 && e.bands.max()! < 0.02) }
    do { var t = Taccuino(); check("traguardi: da vuoto nessuno", !t.goals.contains(where: \.done)); t.records = [Record(title: "A", plays: 1)]; check("traguardi: il primo disco", t.goals.filter(\.done).map(\.id) == ["primo"]) }
    do { var f = Furniture(kind: .rack, x: 0, y: 0); f.tones = ["pre": 2]; check("colori: si salvano", (try? JSONDecoder().decode(Furniture.self, from: JSONEncoder().encode(f)))?.tone(.pre) == 2 && f.tone(.dac) == 1) }
    var t = Taccuino(); t.records = [Record(title: "Uno", media: .cassetta)]; t.play(t.records[0].id, with: [GearPiece(kind: .giradischi, name: "X")], tubes: false); check("cassetta: niente polvere né ore di puntina", t.records[0].plays == 1 && t.records[0].dusty == 0 && t.playing == nil && t.on == t.records[0].id && t.cards.isEmpty)
}
// I sogni: il vero resta intatto, si torna indietro uguali, la lista è solo quello che manca.
do {
    let p = Project.start; var q = p; q.dream(true); check("sogno: parte da quello che hai", q.pieces == p.pieces && q.wishes.isEmpty); q.speaker = Catalog.base[1]; q.bringDeck(); q.deck = "sl1200"; q.tidy()
    check("sogno: la lista", Set(q.wishes.map(\.kind)).isSuperset(of: [.casse, .giradischi]), q.wishes); let list = q.wishes; q.dream(false); check("sogno: il tuo torna com'era", q.speaker == p.speaker && q.speakers == p.speakers && q.subs == p.subs && q.room.furniture.filter { $0.kind == .rack } == p.room.furniture.filter { $0.kind == .rack }); check("sogno: la lista non cambia guardando il tuo", q.wishes == list)
    check("sogno: prova un pezzo solo", q.trying(.casse).map { $0.speaker == Catalog.base[1] && $0.amp == p.amp } == true); let v = q.worth(); check("sogno: ogni guadagno è un numero", v.allSatisfy { $0.gain.isFinite }, v)
    q.dream(true); q.room.poly = [Pt(x: 0, y: 0), Pt(x: 6, y: 0), Pt(x: 6, y: 5), Pt(x: 0, y: 5)]; q.tidy(); q.dream(false); check("sogno: stanza cambiata, tutto resta dentro", q.speakers.allSatisfy { $0.x > 0 && $0.x < 6 && $0.y > 0 && $0.y < 5 } && Sim.solve(q) != nil)
    let s = try! JSONDecoder().decode(Project.self, from: JSONEncoder().encode(q)); check("sogno: si salva", s.other == q.other)
    var c = Project.start; c.copy([.casse, .giradischi], from: Impianto(Ready.valvole.project)); check("esplora: copia solo quello scelto", c.dreaming == true && c.speaker.name == Ready.valvole.project.speaker.name && c.hasDeck && c.amp == p.amp)
}
for r in Ready.allCases { let p = r.project; check("pronto \(r): si calcola", Sim.solve(p) != nil); check("pronto \(r): niente si tocca", p.items.allSatisfy { i in p.position(i).map { !p.collides(i, $0.x, $0.y) } ?? true }); check("pronto \(r): il rack va bene", p.room.furniture.filter { $0.kind == .rack }.flatMap { p.rackNotes($0) }.isEmpty); check("pronto \(r): casse e ampli veri", !p.speaker.brand.isEmpty && p.amp.model != nil) }
// Le stanze da capire suonano davvero come si dice.
do {
    func echo(_ r: Ready) -> Double { r.project.room.reverb }; let a = echo(.anecoica), b = echo(.riverberante), n = echo(.normata), m = echo(.monolocale); check("stanze: l'anecoica quasi non ha eco", a < 0.15, a) /* con pareti che trattengono il 95% la formula non scende sotto 0,137; una vera sta ancora più giù */; check("stanze: la riverberante ne ha per secondi", b > 2, b)
    // ITU-R BS.1116: 0,25 per la radice cubica del volume diviso 100, con 5 centesimi di gioco.
    let want = 0.25 * pow(Ready.normata.project.room.volume / 100, 1.0 / 3); check("stanze: la sala da laboratorio sta nella norma", abs(n - want) < 0.05, [n, want]); check("stanze: il monolocale è una casa normale", m > 0.2 && m < 0.8, m)
    check("stanze: negozio più asciutto di casa, loft più lungo", echo(.negozio) < m && echo(.loft) > m, [echo(.negozio), m, echo(.loft)]); check("stanze: ognuna ha il suo nome", Set(Ready.allCases.map(\.name)).count == Ready.allCases.count); for r in Ready.allCases { let p = r.project; check("stanze \(r): casse davanti, senza errori di posto", p.wrong == nil, p.wrong as Any) }
}
// I giochi: la mossa giusta la decide il motore, non noi.
do {
    // Ogni stanza ha un impianto suo, e i pezzi modellati ci sono davvero: se manca un nome non si ripiega in silenzio su un altro.
    let sets = Ready.allCases.map { ("\($0)", $0.project) } + Decade.allCases.map { ("\($0)", $0.project) }, games = Caso.allCases.map { ("\($0)", $0.project) }
    check("venti stanze, venti casse diverse", Set(sets.map { $0.1.speaker.full }).count == sets.count, sets.count); check("venti stanze, venti ampli diversi", Set(sets.compactMap { $0.1.amp.model?.full }).count == sets.count); check("cinque difetti, cinque impianti", Set(games.map { $0.1.speaker.full }).count == 5 && Set(games.compactMap { $0.1.amp.model?.full }).count == 5)
    for (n, p) in sets + games { for q in Set(p.room.furniture.compactMap(\.made)) where q.hasPrefix("sc_") { check("\(n): il pezzo \(q) esiste", FileManager.default.fileExists(atPath: "App/Scena/\(q).cassa") && FileManager.default.fileExists(atPath: "App/Scena/c_\(q).webp")) } }
    for c in Caso.allCases { let m = c.marks; check("difetto \(c): la mossa giusta rende almeno 6 punti", m.then[0] - m.now >= 6, m); check("difetto \(c): le altre no", m.then.dropFirst().allSatisfy { $0 - m.now <= 2 }, m); check("difetto \(c): ordine completo", Set(c.order) == [0, 1, 2]) }
    for w in Cliente.allCases { let b = Spesa.best(w); check("budget \(w): una spesa giusta c'è", b.map { $0.0.sum <= 500 && $0.0.missing == nil } == true, b?.0.sum as Any) }
    var s = Spesa(who: .dischi); check("budget: senza casse non parte", s.missing != nil); s.toggle(.find("Stage A130")); s.toggle(.find("piatto")); check("budget: casse passive vogliono l'ampli", s.missing != nil); s.toggle(.find("A-S201")); check("budget: troppo", s.sum == 605 && s.missing != nil); s.toggle(.find("R1280DB")); check("budget: una coppia per volta, e l'ampli è di troppo", s.items.filter { $0.kind == .casse }.count == 1 && s.missing == nil && s.waste != nil)
    check("budget: ogni pezzo esiste nel catalogo", Merce.all.allSatisfy { m in m.kind == .casse ? Catalog.speakers.contains { $0.name == m.id } : m.kind == .ampli ? Amps.all.contains { $0.name == m.id } : true })
    for d in Decade.allCases { let p = d.project; check("museo \(d): in ordine e niente si tocca", p.wrong == nil && p.room.furniture.filter { $0.kind == .rack }.flatMap { p.rackNotes($0) }.isEmpty && p.items.allSatisfy { i in p.position(i).map { !p.collides(i, $0.x, $0.y) } ?? true } && p.amp.model != nil) }
}
// La cura: le ore salgono coi dischi e avvisano al momento giusto.
do {
    let g = GearPiece(kind: .giradischi, name: "X"), a = GearPiece(kind: .ampli, name: "Y"); var t = Taccuino(); t.records = [Record(title: "Uno")]; let id = t.records[0].id
    for _ in 0..<30 { t.play(id, with: [g, a], tubes: false) }; check("cura: trenta dischi, venti ore", abs(t.card(g).hours - 20) < 1e-9 && t.card(a).hours == 0, t.card(g).hours); check("cura: disco da pulire", Set(t.dues([g, a], tubes: false).map(\.kind)) == [.lavaggio, .pulizia]); t.wash(id); t.cards[g.id]?.strokes = nil; check("cura: pulito", t.dues([g, a], tubes: false).isEmpty)
    t.cards[g.id]?.hours = 275; check("cura: puntina quasi finita", t.dues([g], tubes: false).first.map { $0.kind == .puntina && !$0.now } == true); t.cards[g.id]?.hours = 301; check("cura: puntina finita", t.dues([g], tubes: false).first?.now == true); t.cards[g.id]?.tip = .microlineare; check("cura: punta che dura di più", t.dues([g], tubes: false).isEmpty)
    t.cards[a.id] = { var c = Passport(); c.hours = 1900; c.warranty = .now.addingTimeInterval(5 * 86400); return c }(); check("cura: valvole e garanzia", Set(t.dues([a], tubes: true).map(\.kind)) == [.valvole, .garanzia]); t.prices[g.id] = 900; let b = t.bill([g, a]); check("conto: somma e prezzi mancanti", b.sum == 900 && b.blank == 1)
    check("taccuino: si salva", (try? JSONDecoder().decode(Taccuino.self, from: JSONEncoder().encode(t))) == t); check("taccuino: file vecchio o vuoto", (try? JSONDecoder().decode(Taccuino.self, from: Data("{}".utf8))) == Taccuino())
}
// Ogni giorno: il disco di oggi, i ricordi, la sfida, il mese, l'ora vera, il cavo, i pannelli.
do {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Rome")!; let t = cal.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 15))!, day = 86400.0
    var b = Taccuino(); check("oggi: senza dischi niente", b.daily(at: t, cal) == nil && b.weekly(at: t, cal) == nil && b.recap(at: t, cal) == nil && b.memory(at: t, cal) == nil && b.sprout(at: t, cal) == 0 && b.quiz(3) == nil)
    b.records = (0..<8).map { Record(title: "D\($0)", artist: "A\($0 % 4)", cover: "c\($0)", added: t.addingTimeInterval(-400 * day)) }; b.records[3].lent = "Un amico"
    let d = b.daily(at: t, cal); check("oggi: c'è un disco", d != nil); if let d { b.play(d.id, with: [], tubes: false, at: t) }; check("oggi: resta lo stesso dopo averlo ascoltato", b.daily(at: t.addingTimeInterval(3600), cal)?.id == d?.id)
    let week = (0..<30).compactMap { b.daily(at: t.addingTimeInterval(Double($0) * day), cal) }; check("oggi: cambia ogni giorno", zip(week, week.dropFirst()).allSatisfy { $0.id != $1.id }); check("oggi: mai uno in prestito", week.allSatisfy { $0.lent == nil })
    b.diary = []; b.play(b.records[1].id, with: [], tubes: false, at: cal.date(byAdding: .year, value: -1, to: t)!); check("ricordi: un anno fa", b.memory(at: t, cal)?.record.id == b.records[1].id); check("ricordi: niente se non è il periodo", b.memory(at: t.addingTimeInterval(20 * day), cal) == nil)
    let kinds = Set((0..<20).compactMap { b.weekly(at: t.addingTimeInterval(Double($0) * 7 * day), cal)?.id }); check("sfida: cambia", kinds.count >= 3, kinds); let g0 = b.weekly(at: t, cal); check("sfida: la stessa per tutta la settimana", b.weekly(at: t.addingTimeInterval(2 * day), cal)?.id == g0?.id)
    for k in 0..<20 { var c = b; let w = t.addingTimeInterval(Double(k) * 7 * day), s = cal.dateInterval(of: .weekOfYear, for: w)!.start; for i in 0..<7 { c.play(c.records[i].id, with: [], tubes: false, at: s.addingTimeInterval(Double(i) * day * 0.9 + 3600)) }; if let g = c.weekly(at: s.addingTimeInterval(6.9 * day), cal) { check("sfida: si può finire, \(k)", g.done, g) } }
    b.diary = []; for i in 0..<7 { b.play(b.records[i % 2].id, with: [], tubes: false, at: t.addingTimeInterval(-Double(i) * day)) }; check("piantina: cresce", b.sprout(at: t, cal) == 3); let r = b.recap(at: t, cal); check("mese: conta giusto", r?.plays == 7 && r?.days == 7 && r?.top?.id == b.records[0].id && r?.times == 4 && abs((r?.hours ?? 0) - 7 * 40 / 60) < 1e-9, r as Any)
    check("mese: i primi giorni racconta quello finito", b.recap(at: cal.date(from: DateComponents(year: 2026, month: 6, day: 3))!, cal)?.month == r?.month)
    check("indovina: quattro nomi diversi, uno giusto", (1...200).allSatisfy { s in guard let q = b.quiz(UInt64(s)) else { return false }; return Set(q.options.map(\.name)).count == 4 && q.options.contains { $0.id == q.answer.id } && (0...1).contains(q.x) && (0...1).contains(q.y) }); check("indovina: cambia posto", Set((1...60).compactMap { s in b.quiz(UInt64(s)).flatMap { q in q.options.firstIndex { $0.id == q.answer.id } } }).count == 4)
    let rome = TimeZone(identifier: "Europe/Rome")!, jun = cal.date(from: DateComponents(year: 2026, month: 6, day: 21, hour: 12))!, dec = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!, a = Sun.hours(jun, rome), z = Sun.hours(dec, rome)
    // A Roma il 21 giugno il sole tramonta verso le 20:49, il 21 dicembre verso le 16:43.
    check("sole: giugno", abs(a.set - 20.8) < 0.6 && abs(a.rise - 5.6) < 0.6, a); check("sole: dicembre", abs(z.set - 16.7) < 0.6 && abs(z.rise - 7.57) < 0.6, z); check("sole: di notte è sera", Sun.sky(cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 22))!, rome) == .sera && Sun.sky(jun, rome) == .giorno)
    check("cavo: corto", Lead(3, 8).mm == 1.5 && Lead(3, 8).enough); check("cavo: lungo su 4 ohm", Lead(15, 4).mm == 4 && Lead(15, 4).loss < 0.45, Lead(15, 4)); check("cavo: troppo lungo lo dice", !Lead(200, 4).enough)
    let pad = AcousticPanel(kind: .spesso, wall: 0).recipe!; check("fai da te: due lastre per 10 cm", abs(pad.slabs - 2) < 1e-9 && abs(pad.wood - 3.52) < 1e-9, pad); check("fai da te: i difficili no", AcousticPanel(kind: .diffusore, wall: 0).recipe == nil)
    var p = Project.start; let was = p.room.reverb; p.addReflections(); check("fai da te: meno eco", p.room.recipes.count == p.room.panels.count + p.room.clouds.count && p.room.reverb < was && abs(p.room.bare.reverb - was) < 1e-9)
    p.mood = Mood(sky: .giorno, strip: nil, live: true, out: .neve); check("atmosfera: si salva", (try? JSONDecoder().decode(Project.self, from: JSONEncoder().encode(p)))?.mood == p.mood)
}
// I consigli partono da un processo di sistema, che ha solo mezzo mega di memoria di lavoro: se non hanno il loro spazio qui il programma si chiude.
do {
    var p = Project.start; p.move(.speaker(0), to: p.drop(.speaker(0), at: Pt(x: 0.9, y: 2.2))); p.tidy(); let q = p, done = DispatchSemaphore(value: 0); var n = 0
    let t = Thread { if let s = Sim.solve(q) { n = q.fixes(s).count }; done.signal() }; t.stackSize = 256 * 1024; t.start(); done.wait(); check("consigli: bastano 256 KB a chi li chiede", n > 0, n)
    let l = NSLock(); var seen: [Int] = []; Deep.each(37) { k in l.lock(); seen.append(k); l.unlock() }; check("lavori insieme: tutti e una volta sola", seen.sorted() == Array(0..<37)); check("lavori: uno dentro l'altro", Deep.run { Deep.inside && Deep.run { 7 } == 7 } && !Deep.inside)
}
// Il sub non sta dentro una trappola e il woofer guarda la stanza, in ogni angolo e con ogni misura.
do {
    var inside = 0, wrong = 0, traps = 0, moved = 0
    for c in 0..<4 { for kind in [PanelKind.trappola, .tubo] {
        var p = Project.start; p.room.furniture = []; p.room.openings = []; let b = p.room.bounds, x = c == 0 || c == 3 ? b.x0 + 0.3 : b.x1 - 0.3, y = c < 2 ? b.y0 + 0.3 : b.y1 - 0.3; p.subs = [Sub(x: x, y: y)]
        for i in p.room.poly.indices { p.room.panels.append(AcousticPanel(kind: kind, wall: i)) }; p.tidy(); let s = p.subs[0], h = p.half(.sub(0)); if p.room.panels.contains(where: { p.trapped($0, s.x, s.y, h.0, h.1) }) { inside += 1 }
        let fx = [0.0, 1, 0, -1][s.turns], fy = [1.0, 0, -1, 0][s.turns]; if !p.room.contains(s.x + fx * 1.2, s.y + fy * 1.2) { wrong += 1 }; if hypot(s.x - x, s.y - y) > 0.05 { moved += 1 }
        var q = Project.start; q.room.furniture = []; q.room.openings = []; q.subs = [Sub(x: x, y: y)]; q.tidy(); let at = q.subs[0]; q.addTraps(); traps += q.room.panels.count; let g = q.half(.sub(0)); if q.room.panels.contains(where: { q.trapped($0, at.x, at.y, g.0, g.1) }) { inside += 1 }; q.tidy(); if hypot(q.subs[0].x - at.x, q.subs[0].y - at.y) > 0.01 { wrong += 1 }
    } }
    check("sub: mai dentro una trappola", inside == 0 && moved > 0, (inside, moved)); check("sub: il woofer guarda la stanza", wrong == 0, wrong); check("trappole: negli altri angoli ci sono", traps >= 16, traps)
    var p = Project.start; p.subs = [Sub(x: 0.4, y: 0.4)]; p.tidy(); p.subs[0].turns = 2; p.subs[0].hand = true; p.tidy(); check("sub: girato da te resta così", p.subs[0].turns == 2)
}
do {
    check("apparecchi veri: nomi diversi", Set(Unit.all.map(\.id)).count == Unit.all.count, 0)
    for u in Unit.all {
        check("vero \(u.id): misure credibili", u.w >= 100 && u.w <= 490 && u.h >= 30 && u.h <= 180 && u.d >= 60 && u.d <= 450, (u.w, u.h, u.d))
        var p = Project.start; p.add(.rack); if let k = p.room.furniture.lastIndex(where: { $0.kind == .rack }) { p.room.furniture[k].gear = Array(repeating: .vuoto, count: p.room.furniture[k].slots.count) }; p.choose(u, for: u.gear); p.bring(u.gear); let b = p.bulk(u.gear); check("vero \(u.id): il rack usa le sue misure", abs(b.w * 1000 - u.w) < 0.01 && abs(b.h * 1000 - u.h) < 0.01, b.w)
        if let f = p.room.furniture.first(where: { $0.racks.contains(u.gear) }), let n = f.racks.firstIndex(of: u.gear) { check("vero \(u.id): ci sta", !p.rackNotes(f).contains { $0.id == n && $0.bad }, f.racks.count); check("vero \(u.id): non esce dal ripiano", p.forward(u.gear, in: f) + b.d / 2 <= f.d / 2 + 0.001, p.forward(u.gear, in: f)); check("vero \(u.id): colore che esiste", u.tones.isEmpty || u.tones.contains(p.tone(u.gear, in: f)), 0) } else { check("vero \(u.id): finisce nel rack", false, 0) }
        let back = (try? JSONEncoder().encode(p)).flatMap { try? JSONDecoder().decode(Project.self, from: $0) }; check("vero \(u.id): si salva", back?.unit(u.gear) == u, 0)
        var c = Project.start; c.copy([.giradischi], from: Impianto(p)); check("vero \(u.id): entra nel tuo impianto", Impianto(p).units == p.units, 0)
        p.choose(nil, for: u.gear); check("vero \(u.id): si toglie", p.unit(u.gear) == nil && p.units == nil, 0)
    }
    do { // un ampli per cassa
        var q = Project.start; let duo = Amps.all.first { $0.mono }!, one = Amps.all.first { $0.name == "A-S501" }!, av = Amps.all.first { $0.kind == .av }!
        q.pick(duo); check("due mono: sono due da soli", q.twin && q.ampBox != nil && q.twinBox != nil); if let a = q.ampBox, let b = q.twinBox { check("due mono: non uno dentro l'altro", hypot(a.p.x - b.p.x, a.p.y - b.p.y) > duo.w / 1000 || abs(a.z - b.z) > duo.h / 1000, [a.p, b.p]) }
        q.pick(one); check("cambio ampli: torna uno solo", !q.twin && q.twinBox == nil); q.setTwin(true); check("uno per cassa", q.twin && q.twinBox != nil && q.cable(1) != nil); q.pick(av); check("un sintoampli non va in coppia", !q.twin)
        var f = Furniture(kind: .rack, x: 2, y: 0.4); f.w = 1.6; f.d = 0.45; f.h = 0.77; f.made = "su_prova"; f.spots = [-0.52, 0, 0.52].map { Slot(x: $0, y: 0.77, free: 9, w: 0.52) } + [Slot(x: 0, y: 0.4, free: 0.34, w: 0.36)]; f.gear = [.ampli, .pre, .vuoto, .vuoto]
        q = .start; q.room.furniture.removeAll { $0.kind == .mobileTV }; q.room.furniture.append(f); q.pick(duo); let g = q.room.furniture.last!
        var z = Project.start; z.power(.ampli, false); check("spento: resta spento", !z.isOn(.ampli) && z.isOn(.cd) && (try? JSONDecoder().decode(Project.self, from: JSONEncoder().encode(z)))?.isOn(.ampli) == false); z.power(.ampli, true); check("riacceso: niente da ricordare", z.off == nil)
        check("mobile su misura: i due finali ai lati", g.racks == [.ampli, .pre, .gemello, .vuoto], g.racks); check("mobile su misura: si rilegge uguale", (try? JSONDecoder().decode(Furniture.self, from: JSONEncoder().encode(g))) == g)
        check("due ampli: un cavo per ampli e una cassa per uno", q.wires.contains { $0.id == "pre" && $0.to == .gear(.ampli) } && q.wires.contains { $0.id == "pre2" && $0.to == .gear(.gemello) } && q.wires.contains { $0.id == "cassa1" && $0.from == .gear(.gemello) })
        check("due ampli: collegati bene suonano", q.faults(g, q.wired(g)).isEmpty, q.faults(g, q.wired(g)).map(\.title)); check("due ampli: manca niente", q.missing == nil, q.missing ?? "")
        for n in 0..<8 { if let z = q.puzzle(g, n) { check("due ampli: la sfida ha un errore", !q.faults(g, z.placed).isEmpty) } }
        q.pick(one); check("rack: cambiando resta un ampli solo", !q.room.furniture.last!.racks.contains(.gemello)); q.room.furniture[q.room.furniture.count - 1].gear = [.ampli, .vuoto, .vuoto, .vuoto]; q.pick(Amps.all.first { $0.kind == .finale }!); check("un finale chiede il pre", q.missing != nil)
    }
    do { var m = Project.start; m.pick(Amps.all.first { $0.name.hasPrefix("Classic 120") } ?? Amps.all[0]); m.amp.place = "mobile"; check("ampli già nel mobile: non se ne disegna un secondo", m.ampBox == nil && m.ampHost == nil && m.ampFloor == nil && (m.cable(0) ?? 0) > 1, 0); m.pick(Amps.all[0]); check("ampli già nel mobile: cambiando modello torna", m.ampBox != nil, 0) }
    do { // casse e ampli dentro il file di una stanza
        let n = Catalog.speakers.count, k = Amps.all.count; var m = Catalog.first; m.brand = "Prova"; m.name = "Ospite 1"; var a = Amps.built[0]; a.brand = "Prova"; a.name = "Ampli 1"; var g = Guests(); g.take([m], [a]); Guests.now = g
        check("ospiti: entrano nel catalogo", Catalog.speakers.count == n + 1 && Amps.all.count == k + 1 && Catalog.all.contains { $0.id == m.id }, Catalog.speakers.count); m.h += 10; g.take([m], [a]); check("ospiti: si aggiornano senza doppioni", g.speakers == [m] && g.amps.count == 1, g.speakers.count)
        let was = g; var bad = m; bad.name = "Enorme"; bad.h = 90000; g.take([Catalog.first, bad], [Amps.built[0]]); check("ospiti: il catalogo non si tocca, le misure assurde non entrano", g == was, g.speakers.count)
        var s = m; s.form = "u"; s.name = "Sub ospite"; g.take([s], []); Guests.now = g; check("ospiti: un sub sta tra i sub", Catalog.subs.contains { $0.id == s.id } && !Catalog.speakers.contains { $0.id == s.id }, 0); Guests.now = Guests(); check("ospiti: via loro tutto come prima", Catalog.speakers.count == n && Amps.all.count == k, 0)
        var p = Project.start; if let q = Catalog.built.first(where: { $0.name == "La Scala AL5" }), let b = Amps.built.first(where: { $0.name.hasPrefix("Classic 120") }) { p.speaker = q; p.speaker.brand = Guests.mark + q.brand; p.pick(b); p.amp.model?.brand = Guests.mark + b.brand; p.adopt(); check("ospiti: quando il catalogo ha il modello si usa il suo", p.speaker == q && p.amp.model == b && p.ampInside, p.speaker.id); p.speakers = [Pt(x: 1.4, y: 0.42), Pt(x: 3.2, y: 0.42)]; var r = p; r.speaker.look = nil; check("fatte per il muro: lì non perdono punti", p.cramped < 0.05 && r.cramped > 0.2, (p.cramped, r.cramped)); check("casse: la tromba dei medi conta", q.waysPoints == 100, q.waysPoints) } else { check("ospiti: modelli nel catalogo", false, 0) }
    }
    var w = Project.start; w.units = ["dac": "cd6007", "cd": "boh"]; check("vero: un modello sbagliato non conta", w.unit(.dac) == nil && w.unit(.cd) == nil, 0)
}
// Il voto: una stanza vuota o quasi quadrata non può sembrare a posto, e quello che toglie punti torna con il totale.
do {
    func stanza(_ w: Double, _ l: Double, vuota: Bool = false) -> Project { var p = Project.fresh; p.ask = nil; p.resize(w, l, 2.7); if vuota { p.room.furniture = [] }; p.tidy(); return p }
    let a = stanza(4, 4), v = stanza(4, 4, vuota: true), n = stanza(3.9, 4), k = [a, v, n].map { p in Score(p, p.curve(Sim.solve(p)!)) }
    check("4x4 vuota: da sistemare", k[1].total < 40 && k[1].total < k[0].total - 10, k.map(\.total)); check("3,90x4 di partenza non è a posto", k[2].total < 65, k[2].total)
    // Nessuna regola sulla forma: deve venire fuori dal calcolo dei modi.
    let q4 = a.room.modal!, r58 = stanza(4.2, 5.8).room.modal!, doppia = stanza(2.7, 5.4).room.modal!; var smorzata = a; smorzata.addTraps(); smorzata.addReflections()
    check("4x4: i modi si ammucchiano da soli", q4.spread > r58.spread + 0.5 && abs(q4.peak - 42.9) < 1.5 && q4.axes == [0, 1], (q4, r58)); check("lunga il doppio: peggio ancora", doppia.spread > r58.spread + 0.8, doppia.spread); check("le trappole smorzano i modi", smorzata.room.modal!.spread < q4.spread - 0.2, smorzata.room.modal!.spread)
    // Le trappole non lavorano uguale su ogni nota: a 43 Hz la coda dura di più che a 100, e senza trappole il conto resta quello di prima.
    do { let t = smorzata.room.fades, u = a.room.fades; check("trappole: meno efficaci in basso", t(43) > t(100) * 1.15 && t(43) < a.room.rumble && u(43) == a.room.rumble, (t(43), t(100))) }
    // Un soffitto a quadrotti si può dire, e cambia il conto.
    do { var p = Project.fresh; p.ask = nil; let e = p.room.reverb; if let q = p.queries.first(where: { $0.id == "soffitto" }) { q.answers[2].set(&p) }; check("soffitto a quadrotti", p.room.top == .quadrotti && p.room.reverb < e * 0.8, (e, p.room.reverb)) }
    // Tutti i materiali precisi si leggono, e cambiano il conto solo della loro superficie.
    do { check("materiali letti", Stuffs.all.count > 400 && Stuffs.table.count == Stuffs.all.count, Stuffs.all.count); check("materiali con una famiglia", Stuffs.all.allSatisfy { $0.group == "a" || $0.mat != nil })
        var p = Project.fresh; let e = p.room.reverb; p.room.set(.top, Stuffs.all.first { $0.group == "s" && $0.family == "quadrotti" }); check("materiale preciso", p.room.stuff(.top) != nil && p.room.reverb < e * 0.9); p.room.top = .muro; check("cambi famiglia, torna normale", p.room.stuff(.top) == nil && abs(p.room.reverb - e) < 1e-9)
        p.room.set(.wall(1), Stuffs.all.first { $0.group == "m" && $0.family == "gesso" }); check("muro preciso", p.room.stuff(.wall(1)) != nil && p.room.stuff(.wall(0)) == nil); p.reshape(.elle); check("cambi pianta, muri da ridire", p.room.stuff(.wall(1)) == nil); p.resize(5, 6, 2.7); check("la L resta a L", p.room.poly.count == 6 && abs(p.room.bounds.x1 - 5) < 0.01) }
    check("i punti tolti tornano", k.allSatisfy { s in let r = s.losses.reduce(0) { $0 + $1.points }; return abs(100 - s.exact - r) < 3 && s.losses.allSatisfy { !$0.part.say.isEmpty && !$0.part.todo.isEmpty } }, k.map { $0.losses.map(\.points) })
    // Bassi irregolari: anche con tutto il resto perfetto il voto non arriva a "Quasi al meglio".
    var s = k[2]; for i in s.parts.indices { s.parts[i].points = s.parts[i].id == "regolari" ? 70 : 100 }; check("un difetto serio mette un tetto", s.total < 82 && s.total > 65, s.total)
    let ondeggia = Sim.freqs.map { f in f < 45 ? -20.0 : 8 * sin(log2(f) * 9) }, piatta = Sim.freqs.map { f in f < 45 ? -20.0 : 0.0 }; check("bassi irregolari pesano", Score.bass(ondeggia, Audio.flatness(ondeggia)) < 75 && Score.bass(piatta, Audio.flatness(piatta)) > 85, (Score.bass(ondeggia, Audio.flatness(ondeggia)), Score.bass(piatta, Audio.flatness(piatta))))
}

// Stanze di riferimento: il voto deve metterle nell'ordine in cui suonano davvero. Stesse casse, stesso triangolo.
do {
    func F(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int = 0, _ w: Double? = nil, _ d: Double? = nil, _ h: Double? = nil, mm: Double? = nil) -> Furniture { var f = Furniture(kind: k, x: x, y: y, turns: t); if let w { f.w = w }; if let d { f.d = d }; if let h { f.h = h }; f.thick = mm; return f }
    /// Triangolo con lati uguali centrato: casse a `back` dal muro davanti.
    func base(_ w: Double, _ l: Double, _ h: Double, _ wall: Mat, _ top: Mat, _ floor: Mat, back: Double = 0.7, side: Double = 2.0) -> Project {
        var p = Project.fresh; p.ask = nil; var r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: l), Pt(x: 0, y: l)]; r.ceiling.high = h; r.walls = Array(repeating: wall, count: 4); r.top = top; r.floor = floor; r.furniture = []; r.openings = []
        p.room = r; p.speakers = [Pt(x: w / 2 - side / 2, y: back), Pt(x: w / 2 + side / 2, y: back)]; p.speakerZ = 1.0; p.ear = Pt(x: w / 2, y: back + side * 0.9); p.earZ = 1.05; p.subs = []
        // La distanza è quella del frontale, da dove esce il suono: la stanza di prova resta la stessa anche con una cassa più profonda.
        for n in p.speakers.indices { let b = p.bassPoint(n).at, s = p.speakers[n]; p.speakers[n] = Pt(x: 2 * s.x - b.x, y: 2 * s.y - b.y) }; return p
    }
    func win(_ c: Curtain?) -> Opening { var o = Opening(); o.kind = .finestra; o.wall = 1; o.s = 2; o.w = 1.6; o.h = 1.4; o.z = 0.8; o.curtain = c; o.drawn = c != nil; return o }
    /// Salotto normale: divano sotto chi ascolta, tappeto, mobile.
    func casa(_ p: Project, _ mm: Double = 12) -> Project { var p = p; let w = p.room.bounds.x1; p.room.furniture = [F(.divano, w / 2, p.ear.y + 0.15, 2, 2.0, 0.95, 0.8), F(.tappeto, w / 2, p.ear.y - 1.0, 0, 2.4, 1.7, 0.02, mm: mm), F(.mobileTV, w / 2, 0.25, 0, 1.4, 0.4, 0.5)]; return p }
    func curata(_ p: Project) -> Project { var p = casa(p, 20); let l = p.room.bounds.y1; p.room.furniture += [F(.libreria, p.room.bounds.x1 / 2, l - 0.2, 2, 2.0, 0.35, 2.1)]; p.room.openings = [win(.pesante)]; p.addReflections(); p.addTraps(); return p }
    func voto(_ p: Project) -> Int { Score(p, p.curve(Sim.solve(p)!)).total }
    func buia(_ w: Double, _ l: Double) -> Project { base(w, l, 2.7, .mattone, .muro, .parquet) }
    var angoli = base(4.2, 5.8, 2.7, .mattone, .muro, .parquet); angoli.speakers = [Pt(x: 0.25, y: 0.25), Pt(x: 3.95, y: 0.25)]; angoli.ear = Pt(x: 2.1, y: 5.3); angoli.room.furniture = [F(.divano, 2.1, 5.35, 2, 2.0, 0.9, 0.8), F(.tappeto, 2.1, 3, 0, 2.4, 1.7, 0.02), F(.libreria, 0.2, 3, 1, 2.0, 0.35, 2.1)]; angoli.room.openings = [win(.media)]
    let curato = voto(curata(base(4.2, 5.8, 2.7, .mattone, .muro, .parquet, back: 0.8, side: 2.1))), storto = voto(angoli), vuota = voto(base(4, 4, 2.7, .mattone, .muro, .piastrelle)), cubo = voto(base(3, 3, 3, .mattone, .muro, .piastrelle, side: 1.6)), quadra = voto(casa(buia(4, 4))), lunga = voto(casa(buia(3.55, 4.5))), quadraOk = voto(curata(buia(4, 4))), lungaOk = voto(curata(buia(3.55, 4.5)))
    check("riferimento: il salotto curato è una buona base", curato >= 68, curato); check("riferimento: casse negli angoli e divano al muro", storto < 40, storto); check("riferimento: vuote sotto 35", max(vuota, cubo) < 35, (vuota, cubo))
    check("riferimento: stessi arredi e metri, la quadrata va peggio", quadra <= lunga - 5 && quadraOk <= lungaOk - 4, (quadra, lunga, quadraOk, lungaOk)); check("riferimento: curare la stanza vale", quadraOk >= quadra + 18 && lungaOk >= lunga + 15, (quadra, quadraOk, lunga, lungaOk))
}

// Gemello digitale: domande, limiti, eco misurata, posizioni.
do {
    var p = Project.start; p.room.furniture.append(Furniture(kind: .libreria, x: 0.5, y: p.room.bounds.y1 - 0.2)); p.room.knock = nil; p.done = []; p.tidy()
    let all = p.queries; print("  domande", all.map { "\($0.id.prefix(9)) \(String(format: "%.2f", $0.swing))" }.joined(separator: ", ")); check("si chiedono muri, tappeto, divano e libreria", all.first?.id == "muri" && ["pavimento", "libri"].allSatisfy { k in all.contains { $0.id == k } } && all.contains { $0.id.hasPrefix("t") } && all.contains { $0.id.hasPrefix("d") })
    check("solo domande che contano", all.allSatisfy { $0.swing >= 0.02 && $0.answers.count >= 2 })
    var q = p, n = 0; while let k = q.queries.first, n < 40 { q.reply(k, k.answers[0].id); n += 1 }; check("le domande finiscono", n < 40 && q.queries.isEmpty && q.room.knock == true)
    var z = p; n = 0; while let k = z.queries.first, n < 40 { z.reply(k, nil); n += 1 }; check("non lo so non cambia niente", n < 40 && z.room == p.room)
    var m = p; m.reply(m.queries[0], 2); check("muri diversi: uno alla volta", m.queries.first?.id.hasPrefix("muro") == true); while let k = m.queries.first, k.id.hasPrefix("muro") { m.reply(k, k.id == "muro0" ? 1 : 0) }; check("un muro solo di cartongesso", m.room.walls.filter { $0 == .gesso }.count == 1 && m.room.knock == true)
    // Una stanza ricevuta: ogni muro lungo e ogni mobile che conta, uno alla volta.
    var g = p; g.ask = nil; g.room.furniture.append(Furniture(kind: .poltrona, x: 1, y: 1)); var big = Furniture(kind: .poltrona, x: 2, y: 1); big.w += 0.3; g.room.furniture.append(big); g.tidy(); let ok = g.invite(), long = g.room.knocks, ids = g.queries.map(\.id)
    check("stanza ricevuta: parte dai muri, uno alla volta", ok && g.ask == 5 && g.redo == true && Array(ids.prefix(long.count)) == long.map { "muro\($0)" }, ids); check("stanza ricevuta: poltrone diverse, domande diverse", ids.filter { $0.hasPrefix("poltrone") }.count == 2, ids)
    check("ogni domanda sui muri e sui mobili segna di cosa parla", g.queries.allSatisfy { !$0.walls.isEmpty || !$0.things.isEmpty || ["soffitto", "pavimento"].contains($0.id) }); n = 0; while let k = g.queries.first, n < 60 { g.reply(k, 0); n += 1 }; check("stanza ricevuta: le domande finiscono", n < 60 && g.queries.isEmpty && g.room.knock == true); g.ask = nil; g.redo = nil; check("a domande finite non ricomincia", !g.invite() && g.ask == nil)
    var nk = p; nk.ask = nil; nk.room.poly = [Pt(x: 0, y: 0), Pt(x: 2, y: 0), Pt(x: 2, y: -0.3), Pt(x: 4, y: -0.3), Pt(x: 4, y: 5), Pt(x: 0, y: 5)]; nk.room.walls = Array(repeating: .muro, count: 6); nk.room.openings = []; nk.invite(); let first = nk.queries[0]; nk.reply(first, 1); check("la spalla corta segue il muro accanto", !nk.room.knocks.contains(1) && nk.room.walls[0] == .gesso && nk.room.walls[1] == .gesso && nk.room.walls[2] == .muro, nk.room.walls)
    var u = p; u.reply(u.queries[0], 1); check("si torna indietro", u.unreply() && u.queries.first?.id == "muri" && !{ var w = p; return w.unreply() }())
    var v = p; for k in v.room.furniture.indices where v.room.furniture[k].kind == .libreria { v.room.furniture[k].fill = 0.15 }; check("libreria vuota: più eco", v.room.reverb > p.room.reverb * 1.02 && v.room.rumble > p.room.rumble)
    check("si salva e si rilegge", { var w = q; w.reach = 1; w.still = ["divano"]; w.room.extra = [0, 1, 2, 3, 4, 5]; return (try? JSONDecoder().decode(Project.self, from: JSONEncoder().encode(w))) == w }())
    // L'eco misurata: una stanza con più roba di quella disegnata.
    func rows(_ r: Room, _ skip: Set<Int> = []) -> [DecayAudit.BandResult] { (0...5).filter { !skip.contains($0) }.map { DecayAudit.BandResult(hz: Int(Bands.hz[$0]), edt: nil, t20: r.echo($0), t30: nil, split: false) } }
    var vera = p.room; vera.extra = [0, 3, 6, 8, 8, 7]; func take(_ s: Set<Int> = []) -> Take { Take(ear: p.ear, z: p.earZ, data: [], decay: DecayAudit(rate: 48000, peakSeconds: 0, results: rows(vera, s)), setup: MeasurementSetup(p)) }
    if let e = Learn.echo(p, [take()]) { var w = p; w.room.extra = e.extra; check("l'eco misurata diventa quella vera", (1...5).allSatisfy { abs(w.room.echo($0) / vera.echo($0) - 1) < 0.01 }); check("i bassi non si toccano", w.room.rumble == p.room.rumble)
        let before = w.room.reverb; if let k = w.queries.first(where: { $0.id == "pavimento" }) { w.reply(k, 3) }; check("rispondere dopo non cambia l'eco misurata", abs(w.room.reverb - before) < 0.005)
        let dry = w.room.reverb; w.room.clouds.append(Cloud(x: 2, y: 2)); check("un pannello nuovo conta ancora", w.room.reverb < dry - 0.005)
    } else { check("l'eco misurata si legge", false) }
    check("una banda persa si completa", Learn.echo(p, [take([1, 5])]) != nil); check("senza voci non si inventa", Learn.echo(p, [take([2, 3])]) == nil)
    // I limiti.
    var a = Project.start; a.speakers = [Pt(x: 0.6, y: 0.5), Pt(x: 3.2, y: 0.5)]; a.tidy(); a.reach = 0; if let s = Sim.solve(a) { let f = a.fixes(s), d = a.choose(f, now: Score(a, a.curve(s))); check("solo spostare: niente da comprare", !f.contains { $0.buy } && d?.buy != true) }
    a.reach = nil; a.keep("casse", true); a.keep("divano", true); if let s = Sim.solve(a) { let f = a.fixes(s); check("casse e divano restano fermi", f.allSatisfy { q in zip(q.project.speakers, a.speakers).allSatisfy { hypot($0.x - $1.x, $0.y - $1.y) < 0.01 } && hypot(q.project.ear.x - a.ear.x, q.project.ear.y - a.ear.y) < 0.01 }) }
    // Le posizioni.
    var b = Project.start; b.tidy(); if let s = Sim.solve(b), let (g, t) = b.settled(s) { let k = g.slack(); print("  margini", k, "voto", String(format: "%.1f", Score(g, g.curve(t)).exact)); check("ogni posizione ha il suo margine", k["casse"] != nil && k["posto"] != nil && k.values.allSatisfy { $0 >= 0 && $0 <= 20 }) }
}
// Soffitti ribassati, porte e finestre rientrate, nicchie: contano come sono, non arrotondati.
do {
    func room(_ poly: [Pt], _ h: Double) -> Project { var p = Project.fresh; p.ask = nil; var r = Room(); r.poly = poly; r.walls = poly.map { _ in .muro }; r.furniture = []; r.openings = []; r.panels = []; r.ceiling = Ceiling(kind: .flat, high: h, low: 1.6); p.room = r; p.subs = []; p.speakers = [Pt(x: 0.8, y: 0.6), Pt(x: 2.6, y: 0.6)]; p.ear = Pt(x: 1.7, y: 3.1); p.speakerZ = 0.7; return p }
    func box(_ w: Double, _ d: Double, _ h: Double) -> Project { room([Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: d), Pt(x: 0, y: d)], h) }
    func gap(_ a: Project, _ b: Project, _ fine: Double = 1) -> Double { guard let s = Sim.work(a), let t = Sim.work(b, fine: fine) else { return 99 }; let x = a.curve(s).sum, y = b.curve(t).sum, e = Sim.freqs.indices.filter { Sim.freqs[$0] < 130 }.map { abs(x[$0] - y[$0]) }.sorted(); return e[e.count * 9 / 10] }
    var a = box(4.3, 5.1, 2.7); a.room.drops = [Drop(poly: a.room.poly, z: 2.4)]
    check("ribassato ovunque: volume giusto", abs(a.room.volume - 4.3 * 5.1 * 2.4) < 0.05); check("ribassato ovunque suona come un soffitto più basso", gap(a, box(4.3, 5.1, 2.4)) < 0.5)
    var n = box(4, 5.1, 2.7); n.room.openings = [Opening(kind: .porta, wall: 1, s: 2.55, w: 5.1, h: 2.7, z: 0, deep: 0.3)]; var m = box(4.3, 5.1, 2.7); m.room.openings = [Opening(kind: .porta, wall: 1, s: 2.55, w: 5.1, h: 2.7, z: 0)]
    check("rientro: volume giusto", abs(n.room.volume - m.room.volume) < 0.05); check("rientro su tutta la parete suona come una stanza più larga", gap(n, m) < 0.5)
    var l = room([Pt(x: 0, y: 0), Pt(x: 5.4, y: 0), Pt(x: 5.4, y: 1.15), Pt(x: 3.95, y: 1.15), Pt(x: 3.95, y: 5.6), Pt(x: 0, y: 5.6)], 2.7); l.room.openings = [Opening(kind: .finestra, wall: 5, s: 3, w: 1.6, h: 2.1, z: 0, deep: 0.12)]; l.room.drops = [Drop(poly: [Pt(x: 0, y: 4.6), Pt(x: 3.95, y: 4.2), Pt(x: 3.95, y: 5.6), Pt(x: 0, y: 5.6)], z: 2.5)]
    check("stanza a L uguale alla griglia fine entro 1 dB", gap(l, l, 2) < 1)
    if let d = try? JSONEncoder().encode(l), let q = try? JSONDecoder().decode(Project.self, from: d) { check("soffitto e rientri restano nel file", q.room.drops == l.room.drops && q.room.openings == l.room.openings) } else { check("il file si rilegge", false) }
    l.room.furniture = [Furniture(kind: .quadro, x: 3.93, y: 3, turns: 1)]; l.tidy(); check("il quadro resta sul muro interno", l.room.furniture.first.map { abs($0.x + $0.d / 2 - 3.95) < 0.02 } ?? false)
}
// Una cassa sola, soundbar e strumenti.
do {
    var p = Project.start; p.tidy(); let subs = p.subs.count, bar = Catalog.speakers.first { $0.form == "b" }!; p.fit(bar)
    check("la soundbar è un pezzo solo", p.speakers.count == 1 && p.format == .mono && p.subs.count == subs && p.shownFormat == .m11)
    check("la soundbar sta sul mobile della TV", p.support(.speaker(0))?.kind == .mobileTV, p.speakers)
    check("la soundbar ha l'ampli dentro", p.speaker.active && p.channelsNeeded == 1)
    if let s = Sim.solve(p) { let c = p.curve(s), v = Score(p, c), f = p.fixes(s); check("soundbar: il voto c'è", v.exact.isFinite && v.total > 5 && v.total < 90, v.total); check("soundbar: ogni consiglio resta con un pezzo solo", f.allSatisfy { $0.project.speakers.count == 1 }, f.map(\.id)); _ = p.choose(f, now: v); check("soundbar: controllo completo", !Exam.items(p, s, []).contains { $0.id == "centro" || $0.id == "simmetria" }); print("  soundbar", v.total, v.parts.map { "\($0.id) \($0.points)" }) } else { check("soundbar si calcola", false) }
    let back = Project.start.speaker; p.fit(back); check("tolta la soundbar tornano due", p.speakers.count == 2 && p.format == .stereo && p.angle(p.speakers[0]) < p.angle(p.speakers[1]) && p.wrong != .behind && p.wrong != .side, p.speakers)
    var m = Project.start; m.tidy(); m.single(true); check("una cassa sola", m.speakers.count == 1 && m.speaker == Project.start.speaker); m.apply(.s51); check("il 5.1 rimette le due davanti", m.speakers.count == 2 && m.extras.count == 3); m.fit(bar); check("soundbar al posto del 5.1", m.speakers.count == 1 && m.extras.isEmpty)
    if let d = try? JSONEncoder().encode(m), let q = try? JSONDecoder().decode(Project.self, from: d) { check("la soundbar si salva", q == m) } else { check("la soundbar si salva", false) }
    var two = Project.start; two.tidy(); let tv = two.room.reverb
    for k in [FurnitureKind.batteria, .elettronica, .pianoforte, .coda, .tastiera, .chitarra, .combo] { var q = Project.start; q.room.poly = [Pt(x: 0, y: 0), Pt(x: 7, y: 0), Pt(x: 7, y: 8), Pt(x: 0, y: 8)]; q.tidy(); q.add(k); check("aggiungo \(k.name)", clean(q) && q.room.reverb.isFinite && Sim.solve(q) != nil, q.room.furniture.last!) }
    two.add(.pianoforte); check("il pianoforte toglie poco eco", two.room.reverb < tv && two.room.reverb > tv * 0.8, (tv, two.room.reverb))
}
// L'onda in tre dimensioni: la pelle sta dove dice il calcolo, gira intorno ai mobili e non esce dalla stanza.
do {
    var p = Project.start; p.resize(5.2, 4.1, 2.6); p.tidy(); let g = Sim.grid(p.room), c = SIMD3(2.6, 2.0, 1.3), X = g.nx + 2, Y = g.ny + 2, desk = Field3.Desk()
    func at(_ q: Int) -> SIMD3<Double> { let v = g.pos(q % X, (q / X) % Y, q / (X * Y)); return SIMD3(v.0, v.1, v.2) }; func len(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
    var ball = Wave.frame(g, g.index.indices.map { Float(len(at($0) - c)) }); ball.index = ball.index.map { max(0, $0) }
    for fine in [1, 2] {
        let n = ball.skin(1, fine: fine, desk); func pt(_ k: Int32) -> SIMD3<Double> { let o = Int(k) * 6; return SIMD3(Double(desk.v[o]), Double(desk.v[o + 2]), Double(desk.v[o + 1])) }; func nr(_ k: Int32) -> SIMD3<Double> { let o = Int(k) * 6 + 3; return SIMD3(Double(desk.v[o]), Double(desk.v[o + 2]), Double(desk.v[o + 1])) }
        let off = (0..<n.vertices).map { abs(len(pt(Int32($0)) - c) - 1) }.max() ?? 9; check("bolla \(fine): raggio giusto", n.vertices > 500 && off < 0.025, off)
        var area = 0.0, right = 0, edges: [Int64: Int] = [:]
        for k in stride(from: 0, to: n.indices, by: 3) { let i = [desk.t[k], desk.t[k + 1], desk.t[k + 2]], a = pt(i[0]), u = pt(i[1]) - a, v = pt(i[2]) - a, w = SIMD3(u.z * v.y - u.y * v.z, u.x * v.z - u.z * v.x, u.y * v.x - u.x * v.y); area += len(w) / 2; if (w * nr(i[0])).sum() > 0 { right += 1 }; for (a, b) in [(0, 1), (1, 2), (2, 0)] { edges[Int64(min(i[a], i[b])) << 32 | Int64(max(i[a], i[b])), default: 0] += 1 } }
        check("bolla \(fine): superficie giusta", abs(area / (4 * Double.pi) - 1) < 0.03, area); check("bolla \(fine): normali e triangoli d'accordo", Double(right) > Double(n.indices / 3) * 0.99, "\(right) su \(n.indices / 3)"); check("bolla \(fine): chiusa", edges.values.allSatisfy { $0 == 2 })
    }
    var e = p; e.room.furniture = []; let h = Sim.grid(e.room), free = Wave.reach(h, [c]); check("onda: in aria libera è la distanza", h.cells.allSatisfy { q in let v = h.pos(q % (h.nx + 2), (q / (h.nx + 2)) % (h.ny + 2), q / ((h.nx + 2) * (h.ny + 2))); return abs(Double(free[q]) - len(SIMD3(v.0, v.1, v.2) - c)) < 0.001 })
    var a = Furniture(kind: .armadio, x: 2.6, y: 2.0); a.w = 1.6; a.d = 0.6; a.h = 2.2; e.room.furniture = [a]; let k = Sim.grid(e.room), from = SIMD3(2.6, 0.8, 1.0), bent = Wave.reach(k, [from]); let back = k.cells[k.near(2.6, 2.9, 1.0)], bp = k.pos(back % (k.nx + 2), (back / (k.nx + 2)) % (k.ny + 2), back / ((k.nx + 2) * (k.ny + 2))), line = len(SIMD3(bp.0, bp.1, bp.2) - from); check("onda: gira intorno all'armadio", Double(bent[back]) > line + 0.1 && Double(bent[back]) < line + 1.2, "\(bent[back]) contro \(line)")
    for shape in [nil, true] as [Bool?] { var q = p; if shape == true { q.room.poly = [Pt(x: 0, y: 0), Pt(x: 5.2, y: 0), Pt(x: 5.2, y: 4.1), Pt(x: 2.6, y: 4.1), Pt(x: 2.6, y: 2.6), Pt(x: 0, y: 2.6)]; q.tidy() }
        guard let b = Wave.bubble(q) else { check("onda: si calcola", false); continue }; let n = b.near.skin(Float(b.long * 0.4), desk), all = (0..<n.vertices).allSatisfy { let o = $0 * 6, x = Double(desk.v[o]), z = Double(desk.v[o + 1]), y = Double(desk.v[o + 2]); return x > -0.01 && x < 5.21 && y > -0.01 && y < 4.11 && z > -0.01 && z < q.room.ceiling.high + 0.01 }
        check("onda: resta nella stanza", n.vertices > 100 && all, n.vertices); check("onda: ti raggiunge prima della fine", b.ear > 0.3 && b.ear + 0.9 < b.long, b.ear); check("onda: al massimo tre rimbalzi", b.back.count <= 3 && b.back.allSatisfy { $0.db < 0.5 && $0.from >= 0 }, b.back.map(\.db)) }
    let t = Wave.tones(p)!; for hz in [40.0, 63] { let m = NoteMap(t, hz, from: p.ear), f = Wave.cloud(p, hz, zero: m.zero)!, up: Double = p.earZ / g.sz + 0.5, z = Int(up), k = Float(up - Double(z)); var s = 0.0, n = 0.0; for j in 2..<g.ny { for i in 2..<g.nx { let q = g.id(i, j, z), o = g.pos(i, j, z); if g.index[q] >= 0, let v = m.at(Pt(x: o.0, y: o.1)), v > -8 { s += abs(v - Double(f.v[q] * (1 - k) + f.v[g.id(i, j, z + 1)] * k)); n += 1 } } }; check("bassi in 3D come la mappa a \(hz)", s / n < 1, s / n) }
    let d = p.drivers(0); check("altoparlanti sul frontale", !d.isEmpty && d.allSatisfy { hypot($0.at.x - p.speakers[0].x, $0.at.y - p.speakers[0].y) > p.speaker.d / 2000 - 0.01 && $0.at.z > p.base(.speaker(0)) && $0.at.z < p.base(.speaker(0)) + p.speaker.h / 1000 }, d.map(\.at))
    for hz in [100.0, 1000, 8000] { let b = Beam.balloon(p, 0, hz); check("palloncino dentro la stanza a \(hz)", b.v.allSatisfy { let q = $0 + b.at; return q.y > -0.01 && q.y < p.room.ceiling.high + 0.01 && q.x > -0.05 && q.x < 5.25 && q.z > -0.05 && q.z < 4.15 }) }
}
// I bassi escono dai woofer, sul frontale: anche nel voto.
do {
    func len2(_ v: SIMD3<Double>) -> Double { (v * v).sum() }
    var p = Project.start; p.resize(5.2, 4.1, 2.6); p.tidy(); let m = Catalog.all.first { $0.name == "RP-600M" } ?? p.speaker; p.speaker = m; p.tidy()
    for n in p.speakers.indices { let b = p.bassPoint(n), w = p.drivers(n).filter { !$0.high }; check("bassi dal frontale \(n)", abs(hypot(b.at.x - p.speakers[n].x, b.at.y - p.speakers[n].y) - m.d / 2000) < 0.001 && w.contains { abs($0.at.z - b.z) < 0.02 }, b) }
    let l = p.bassPoint(0), r = p.bassPoint(1); check("bassi verso di te", hypot(l.at.x - p.ear.x, l.at.y - p.ear.y) < hypot(p.speakers[0].x - p.ear.x, p.speakers[0].y - p.ear.y) && l.z == r.z)
    var q = p; q.speaker.cones = []; check("bassi senza coni noti", abs(q.bassPoint(0).z - q.base(.speaker(0)) - q.speaker.h / 1000 * 0.6) < 1e-9)
    // Un centimetro alla volta il voto non salta.
    var last: Double?, jump = 0.0; let s = Sim.solve(p)!; for k in 0..<12 { var v = p; v.speakers[0].y += Double(k) * 0.01; let e = Score(v, v.curve(s)).exact; if let l = last { jump = max(jump, abs(e - l)) }; last = e }; check("casse avanti di un centimetro: niente salti", jump < 2, jump)
    // Il primo rimbalzo sul muro dietro, a mano: parte dal tweeter sul frontale.
    var e = p; e.room.furniture = []; e.room.openings = []; e.room.panels = []; let t = e.treblePoint(0); check("alti dal tweeter", e.drivers(0).contains { $0.high && len2($0.at - t) < 1e-4 }, t)
    let hear = SIMD3(e.ear.x, e.ear.y, e.earZ), wall = SIMD3(t.x, -t.y, t.z), late = (len2(hear - wall).squareRoot() - len2(hear - t).squareRoot()) / 343 * 1000; check("rimbalzo dietro come a mano", Wave.echoes(e).contains { abs($0.ms - late) < 0.05 }, "\(late) \(Wave.echoes(e).map { $0.ms })")
    // Un woofer spostato di lato non deve rendere diverse la destra e la sinistra.
    var w = p; w.speaker.cones = [Cone(mm: 300, y: 0.4, x: 0.75), Cone(mm: 25, y: 0.8, x: 0.2)]; let wl = w.bassPoint(0).at, wr = w.bassPoint(1).at; check("woofer di lato: destra e sinistra uguali", abs(hypot(wl.x - w.ear.x, wl.y - w.ear.y) - hypot(wr.x - w.ear.x, wr.y - w.ear.y)) < abs(hypot(w.speakers[0].x - w.ear.x, w.speakers[0].y - w.ear.y) - hypot(w.speakers[1].x - w.ear.x, w.speakers[1].y - w.ear.y)) + 1e-6)
    let u = MeasurementSetup(p); check("le misure già fatte restano valide", abs(u.heights[1] - p.base(.speaker(0)) - m.h / 1000 * 0.6) < 1e-9)
}
// La sala vista da dentro: in ogni stanza pronta si sta nella stanza, in piedi, con tutte le casse davanti.
for p in Ready.allCases.map(\.project) + Decade.allCases.map(\.project) + Caso.allCases.map(\.project) + Famous.allCases.map(\.project) + [Project.start] {
    let l = p.lookout; check("vista da dentro", l.map { v in p.room.contains(v.x, v.y) && v.z < p.room.height(v.x, v.y) - 0.2 && v.span < 1.15 } ?? false, "\(p.room.bounds) \(String(describing: l))")
}
// Le cose da fare nelle stanze: ce n'è una ovunque, e quello che promettono succede davvero.
do {
    let l = Ready.allCases.map(\.rawValue) + Decade.allCases.map(\.rawValue); check("una cosa da fare in ogni stanza", l.allSatisfy { !Cosa.list($0).isEmpty }); check("cose senza doppioni", l.allSatisfy { a in Set(Cosa.list(a).map(\.id)).count == Cosa.list(a).count })
    check("vetrina delle cose", Cosa.showcase.allSatisfy { Cosa.list($0.at).indices.contains($0.n) })
    var p = Ready.loft.project; var t = [p.room.reverb]; for n in 0..<Project.dressing { p.dress(n); t.append(p.room.reverb) }; check("nel loft ogni mossa spegne l'eco", zip(t, t.dropFirst()).allSatisfy { $1 < $0 * 0.995 } && t.last! < t[0] * 0.8, t)
    check("lo scaffale del negozio", Project.shelf.count == 4, Project.shelf.map(\.full))
    for r in [Ready.anecoica, .essenziale, .riverberante] {
        let room = r.project.room, s = Scoppio.make(room, 22050).l.map(Double.init); var c = [Double](repeating: 0, count: s.count + 1); for i in s.indices.reversed() { c[i] = c[i + 1] + s[i] * s[i] }
        let n = Int(0.02 * 22050); let a = c[n], q = (n..<s.count).first { c[$0] < a * 0.003 } ?? s.count, e = Double(q - n) / 22050 * 60 / 25.2, lo = room.echoes.min() ?? 0, hi = room.echoes.max() ?? 0
        check("scoppio pulito \(r)", s.allSatisfy { $0.isFinite && abs($0) <= 0.86 } && s.contains { abs($0) > 0.8 }); if r != .anecoica { check("la coda dura quanto l'eco \(r)", e > lo * 0.7 && e < hi * 1.3, "\(e) \(room.echoes)") }
    }
    for (a, w) in [("monolocale", "cavi"), ("negozio", "cavi")] { let q = Ready(rawValue: a)!.project; check("\(w) da collegare: \(a)", q.room.furniture.contains { !q.pluggable($0).isEmpty }) }
    for a in ["valvole", "essenziale", "oggi"] { let q = Ready(rawValue: a)?.project ?? Decade(rawValue: a)!.project; check("impianto da accendere: \(a)", q.room.furniture.contains { !$0.sleepers.isEmpty }) }
    for a in l where Cosa.list(a).contains(where: { if case .disco(.vinile) = $0.fa { true } else { false } }) { let q = Ready(rawValue: a)?.project ?? Decade(rawValue: a)!.project; check("giradischi per il disco: \(a)", q.hasDeck) }
}
print(bad == 0 ? "TUTTO BENE" : "\(bad) ERRORI"); exit(bad == 0 ? 0 : 1)
