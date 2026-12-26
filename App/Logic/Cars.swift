import Foundation

/// Un'auto vera: misure esterne, taglie degli altoparlanti di serie e dove stanno.
struct CarSpec: Identifiable, Equatable {
    enum High: Int { case typical, mirror, dash, handle; var name: String { switch self { case .typical: L("Vicino allo specchietto, posizione tipica"); case .mirror: L("Triangolo dello specchietto"); case .dash: L("Sopra il cruscotto"); case .handle: L("Vicino alla maniglia") } } }
    var brand: String; var name: String; var years: String; var kind: CarKind
    var size: (l: Double, w: Double, h: Double, base: Double)
    /// Diametri in mm. Dietro 0: la fonte non lo dice.
    var front: Int; var rear: Int
    /// Dietro nel fianco e non nella porta: le auto a tre porte.
    var side: Bool; var high: High; var source: String
    var id: String { brand + " " + name }
    static func == (a: CarSpec, b: CarSpec) -> Bool { a.id == b.id }
    static func inch(_ mm: Int) -> Double { switch mm { case 0..<115: 4; case 115..<150: 5.25; case 150..<185: 6.5; default: 8 } }

    /// Taglie: guida Norauto Italia (N), libretti Fiat e Citroën (L), guide di montaggio dei modelli recenti (G).
    private static let table = """
    Alfa Romeo|147|2005-2010|compatta|4.22|1.73|1.44|2.55|165|165|p|0|N
    Alfa Romeo|159|2005-2011|berlina|4.66|1.83|1.42|2.70|165|165|p|0|N
    Alfa Romeo|Giulietta|2010-2020|compatta|4.35|1.80|1.47|2.63|165|0|p|0|N
    Alfa Romeo|MiTo|2008-2018|utilitaria|4.06|1.72|1.45|2.51|165|100|f|0|N
    Audi|A1|2010-2018|utilitaria|3.95|1.74|1.42|2.47|165|0|f|0|N
    Audi|A3|2007-2012|compatta|4.24|1.77|1.42|2.58|165|165|p|0|N
    Audi|A3|2013-2020|compatta|4.31|1.79|1.43|2.64|200|0|p|0|N
    Audi|A4|2008-2015|berlina|4.70|1.83|1.43|2.81|200|165|p|0|N
    Audi|Q3|2011-2018|suv|4.38|1.83|1.61|2.60|165|165|p|0|N
    Citroën|C3|2009-2016|utilitaria|3.94|1.73|1.52|2.47|165|130|p|2|L
    Citroën|C4|2004-2010|compatta|4.26|1.77|1.46|2.61|165|130|p|0|N
    Dacia|Sandero|2012-2020|utilitaria|4.06|1.73|1.52|2.59|130|130|p|0|N
    Dacia|Duster|2018-2023|suv|4.34|1.80|1.69|2.67|165|165|p|0|G
    Fiat|500|2007-2024|utilitaria|3.55|1.63|1.49|2.30|165|100|f|0|N
    Fiat|500X|2015-2024|suv|4.25|1.80|1.60|2.57|165|165|p|0|G
    Fiat|Bravo|2007-2014|compatta|4.34|1.79|1.50|2.60|165|100|p|0|N
    Fiat|Grande Punto|2005-2012|utilitaria|4.03|1.69|1.49|2.51|165|130|p|3|L
    Fiat|Panda|2003-2012|utilitaria|3.54|1.59|1.54|2.30|165|130|p|3|L
    Fiat|Panda|2012 in poi|utilitaria|3.65|1.64|1.55|2.30|165|130|p|0|G
    Fiat|Punto|2003-2006|utilitaria|3.87|1.66|1.48|2.46|165|130|p|0|N
    Fiat|Punto Evo|2009-2018|utilitaria|4.06|1.69|1.49|2.51|165|100|p|0|N
    Fiat|Tipo|2016 in poi|compatta|4.37|1.79|1.49|2.64|165|130|p|0|G
    Ford|Fiesta|2008-2012|utilitaria|3.95|1.72|1.48|2.49|165|165|p|0|N
    Ford|Focus|2011-2018|compatta|4.36|1.82|1.47|2.65|165|165|p|0|N
    Ford|Ka|2009-2015|utilitaria|3.62|1.66|1.50|2.30|165|100|f|0|N
    Ford|Kuga|2008-2012|suv|4.44|1.84|1.68|2.69|165|165|p|0|N
    Jeep|Renegade|2014 in poi|suv|4.24|1.81|1.67|2.57|165|165|p|0|G
    Kia|Picanto|2011-2017|utilitaria|3.60|1.60|1.48|2.39|165|0|p|0|N
    Lancia|Ypsilon|2006-2011|utilitaria|3.81|1.70|1.53|2.39|165|165|f|0|N
    Lancia|Ypsilon|2011-2023|utilitaria|3.84|1.68|1.52|2.39|165|0|p|0|N
    Nissan|Micra|2008-2011|utilitaria|3.72|1.66|1.54|2.43|165|165|p|0|N
    Nissan|Qashqai|2007-2013|suv|4.32|1.78|1.61|2.63|165|0|p|0|N
    Opel|Astra|2010-2015|compatta|4.42|1.81|1.51|2.69|165|165|p|0|N
    Opel|Corsa|2000-2006|utilitaria|3.82|1.65|1.44|2.49|165|130|p|1|G
    Opel|Corsa|2009-2014|utilitaria|4.00|1.71|1.49|2.51|165|130|p|0|N
    Opel|Mokka|2013-2019|suv|4.28|1.78|1.65|2.56|165|165|p|0|N
    Peugeot|207|2006-2012|utilitaria|4.03|1.72|1.47|2.54|165|165|p|0|N
    Peugeot|208|2012-2019|utilitaria|3.96|1.74|1.46|2.54|165|0|p|0|N
    Peugeot|2008|2013-2019|suv|4.16|1.74|1.56|2.54|165|0|p|1|G
    Peugeot|3008|2016-2023|suv|4.45|1.84|1.62|2.68|165|165|p|1|G
    Renault|Clio|2005-2012|utilitaria|3.99|1.71|1.49|2.58|130|130|p|0|N
    Renault|Clio|2013-2019|utilitaria|4.06|1.73|1.45|2.59|165|0|p|0|N
    Renault|Megane|2009-2015|compatta|4.29|1.81|1.47|2.64|130|130|p|0|N
    Seat|Ibiza|2008-2017|utilitaria|4.05|1.69|1.45|2.47|165|165|p|0|N
    Seat|Leon|2009-2012|compatta|4.32|1.77|1.46|2.58|165|165|p|0|N
    Suzuki|Swift|2011-2017|utilitaria|3.85|1.70|1.51|2.43|165|0|p|0|N
    Toyota|Aygo|2014-2021|utilitaria|3.46|1.62|1.46|2.34|165|0|p|0|N
    Toyota|C-HR|2016-2023|suv|4.36|1.80|1.57|2.64|165|165|p|2|G
    Toyota|Yaris|2014-2020|utilitaria|3.95|1.70|1.51|2.51|165|165|p|0|N
    Volkswagen|Golf V|2004-2008|compatta|4.20|1.76|1.48|2.58|165|165|p|0|N
    Volkswagen|Golf VI|2008-2012|compatta|4.20|1.78|1.48|2.58|165|0|p|0|N
    Volkswagen|Golf VII|2012-2019|compatta|4.26|1.79|1.45|2.64|165|0|p|0|N
    Volkswagen|Passat|2015-2023|familiare|4.77|1.83|1.50|2.79|165|165|p|0|N
    Volkswagen|Polo|2009-2017|utilitaria|3.97|1.68|1.46|2.47|165|165|p|0|N
    Volkswagen|Tiguan|2016-2023|suv|4.49|1.84|1.65|2.68|165|165|p|0|N
    Volkswagen|up!|2012-2023|utilitaria|3.54|1.64|1.48|2.41|165|0|p|0|N
    """
    static let all: [CarSpec] = table.split(separator: "\n").compactMap { row in
        let c = row.trimmingCharacters(in: .whitespaces).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard c.count == 13, let k = CarKind(rawValue: c[3]), let l = Double(c[4]), let w = Double(c[5]), let h = Double(c[6]), let b = Double(c[7]), let f = Int(c[8]), let r = Int(c[9]), let t = Int(c[11]) else { return nil }
        return CarSpec(brand: c[0], name: c[1] + (table.components(separatedBy: "\(c[0])|\(c[1])|").count > 2 ? " " + String(c[2].prefix(4)) : ""), years: c[2], kind: k, size: (l, w, h, b), front: f, rear: r, side: c[10] == "f", high: High(rawValue: t) ?? .typical, source: c[12])
    }
    static let byID: [String: CarSpec] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    static let credit = L("Taglie da guida Norauto Italia, libretti Fiat e Citroën e guide di montaggio. Possono cambiare con l'allestimento: controlla prima di comprare.")

