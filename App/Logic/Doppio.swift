import Foundation

// Un ampli solo per tutte e due le casse, oppure uno per cassa. Qui si decide quanti sono, dove stanno e cosa manca per farli suonare.

extension Gear {
    /// I due posti dove sta il tuo ampli.
    var power: Bool { self == .ampli || self == .gemello }
}
extension AmpModel {
    /// Venduto come due apparecchi da un canale: sono due per forza.
    var mono: Bool { name.localizedCaseInsensitiveContains("mono)") || name.localizedCaseInsensitiveContains("monoblo") }
    /// Solo potenza: niente ingressi da scegliere. Il volume lo mette qualcun altro.
    var bare: Bool { kind == .finale || mono || ["MC275", "Reference 160 S"].contains(name) }
    /// Due di questi hanno senso: un sintoampli o un compatto con la rete dentro non si mettono in coppia.
    var pairs: Bool { kind != .av && kind != .piccolo }
}
extension Project {
    /// Uno per cassa: quello di sinistra è `.ampli`, quello di destra `.gemello`.
    var twin: Bool { guard let m = amp.model, speakers.count > 1 else { return false }; return m.mono || amp.twin == true && m.pairs }
    /// Cambia quanti sono. Il secondo prende il primo ripiano libero che lo regge, altrimenti va accanto al primo o per terra.
    mutating func setTwin(_ on: Bool) { amp.twin = on ? true : nil; matchTwin() }
    /// Rimette d'accordo il rack con quanti ampli ci sono.
    mutating func matchTwin() {
        if !twin { for k in room.furniture.indices where room.furniture[k].kind == .rack && room.furniture[k].gear?.contains(.gemello) == true { room.furniture[k].gear = room.furniture[k].racks.map { $0 == .gemello ? .vuoto : $0 } }; return }
        guard let m = amp.model, !room.furniture.contains(where: { $0.racks.contains(.gemello) }), let f = racked, let k = room.furniture.firstIndex(where: { $0.id == f.id }), let here = f.racks.firstIndex(of: .ampli) else { return }
        let s = f.slots, free = s.indices.filter { f.racks[$0] == .vuoto && m.h / 1000 <= s[$0].free && m.w / 1000 <= s[$0].w + 0.002 }
        // Alla stessa altezza del primo, se si può: due finali stanno bene uno a sinistra e uno a destra.
        guard let n = free.min(by: { (abs(s[$0].y - s[here].y), abs($0 - here)) < (abs(s[$1].y - s[here].y), abs($1 - here)) }) else { return }; var g = f.racks; g[n] = .gemello
        if s[n].y == s[here].y, s[n].x < s[here].x { g[n] = .ampli; g[here] = .gemello }; room.furniture[k].gear = g
    }
    /// Dove sta il secondo ampli.
    var twinBox: (p: Pt, z: Double, turns: Int, on: Furniture?)? {
        guard twin, amp.model != nil, !ampInside else { return nil }
        if let f = room.furniture.first(where: { $0.racks.contains(.gemello) }), let n = f.racks.firstIndex(of: .gemello) { let q = f.slots[n], a = -Double(f.turns) * .pi / 2; return (Pt(x: f.x + cos(a) * q.x, y: f.y - sin(a) * q.x), f.z + q.y, f.turns, f) }
        if let s = ampSpot, let f = room.furniture.first(where: { $0.id == s.on }), let u = ampSlot(on: f, level: s.level, beside: s.u) { let a = -Double(f.turns) * .pi / 2; return (Pt(x: f.x + cos(a) * u, y: f.y - sin(a) * u), s.y, f.turns, f) }
        return twinFloor.map { ($0.p, 0, $0.turns, nil) }
    }
    /// Di chi è la cassa `k`: il suo ampli, se ne ha uno suo.
    func drives(_ k: Int) -> (p: Pt, z: Double, turns: Int, on: Furniture?)? { k == 1 && twin ? twinBox ?? ampBox : ampBox }
    /// C'è qualcosa prima del finale che regola il volume?
    var hasVolume: Bool { let g = Set(room.furniture.flatMap(\.racks)); return g.contains(.pre) || g.contains(.streamer) || g.contains(.dac) }
}
