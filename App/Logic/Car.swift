import Foundation

/// Auto di base: misure tipiche della categoria, non di un modello preciso.
enum CarKind: String, Codable, CaseIterable, Identifiable {
    case utilitaria, compatta, berlina, familiare, suv, furgone
    var id: String { rawValue }
    var name: String { switch self { case .suv: "SUV"; default: rawValue.capitalized } }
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
    /// Woofer da porta qualunque, come quelli montati in fabbrica.
    static let stock = Woofer(name: "Di serie", fs: 75, qts: 0.75, qes: 0.9, vas: 12, re: 3.4, sd: 130, xmax: 2.5, pe: 40)
}
struct CarCurve { var sum: [Double]; var sub: [Double]; var front: [Double] }
extension Car {
    /// L'aria chiusa dell'abitacolo spinge i bassi: sale di 12 dB per ottava sotto una certa frequenza, fino a un tetto perché l'auto non è stagna.
    func boost(_ f: Double) -> Double { let fc = 343 / (2 * kind.cabin), g = 20 * log10(1 + pow(fc / f, 2) * 0.8); return min(22, g) }
    /// Punto in cui la spinta comincia a sentirsi.
    var knee: Double { 343 / (2 * kind.cabin) }
    static let freqs: [Double] = (0..<110).map { 18 * pow(300 / 18, Double($0) / 109) }
    /// Livello con 1 W su ogni cosa, seduti davanti. Fronte e sub si sommano in potenza: in un'auto le fasi cambiano troppo da punto a punto.
    func curve(_ w: Woofer, _ b: Box) -> CarCurve {
        var c = CarCurve(sum: [], sub: [], front: []); var door = Box(kind: .chiusa); door.w = 60; door.h = 60; door.d = silent ? 14 : 22; door.t = 0.1; door.loss = 0; door.back = .passante
        let loss = kind.closed ? -3.0 : 0
        for f in Self.freqs {
            let s = sub ? dB((Audio.response(w, b, f) * Reach.gain(w, b, f) * Audio.filter(.lr4, high: false, cut, f)).abs) + boost(f) + subGain + loss : -99
            // Porta non trattata: perde aria e i bassi si annullano.
            let leak = silent ? 0 : 20 * log10(1 / (1 + pow(95 / f, 2)).squareRoot())
            let m = dB((Audio.response(frontW, door, f) * (sub ? Audio.filter(.lr4, high: true, cut, f) : Cx(1))).abs) + boost(f) + leak
            c.sub.append(s); c.front.append(m); c.sum.append(10 * log10(pow(10, s / 10) + pow(10, m / 10)))
        }
        return c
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
        for d in all { guard d.kind != "guitar_bass", let w = d.woofer, d.inches >= 5, d.inches <= c.kind.door.inch + 0.2, let deep = d.depth, deep <= c.kind.door.depth, (d.ohm ?? 8) <= 4.5, (d.hi ?? 0) >= 3000 else { continue }; let f = Audio.f3(w, door), m = [80.0, 100, 150].map { Enclosure.maxSPL(w, door, $0, watt: min(c.frontWatt, w.pe)).db }.min()!; r.append((d, f, m, m - max(0, log2(f / 60)) * 5 + ((d.sens ?? 86) - 86) * 0.4)) }
        return r.sorted { $0.s > $1.s }.prefix(25).map { ($0.driver, $0.f3, $0.db) }
    }
}
