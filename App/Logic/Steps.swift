import Foundation

/// Una cosa da fare a mano nella stanza vera.
struct Step: Codable, Equatable, Identifiable { var id: String; var what: String; var how: String; var done = false }

extension Project {
    private static func one(_ v: Double) -> String { let q = Int((v * 10).rounded()); return q % 10 == 0 ? "\(q / 10)" : "\(q / 10),\(q % 10)" }
    /// Come si chiama un muro per chi è seduto ad ascoltare.
    private func wallName(_ k: Int) -> String {
        let p = room.poly[k], q = room.poly[room.next(k)], m = Pt(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), a = angle(m)
        return abs(a) < 45 ? L("dal muro davanti") : abs(a) > 135 ? L("dal muro dietro") : a < 0 ? L("dal muro di sinistra") : L("dal muro di destra")
    }
    /// Dove mettere un oggetto, col metro: la distanza dal suo bordo ai due muri che servono.
    func tape(_ i: Item) -> String {
        guard let q = position(i) else { return "" }; let (a, b) = half(i); var best: [(String, Double)] = []
        for k in room.poly.indices {
            let p = room.poly[k], n = room.poly[room.next(k)], l = room.length(k); if l < 0.05 { continue }; let ex = (n.x - p.x) / l, ey = (n.y - p.y) / l, t = (q.x - p.x) * ex + (q.y - p.y) * ey; if t < -0.02 || t > l + 0.02 { continue }
            let far = abs((q.x - p.x) * ey - (q.y - p.y) * ex), body = i == .ear ? 0 : abs(ey) * a + abs(ex) * b, d = max(0, far - body), name = wallName(k)
            if let j = best.firstIndex(where: { $0.0 == name }) { if d < best[j].1 { best[j].1 = d } } else { best.append((name, d)) }
        }
        // Un muro per direzione: davanti o dietro, e di lato.
        func near(_ s: [String]) -> (String, Double)? { best.filter { s.contains($0.0) }.min { $0.1 < $1.1 } }
        let o = [near([L("dal muro davanti"), L("dal muro dietro")]), near([L("dal muro di sinistra"), L("dal muro di destra")])].compactMap { $0 }
        return o.map { v in v.1 < 0.03 ? L("attaccato: 0 cm \(v.0)") : L("\(Int((v.1 * 100).rounded())) cm \(v.0)") }.joined(separator: ", ")
    }
    /// Cosa è cambiato rispetto a prima, in ordine: prima si sposta, poi si monta, poi si regola.
    func steps(from old: Project) -> [Step] {
        var o: [Step] = []; let many = subs.count > 1
        func far(_ a: Pt?, _ b: Pt?) -> Bool { guard let a, let b else { return true }; return hypot(a.x - b.x, a.y - b.y) > 0.03 }
        for n in speakers.indices where far(position(.speaker(n)), old.position(.speaker(n))) { o.append(Step(id: "cassa\(n)", what: angle(speakers[n]) < 0 ? L("Sposta la cassa sinistra") : L("Sposta la cassa destra"), how: tape(.speaker(n)))) }
        if abs(base(.speaker(0)) - old.base(.speaker(0))) > 0.04, speaker.form != "f", support(.speaker(0)) == nil { o.append(Step(id: "altezza", what: old.base(.speaker(0)) < 0.2 ? L("Metti le casse sugli stand") : base(.speaker(0)) > old.base(.speaker(0)) ? L("Alza le casse") : L("Abbassa le casse"), how: L("La base a \(Int((base(.speaker(0)) * 100).rounded())) cm da terra: il tweeter guarda le orecchie"))) }
        for n in subs.indices { let new = !old.subs.indices.contains(n); if new || far(position(.sub(n)), old.position(.sub(n))) { o.append(Step(id: "sub\(n)", what: (new ? L("Metti ") : L("Sposta ")) + (many ? L("il sub \(n + 1)") : L("il sub")), how: tape(.sub(n)))) } }
        if far(ear, old.ear) { o.append(Step(id: "posto", what: L("Siediti qui"), how: L("Testa a ") + tape(.ear))) }
        for (i, g) in added(to: old).enumerated() {
            let same = room.panels.filter { p in p.name == g.pad.name && p.measure == g.pad.measure && !old.room.panels.contains { $0.id == p.id } }, at = Set(same.map { $0.kind.corner ? "" : wallName($0.wall).replacingOccurrences(of: L("dal "), with: "") }).filter { !$0.isEmpty }.sorted().joined(separator: ", ")
            o.append(Step(id: "pad\(g.pad.kind.rawValue)\(i)", what: L("Monta \(g.n) × \(g.pad.name.lowercased())"), how: g.pad.measure + (g.pad.kind.corner ? L(", negli angoli da terra in su") : at.isEmpty ? "" : L(", sul \(at)"))))
        }
        let c = room.clouds.count - old.room.clouds.count; if c > 0 { o.append(Step(id: "soffitto", what: L("Appendi \(c) \(c == 1 ? L("pannello") : L("pannelli")) al soffitto"), how: L("A metà strada tra te e le casse"))) }
        if !subs.isEmpty, filter != old.filter || old.subs.isEmpty {
            var w: [String] = [L("taglio \(Int(filter.fc)) Hz")]; if abs(filter.gain - old.filter.gain) > 0.2 { w.append(L("volume \(filter.gain > old.filter.gain ? L("più alto") : L("più basso")) di \(Self.one(abs(filter.gain - old.filter.gain))) dB")) }
            if abs(filter.delay - old.filter.delay) > 0.1 || filter.delay > 0.1 { w.append(L("ritardo \(Self.one(filter.delay)) ms")) }; if filter.invert != old.filter.invert { w.append(filter.invert ? L("fase a 180°") : L("fase a 0°")) }
            o.append(Step(id: "regola", what: L("Regola il sub"), how: w.joined(separator: ", ").prefix(1).uppercased() + w.joined(separator: ", ").dropFirst()))
        }
        if eqOn, eq != old.eq || !old.eqOn { o.append(Step(id: "eq", what: L("Carica la correzione nel DSP"), how: L("\(eq.count == 1 ? L("Un filtro") : L("\(eq.count) filtri")), li trovi in Correggi col DSP"))) }
        return o
    }
}
