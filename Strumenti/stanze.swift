import Foundation

/// Stanze casuali ma credibili, sempre le stesse per lo stesso numero: così quella che fallisce si ritrova.
struct Dado: RandomNumberGenerator {
    var s: UInt64
    init(_ n: Int) { s = UInt64(n) &* 0x9E3779B97F4A7C15 &+ 0x1234567; for _ in 0..<3 { _ = next() } }
    mutating func next() -> UInt64 { s = s &+ 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    mutating func f(_ a: Double, _ b: Double) -> Double { Double.random(in: a...b, using: &self) }
    mutating func si(_ p: Double) -> Bool { f(0, 1) < p }
    /// Uno a caso, ognuno col suo peso.
    mutating func uno<T>(_ v: [(T, Double)]) -> T { var x = f(0, v.reduce(0) { $0 + $1.1 }); for (a, p) in v { x -= p; if x <= 0 { return a } }; return v[v.count - 1].0 }
}
enum Stanze {
    enum Uso: String, CaseIterable { case salotto, camera, studio, vuota }
    /// `casa`: solo stanze normali con le casse sistemate, per il confronto con le misure pubblicate.
    static func crea(_ n: Int, uso scelto: Uso? = nil, casa: Bool = false, volume: ClosedRange<Double>? = nil) -> (p: Project, uso: Uso) {
        var g = Dado(n); let uso = scelto ?? g.uno([(Uso.salotto, 5), (.camera, 3), (.studio, 2), (.vuota, 0.6)])
        var p = Project.fresh; p.ask = nil; var w = 0.0, l = 0.0, h = 0.0
        repeat { w = g.f(2.3, uso == .camera ? 4.5 : 6.2); l = w * g.f(1, uso == .studio ? 1.6 : 1.9); h = g.si(0.7) ? g.f(2.6, 2.8) : g.f(2.3, 3.5); if g.si(0.3) { swap(&w, &l) } } while volume.map { !$0.contains(w * l * h) } ?? (w * l > 60 || w * l < 6)
        p.resize(w, l, h)
        let muro = g.uno([(Mat.muro, 70), (.gesso, 15), (.mattone, 10), (.legno, 5)]); let forma = casa || g.si(0.72) ? RoomShape.rettangolo : g.uno([(.elle, 3), (.ti, 1), (.trapezio, 2), (.taglio, 2)])
        p.room.poly = forma.points(w, l); p.room.walls = p.room.poly.map { _ in muro }; if !casa, g.si(0.08) { p.room.walls[Int(g.f(0, Double(p.room.walls.count) - 0.01))] = .vetro }
        p.room.floor = g.uno([(.parquet, 45), (.piastrelle, 35), (.moquette, casa ? 2 : 14), (.legno, 6)]); p.room.top = g.uno([(.muro, 80), (.gesso, 14), (.legno, 6)])
        if !casa, g.si(0.14) { p.room.ceiling.kind = g.uno([(.slope, 3), (.gable, 2), (.press, 0.4)]); p.room.ceiling.low = g.f(1.5, h - 0.3); p.room.ceiling.alongX = g.si(0.5) }
        let m = p.room.poly.count; func muroCasuale(_ g: inout Dado) -> Int { min(m - 1, Int(g.f(0, Double(m)))) }
        var porta = Opening(); porta.kind = !casa && g.si(0.1) ? .varco : .porta; porta.wall = muroCasuale(&g); porta.s = g.f(0.5, 5); porta.open = !casa && g.si(0.15); p.room.openings = [porta]
        for _ in 0..<g.uno([(0, 1), (1, 6), (2, 2)]) { var f = Opening(); f.kind = .finestra; f.wall = muroCasuale(&g); f.s = g.f(0.6, 5); f.w = g.f(0.8, 2.2); f.h = 1.4; f.z = 0.9; if g.si(0.5) { f.curtain = g.si(0.5) ? .leggera : .pesante; f.drawn = g.si(0.6) }; p.room.openings.append(f) }
        let roba: [FurnitureKind] = switch uso {
        case .vuota: []
        case .salotto: [.divano, .mobileTV, .tv] + (g.si(0.7) ? [.tappeto] : []) + (g.si(0.6) ? [.libreria] : []) + (g.si(0.5) ? [.poltrona] : []) + (g.si(0.5) ? [.tavolo, .sedia, .sedia] : []) + (g.si(0.3) ? [.armadio] : []) + (g.si(0.3) ? [.pianta] : [])
        case .camera: [g.si(0.7) ? .lettoDoppio : .letto, .armadio, .comodino] + (g.si(0.4) ? [.scrivania, .sedia] : []) + (g.si(0.5) ? [.tappeto] : []) + (g.si(0.3) ? [.libreria] : [])
        case .studio: [.scrivania, .sedia] + (g.si(0.7) ? [.libreria] : []) + (g.si(0.3) ? [.divano] : []) + (g.si(0.4) ? [.tappeto] : [])
        }
        // Una stanza vuota non ha neanche il divano di partenza.
        p.room.furniture = []; p.tidy(); for k in roba where k == .tappeto || p.room.furniture.filter({ $0.kind != .tappeto && !$0.kind.hung }).reduce(0.0, { $0 + $1.w * $1.d }) < p.room.area * 0.35 { p.add(k) }
        if casa { p.tidy(); return (p, uso) }
        if let c = Catalog.speakers.randomElement(using: &g) { p.speaker = c; p.speakerZ = c.form == "f" ? 0 : g.f(0.4, 0.9) }
        if g.si(0.6) { for k in p.speakers.indices { p.speakers[k].x += g.f(-0.6, 0.6); p.speakers[k].y += g.f(-0.3, 0.8) }; p.ear.x += g.f(-0.5, 0.5); p.ear.y += g.f(-0.8, 0.8) }
        p.earZ = g.f(0.85, 1.25); let b = p.room.bounds
        for _ in 0..<g.uno([(0, 5), (1, 4), (2, 1)]) { p.subs.append(Sub(x: g.f(b.x0 + 0.3, b.x1 - 0.3), y: g.si(0.7) ? b.y0 + 0.3 : g.f(b.y0 + 0.3, b.y1 - 0.3))) }
        if !p.subs.isEmpty, g.si(0.7) { p.subModel = Catalog.subs.randomElement(using: &g) }
        if g.si(0.2) { p.addReflections() }; if g.si(0.15) { p.addTraps() }
        p.tidy(); return (p, uso)
    }
}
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
