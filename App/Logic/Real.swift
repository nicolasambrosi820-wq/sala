import Foundation

/// Un apparecchio vero da mettere nel rack. Misure in millimetri, dichiarate da chi li fa o da chi li vende.
struct Unit: Identifiable, Equatable {
    var id: String, gear: Gear, brand: String, name: String, w: Double, h: Double, d: Double
    /// I colori in cui esiste: 0 nero, 1 argento. Vuoto se è di un colore solo.
    var tones: [Int] = []
    /// Solo per i pre phono: accetta anche le testine MC.
    var mc = false
    var label: String { brand + " " + name }
    static let all: [Unit] = [
        Unit(id: "adi2", gear: .dac, brand: "RME", name: "ADI-2 DAC FS", w: 215, h: 52, d: 150),
        Unit(id: "qutest", gear: .dac, brand: "Chord", name: "Qutest", w: 160, h: 41, d: 72, tones: [0, 1]),
        Unit(id: "dm200", gear: .dac, brand: "Cambridge Audio", name: "DacMagic 200M", w: 215, h: 52, d: 191),
        Unit(id: "d90iii", gear: .dac, brand: "Topping", name: "D90 III", w: 220, h: 45, d: 160, tones: [0, 1]),
        Unit(id: "ares12", gear: .dac, brand: "Denafrips", name: "Ares 12th-1", w: 215, h: 63, d: 230, tones: [0, 1]),
        Unit(id: "wiimultra", gear: .streamer, brand: "WiiM", name: "Ultra", w: 205, h: 73, d: 205, tones: [0, 1]),
        Unit(id: "dmpa6", gear: .streamer, brand: "Eversolo", name: "DMP-A6", w: 270, h: 90, d: 187),
        Unit(id: "cxn100", gear: .streamer, brand: "Cambridge Audio", name: "CXN100", w: 430, h: 85, d: 305),
        Unit(id: "a100", gear: .streamer, brand: "Aurender", name: "A100", w: 330, h: 55, d: 353),
        Unit(id: "ls8", gear: .pre, brand: "Audio Research", name: "LS8", w: 483, h: 134, d: 260),
        Unit(id: "cd6007", gear: .cd, brand: "Marantz", name: "CD6007", w: 440, h: 105, d: 340, tones: [0, 1]),
        Unit(id: "fonomm", gear: .phono, brand: "Rega", name: "Fono MM", w: 180, h: 45, d: 150),
        Unit(id: "alvaduo", gear: .phono, brand: "Cambridge Audio", name: "Alva Duo", w: 215, h: 48, d: 159, mc: true),
        Unit(id: "phonos3b", gear: .phono, brand: "Pro-Ject", name: "Phono Box S3 B", w: 206, h: 55, d: 153, tones: [0, 1], mc: true),
        Unit(id: "rc1572", gear: .pre, brand: "Rotel", name: "RC-1572 MKII", w: 431, h: 99, d: 338, tones: [0, 1]),
    ]
    static func of(_ g: Gear) -> [Unit] { all.filter { $0.gear == g } }
    static func find(_ id: String?) -> Unit? { all.first { $0.id == id } }
}
extension Project {
    /// Il modello vero scelto per quel tipo di apparecchio, se c'è.
    func unit(_ g: Gear) -> Unit? { units.flatMap { Unit.find($0[g.rawValue]) }.flatMap { $0.gear == g ? $0 : nil } }
    mutating func choose(_ u: Unit?, for g: Gear) { var l = units ?? [:]; l[g.rawValue] = u?.id; units = l.isEmpty ? nil : l }
    /// Sempre nello stesso ordine: serve a capire se il disegno è cambiato.
    var unitKey: String { (units ?? [:]).sorted { $0.key < $1.key }.map { $0.value }.joined() }
    /// Il colore da disegnare: se quel modello non esiste nel colore scelto, vale il suo.
    func tone(_ g: Gear, in f: Furniture) -> Int { let t = f.tone(g); guard let u = unit(g) else { return t }; return u.tones.contains(t) ? t : u.tones.first ?? 0 }
    /// Quanto sta in avanti sul ripiano, in metri: quelli piccoli si tengono vicino al bordo, non persi in fondo.
    func forward(_ g: Gear, in f: Furniture) -> Double { let b = bulk(g); guard g != .giradischi, !g.power, g.media == nil, b.d < 0.25 else { return 0 }; return max(0, (f.d - b.d) / 2 - 0.035) }
}
