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
extension Project {
    mutating func pick(_ m: AmpModel) { amp.model = m; amp.channels = m.channels; amp.watt = m.watt(amp.ohm) }
    /// Volume che serve davvero dove ascolti: 100 dB di picco per i film, 95 per la musica.
    var goal: Double { format.parts[0] > 2 ? 100 : 95 }
    var ampOK: Bool { amp.channels >= channelsNeeded && level(farthest) >= goal }
    /// Il verdetto in una frase.
    var ampSay: String {
        let need = channelsNeeded, top = level(farthest)
        if amp.channels < need { return "Servono \(need) canali, ne ha \(amp.channels)." }
        if top < goal { let w = amp.watt * pow(10, (goal - top) / 10); return "Da te arriva a \(Int(top.rounded())) dB. Per \(Int(goal)) servono circa \(Int((w / 5).rounded(.up) * 5)) W." }
        return "Da te arriva a \(Int(top.rounded())) dB: abbastanza anche per i picchi."
    }
    /// Il mobile su cui sta: quello della TV se c'è, basta che sia largo a sufficienza e libero.
    var ampHost: UUID? { guard let m = amp.model else { return nil }; let used = Set(rests.values.map(\.on)); return room.furniture.first { $0.kind == .mobileTV && $0.w * 1000 >= m.w + 80 && !used.contains($0.id) }?.id }
}
