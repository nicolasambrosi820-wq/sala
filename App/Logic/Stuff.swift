import Foundation

/// Un materiale preciso: non "un muro", ma "mattone forato da 8, intonaco ruvido". Stanno in materiali.txt, una riga per materiale.
/// `source` dice da dove vengono i numeri: M misura pubblicata, D ricavato da una misura, S stima.
struct Stuff: Identifiable, Equatable {
    var id: String, group: Character, family: String, it: String, en: String, low: Double, bands: [Double], source: Character
    var name: String { Lingua.italian ? it : en }
    var proof: String { switch source { case "M": L("Misurato in laboratorio"); case "D": L("Ricavato da una misura"); default: L("Stima") } }
    /// La famiglia che si vede nella stanza. I pannelli non ne hanno una.
    var mat: Mat? { Mat(rawValue: family) }
}
enum Stuffs {
    static let all: [Stuff] = (Bundle.main.url(forResource: "materiali", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/materiali.txt") ? URL(fileURLWithPath: "App/materiali.txt") : nil)).flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(parse) ?? []
    static let table: [String: Stuff] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    static func parse(_ t: String) -> [Stuff] {
        t.split(separator: "\n").compactMap { r in
            let c = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init); guard c.count == 7, let g = c[0].first, let s = c[6].first, let low = Double(c[4]) else { return nil }
            let b = c[5].split(separator: " ").compactMap { Double($0) }; guard b.count == Bands.hz.count, (b + [low]).allSatisfy({ $0 >= 0 && $0 <= 1 }) else { return nil }
            return Stuff(id: c[0], group: g, family: c[1], it: c[2], en: c[3], low: low, bands: b, source: s)
        }
    }
    /// Prima quelli della stessa famiglia di adesso, poi gli altri.
    static func pick(_ group: Character, like m: Mat? = nil, _ words: String = "") -> [Stuff] {
        let w = words.lowercased().split(separator: " "), l = all.filter { s in s.group == group && w.allSatisfy { s.name.lowercased().contains($0) } }
        return l.filter { $0.mat == m } + l.filter { $0.mat != m }
    }
}
/// Una superficie della stanza.
enum Face: Hashable { case wall(Int), floor, top
    var slot: String { switch self { case .wall(let i): "m\(i)"; case .floor: "p"; case .top: "s" } }
    var group: Character { switch self { case .wall: "m"; case .floor: "p"; case .top: "s" } }
}
extension Room {
    func mat(_ s: Face) -> Mat { switch s { case .wall(let i): walls.indices.contains(i) ? walls[i] : .muro; case .floor: floor; case .top: top } }
    /// Il materiale preciso, se l'hai detto. Vale finché la famiglia è la stessa e i muri sono quelli: cambi muro o pianta e si torna al materiale normale.
    func stuff(_ s: Face) -> Stuff? {
        guard let made, let v = made[s.slot].flatMap({ Stuffs.table[$0] }), v.mat == mat(s) else { return nil }
        if case .wall = s, made["n"] != String(poly.count) { return nil }; return v
    }
    mutating func set(_ s: Face, _ v: Stuff?) {
        var m = made ?? [:]; if case .wall = s, m["n"] != String(poly.count) { m = m.filter { !$0.key.hasPrefix("m") }; m["n"] = String(poly.count) }
        m[s.slot] = v?.id; made = m.isEmpty || Set(m.keys) == ["n"] ? nil : m; guard let k = v?.mat else { return }
        switch s { case .wall(let i): if walls.indices.contains(i) { walls[i] = k; knock = true }; case .floor: floor = k; case .top: top = k }
    }
    func band(_ s: Face, _ k: Int) -> Double { stuff(s)?.bands[k] ?? mat(s).bands[k] }
    func mid(_ s: Face) -> Double { band(s, 2) }
    /// Quanto assorbe nei bassi, con la correzione della misura.
    func soaked(_ s: Face) -> Double {
        let m = mat(s); guard let v = stuff(s) else { return m.soaked(damp) }
        return v.low >= 0.6 ? v.low : max(v.low * min(1, damp), min(max(v.low, m.most), v.low * damp))
    }
}
