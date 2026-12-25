import Foundation

/// La cassa che hai progettato, misurata senza stanza: microfono a 2 metri, all'altezza del tweeter.
/// Coni come pistoni ideali, crossover ideale e i bordi del frontale che rimandano il suono.
struct Chamber: Equatable {
    /// Metri; il centro è il tweeter. `y` è l'altezza di ogni woofer rispetto a lui.
    var w: Double, top: Double, bottom: Double
    var cones: [Double], a: Double, dome: Double, tweeterFs: Double
    var woofer: Woofer, box: Box, passive: Passive
    /// Le curve vere di woofer e tweeter, se le hai caricate.
    var low: Trace?, high: Trace?
    init(box b: Box, woofer d: Woofer, passive p: Passive, dome r: Double = 0.0152, tweeterFs t: Double = 900, low l: Trace? = nil, high hi: Trace? = nil) {
        let f = Build.front(b, d, main: true); w = b.w / 100; top = max(0.03, (b.h - f.tweeter) / 100); bottom = max(0.03, f.tweeter / 100)
        cones = Build.cones(b, d, main: true).map { ($0 - f.tweeter) / 100 }; a = (max(20, d.sd) / 1e4 / Double.pi).squareRoot(); dome = r; tweeterFs = t; woofer = d; box = b; passive = p; low = l; high = hi
    }
    static let far = 2.0
    static let freqs: [Double] = (0...112).map { 25 * pow(800, Double($0) / 112) }
    /// Una direzione: gradi di lato e in alto.
    static func ray(_ side: Double, _ up: Double) -> SIMD3<Double> { let s = side * Double.pi / 180, u = up * Double.pi / 180; return SIMD3(sin(s) * cos(u), sin(u), cos(s) * cos(u)) }
    /// Quanto stringe un cono di raggio r: 1 davanti, sempre meno di lato.
    private static func piston(_ k: Double, _ r: Double, _ s: Double) -> Double { let x = k * r * s; return x < 0.02 ? 1 : 2 * j1(x) / x }
    /// La cassa come una sfera rigida dello stesso volume, con un cono sopra: la soluzione esatta dice quanto suono gira di lato e dietro finché l'onda è più grande del mobile.
    private struct Ball {
        var c: [Cx] = [], size = 0.0
        init(_ f: Double, _ ra: Double, _ cone: Double) {
            let k: Double = 2 * Double.pi * f / 343, x = k * ra, n = Int(x + 10), al: Double = asin(min(0.99, cone / ra))
            func hankel(_ z: Double, _ m: Int) -> [Cx] { var h = [Cx(sin(z) / z, cos(z) / z)]; h.append(Cx(sin(z) / (z * z) - cos(z) / z, cos(z) / (z * z) + sin(z) / z)); for i in 1..<max(2, m) { h.append(h[i] * (Double(2 * i + 1) / z) + h[i - 1] * -1) }; return h }
            size = x; let hx = hankel(x, n + 1), p = Ball.legendre(cos(al), n + 1)
            // Da lontano, come si misura: la distanza non pesa, conta solo la direzione.
            for m in 0..<n { let slope: Cx = m == 0 ? hx[1] * -1 : hx[m - 1] + hx[m] * (-Double(m + 1) / x), u: Double = m == 0 ? (1 - cos(al)) / 2 : (p[m - 1] - p[m + 1]) / 2; c.append([Cx(0, 1), Cx(-1), Cx(0, -1), Cx(1)][m % 4] / slope * u) }
        }
        static func legendre(_ x: Double, _ n: Int) -> [Double] { var p = [1.0, x]; for m in 1..<max(2, n) { p.append((Double(2 * m + 1) * x * p[m] - Double(m) * p[m - 1]) / Double(m + 1)) }; return p }
        func level(_ z: Double) -> Double { let p = Ball.legendre(max(-1, min(1, z)), c.count); var o = Cx(0); for m in c.indices { o = o + c[m] * p[m] }; return o.abs * pow(10, Chamber.square(size, z) / 20) }
    }
    /// Quanto una cassa vera, con gli spigoli, si scosta dalla sfera: righe per grandezza rispetto all'onda, colonne ogni 15 gradi. Calcolato risolvendo l'equazione delle onde intorno a cinque mobili diversi.
    private static let sizes = [0.3, 0.6, 0.9, 1.2, 1.6, 2, 2.5, 3.2, 4, 5, 6.3, 8]
    private static let edgy: [[Double]] = [
        [0, 0, 0, 0, -0.1, -0.1, -0.1, -0.1, -0.1, -0.1, -0.1, -0.1, -0.1], [0, 0, 0, -0.1, -0.1, -0.2, -0.3, -0.4, -0.5, -0.4, -0.4, -0.4, -0.4], [0, 0, 0.1, 0.1, 0.1, 0, -0.2, -0.4, -0.6, -0.6, -0.6, -0.5, -0.5],
        [0, 0, 0.1, 0.2, 0.4, 0.4, 0.3, -0.1, -0.6, -0.7, -0.6, -0.5, -0.4], [0, -0.1, -0.3, -0.5, -0.4, -0.2, 0, -0.2, -1.2, -2, -1.8, -1.5, -1.4], [0, -0.1, -0.5, -1.1, -1.6, -1.6, -1.1, -0.9, -1.5, -3.7, -3.9, -3.2, -3],
        [0, -0.1, -0.4, -0.9, -1.7, -2.5, -2.3, -1.4, -1.1, -2.9, -6.1, -4.7, -4.3], [0, -0.2, -0.8, -1.4, -1.9, -2.8, -4, -3.2, -1.4, -1.1, -6.5, -6.8, -6], [0, -0.2, -0.8, -1.9, -3, -3.4, -3.7, -4.3, -2.7, -1.2, -2.7, -8.2, -7],
        [0, -0.3, -1.1, -1.8, -2.4, -3, -3, -3.1, -3.3, -0.2, 0.9, -10.8, -7.7], [0, -0.1, -0.2, -0.4, -0.6, -0.8, -1.2, -1.2, -0.9, -0.2, 2, -4.3, -5.8], [0, 0.3, 0.9, 1.3, 1.3, 0.3, -0.9, -2.7, -3.4, -1.6, 1, 3, -5.2]]
    private static func square(_ x: Double, _ z: Double) -> Double {
        let t: Double = acos(max(-1, min(1, z))) * 12 / Double.pi, j = min(11, Int(t)), b: Double = t - Double(j); func at(_ i: Int) -> Double { edgy[i][j] * (1 - b) + edgy[i][j + 1] * b }
        if x <= sizes[0] { return at(0) * x / sizes[0] }; var i = 0; while i < 10, x > sizes[i + 1] { i += 1 }
        let a: Double = min(1, log(x / sizes[i]) / log(sizes[i + 1] / sizes[i])); return at(i) * (1 - a) + at(i + 1) * a
    }
    /// Raggio della sfera: di una torre conta il pezzo intorno all'altoparlante, non tutta l'altezza.
    private var ball: Double { let h: Double = min(top + bottom, 1.6 * w), v: Double = w * h * box.d / 100; return pow(3 * v / 4 / Double.pi, 1 / 3) }
    /// Vicino a 1 vale la sfera, vicino a 0 valgono i bordi e il cono piatto.
    private func round(_ f: Double) -> Double { let x: Double = 2 * Double.pi * f / 343 * ball, t: Double = max(0, min(1, log2(11 / x))); return t * t * (3 - 2 * t) }
    /// I bordi del frontale visti da un altoparlante: dove sono, quanto distano e quanta parte del giro coprono.
    private func rim(_ y: Double) -> [(SIMD3<Double>, Double, Double)] {
        let n = 48; return (0..<n).map { i in
            let t: Double = (Double(i) + 0.5) / Double(n) * 2 * Double.pi, c: Double = cos(t), s: Double = sin(t), ex: Double = abs(c) < 1e-6 ? 9 : w / 2 / abs(c), ey: Double = abs(s) < 1e-6 ? 9 : (s > 0 ? top - y : bottom + y) / abs(s), l: Double = max(0.01, min(ex, ey)); return (SIMD3(c * l, y + s * l, 0), l, 1 / Double(n)) }
    }
    /// Un altoparlante sul mobile, sentito dal microfono in quella direzione.
    private func one(_ y: Double, _ r: Double, _ f: Double, _ u: SIMD3<Double>, _ edge: [(SIMD3<Double>, Double, Double)]) -> Cx {
        let k: Double = 2 * Double.pi * f / 343, m = u * Chamber.far, v = m - SIMD3(0, y, 0), d: Double = (v * v).sum().squareRoot(), z: Double = v.z / d, off: Double = max(0, 1 - z * z).squareRoot()
        // Davanti arriva il suono diretto; passato il fianco resta solo quello che gira intorno ai bordi.
        let g0: Double = min(1, max(0, 0.5 + z / 0.35)), g: Double = g0 * g0 * (3 - 2 * g0), near = Chamber.piston(k, r, 1), shade: Double = z < 0 ? 1 / (1 + k * w * -z * 0.6).squareRoot() : 1
        var s = Cx(0); for e in edge { let q = m - e.0, l: Double = (q * q).sum().squareRoot(), t: Double = k * (e.1 + l - d); s = s + Cx(cos(t), -sin(t)) * (e.2 * d / l) }
        let direct: Double = g * Chamber.piston(k, r, off), t: Double = k * (d - Chamber.far), sum = Cx(direct) + s * ((0.5 - g) * near * shade); return sum * Cx(cos(t), -sin(t)) * (Chamber.far / d)
    }
    /// Compensazione del mobile: i bassi del woofer tornano su di quanto hai scelto.
    private func lift(_ f: Double) -> Cx { guard let d = passive.step, d > 0 else { return Cx(1) }; let g: Double = pow(10, d / 20), x: Double = f / (step * 0.7), k: Double = g.squareRoot(); return Cx(g, x * k) / Cx(1, x * k) }
    /// Il segnale che arriva a ogni via dopo il crossover, con il carattere dell'altoparlante: quello vero se c'è la sua curva, altrimenti piatto con il suo calo naturale.
    private var drive: [(Cx, Cx)] {
        let fs = Chamber.freqs, fc = passive.fc
        // Sotto i 200 Hz comanda la cassa, che si calcola: la curva del produttore entra piano da lì in su. I due si portano allo stesso livello, come fa la resistenza sul tweeter.
        let cone = low.map { t -> [Cx] in let z = t.mean(250, max(500, fc * 0.7)), v = { (f: Double) -> Double in let k: Double = max(0, min(1, log2(f / 150))); return (t.level(f) - z) * k }; return Trace.minimum(fs.map(v), at: fs, level: v) }
        let dome = high.map { t -> [Cx] in let z = t.mean(fc * 1.3, 10000), v = { (f: Double) -> Double in max(-80, t.level(f) - z) }; return Trace.minimum(fs.map(v), at: fs, level: v) }
        // Con 12 dB per ottava il tweeter va collegato al contrario, come dice la pagina del crossover.
        let sign: Double = passive.slope == .lr2 ? -1 : 1
        return fs.indices.map { i in
            let f = fs[i], x: Double = f / tweeterFs, own: Cx = dome?[i] ?? Cx(-x * x) / Cx(1 - x * x, x / 0.7), w: Cx = Audio.response(woofer, box, f) * (cone?[i] ?? Cx(1))
            return (w * Audio.filter(passive.slope, high: false, fc, f) * lift(f), own * Audio.filter(passive.slope, high: true, fc, f) * sign) }
    }
    /// Livello in dB a tutte le frequenze per ogni direzione, prima di mettere lo zero.
    func raw(_ rays: [SIMD3<Double>]) -> [[Double]] {
        let edges = cones.map(rim), high = rim(0), ahead = Chamber.ray(0, 0), mixes = Chamber.freqs.map(round), back = rays.contains { $0.z < 0.3 }, big = Chamber.freqs.indices.map { mixes[$0] > 0 || back ? Ball(Chamber.freqs[$0], ball, a) : nil }, small = Chamber.freqs.indices.map { mixes[$0] > 0 || back ? Ball(Chamber.freqs[$0], ball, dome) : nil }
        /// Di quanto correggere: il davanti resta quello dei bordi, di lato si segue la sfera.
        func fix(_ y: Double, _ r: Double, _ i: Int, _ u: SIMD3<Double>, _ e: [(SIMD3<Double>, Double, Double)], _ b: Ball?) -> Cx {
            let f = Chamber.freqs[i], p = one(y, r, f, u, e); guard let b else { return p }; let v = u * Chamber.far - SIMD3(0, y, 0), z: Double = v.z / (v * v).sum().squareRoot(); if z > 0.9999 { return p }
            // Di lato e dietro vale sempre la soluzione esatta: i bordi da soli darebbero troppo poco.
            let q: Double = max(0, min(1, (0.26 - z) / 0.52)), mix: Double = max(mixes[i], q * q * (3 - 2 * q)); if mix <= 0 { return p }
            let want: Double = b.level(z) / b.level(1) * one(y, r, f, ahead, e).abs; return p * pow(want / max(1e-6, p.abs), mix)
        }
        let drive = drive, n = Double(max(1, cones.count))
        return rays.map { u in Chamber.freqs.indices.map { i in
            var p = Cx(0); for (y, e) in zip(cones, edges) { p = p + fix(y, a, i, u, e, big[i]) }; let share: Double = 1 / n
            return max(-60, dB((p * share * drive[i].0 + fix(0, dome, i, u, high, small[i]) * drive[i].1).abs)) } }
    }
    /// Lo zero: la media davanti tra 300 Hz e 3 kHz.
    var zero: Double { let v = raw([Chamber.ray(0, 0)])[0], s = zip(Chamber.freqs, v).filter { $0.0 >= 300 && $0.0 <= 3000 }.map(\.1); return s.reduce(0, +) / Double(max(1, s.count)) }
    /// Una curva sola, per quando giri la cassa.
    func curve(_ side: Double, _ up: Double, zero z: Double) -> [Double] { raw([Chamber.ray(side, up)])[0].map { $0 - z } }

