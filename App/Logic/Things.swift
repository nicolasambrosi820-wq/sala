import Foundation

/// Quello che c'è nella stanza, visto dalle onde lunghe: un pezzo alla volta, nel punto in cui sta.
struct Thing {
    enum Stuff: Equatable {
        /// Pannelli chiusi: l'onda ci gira attorno e le ante che vibrano ne prendono una parte. Assorbimento a 125 Hz.
        case shell(Double)
        /// Gommapiuma, molle e imbottitura: l'onda entra e l'aria sfrega nei pori. Resistenza al passaggio in Pa·s/m².
        case foam(Double)
        /// Un piano sottile che l'onda non attraversa: tavolo, scrivania, mensola.
        case plate
    }
    var x0, y0, z0, x1, y1, z1: Double; var stuff: Stuff
    func holds(_ x: Double, _ y: Double, _ z: Double) -> Bool { x > x0 && x < x1 && y > y0 && y < y1 && z > z0 && z < z1 }
    /// Quanta parte di una cella larga `a`, `b`, `c` e centrata qui è piena di questo pezzo.
    func share(_ x: Double, _ y: Double, _ z: Double, _ a: Double, _ b: Double, _ c: Double) -> Double {
        func o(_ p: Double, _ d: Double, _ u: Double, _ v: Double) -> Double { max(0, min(p + d / 2, v) - max(p - d / 2, u)) / d }; return o(x, a, x0, x1) * o(y, b, y0, y1) * o(z, c, z0, z1)
    }
    static let air = 1.2
}
extension Furniture {
    /// I pezzi di cui è fatto, girati come sta nella stanza. Vuoto per le cose troppo piccole o sottili per farsi sentire sotto i 200 Hz.
    var things: [Thing] {
        let a = -Double(turns) * Double.pi / 2, c = cos(a), s = sin(a), W = w / 2, D = d / 2
        func box(_ u0: Double, _ v0: Double, _ z0: Double, _ u1: Double, _ v1: Double, _ z1: Double, _ m: Thing.Stuff) -> Thing {
            let p = (x + u0 * c + v0 * s, y - u0 * s + v0 * c), q = (x + u1 * c + v1 * s, y - u1 * s + v1 * c)
            return Thing(x0: min(p.0, q.0), y0: min(p.1, q.1), z0: z + z0, x1: max(p.0, q.0), y1: max(p.1, q.1), z1: z + z1, stuff: m)
        }
        switch kind {
        case .divano: return [box(-W, -D, 0.1, W, D, 0.44, .foam(6000)), box(-W, -D, 0.44, W, -D + 0.28, h, .foam(6000)), box(-W, -D, 0.44, -W + 0.2, D, 0.6, .foam(6000)), box(W - 0.2, -D, 0.44, W, D, 0.6, .foam(6000))]
        case .poltrona: return [box(-W, -D, 0.12, W, D, 0.44, .foam(6000)), box(-W, -D, 0.44, W, -D + 0.22, h, .foam(6000))]
        case .pouf: return [box(-W, -D, 0.1, W, D, h, .foam(6000))]
        case .letto, .lettoDoppio: return [box(-W, -D, 0.22, W, D, max(0.4, h), .foam(5000)), box(-W, -D, 0.1, W, -D + 0.07, 0.95, .shell(0.15))]
        case .armadio: return [box(-W, -D, 0, W, D, h, .shell(0.28))]
        case .libreria: return h < 0.1 ? [box(-W, -D, 0, W, D, h, .plate)] : [box(-W, -D, 0, W, D, h, .shell(0.2))]
        case .mobileTV, .comodino, .rack: return [box(-W, -D, 0.08, W, D, h, .shell(0.2))]
        case .camino: return [box(-W, -D, 0, W, D, h, .shell(0.02))]
        case .stufa: return [box(-W, -D, 0, W, D, min(h, 1.16), .shell(0.02))]
        case .scrivania, .tavolo, .mensola: return [box(-W, -D, h - 0.03, W, D, h, .plate)]
        case .scala: return (0..<6).map { let q = Double($0) / 6, t = h * (q + 1.0 / 6); return box(-W + 2 * W * q, -D, t - 0.04, -W + 2 * W * (q + 1.0 / 6), D, t, .plate) }
        case .tappeto, .tv, .quadro, .lampada, .pianta, .sedia, .termosifone, .specchio, .piantana, .applique, .batteria, .elettronica, .tastiera, .chitarra: return []
        case .pianoforte, .combo: return [box(-W, -D, 0, W, D, h, .shell(0.1))]
        case .coda: return [box(-W, -D, max(0, h - 0.38), W, D, h, .shell(0.1))]
        }
    }
}
extension Room {
    /// Tutto quello che le onde incontrano.
    var things: [Thing] { furniture.flatMap(\.things) }
    /// Un tappeto sopra questo punto del pavimento?
    func rug(_ x: Double, _ y: Double) -> Bool { furniture.contains { f in guard f.kind == .tappeto else { return false }; let odd = f.turns % 2 == 1, a = (odd ? f.d : f.w) / 2, b = (odd ? f.w : f.d) / 2, u = (x - f.x) / a, v = (y - f.y) / b; return f.round == true ? u * u + v * v < 1 : abs(u) < 1 && abs(v) < 1 } }
}
