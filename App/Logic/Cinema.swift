import Foundation

/// Due scene originali per sentire e vedere cosa sa fare il tuo impianto.
enum FilmScene: String, CaseIterable, Identifiable {
    case elicottero, esplosione
    var id: String { rawValue }
    var name: String { self == .elicottero ? L("Elicottero") : L("Esplosione") }
    var info: String { self == .elicottero ? L("Ti gira intorno due volte") : L("Parte davanti, il sub fa il resto") }
    var icon: String { self == .elicottero ? "fanblades.fill" : "burst.fill" }
    var seconds: Double { self == .elicottero ? 16 : 5 }
    /// Direzione voluta dal film: gradi in piano, 0 davanti, positivi a destra, e alzata.
    func aim(_ t: Double) -> (deg: Double, up: Double) {
        self == .elicottero ? (((t / seconds * 720).truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180, 35) : (0, 5)
    }
}

/// Come quella direzione esce davvero dalle casse che hai.
struct Rig {
    struct Voice: Identifiable { var id: String; var item: Item; var name: String; var at: SIMD3<Double>; var deg: Double; var up: Double; var channel: Channel? }
    var voices: [Voice] = []
    var subs: [Item] = []
    var ear: SIMD3<Double>
    var front: (x: Double, y: Double)
    init(_ p: Project) {
        ear = SIMD3(p.ear.x, p.ear.y, p.earZ); front = p.front
        for k in p.speakers.indices { let s = p.speakers[k]; let z: Double = p.base(.speaker(k)) + p.speaker.h / 1000 * 0.75; voices.append(Rig.voice(p, "f\(k)", .speaker(k), "", SIMD3(s.x, s.y, z), nil)) }
        // Sinistra e destra per come le senti, non per come sono numerate.
        voices.sort { $0.deg < $1.deg }; for k in voices.indices { voices[k].name = k == 0 ? L("Sinistra") : L("Destra") }
        for e in p.extras { voices.append(Rig.voice(p, e.id, .extra(e.id), e.ch.name, SIMD3(e.x, e.y, e.z), e.ch)) }
        subs = p.subs.indices.map { .sub($0) }
    }
    private static func voice(_ p: Project, _ id: String, _ i: Item, _ n: String, _ at: SIMD3<Double>, _ c: Channel?) -> Voice { let q = Pt(x: at.x, y: at.y), far: Double = max(0.2, hypot(at.x - p.ear.x, at.y - p.ear.y)); return Voice(id: id, item: i, name: n, at: at, deg: p.angle(q), up: atan2(at.z - p.earZ, far) * 180 / .pi, channel: c) }
    static func turn(_ a: Double, _ b: Double) -> Double { var d = (b - a).truncatingRemainder(dividingBy: 360); if d < 0 { d += 360 }; return d }
    /// Le due casse vicine alla direzione si dividono il suono a potenza costante. Se dietro non c'è niente, passa piano da una davanti all'altra invece di saltare.
    private func pair(_ v: [Int], _ deg: Double) -> [(Int, Double)] {
        guard v.count > 1 else { return v.map { ($0, 1) } }; let o = v.sorted { voices[$0].deg < voices[$1].deg }
        for k in o.indices {
            let a = o[k], b = o[(k + 1) % o.count], gap = Rig.turn(voices[a].deg, voices[b].deg), x = Rig.turn(voices[a].deg, deg); guard x <= gap else { continue }
            let t = gap < 0.01 ? 0 : x / gap; return [(a, cos(t * .pi / 2)), (b, sin(t * .pi / 2))]
        }
        return [(o[0], 1)]
    }
    /// Quanto suona ogni cassa, da 0 a 1.
    func gains(_ deg: Double, _ up: Double) -> [Double] {
        var g = [Double](repeating: 0, count: voices.count); let low = voices.indices.filter { voices[$0].channel?.top != true }, top = voices.indices.filter { voices[$0].channel?.top == true }
        let high: Double = top.isEmpty ? 0 : max(0, min(1, up / 45)), a = cos(high * .pi / 2), b = sin(high * .pi / 2)
        for (i, v) in pair(low, deg) { g[i] += v * a }; if !top.isEmpty { for (i, v) in pair(top, deg) { g[i] += v * b } }; return g
    }
    /// Il punto da cui ti sembra arrivare, sommando le casse che suonano. A `far` metri da te.
    func heard(_ g: [Double], far: Double) -> SIMD3<Double> {
        var s = SIMD3<Double>(0, 0, 0); for (i, v) in voices.enumerated() { let d = v.at - ear, l = max(0.1, (d * d).sum().squareRoot()); s += d / l * (g[i] * g[i]) }
        let l = (s * s).sum().squareRoot(); guard l > 0.02 else { return ear + SIMD3(front.x, front.y, 0.2) * far }; return ear + s / l * far
    }
    /// Cosa manca per sentire la scena com'è nel film.
    func missing(_ s: FilmScene) -> String? {
        if s == .esplosione { return subs.isEmpty ? L("Non hai un sub: il colpo sotto i 40 Hz resta fuori.") : nil }
        let back = voices.contains { abs($0.deg) > 85 }, top = voices.contains { $0.channel?.top == true }
        return !back ? L("Senza casse di lato o dietro resta davanti a te.") : !top ? L("Senza casse in alto ti gira intorno all'altezza delle orecchie.") : nil
    }
}

/// Suoni generati dal codice: niente registrazioni di film.
enum Foley {
    struct Noise { var s: UInt64; mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF) * 2 - 1 } }
    /// La voce delle casse e, a parte, quella del sub.
    static func make(_ s: FilmScene, _ fs: Double) -> (main: [Float], low: [Float]) {
        let n = Int(s.seconds * fs); var m = [Double](repeating: 0, count: n), l = m, r = Noise(s: 77), a = 0.0, b = 0.0, c = 0.0
        if s == .elicottero {
            // Pale: colpi a 11 al secondo, aria mossa e il fischio della turbina.
            for i in 0..<n {
                let t = Double(i) / fs, beat = (t * 11).truncatingRemainder(dividingBy: 1), hit = exp(-beat * 9), w = r.next()
                a += (w - a) * (1 - exp(-2 * Double.pi * 900 / fs)); b += (a - b) * (1 - exp(-2 * Double.pi * 140 / fs))
                let air = (a - b) * (0.25 + 1.5 * hit), thump = sin(2 * .pi * 82 * beat / 11) * hit * 0.9, whine = (sin(2 * .pi * 1240 * t) + 0.5 * sin(2 * .pi * 1862 * t)) * 0.018
                m[i] = air * 1.6 + thump * 0.55 + whine; l[i] = thump * 0.35
            }
        } else {
            for i in 0..<n {
                let t = Double(i) / fs - 0.25; guard t > 0 else { continue }; let w = r.next(), cut = 60 + 7000 * exp(-t * 3.2); a += (w - a) * (1 - exp(-2 * Double.pi * cut / fs)); b += (a - b) * (1 - exp(-2 * Double.pi * cut / fs))
                let rise = min(1, t * 400), phase = 2 * .pi * (28 * t + 34 * (1 - exp(-t * 7)) / 7); c = sin(phase) * exp(-t * 1.5) * rise
                m[i] = (b * 2.2 * exp(-t * 1.5) + (a - b) * 0.9 * exp(-t * 5)) * rise + c * 0.35; l[i] = c
            }
        }
        // Entrata e uscita morbide, picco sotto lo zero.
        let e = Int(fs * (s == .elicottero ? 0.6 : 0.3)); for i in 0..<e { let k = Double(i) / Double(e); if s == .elicottero { m[i] *= k; l[i] *= k }; m[n - 1 - i] *= k; l[n - 1 - i] *= k }
        func out(_ v: [Double], _ top: Double) -> [Float] { let p = max(1e-6, v.map(abs).max() ?? 1); return v.map { Float($0 / p * top) } }; return (out(m, 0.7), out(l, 0.8))
    }
}