    struct Report {
        var zero = 0.0, front: [Double] = [], window: [Double] = [], power: [Double] = []
        /// Di lato da 0 a 90 gradi, ogni 5; in alto e in basso da -30 a 30, ogni 5.
        var side: [[Double]] = [], tall: [[Double]] = []
        /// Quanto la cassa punta in avanti, in dB.
        var focus: [Double] { zip(window, power).map { $0 - $1 } }
        static func mean(_ v: [Double], _ lo: Double, _ hi: Double) -> Double { let s = zip(Chamber.freqs, v).filter { $0.0 >= lo && $0.0 <= hi }.map(\.1); return s.reduce(0, +) / Double(max(1, s.count)) }
        /// Più e meno quanto, davanti, da 200 Hz a 10 kHz.
        var ripple: Double { let s = zip(Chamber.freqs, front).filter { $0.0 >= 200 && $0.0 <= 10000 }.map(\.1); return ((s.max() ?? 0) - (s.min() ?? 0)) / 2 }
        /// Dove davanti scende di 6 dB sotto lo zero, scendendo.
        var low: Double { guard let i = front.indices.reversed().first(where: { Chamber.freqs[$0] < 300 && front[$0] < -6 }) else { return Chamber.freqs[0] }; return Chamber.freqs[min(front.count - 1, i + 1)] }
        /// Fin dove puoi spostarti di lato prima di perdere 6 dB in una delle tre ottave tra 1 e 8 kHz.
        var wide: Int { ((side.firstIndex { v in [1000.0, 2000, 4000].contains { Report.mean(front, $0, $0 * 2) - Report.mean(v, $0, $0 * 2) > 6 } } ?? side.count) - 1) * 5 }
        /// Quanto si perde intorno al taglio alzandosi o abbassandosi di 15 gradi: il caso peggiore.
        func dip(_ fc: Double) -> Double { guard tall.count == 13 else { return 0 }; let a = Report.mean(front, fc * 0.8, fc * 1.25); return max(0, max(a - Report.mean(tall[3], fc * 0.8, fc * 1.25), a - Report.mean(tall[9], fc * 0.8, fc * 1.25))) }
    }
    func measure() -> Report {
        var r = Report(); let z = zero; r.zero = z; func cut(_ v: [[Double]]) -> [[Double]] { v.map { $0.map { $0 - z } } }
        r.side = cut(raw((0...18).map { Chamber.ray(Double($0) * 5, 0) })); r.tall = cut(raw((-6...6).map { Chamber.ray(0, Double($0) * 5) })); r.front = r.side[0]
        func power(_ v: [([Double], Double)]) -> [Double] { Chamber.freqs.indices.map { i in let t = v.reduce(0) { $0 + $1.1 }; return 10 * log10(v.reduce(0) { $0 + pow(10, $1.0[i] / 10) * $1.1 } / t) } }
        // Finestra d'ascolto: davanti, 10 gradi sopra e sotto, 10, 20 e 30 di lato.
        r.window = power([(r.front, 1), (r.tall[4], 1), (r.tall[8], 1), (r.side[2], 2), (r.side[4], 2), (r.side[6], 2)])
        // Tutto il suono che esce: due giri completi, ogni direzione pesata per quanta sfera copre.
        let ring = cut(raw((0...12).map { Chamber.ray(Double($0) * 15, 0) })), wheel = cut(raw((1..<24).filter { $0 != 12 }.map { i in let a = Double(i) * 15 * Double.pi / 180; return SIMD3(0, sin(a), cos(a)) })), at = (1..<24).filter { $0 != 12 }
        func cap(_ d: Double) -> Double { let h = 7.5 * Double.pi / 180, t = d * Double.pi / 180; return cos(max(0, t - h)) - cos(min(Double.pi, t + h)) }
        var all: [([Double], Double)] = []; for (i, v) in ring.enumerated() { all.append((v, cap(Double(i) * 15) * (i == 0 || i == 12 ? 1 : 0.5))) }
        for (i, v) in zip(at, wheel) { let d = Double(i) * 15; all.append((v, cap(d > 180 ? 360 - d : d) * 0.25)) }
        r.power = power(all); return r
    }
    /// Il gradino del mobile: sotto questa frequenza il suono gira dietro invece di venire avanti.
    var step: Double { 115 / max(0.05, w) }
    /// Oltre questa il woofer stringe troppo per passare bene la mano al tweeter.
    var handover: Double { 343 * 2 / (2 * Double.pi * a) }
}