    /// Altoparlante di serie per taglia. Quello da 165 parte da uno di una Honda Civic misurato davvero (Fs 74,7 Hz, Qts 0,69, cono da 125,5 mm, 10 g); gli altri sono valori tipici.
    static func stock(_ mm: Int) -> Woofer {
        switch mm {
        case 0..<115: Woofer(name: "Di serie", fs: 120, qts: 0.85, qes: 1.05, vas: 2.2, re: 3.4, sd: 55, xmax: 1.5, pe: 20)
        case 115..<150: Woofer(name: "Di serie", fs: 95, qts: 0.75, qes: 0.92, vas: 4.8, re: 3.4, sd: 85, xmax: 2, pe: 25)
        case 150..<185: Woofer(name: "Di serie", fs: 74.7, qts: 0.69, qes: 0.83, vas: 9.7, re: 3.4, sd: 123.7, xmax: 2.5, pe: 40)
        default: Woofer(name: "Di serie", fs: 58, qts: 0.65, qes: 0.78, vas: 24, re: 3.4, sd: 210, xmax: 3.5, pe: 60)
        }
    }
}

/// L'abitacolo calcolato come una stanza piccola: ogni altoparlante al suo posto, tu al volante.
struct Cabin {
    var front: [Cx], rear: [Cx], sub: [Cx]
    private final class Box { var v: [String: Cabin] = [:]; let lock = NSLock() }
    private static let memo = Box()
    static func of(_ c: Car) -> Cabin {
        let key = c.kind.rawValue + (c.model ?? "") + (c.spec?.side == true ? "f" : "p"); memo.lock.lock(); defer { memo.lock.unlock() }
        if let v = memo.v[key] { return v }; let v = solve(c); memo.v[key] = v; return v
    }
    /// Misure interne ricavate da quelle esterne.
    static func inside(_ c: Car) -> (l: Double, w: Double, h: Double) { let s = c.size; return (c.kind.cabin * s.base / c.kind.size.base, s.w * 0.8, s.h * 0.76) }
    /// L'abitacolo come una stanza molto piccola. Davanti è x = 0.
    private static func room(_ c: Car) -> Room {
        let q = inside(c); var r = Room(); r.furniture = []; r.poly = [Pt(x: 0, y: 0), Pt(x: q.l, y: 0), Pt(x: q.l, y: q.w), Pt(x: 0, y: q.w)]
        // Davanti e ai lati vetro e lamiera, sotto moquette, sopra il cielo in stoffa.
        r.walls = [.vetro, .legno, .vetro, .vetro]; r.floor = .legno; r.top = .vetro; r.ceiling = Ceiling(kind: .flat, high: q.h, low: q.h); return r
    }
    /// Il colpo che parte dalle porte e, se c'è, dal sub: all'altezza delle orecchie.
    static func pulse(_ c: Car, seconds: Double = 0.022) -> Pulse? {
        let q = inside(c), g = Sim.grid(room(c)); guard g.cells.count > 20 else { return nil }; let (s, rec) = Wave.slice(g, q.h * 0.62); guard !rec.isEmpty else { return nil }
        var src = [g.spread(0.42, 0.05, 0.28), g.spread(0.42, q.w - 0.05, 0.28)]; if c.sub { src.append(g.spread(q.l - 0.25, q.w / 2, 0.25)) }
        let step = g.dt, every = max(1, Int((0.00012 / step).rounded())), frames = min(240, Int(seconds / (step * Double(every)))); var out = [Float](repeating: 0, count: frames * rec.count)
        let dt = Wave.movie(g, src, rec.map { $0.c[1] }, every: every, frames: frames, &out); guard dt > 0 else { return nil }
        let peak = (0..<frames).map { f -> Float in var m: Float = 0; for i in (f * rec.count)..<((f + 1) * rec.count) { m = max(m, abs(out[i])) }; return m }
        return Pulse(slice: s, frames: frames, dt: dt, data: out, peak: peak)
    }
    private static func solve(_ c: Car) -> Cabin {
        let q = inside(c), g = Sim.grid(room(c)), door = 0.42, back: (Double, Double) = c.spec?.side == true ? (1.72, 0.5) : (1.55, 0.3)
        // Le cinque sorgenti partono dai loro punti esatti e si ascoltano tutte dall'orecchio.
        let at = [(door, 0.05, 0.28), (door, q.w - 0.05, 0.28), (min(q.l - 0.1, back.0), 0.05, back.1), (min(q.l - 0.1, back.0), q.w - 0.05, back.1), (q.l - 0.25, q.w / 2, 0.25)].map { g.spread($0.0, $0.1, $0.2) }
        let used = Array(Set(at.flatMap { $0.map(\.0) })), place = Dictionary(uniqueKeysWithValues: used.enumerated().map { ($1, $0) })
        guard let h = Sim.run(g, from: g.spread(1.05, q.w * 0.27, q.h * 0.78), to: used.map { Sim.Ear(Int($0)) }, seconds: 0.6) else { let one = [Cx](repeating: Cx(1), count: Sim.nf); return Cabin(front: one, rear: one, sub: one) }
        func v(_ k: Int, _ i: Int) -> Cx { at[k].reduce(Cx(0)) { let o = place[$1.0]! * Sim.nf + i; return $0 + Cx(Double(h.re[o]), Double(h.im[o])) * Double($1.1) } }
        let half = 0.5.squareRoot(), idx = 0..<Sim.nf
        return Cabin(front: idx.map { (v(0, $0) + v(1, $0)) * half }, rear: idx.map { (v(2, $0) + v(3, $0)) * half }, sub: idx.map { v(4, $0) })
    }
}
