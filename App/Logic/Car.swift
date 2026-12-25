import Foundation

/// Auto di base: misure tipiche della categoria, non di un modello preciso.
enum CarKind: String, Codable, CaseIterable, Identifiable {
    case utilitaria, compatta, berlina, familiare, suv, furgone
    var id: String { rawValue }
    var name: String { switch self { case .suv: "SUV"; default: Ld(rawValue.capitalized) } }
    /// Lunghezza, larghezza, altezza, passo.
    var size: (l: Double, w: Double, h: Double, base: Double) { switch self { case .utilitaria: (3.6, 1.65, 1.5, 2.35); case .compatta: (4.25, 1.8, 1.46, 2.62); case .berlina: (4.7, 1.84, 1.45, 2.8); case .familiare: (4.65, 1.82, 1.49, 2.72); case .suv: (4.45, 1.85, 1.65, 2.65); case .furgone: (4.8, 1.9, 1.95, 3.0) } }
    /// Dal parabrezza al fondo dell'aria chiusa dentro.
    var cabin: Double { switch self { case .utilitaria: 2.0; case .compatta: 2.4; case .berlina: 2.3; case .familiare: 3.1; case .suv: 2.9; case .furgone: 3.6 } }
    /// Litri del bagagliaio.
    var trunk: Double { switch self { case .utilitaria: 220; case .compatta: 370; case .berlina: 480; case .familiare: 580; case .suv: 480; case .furgone: 2500 } }
    /// Posto nelle porte: pollici e profondità in mm.
    var door: (inch: Double, depth: Double) { switch self { case .utilitaria: (6.5, 60); case .compatta, .berlina, .familiare: (6.5, 68); case .suv: (6.5, 72); case .furgone: (6.5, 65) } }
    /// La berlina ha lo schienale tra bagagliaio e abitacolo: qualcosa si perde.
    var closed: Bool { self == .berlina }
}
struct Car: Codable, Equatable {
    var kind = CarKind.compatta
    var front = "Di serie"; var frontW = Car.stock; var rear = true
    var tweeter = true; var sub = true
    var cut = 80.0; var frontWatt = 50.0; var subGain = 0.0
    var silent = false
    /// Auto vera scelta dal catalogo, vuoto se è una categoria.
    var model: String?
    /// Woofer da porta qualunque, come quelli montati in fabbrica.
    static let stock = CarSpec.stock(165)
}
struct CarCurve { var sum: [Double]; var sub: [Double]; var front: [Double] }
extension Car {
    var spec: CarSpec? { model.flatMap { CarSpec.byID[$0] } }
    var size: (l: Double, w: Double, h: Double, base: Double) { spec?.size ?? kind.size }
    var stockFront: Bool { front == "Di serie" }
    /// Quello che suona davvero nelle porte: di serie segue la taglia dell'auto.
    var woofer: Woofer { stockFront ? CarSpec.stock(spec?.front ?? 165) : frontW }
    var rearW: Woofer { CarSpec.stock(spec.map { $0.rear == 0 ? 130 : $0.rear } ?? 165) }
    var doorInch: Double { spec.map { CarSpec.inch($0.front) } ?? kind.door.inch }
    /// Sceglie un'auto vera e rimette gli altoparlanti di serie.
    mutating func pick(_ s: CarSpec) { model = s.id; kind = s.kind; front = "Di serie"; frontW = CarSpec.stock(s.front); rear = true; tweeter = true }
    /// Quanto l'abitacolo alza il sub, rispetto ai medi.
    func boost(_ f: Double) -> Double {
        let h = Cabin.of(self).sub, d = h.map { dB($0.abs) }; let ref = Sim.freqs.indices.filter { Sim.freqs[$0] > 110 }, m = ref.map { d[$0] }.reduce(0, +) / Double(max(1, ref.count))
        guard let k = Sim.freqs.firstIndex(where: { $0 >= f }) else { return 0 }; if k == 0 { return d[0] - m }; let t = log(f / Sim.freqs[k - 1]) / log(Sim.freqs[k] / Sim.freqs[k - 1]); return d[k - 1] * (1 - t) + d[k] * t - m
    }
    /// Punto in cui la spinta comincia a sentirsi.
    var knee: Double { 343 / (2 * Cabin.inside(self).l) }
    static let freqs = Sim.freqs
    /// Livello seduti al volante, con ogni altoparlante al suo posto.
    func curve(_ w: Woofer, _ b: Box) -> CarCurve {
        let cab = Cabin.of(self), fw = woofer, rw = rearW; var c = CarCurve(sum: [], sub: [], front: []); var door = Box(kind: .chiusa); door.w = 60; door.h = 60; door.d = silent ? 14 : 22; door.t = 0.1; door.loss = 0; door.back = .passante
        let loss = pow(10, (subGain - (kind.closed ? 3 : 0)) / 20); var plus: [Double] = [], minus: [Double] = []
        for (i, f) in Self.freqs.enumerated() {
            var s = Cx(0); if sub { s = Audio.response(w, b, f) * Reach.gain(w, b, f); s = s * Audio.filter(.lr4, high: false, cut, f) * cab.sub[i]; s = s * loss }
            // Porta non trattata: perde aria e i bassi si annullano.
            let leak: Double = silent ? 1 : 1 / (1 + pow(130 / f, 2)).squareRoot(), hp: Cx = sub ? Audio.filter(.lr4, high: true, cut, f) : Cx(1)
            let pass: Cx = hp * leak, size: Double = (rw.sd / fw.sd).squareRoot()
            let a: Cx = Audio.response(fw, door, f) * pass * cab.front[i]; var r = Cx(0); if rear { r = Audio.response(rw, door, f) * pass * cab.rear[i]; r = r * size }; let m: Cx = a + r
            c.sub.append(sub ? dB(s.abs) : -99); c.front.append(dB(m.abs)); plus.append(dB((s + m).abs)); minus.append(dB((s + m * -1).abs))
        }
        // La fase del sub si sceglie a orecchio in due posizioni: si tiene quella che suona più piena all'incrocio.
        let near = Self.freqs.indices.filter { Self.freqs[$0] > cut * 0.7 && Self.freqs[$0] < cut * 1.4 }
        var up = 0.0, down = 0.0; for k in near { up += plus[k]; down += minus[k] }; c.sum = up >= down ? plus : minus; return c
    }
    /// Dove comincia a suonare davvero: 6 dB sotto la media tra 40 e 120 Hz.
    func depth(_ w: Woofer, _ b: Box) -> Double { let c = curve(w, b).sum, m = zip(Self.freqs, c).filter { $0.0 > 40 && $0.0 < 120 }.map(\.1), a = m.reduce(0, +) / Double(m.count); return zip(Self.freqs, c).first { $0.1 > a - 6 }?.0 ?? 18 }
    /// Corrente chiesta all'impianto dell'auto con ampli in classe D, e cavo per una caduta sotto il 3%.
    static func wiring(_ watt: Double, metres: Double = 5) -> (amps: Double, mm2: Double, fuse: Double) {
        let a = watt / (13.8 * 0.8), need = 2 * 0.0175 * metres * a * 0.55 / (13.8 * 0.03), sizes = [4.0, 6, 10, 16, 21, 25, 35, 50, 70], s = sizes.first { $0 >= need } ?? 70, fuses = [15.0, 20, 25, 30, 40, 50, 60, 80, 100, 125, 150, 200, 250]; return (a, s, fuses.first { $0 >= a } ?? (a / 50).rounded(.up) * 50)
    }
    var totalWatt: Double { (rear ? 4 : 2) * frontWatt }
}
extension Chooser {
    /// Sub per il bagagliaio: massimo un quinto dello spazio, con la spinta dell'abitacolo già contata.
    static func carSub(_ all: [Driver], _ c: Car, litres: Double, amp: Double, prices: [String: Double]) -> [Pick] { pick(all, Wish(sub: true, litres: litres, low: 28, maxInch: litres < 25 ? 10 : 12.5, amp: amp), prices: prices, gain: c.boost) }
    /// Porte: contano diametro, profondità, 4 ohm e quanto scende.
    static func carDoor(_ all: [Driver], _ c: Car, prices: [String: Double]) -> [(driver: Driver, f3: Double, db: Double)] {
        var door = Box(kind: .chiusa); door.w = 60; door.h = 60; door.d = 14; door.t = 0.1; door.loss = 0; door.back = .passante; door.watt = c.frontWatt; var r: [(driver: Driver, f3: Double, db: Double, s: Double)] = []
        for d in all { guard d.kind != "guitar_bass", let w = d.woofer, d.inches >= max(3.5, c.doorInch - 1.6), d.inches <= c.doorInch + 0.2, let deep = d.depth, deep <= c.kind.door.depth, (d.ohm ?? 8) <= 4.5, (d.hi ?? 0) >= (c.doorInch > 7 ? 1500 : 3000) else { continue }; let f = Audio.f3(w, door), m = [80.0, 100, 150].map { Enclosure.maxSPL(w, door, $0, watt: min(c.frontWatt, w.pe)).db }.min()!; r.append((d, f, m, m - max(0, log2(f / 60)) * 5 + ((d.sens ?? 86) - 86) * 0.4)) }
        return r.sorted { $0.s > $1.s }.prefix(25).map { ($0.driver, $0.f3, $0.db) }
    }
}
