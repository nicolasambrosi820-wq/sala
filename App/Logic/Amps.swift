import Foundation

/// Amplificatori veri. Watt per canale con due canali accesi, come li dichiara chi li fa.
struct AmpModel: Codable, Equatable, Identifiable, Hashable {
    enum Kind: String, Codable { case integrato = "i", valvole = "v", finale = "f", av = "a", piccolo = "m"
        var name: String { switch self { case .integrato: L("Integrato"); case .valvole: L("Valvolare"); case .finale: L("Finale"); case .av: L("Sintoampli"); case .piccolo: L("Compatto") } } }
    var brand: String, name: String, kind: Kind, channels: Int, w8: Double, w4: Double, w: Double, h: Double, d: Double, seen: Bool
    /// Solo per quello costruito da te: progetto e finiture.
    var own: String?
    var id: String { brand + name }
    var full: String { brand + " " + name }
    var label: String { Ld(brand) + " " + Ld(name) }
    /// Watt sul carico delle tue casse. Se a 4 ohm non sono dichiarati si contano quelli a 8: mai promettere di più.
    func watt(_ ohm: Double) -> Double { let low = w4 > 0 ? w4 : w8; return ohm <= 4 ? low : ohm >= 8 ? w8 : (w8 + low) / 2 }
}
enum Amps {
    static var all: [AmpModel] { Guests.now.amps.isEmpty ? built : built + Guests.now.amps }
    /// Il tuo valvolare, se l'hai finito.
    static var mine: AmpModel? { Lavoro.load().flatMap { $0.done == nil ? nil : $0.model } }
    static let built: [AmpModel] = (Bundle.main.url(forResource: "ampli", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/ampli.txt") ? URL(fileURLWithPath: "App/ampli.txt") : nil)).flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(parse) ?? []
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
    var active: Bool { (Self.powered.contains(brand) && name != "P12") || form == "b" || form == "m" && Self.studio.contains(brand) }
}
extension Project {
    /// "mobile": l'ampli è già modellato dentro un mobile rifatto a mano, non se ne disegna un secondo. Se ne scegli un altro, torna a decidere l'app.
    var ampInside: Bool { amp.place == "mobile" }
    mutating func pick(_ m: AmpModel) { if ampInside, amp.model != m { amp.place = nil }; amp.model = m; amp.channels = m.channels; amp.watt = m.watt(amp.ohm); matchTwin() }
    /// Volume che serve davvero dove ascolti: 100 dB di picco per i film, 95 per la musica.
    var goal: Double { format.parts[0] > 2 ? 100 : 95 }
    var ampOK: Bool { speaker.active && amp.model == nil || amp.channels >= channelsNeeded && level(farthest) >= goal - 3 }
    /// Il verdetto in una frase.
    var ampSay: String {
        if speaker.active, amp.model == nil { return L("Le tue casse ce l'hanno già dentro: basta la corrente.") }
        let need = channelsNeeded, top = level(farthest)
        // Senza un ampli scelto non si promette niente: si dice cosa farebbe uno così.
        if amp.model == nil { return L("Con un ampli da \(Int(amp.watt.rounded())) W arriveresti a \(Int(top.rounded())) dB.") }
        if amp.channels < need { return L("Servono \(need) canali, ne ha \(amp.channels).") }
        if top < goal - 3 { let w = amp.watt * pow(10, (goal - top) / 10); return L("Da te arriva a \(Int(top.rounded())) dB. Per \(Int(goal)) servono circa \(Int((w / 5).rounded(.up) * 5)) W.") }
        return top < goal ? L("Da te arriva a \(Int(top.rounded())) dB: va bene, ai volumi da festa è al limite.") : L("Da te arriva a \(Int(top.rounded())) dB: abbastanza anche per i picchi.")
    }
    /// Il rack ha già il suo amplificatore dentro: se non dici altro, il tuo sta lì e non se ne disegna un secondo.
    var racked: Furniture? { amp.place == nil ? room.furniture.first { ampLevel($0) != nil } : nil }
    /// Il ripiano del rack dove il tuo ampli ci sta davvero.
    func ampLevel(_ f: Furniture) -> Int? {
        let s = f.slots, g = f.racks; return g.indices.first { n in g[n] == .ampli && (amp.model.map { $0.h / 1000 <= s[n].free && $0.w / 1000 <= s[n].w } ?? true) }
    }
    /// Per terra, quando non c'è un mobile adatto: vicino a una cassa, contro il muro, dove non c'è niente.
    var ampFloor: (p: Pt, turns: Int)? {
        ampInside || racked != nil || ampHost != nil ? nil : floorSpot(second: false) }
    /// Il secondo per terra, accanto alla sua cassa.
    var twinFloor: (p: Pt, turns: Int)? { twin ? floorSpot(second: true) : nil }
    private func floorSpot(second: Bool) -> (p: Pt, turns: Int)? {
        guard let m = amp.model, speakers.count > 1 else { return nil }; let f = front, turns = abs(f.x) > abs(f.y) ? (f.x > 0 ? 1 : 3) : (f.y > 0 ? 2 : 0), w = m.w / 2000 + 0.02, d = m.d / 2000 + 0.02, a = turns % 2 == 1 ? d : w, b = turns % 2 == 1 ? w : d, B = room.bounds
        func free(_ x: Double, _ y: Double) -> Bool { fits(x, y, a, b) && !items.contains { o in if o == .ear { return false }; if case .furniture(let id) = o, let q = room.furniture.first(where: { $0.id == id }), q.kind == .tappeto || q.z > m.h / 1000 + 0.05 { return false }; if case .extra = o { return false }; guard let q = position(o) else { return false }; let (c, e) = half(o); return abs(x - q.x) < a + c && abs(y - q.y) < b + e } }
        for s in stride(from: second ? 0.95 : twin ? 0.05 : 0.5, through: 1.3, by: 0.05) { for g in second ? [s, 1.9 - s] : twin ? [0.1 - s, s] : [s, 1 - s] { let x = speakers[0].x + (speakers[1].x - speakers[0].x) * g, y = speakers[0].y + (speakers[1].y - speakers[0].y) * g, p = turns == 0 ? Pt(x: x, y: B.y0 + b + 0.05) : turns == 2 ? Pt(x: x, y: B.y1 - b - 0.05) : turns == 1 ? Pt(x: B.x1 - a - 0.05, y: y) : Pt(x: B.x0 + a + 0.05, y: y); if free(p.x, p.y) { return (p, turns) } } }
        return nil
    }
    /// Dov'è davvero l'ampli nella stanza: serve per guardarlo da vicino come una cassa.
    var ampBox: (p: Pt, z: Double, turns: Int, on: Furniture?)? {
        guard amp.model != nil else { return nil }
        if let f = racked, let n = ampLevel(f) { let q = f.slots[n], a = -Double(f.turns) * .pi / 2; return (Pt(x: f.x + cos(a) * q.x, y: f.y - sin(a) * q.x), f.z + q.y, f.turns, f) }
        if let s = ampSpot, let f = room.furniture.first(where: { $0.id == s.on }) { let a = -Double(f.turns) * .pi / 2; return (Pt(x: f.x + cos(a) * s.u, y: f.y - sin(a) * s.u), s.y, f.turns, f) }
        return ampFloor.map { ($0.p, 0, $0.turns, nil) }
    }
    /// Metri di cavo da comprare per la cassa: lungo i muri, su e giù, con un po' di margine.
    func cable(_ k: Int) -> Double? {
        guard speakers.indices.contains(k) else { return nil }; let q = speakers[k]; let a: Pt, z: Double
        if twin, let b = drives(k) { a = b.p; z = b.z } else if ampInside, let f = room.furniture.first(where: { $0.kind == .mobileTV }) { a = Pt(x: f.x, y: f.y); z = f.z + f.h } else if let f = racked { a = Pt(x: f.x, y: f.y); z = f.slots[ampLevel(f) ?? 0].y } else if let spot = ampSpot, let f = room.furniture.first(where: { $0.id == spot.on }) { a = Pt(x: f.x, y: f.y); z = spot.y } else if let f = ampFloor { a = f.p; z = 0.1 } else { return nil }
        return ((abs(a.x - q.x) + abs(a.y - q.y) + z + base(.speaker(k)) + 0.5) * 1.1 * 2).rounded(.up) / 2
    }
    /// Dove si può appoggiare su un mobile: sopra o in un ripiano, prima al centro, poi di lato, senza finire dentro le casse.
    func ampSlot(on f: Furniture, level: Int = -1, beside: Double? = nil) -> Double? {
        guard let m = amp.model, f.kind.flat, !f.kind.hung, f.w * 1000 >= m.w + (level < 0 ? 10 : 90), f.d * 1000 >= m.d * 0.75 else { return nil }
        if level < 0 { guard f.z + f.h < 1.3 else { return nil } } else { guard f.bays.indices.contains(level), f.bays[level].free * 1000 >= m.h + 40, f.bays[level].y < 1.5 else { return nil } }
        let half = m.w / 2000, a = -Double(f.turns) * .pi / 2, c = cos(a), s = sin(a), lim = max(0, f.w / 2 - half - (level < 0 ? 0.01 : 0.045)); var busy: [(Double, Double)] = beside.map { [($0, half + 0.02)] } ?? []
        for (k, r) in rests where r.on == f.id && r.level == level { let i = item(k); if let q = position(i) { let b = body(i); busy.append(((q.x - f.x) * c - (q.y - f.y) * s, max(b.w, b.d * 0.8) / 2)) } }
        // Due uguali: uno di qua e uno di là dal centro, se c'è posto per tutti e due.
        func open(_ u: Double) -> Bool { abs(u) <= lim + 0.001 && busy.allSatisfy { abs($0.0 - u) >= $0.1 + half + 0.01 } }
        if beside == nil, twin { let u = half + 0.03; if open(u), open(-u) { return -u } }
        for k in 0...40 { for g in k == 0 ? [1.0] : [-1.0, 1] { let u = g * Double(k) * 0.05; if abs(u) <= lim + 0.001, busy.allSatisfy({ abs($0.0 - u) >= $0.1 + half + 0.01 }) { return u } } }
        return nil
    }
    struct AmpSpot: Identifiable, Equatable { var on: UUID; var level: Int; var name: String; var u: Double; var y: Double; var id: String { level < 0 ? on.uuidString : "\(on.uuidString)#\(level)" } }
    /// Tutti i posti dove l'ampli ci sta davvero, ripiani della libreria compresi.
    var ampPlaces: [AmpSpot] {
        guard amp.model != nil else { return [] }; var o: [AmpSpot] = []
        for f in room.furniture where f.kind.flat {
            if let u = ampSlot(on: f) { o.append(AmpSpot(on: f.id, level: -1, name: L("Sopra: \(f.kind.name.lowercased())"), u: u, y: f.z + f.h)) }
            for (n, b) in f.bays.enumerated() { if let u = ampSlot(on: f, level: n) { o.append(AmpSpot(on: f.id, level: n, name: L("\(f.kind.name), ripiano \(n + 1)"), u: u, y: b.y)) } }
        }
        return o
    }
    /// Il posto scelto da te, altrimenti il mobile della TV, altrimenti il più vicino alle casse.
    var ampSpot: AmpSpot? {
        guard amp.model != nil, amp.place != "terra", !ampInside, racked == nil else { return nil }; let ok = ampPlaces; if let w = amp.place, let f = ok.first(where: { $0.id == w }) { return f }
        func at(_ q: AmpSpot) -> Furniture? { room.furniture.first { $0.id == q.on } }
        if let f = ok.first(where: { at($0)?.kind == .mobileTV }) { return f }; let n = Double(max(1, speakers.count)), x = speakers.map(\.x).reduce(0, +) / n, y = speakers.map(\.y).reduce(0, +) / n
        // Un tavolo in mezzo alla sala non è il posto dell'ampli: meglio per terra vicino alle casse. In libreria all'altezza delle mani.
        func far(_ q: AmpSpot) -> Double { at(q).map { hypot($0.x - x, $0.y - y) + abs(q.y - 0.8) * 0.3 } ?? 99 }
        return ok.filter { q in at(q).map { hypot($0.x - x, $0.y - y) < 1.8 } ?? false }.min { far($0) < far($1) }
    }
    var ampHost: UUID? { ampSpot?.on }
}
