import Foundation

/// Amplificatori veri. Watt per canale con due canali accesi, come li dichiara chi li fa.
struct AmpModel: Codable, Equatable, Identifiable, Hashable {
    enum Kind: String, Codable { case integrato = "i", finale = "f", av = "a", piccolo = "m"
        var name: String { switch self { case .integrato: "Integrato"; case .finale: "Finale"; case .av: "Sintoampli"; case .piccolo: "Compatto" } } }
    var brand: String, name: String, kind: Kind, channels: Int, w8: Double, w4: Double, w: Double, h: Double, d: Double, seen: Bool
    var id: String { brand + name }
    var full: String { brand + " " + name }
    /// Watt sul carico delle tue casse. Se a 4 ohm non sono dichiarati si contano quelli a 8: mai promettere di più.
    func watt(_ ohm: Double) -> Double { let low = w4 > 0 ? w4 : w8; return ohm <= 4 ? low : ohm >= 8 ? w8 : (w8 + low) / 2 }
}
enum Amps {
    static let all: [AmpModel] = Bundle.main.url(forResource: "ampli", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(parse) ?? []
    static func parse(_ t: String) -> [AmpModel] {
        t.split(separator: "\n").compactMap { l in
            let p = l.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
            guard p.count >= 9, let k = AmpModel.Kind(rawValue: p[2]), let c = Int(p[3]), let a = Double(p[4]), let b = Double(p[5]), let w = Double(p[6]), let h = Double(p[7]), let d = Double(p[8]) else { return nil }
            return AmpModel(brand: p[0], name: p[1], kind: k, channels: c, w8: a, w4: b, w: w, h: h, d: d, seen: p.count > 9 && p[9] == "v")
        }
    }
}
extension SpeakerModel {
    private static let powered: Set<String> = ["Genelec", "Adam Audio", "Neumann", "Edifier", "Sonos", "PreSonus", "Mackie", "Kali Audio", "KRK", "Eve Audio", "Audioengine", "Apple", "M-Audio", "IK Multimedia", "Devialet", "HEDD", "Google", "Amazon", "Alesis", "Behringer", "Kanto"]
    private static let studio: Set<String> = ["Focal", "JBL", "Dynaudio", "Yamaha", "Tannoy", "Fostex"]
    /// Ha l'amplificatore dentro: si attacca alla corrente.
    var active: Bool { (Self.powered.contains(brand) && name != "P12") || form == "m" && Self.studio.contains(brand) }
}
extension Project {
    mutating func pick(_ m: AmpModel) { amp.model = m; amp.channels = m.channels; amp.watt = m.watt(amp.ohm) }
    /// Volume che serve davvero dove ascolti: 100 dB di picco per i film, 95 per la musica.
    var goal: Double { format.parts[0] > 2 ? 100 : 95 }
    var ampOK: Bool { speaker.active && amp.model == nil || amp.channels >= channelsNeeded && level(farthest) >= goal - 3 }
    /// Il verdetto in una frase.
    var ampSay: String {
        if speaker.active, amp.model == nil { return "Le tue casse ce l'hanno già dentro: basta la corrente." }
        let need = channelsNeeded, top = level(farthest)
        if amp.channels < need { return "Servono \(need) canali, ne ha \(amp.channels)." }
        if top < goal - 3 { let w = amp.watt * pow(10, (goal - top) / 10); return "Da te arriva a \(Int(top.rounded())) dB. Per \(Int(goal)) servono circa \(Int((w / 5).rounded(.up) * 5)) W." }
        return top < goal ? "Da te arriva a \(Int(top.rounded())) dB: va bene, ai volumi da festa è al limite." : "Da te arriva a \(Int(top.rounded())) dB: abbastanza anche per i picchi."
    }
    /// Per terra, quando non c'è un mobile adatto: vicino a una cassa, contro il muro, dove non c'è niente.
    var ampFloor: (p: Pt, turns: Int)? {
        guard let m = amp.model, ampHost == nil, speakers.count > 1 else { return nil }; let f = front, turns = abs(f.x) > abs(f.y) ? (f.x > 0 ? 1 : 3) : (f.y > 0 ? 2 : 0), w = m.w / 2000 + 0.02, d = m.d / 2000 + 0.02, a = turns % 2 == 1 ? d : w, b = turns % 2 == 1 ? w : d, B = room.bounds
        func free(_ x: Double, _ y: Double) -> Bool { fits(x, y, a, b) && !items.contains { o in if o == .ear { return false }; if case .furniture(let id) = o, let q = room.furniture.first(where: { $0.id == id }), q.kind == .tappeto || q.z > m.h / 1000 + 0.05 { return false }; if case .extra = o { return false }; guard let q = position(o) else { return false }; let (c, e) = half(o); return abs(x - q.x) < a + c && abs(y - q.y) < b + e } }
        for s in stride(from: 0.5, through: 1.3, by: 0.05) { for g in [s, 1 - s] { let x = speakers[0].x + (speakers[1].x - speakers[0].x) * g, y = speakers[0].y + (speakers[1].y - speakers[0].y) * g, p = turns == 0 ? Pt(x: x, y: B.y0 + b + 0.05) : turns == 2 ? Pt(x: x, y: B.y1 - b - 0.05) : turns == 1 ? Pt(x: B.x1 - a - 0.05, y: y) : Pt(x: B.x0 + a + 0.05, y: y); if free(p.x, p.y) { return (p, turns) } } }
        return nil
    }
    /// Metri di cavo da comprare per la cassa: lungo i muri, su e giù, con un po' di margine.
    func cable(_ k: Int) -> Double? {
        guard speakers.indices.contains(k) else { return nil }; let q = speakers[k]; let a: Pt, z: Double
        if let id = ampHost, let f = room.furniture.first(where: { $0.id == id }) { a = Pt(x: f.x, y: f.y); z = f.z + f.h } else if let f = ampFloor { a = f.p; z = 0.1 } else { return nil }
        return ((abs(a.x - q.x) + abs(a.y - q.y) + z + base(.speaker(k)) + 0.5) * 1.1 * 2).rounded(.up) / 2
    }
    /// Il mobile su cui sta: quello della TV se c'è, basta che sia largo a sufficienza e libero.
    var ampHost: UUID? { guard let m = amp.model else { return nil }; let used = Set(rests.values.map(\.on)); let ok = room.furniture.filter { $0.w * 1000 >= m.w + (m.kind == .piccolo ? 20 : 60) && $0.d * 1000 >= m.d * 0.85 && !used.contains($0.id) }; return [FurnitureKind.mobileTV, .scrivania, .comodino, .tavolo].lazy.compactMap { k in ok.first { $0.kind == k } }.first?.id }
}
