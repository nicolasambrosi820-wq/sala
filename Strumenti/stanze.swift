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
