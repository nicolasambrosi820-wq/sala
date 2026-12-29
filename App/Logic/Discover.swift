import Foundation

// Scopri: come funziona il suono, una cosa per volta. I numeri che si vedono sono calcolati qui, non disegnati a caso.

enum Lesson: String, CaseIterable, Identifiable {
    case onda, bassi, cassa, valvola, puntina
    var id: String { rawValue }
    var title: String { switch self { case .onda: L("Cos'è un'onda"); case .bassi: L("Perché i bassi rimbombano"); case .cassa: L("Come funziona una cassa"); case .valvola: L("Come amplifica una valvola"); case .puntina: L("Come la puntina legge il disco") } }
    var icon: String { switch self { case .onda: "waveform.path"; case .bassi: "square.split.bottomrightquarter"; case .cassa: "hifispeaker"; case .valvola: "lightbulb"; case .puntina: "record.circle" } }
    var say: String {
        switch self {
        case .onda: L("L'aria non viaggia fino a te: ogni pezzetto spinge quello dopo e torna indietro. Viaggia la spinta.")
        case .bassi: L("La nota rimbalza tra due muri e si somma a se stessa. In certi punti si gonfia, in altri si annulla.")
        case .cassa: L("Il cono grande muove tanta aria per i bassi. Quello piccolo è leggero e corre dietro agli acuti.")
        case .valvola: L("Il filo caldo libera elettroni. La griglia fa da rubinetto: un segnale piccolo ne comanda uno grande.")
        case .puntina: L("Il solco ha due pareti: una muove la puntina per la sinistra, l'altra per la destra.")
        }
    }
    var next: Lesson? { let l = Lesson.allCases; return l.firstIndex(of: self).flatMap { l.indices.contains($0 + 1) ? l[$0 + 1] : nil } }
}
enum Physics {
    static func length(_ f: Double) -> Double { 343 / f }
    /// Una cosa di casa lunga più o meno come l'onda.
    static func like(_ m: Double) -> String { m > 9 ? L("come un autobus") : m > 3.2 ? L("come un'auto") : m > 1.4 ? L("come un divano") : m > 0.6 ? L("come una sedia") : m > 0.22 ? L("come un disco") : m > 0.06 ? L("come una mano") : L("come un'unghia") }
    /// La nota che ci sta giusta `n` volte tra due muri lontani `l` metri.
    static func mode(_ n: Int, _ l: Double) -> Double { 343 * Double(n) / (2 * l) }
    /// Quanto è forte quella nota in un punto, da 0 a 1: ai muri sempre 1.
    static func swell(_ n: Int, _ x: Double) -> Double { abs(cos(Double(n) * .pi * x)) }
    /// Quanta parte della nota fa il cono grande. A 2500 Hz metà e metà.
    static func woofer(_ f: Double, cross: Double = 2500) -> Double { 1 / (1 + pow(f / cross, 4)) }
    /// Quanto si muove un cono per suonare forte uguale, rispetto a 100 Hz: un'ottava sotto, quattro volte tanto.
    static func travel(_ f: Double) -> Double { pow(100 / f, 2) }
    /// Triodo tipo ECC83 con 300 V e 100 kΩ: volt all'anodo e corrente in mA, data la griglia.
    static func triode(_ grid: Double) -> (volts: Double, mA: Double) {
        // Modello di Koren coi suoi numeri per la 12AX7: 100, 1.4, 1060, 600, 300.
        func flow(_ v: Double) -> Double { let e = v / 600 * log1p(exp(600 * (0.01 + grid / (300 + v * v).squareRoot()))); return e <= 0 ? 0 : 2000 * pow(e, 1.4) / 1060 }
        var a = 0.0, b = 300.0; for _ in 0..<50 { let m = (a + b) / 2; if 300 - flow(m) * 100 > m { a = m } else { b = m } }; let v = (a + b) / 2; return (v, flow(v))
    }
    /// Come si muove la puntina coi due canali: di lato e su e giù. Uguali: solo di lato.
    static func stylus(_ left: Double, _ right: Double) -> (side: Double, up: Double) { ((left + right) / 2.0.squareRoot(), (left - right) / 2.0.squareRoot()) }
}
