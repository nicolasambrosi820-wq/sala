import Foundation

/// Quello che serve per i film: schermo e valori da scrivere nel sintoampli.
extension Project {
    struct ChannelSetup: Identifiable { var id: String; var name: String; var meters: Double; var trim: Double; var delay: Double }
    func distance(_ x: Double, _ y: Double, _ z: Double) -> Double { let a = x - ear.x, b = y - ear.y, c = z - earZ; return (a * a + b * b + c * c).squareRoot() }
    /// Distanza, correzione di livello rispetto alla cassa sinistra e ritardo che il sintoampli applica.
    var setup: [ChannelSetup] {
        var o: [(String, String, Double)] = []
        for (i, s) in speakers.enumerated() { o.append(("cassa\(i)", speakers.count == 1 ? L("Cassa") : i == 0 ? L("Sinistra") : L("Destra"), distance(s.x, s.y, base(.speaker(i)) + speaker.h / 1000 * 0.8))) }
        for e in extras { o.append((e.id, e.ch.name, distance(e.x, e.y, e.z))) }
        let ref = o.first?.2 ?? 2; for (i, s) in subs.enumerated() { o.append(("sub\(i)", subs.count > 1 ? L("Sub \(i + 1)") : L("Sub"), distance(s.x, s.y, base(.sub(i)) + subLook.h / 2000))) }
        let far = o.map(\.2).max() ?? 2
        return o.map { ChannelSetup(id: $0.0, name: $0.1, meters: ($0.2 * 100).rounded() / 100, trim: $0.0.hasPrefix("sub") ? 0 : (20 * log10(max(0.3, $0.2) / max(0.3, ref)) * 2).rounded() / 2, delay: (far - $0.2) / room.soundSpeed * 1000) }
    }
    /// La TV più centrata davanti a te, con l'angolo che occupa.
    var screen: (tv: Furniture, meters: Double, angle: Double, inches: Double)? {
        guard let t = room.furniture.filter({ $0.kind == .tv }).min(by: { abs(angle(Pt(x: $0.x, y: $0.y))) < abs(angle(Pt(x: $1.x, y: $1.y))) }) else { return nil }
        let d = hypot(t.x - ear.x, t.y - ear.y); return (t, d, 2 * atan(t.w / 2 / max(0.3, d)) * 180 / .pi, Project.inches(t.w))
    }
    /// Schermo 16:9: dalla larghezza alla diagonale.
    static func inches(_ w: Double) -> Double { w * 1.1474 / 0.0254 }
    static func screenWidth(_ d: Double, angle: Double) -> Double { 2 * d * tan(angle * .pi / 360) }
    /// Quanto sei spostato dal centro tra le due casse: decide se la centrale fantasma funziona.
    var offCenter: Double { guard speakers.count > 1 else { return 0 }; return abs(hypot(speakers[0].x - ear.x, speakers[0].y - ear.y) - hypot(speakers[1].x - ear.x, speakers[1].y - ear.y)) }
}
