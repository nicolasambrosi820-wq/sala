import Foundation

/// Quanto assorbono i materiali su sei bande, non su un numero solo.
/// Il cartongesso è la media tra la tabella e quello misurato in una stanza vera vuota (Hoshi e altri, Applied Sciences 2021, 11, 2709).
/// Le righe vengono dalle tabelle pubblicate: il database di Pyroomacoustics (raccolta di Vorländer, "Auralization")
/// e quella della Cornell University (DEA 3500). Dove una voce dell'app sta tra due righe si usa la loro media.
enum Bands {
    static let hz: [Double] = [125, 250, 500, 1000, 2000, 4000]
    static func name(_ k: Int) -> String { hz[k] < 1000 ? "\(Int(hz[k])) Hz" : "\(Int(hz[k] / 1000)) kHz" }
    /// Quanto si mangia l'aria per ogni metro, a 20 gradi e metà umidità: conta solo sugli acuti.
    static let air: [Double] = [0.0001, 0.0003, 0.0006, 0.0011, 0.0021, 0.0067]
    /// Una persona seduta, in metri quadri.
    static let body: [Double] = [0.14, 0.21, 0.5, 0.62, 0.72, 0.70]
    /// Imbottito coperto di stoffa e di pelle, rispetto ai 500 Hz della stoffa.
    static let cloth: [Double] = [0.57, 0.78, 1, 1.16, 1.06, 0.91], hide: [Double] = [0.52, 0.65, 0.75, 0.79, 0.75, 0.65]
}
extension Mat {
    var bands: [Double] {
        switch self {
        case .muro: [0.02, 0.02, 0.03, 0.03, 0.04, 0.05]
        case .mattone: [0.01, 0.02, 0.02, 0.03, 0.03, 0.04]
        case .gesso: [0.20, 0.085, 0.05, 0.05, 0.065, 0.08]
        case .vetro: [0.20, 0.08, 0.06, 0.04, 0.03, 0.02]
        case .legno: [0.28, 0.22, 0.17, 0.09, 0.10, 0.11]
        case .parquet: [0.12, 0.08, 0.07, 0.07, 0.06, 0.06]
        case .piastrelle: [0.01, 0.01, 0.015, 0.02, 0.02, 0.02]
        case .moquette: [0.04, 0.09, 0.22, 0.42, 0.51, 0.58]
        case .tenda: [0.10, 0.28, 0.50, 0.60, 0.65, 0.72]
        case .trappola: [0.60, 0.80, 0.90, 0.90, 0.90, 0.90]
        case .aperto: [0.99, 1, 1, 1, 1, 1]
        case .fonda: [0.85, 0.92, 0.95, 0.95, 0.95, 0.95]
        // Pannelli di fibra minerale appesi a una griglia (stessa raccolta, "Fissured ceiling tile").
        case .quadrotti: [0.49, 0.53, 0.53, 0.75, 0.92, 0.99]
        }
    }
    /// Assorbimento a 125 Hz, dove stanno i rimbombi, e a 500 Hz, dove sta l'eco delle voci.
    /// I quadrotti sono sottili: sotto i 100 Hz assorbono molto meno che a 125, e lì nessuno pubblica misure. Vale la lana da 18 mm con 20 cm d'aria dietro: a 125 Hz lo stesso conto dà 0,49, come la misura pubblicata.
    var alpha: Double { self == .quadrotti ? 0.2 : bands[0] }
    var mid: Double { bands[2] }
    /// Il massimo credibile a 125 Hz per questo materiale: la misura può correggerlo fin qui, non oltre.
    var most: Double {
        switch self { case .muro, .mattone: 0.12; case .piastrelle: 0.05; case .gesso, .vetro: 0.35; case .legno: 0.42; case .parquet: 0.2; case .moquette: 0.12; case .tenda: 0.36; case .trappola: 0.6; case .aperto: 0.99; case .fonda: 0.85; case .quadrotti: 0.4 }
    }
    /// Quanto assorbe davvero a 125 Hz, dopo la correzione della misura.
    func soaked(_ damp: Double) -> Double { alpha >= 0.6 ? alpha : max(alpha * min(1, damp), min(most, alpha * damp)) }
}
extension Curtain {
    /// Cotone leggero quasi teso, tessuto fitto a 9 cm dal vetro, cotone da mezzo chilo al metro ben arricciato.
    var bands: [Double] {
        switch self {
        case .leggera: [0.03, 0.12, 0.15, 0.27, 0.37, 0.42]
        case .media: [0.06, 0.10, 0.38, 0.63, 0.70, 0.73]
        case .pesante: [0.30, 0.45, 0.65, 0.56, 0.59, 0.71]
        }
    }
    var mid: Double { bands[2] }
}
/// Tappeti misurati, dal più sottile a quello alto col sottotappeto: in mezzo si va in proporzione allo spessore.
enum Pile {
    static let rows: [(mm: Double, a: [Double])] = [(3, [0.02, 0.04, 0.08, 0.20, 0.35, 0.40]), (6, [0.03, 0.09, 0.22, 0.42, 0.51, 0.58]), (12, [0.08, 0.08, 0.30, 0.60, 0.75, 0.80]), (20, [0.10, 0.40, 0.62, 0.70, 0.63, 0.88])]
    static func bands(_ mm: Double) -> [Double] {
        if mm <= rows[0].mm { return rows[0].a }; guard let k = rows.firstIndex(where: { $0.mm >= mm }) else { return rows[rows.count - 1].a }
        let a = rows[k - 1], b = rows[k], t: Double = (mm - a.mm) / (b.mm - a.mm); return a.a.indices.map { a.a[$0] + (b.a[$0] - a.a[$0]) * t }
    }
}
extension Furniture {
    /// Spessore del morbido in millimetri: il pelo del tappeto o l'imbottitura di divani, poltrone e letti.
    var plush: Double { thick ?? (kind == .tappeto ? 6 : 150) }
    static let piles: [Double] = [3, 6, 12, 20], pads: [Double] = [80, 150, 250]
    /// La stessa regola della norma, contata sul volume che c'è davvero sui ripiani.
    var stuffed: Double { kind == .libreria ? min(1, max(0.05, fill ?? 1)) : 1 }
    var padded: Bool { switch kind { case .divano, .poltrona, .pouf, .letto, .lettoDoppio: true; default: false } }
    /// Metri quadri di assorbimento su una delle sei bande.
    func soak(_ k: Int) -> Double {
        func soft(_ base: Double) -> Double {
            let s = kind.size, f = Bands.hz[k], size: Double = (w * d) / max(0.01, s.w * s.d), t: Double = Wool.alpha(f, plush / 1000) / Wool.alpha(f, 0.15)
            return base * size * (hide == true ? Bands.hide : Bands.cloth)[k] * t
        }
        switch kind {
        case .letto: return soft(1.6); case .lettoDoppio: return soft(2.8); case .divano: return soft(2.2); case .poltrona: return soft(1); case .pouf: return soft(0.6)
        case .tappeto: return w * d * (round == true ? Double.pi / 4 : 1) * Pile.bands(plush)[k]
        // Un mobile duro assorbe comunque: volume alla due terzi, regola della norma EN 12354-6. Vale anche per tavoli, sedie e piante.
        case .libreria: return max(0.6 * stuffed, pow(w * d * h * stuffed, 2.0 / 3))
        case .armadio, .mobileTV, .comodino, .rack, .camino, .stufa, .tavolo, .scrivania, .sedia, .pianta, .pianoforte, .combo: return max(0.15, pow(w * d * h, 2.0 / 3))
        // Strumenti: stima con la stessa regola, contando solo la parte piena e non l'aria in mezzo.
        case .batteria, .coda: return max(0.15, pow(w * d * h * 0.28, 2.0 / 3))
        case .quadro, .lampada: return 0; default: return 0.15
        }
    }
}
extension AcousticPanel {
    /// Un pannello piccolo assorbe più della sua superficie, per via dei bordi.
    func part(_ k: Int) -> Double { testedBands != nil ? alpha(Bands.hz[k]) : kind.wool ? min(1, alpha(Bands.hz[k]) * 1.7) : alpha(Bands.hz[k]) }
}
extension Room {
    /// Quanto dura l'eco su una delle sei bande, con la formula di Sabine. Sui 125 Hz vale quella dei bassi.
    func echo(_ k: Int) -> Double {
        if k == 0 { return rumble }; let s = soaking(k); return 0.161 * s.air / max(0.1, s.area)
    }
    /// Metri quadri che assorbono e metri cubi d'aria, da 250 Hz in su.
    func soaking(_ k: Int) -> (area: Double, air: Double) {
        var A = envelope(k).absorption, full = 0.0
        A += Double(clouds.count) * 0.72 * 1.2 * min(1.2, Wool.alpha(Bands.hz[k], Cloud.size.h, gap: Cloud.size.gap) / Wool.alpha(500, Cloud.size.h, gap: Cloud.size.gap))
        for f in furniture { A += f.soak(k); if f.kind == .tappeto { A -= f.w * f.d * (f.round == true ? Double.pi / 4 : 1) * band(.floor, k) }; switch f.kind { case .armadio, .libreria, .mobileTV, .comodino, .rack, .camino, .stufa: full += f.w * f.d * f.h * f.stuffed; default: break } }
        // Chi ascolta assorbe anche lui, e sugli acuti assorbe l'aria.
        A += Double(occupants) * Bands.body[k] + 4 * Bands.air[k] * volume; if let e = extra, e.indices.contains(k) { A = max(A * 0.3, A + e[k]) }
        return (A, max(volume * 0.5, volume - full))
    }
    /// Rimbombo a 500 Hz.
    var reverb: Double { echo(2) }
    var echoes: [Double] { Bands.hz.indices.map(echo) }
    /// I muri che a vista possono essere sia pieni sia di cartongesso, finché non lo dici tu o la misura.
    var unsure: [Int] { knock != nil ? [] : poly.indices.filter { walls.indices.contains($0) && [.muro, .gesso].contains(walls[$0]) } }
    /// Risposta alla prova delle nocche: `hollow` se quel muro suona vuoto, `same` se gli altri fanno uguale.
    mutating func knocked(_ i: Int, hollow: Bool, same: Bool) { for k in unsure { walls[k] = (k == i || same) == hollow ? .gesso : .muro }; knock = true }
}
extension Opening {
    func band(_ k: Int) -> Double {
        let base: Double = open || kind == .varco ? 0.95 : kind == .finestra ? Mat.vetro.bands[k] : [0.14, 0.10, 0.05, 0.08, 0.10, 0.10][k]
        guard kind == .finestra, let c = curtain, closed else { return base }; return 1 - (1 - base) * (1 - c.bands[k])
    }
    /// Quanto trattiene a 500 Hz, tenda compresa.
    var mid: Double { band(2) }
}
