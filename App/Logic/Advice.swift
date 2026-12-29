import Foundation

/// Cosa si sente, detto in parole.
struct Sound: Equatable {
    /// Fin dove scende, il rimbombo più forte e il buco più profondo.
    var low: Double
    /// Lo stesso limite con soglie da 7 a 11 dB: per il voto, che non deve dipendere da un decimo.
    var lows: [Double] = []
    /// Sotto questa frequenza non manca niente: con casse da terra per la musica bastano 45 Hz.
    var enough = 34.0; var rough = 0.0; var peak: (f: Double, db: Double)?; var dip: (f: Double, db: Double)?
    static func == (a: Sound, b: Sound) -> Bool { a.low == b.low && a.peak?.f == b.peak?.f && a.dip?.f == b.dip?.f }
    /// Per ogni nota, quelle entro un terzo d'ottava: sono sempre le stesse.
    private static let third: [ClosedRange<Int>] = Sim.freqs.indices.map { i in let k = Sim.freqs.indices.filter { abs(log2(Sim.freqs[$0] / Sim.freqs[i])) < 0.17 }; return k.first!...k.last! }
    init(_ sum: [Double]) {
        let d = Learn.soft(sum, 3), m = Audio.level(Sim.freqs, d), v = d.map { $0 - m }, f = Sim.freqs; var lo = f[0]
        // Un buco stretto non è la fine dei bassi: conta la media su un terzo d'ottava.
        let w = Self.third.map { k in v[k].reduce(0, +) / Double(k.count) }
        lows = [-7, -7.5, -8, -8.5, -9, -9.5, -10, -10.5, -11].map { t in f.indices.last { f[$0] < 75 && w[$0] < t }.map { f[min($0 + 1, f.count - 1)] } ?? f[0] }; lo = lows[4]; low = lo
        let mid = f.indices.filter { f[$0] >= max(24, lo) && f[$0] <= 180 }; rough = mid.isEmpty ? 0 : (mid.map { v[$0] * v[$0] }.reduce(0, +) / Double(mid.count)).squareRoot()
        let k = f.indices.dropFirst().dropLast().filter { f[$0] > max(24, lo) && f[$0] < 130 }
        peak = k.filter { v[$0] >= v[$0 - 1] && v[$0] >= v[$0 + 1] && v[$0] > 5 }.max { v[$0] < v[$1] }.map { (f[$0], v[$0]) }
        dip = k.filter { v[$0] <= v[$0 - 1] && v[$0] <= v[$0 + 1] && v[$0] < -7 }.min { v[$0] < v[$1] }.map { (f[$0], v[$0]) }
    }
    private static func hz(_ f: Double) -> String { "\(Int(f.rounded())) Hz" }
    var title: String { if low > enough { return L("Mancano i bassi sotto \(Self.hz(low))") }; if let p = peak, p.db > 6 { return L("Rimbombano i \(Self.hz(p.f))") }; if let d = dip { return L("Spariscono i \(Self.hz(d.f))") }; return rough > Sound.uneven ? L("Bassi un po' irregolari") : L("Bassi regolari") }
    /// La stessa cosa spiegata a chi non sa cosa siano gli hertz.
    var meaning: String {
        var o: [String] = []; if low > enough { o.append(low > 50 ? L("La cassa della batteria e il basso perdono corpo.") : L("Nei film e nella musica elettronica manca la parte che si sente nella pancia.")) }
        if let p = peak, p.db > 6 { o.append(L("Alcune note di basso suonano molto più forti delle altre.")) }; if let d = dip, o.count < 2 { o.append(L("Intorno a \(Self.hz(d.f)) alcune note quasi non si sentono da dove ascolti.")) }
        return o.isEmpty ? rough > Sound.uneven ? L("Qualche nota esce un po' più forte delle altre.") : L("Le note basse arrivano tutte più o meno allo stesso volume.") : o.joined(separator: " ")
    }
    /// Cosa cambia passando a un'altra curva, le due cose più importanti.
    func change(_ now: [Double], _ after: [Double]) -> String {
        let q = Sound(after), a = Learn.soft(now, 3), b = Learn.soft(after, 3), ma = Audio.level(Sim.freqs, a), mb = Audio.level(Sim.freqs, b); func at(_ f: Double) -> Double { let i = Sim.freqs.firstIndex { $0 >= f } ?? 0; return (b[i] - mb) - (a[i] - ma) }
        var o: [String] = []; if q.low < low * 0.88 { o.append(L("Scendi fino a \(Self.hz(q.low)) invece di \(Self.hz(low)).")) }
        if let p = peak, at(p.f) < -2 { o.append(L("Il rimbombo a \(Self.hz(p.f)) cala di \(Int((-at(p.f)).rounded())) dB.")) }
        if let d = dip, at(d.f) > 2 { o.append(L("Il buco a \(Self.hz(d.f)) si riempie di \(Int(at(d.f).rounded())) dB.")) }
        return o.isEmpty ? L("Sui bassi cambia poco.") : o.prefix(2).joined(separator: " ")
    }
}
extension Sound {
    /// Quanto si sente la differenza, senza decibel. Ai bassi 6 dB in meno suonano circa la metà.
    func plainChange(_ now: [Double], _ after: [Double]) -> String {
        let q = Sound(after), a = Learn.soft(now, 3), b = Learn.soft(after, 3), ma = Audio.level(Sim.freqs, a), mb = Audio.level(Sim.freqs, b); func at(_ f: Double) -> Double { let i = Sim.freqs.firstIndex { $0 >= f } ?? 0; return (b[i] - mb) - (a[i] - ma) }
        if let p = peak, p.db > 6, at(p.f) < -2 { let v = -at(p.f); return v >= 6 ? L("Il rimbombo cala di circa la metà") : v >= 3.5 ? L("Il rimbombo cala in modo netto") : L("Il rimbombo cala un po'") }
        if q.low < low * 0.88 { return L("Arrivano anche i bassi profondi") }
        if let d = dip, at(d.f) > 2 { return at(d.f) > 6 ? L("Il buco nei bassi si riempie quasi tutto") : L("Il buco nei bassi si riempie in parte") }
        return L("I bassi diventano più regolari")
    }
}
extension Project {
    /// Un punto della stanza detto a chi è seduto ad ascoltare.
    func whereIs(_ p: Pt) -> String {
        let a = angle(p), side = a < 0 ? L("a sinistra") : L("a destra"), row = abs(a) < 65 ? L("davanti \(side)") : abs(a) > 115 ? L("dietro \(side)") : L("di fianco \(side)")
        let dir = abs(a) < 12 ? L("davanti a te") : abs(a) > 168 ? L("dietro di te") : row
        let d = room.poly.indices.map { Sim.segment(p.x, p.y, room.poly[$0], room.poly[room.next($0)]) }.sorted()
        if d.count > 1, d[0] < 0.55, d[1] < 0.55 { return L("nell'angolo \(dir)") }; return d[0] < 0.6 ? L("contro il muro, \(dir)") : dir
    }
}
