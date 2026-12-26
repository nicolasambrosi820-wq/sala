/// Mette alla prova il motore su tante stanze. Uso: prova-linux.sh stanze [quante] [dalla numero]. Calcolo veloce (celle doppie) su tutte, quello completo su una ogni cento.
struct Guaio { var tipo: String, n: Int, quanto: Double, nota: String }
enum Prova {
    static func voto(_ p: Project, _ s: Solution) -> Score { Score(p, p.curve(s)) }
    /// La stessa stanza vista allo specchio. Il muro numero 2 resta il muro numero 2.
    static func specchio(_ p: Project) -> Project {
        var q = p; let b = p.room.bounds; func m(_ x: Double) -> Double { b.x0 + b.x1 - x }
        q.room.poly = p.room.poly.map { Pt(x: m($0.x), y: $0.y) }; for k in q.room.furniture.indices { q.room.furniture[k].x = m(p.room.furniture[k].x); q.room.furniture[k].turns = (4 - p.room.furniture[k].turns % 4) % 4 }
        for k in q.room.clouds.indices { q.room.clouds[k].x = m(p.room.clouds[k].x) }; q.speakers = p.speakers.map { Pt(x: m($0.x), y: $0.y) }; for k in q.subs.indices { q.subs[k].x = m(p.subs[k].x) }; q.ear.x = m(p.ear.x); return q
    }
    static func una(_ n: Int) -> (guai: [Guaio], num: [String: Double]) {
        let (p, uso) = Stanze.crea(n); var o: [Guaio] = [], v: [String: Double] = [:]; let b = p.room.bounds
        let nota = "\(uso) \(String(format: "%.1fx%.1fx%.1f", b.x1 - b.x0, b.y1 - b.y0, p.room.ceiling.high)) \(p.room.poly.count) lati, \(p.room.ceiling.kind), \(p.speaker.full), sub \(p.subs.count)"
        func male(_ t: String, _ q: Double, _ e: String = "") { o.append(Guaio(tipo: t, n: n, quanto: q, nota: nota + (e.isEmpty ? "" : " | " + e))) }
        guard let s = Sim.work(p, fine: 0.5, only: true) else { male("non si calcola", 1); return (o, v) }
        let c = p.curve(s), a = Score(p, c), rt = p.room.reverb, rb = p.room.rumble; v["voto"] = a.exact
        // 1. Valori possibili
        if !c.sum.allSatisfy(\.isFinite) || !a.exact.isFinite || a.exact < 0 || a.exact > 100 { male("valore assurdo", a.exact) }
        if let m = c.sum.max(), let z = c.sum.min(), m > 45 || z < -150 { male("livello assurdo", m, "\(z)") }
        if !(rt > 0.02 && rt < 15 && rb > 0.02) { male("riverbero assurdo", rt) }
        if a.parts.contains(where: { $0.points < 0 || $0.points > 100 }) { male("voce fuori scala", 1, "\(a.parts.map(\.points))") }
        if !Room.valid(p.room.poly) || p.speakers.contains(where: { !p.room.contains($0.x, $0.y) }) || !p.room.contains(p.ear.x, p.ear.y) { male("qualcosa fuori dalla stanza", 1) }
        // 2. Allo specchio suona uguale
        if !(p.room.ceiling.kind == .slope && p.room.ceiling.alongX), !p.room.furniture.contains(where: { $0.kind == .scala }) { let q = specchio(p); if let t = Sim.work(q, fine: 0.5, only: true) {
            let d = q.curve(t), e = zip(c.sum, d.sum).map { abs($0 - $1) }.reduce(0, +) / Double(Sim.nf), z = Score(q, d); v["specchio dB"] = e; if e > 0.1 { male("specchio: note diverse", e) }
            if abs(z.exact - a.exact) > 0.6 { male("specchio: voto diverso", abs(z.exact - a.exact), zip(a.parts, z.parts).filter { abs($0.points - $1.points) > 1 }.map { "\($0.id) \($0.points)/\($1.points)" }.joined(separator: ", ")) } } }
        // 3. Un centimetro non cambia il voto
        var g = Dado(n &+ 77_000_000); for giro in 0..<3 {
            var q = p; let w = g.f(0, 2 * .pi), dx = 0.01 * cos(w), dy = 0.01 * sin(w); if giro < 2 { guard q.speakers.count == 2 else { continue }; q.speakers[giro].x += dx; q.speakers[giro].y += dy; if !q.room.contains(q.speakers[giro].x, q.speakers[giro].y) { continue } } else { guard !q.subs.isEmpty else { continue }; q.subs[0].x += dx; q.subs[0].y += dy; if !q.room.contains(q.subs[0].x, q.subs[0].y) { continue } }
            let z = voto(q, s), d = abs(z.exact - a.exact); v["1 cm"] = max(v["1 cm"] ?? 0, d); if d > 3 { male("1 cm: salta il voto", d, zip(a.parts, z.parts).filter { abs($0.points - $1.points) > 4 }.map { "\($0.id) \($0.points)→\($1.points)" }.joined(separator: ", ") + " \(p.wrong.map { "\($0)" } ?? "-")→\(q.wrong.map { "\($0)" } ?? "-")") }
        }
        // 4. Più assorbimento, meno riverbero
        var q = p; q.room.walls = q.room.walls.map { $0 == .aperto || $0 == .fonda ? $0 : .trappola }; if q.room.reverb >= rt || q.room.rumble >= rb { male("più assorbimento, più riverbero", q.room.reverb - rt) }
        var u = p; u.addReflections(); u.addTraps(); if u.room.panels.count > p.room.panels.count, u.room.reverb > rt + 1e-9 || u.room.rumble > rb + 1e-9 { male("più pannelli, più riverbero", u.room.reverb - rt) }
        // 5. Griglia più fine, stesso risultato
        if n % 100 == 0, let f = Sim.work(p) { let d = p.curve(f), e = zip(Learn.soft(c.sum, 4), Learn.soft(d.sum, 4)).enumerated().filter { Sim.freqs[$0.offset] < 120 }.map { abs($0.element.0 - $0.element.1) }; v["veloce/completo dB"] = e.reduce(0, +) / Double(e.count); v["veloce/completo voto"] = abs(Score(p, d).exact - a.exact)
            if n % 1000 == 0, let h = Sim.work(p, fine: 1.5) { let r = p.curve(h), e = zip(Learn.soft(d.sum, 4), Learn.soft(r.sum, 4)).map { abs($0 - $1) }; v["completo/finissimo dB"] = e.reduce(0, +) / Double(e.count); let k = abs(Score(p, r).exact - Score(p, d).exact); v["completo/finissimo voto"] = k; if k > 5 { male("griglia fine: voto diverso", k) } }
            var z = p; z.room.walls = z.room.walls.map { _ in .trappola }; let da = Wave.decay(p).map(\.s).reduce(0, +), db = Wave.decay(z).map(\.s).reduce(0, +); v["coda col motore"] = db / max(0.01, da); if db > da * 1.05 { male("motore: più assorbimento, coda più lunga", db / da) } }
        return (o, v)
    }
}
let arg = ProcessInfo.processInfo.environment, quante = Int(arg["QUANTE"] ?? "") ?? 1000, da = Int(arg["DA"] ?? "") ?? 0, blocco = NSLock(), inizio = Date()
var guai: [Guaio] = [], numeri: [String: [Double]] = [:], fatte = 0
DispatchQueue.concurrentPerform(iterations: quante) { k in
    let r = Prova.una(da + k); blocco.lock(); guai += r.guai; for (a, b) in r.num { numeri[a, default: []].append(b) }; fatte += 1; if fatte % 20000 == 0 { print("fatte", fatte, "guai", guai.count, "secondi", Int(Date().timeIntervalSince(inizio))); fflush(stdout) }; blocco.unlock()
}
print("stanze \(quante) in \(Int(Date().timeIntervalSince(inizio))) s, con guai \(Set(guai.map(\.n)).count)")
for (k, v) in numeri.sorted(by: { $0.key < $1.key }) { let s = v.sorted(); func q(_ p: Double) -> String { String(format: "%.3f", s[max(0, min(s.count - 1, Int(Double(s.count) * p)))]) }; print("  \(k): \(s.count) stanze, mediana \(q(0.5)), 95% \(q(0.95)), 99% \(q(0.99)), 99,9% \(q(0.999)), max \(q(1))") }
for (t, g) in Dictionary(grouping: guai, by: \.tipo).sorted(by: { $0.value.count > $1.value.count }) { print("GUAIO \(t): \(g.count) (\(String(format: "%.3f", Double(g.count) * 100 / Double(quante)))%)"); for e in g.sorted(by: { $0.quanto > $1.quanto }).prefix(Int(arg["ESEMPI"] ?? "") ?? 6) { print("    #\(e.n) \(String(format: "%.2f", e.quanto)) \(e.nota)") } }
