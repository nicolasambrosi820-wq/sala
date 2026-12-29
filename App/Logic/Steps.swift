import Foundation

/// Una cosa da fare a mano nella stanza vera.
/// Una manopola da girare o un filtro da scrivere: come si chiama qui, come c'è scritto sull'apparecchio, quanto.
struct Knob: Codable, Equatable { var name: String; var mark: String; var value: String }
struct Step: Codable, Equatable, Identifiable { var id: String; var what: String; var how: String; var done = false; var knobs: [Knob]? = nil
    /// Minuti che servono di solito, dal tipo di lavoro.
    var minutes: Int { id == "casse" ? 5 : id.hasPrefix("cassa") || id.hasPrefix("sub") ? 3 : id.hasPrefix("pad") ? 15 : id == "soffitto" ? 30 : id == "altezza" || id == "eq" ? 5 : 2 }
}
extension [Step] {
    /// "4 passi, circa 10 minuti": lo stesso conto che poi si vede passo per passo.
    var size: String { let m = reduce(0) { $0 + $1.minutes }, t = m <= 5 ? m : Int((Double(m) / 5).rounded()) * 5; return count == 1 ? L("Un passo, circa \(t) minuti") : L("\(count) passi, circa \(t) minuti") }
}

/// Un muro visto da chi ascolta. Il nome è uno solo in tutta l'app: due muri opposti non si possono chiamare uguale.
enum Side: CaseIterable {
    case front, back, left, right
    var name: String { switch self { case .front: L("muro dietro le casse"); case .back: L("muro dietro di te"); case .left: L("muro di sinistra"); case .right: L("muro di destra") } }
    var from: String { switch self { case .front: L("dal muro dietro le casse"); case .back: L("dal muro dietro di te"); case .left: L("dal muro di sinistra"); case .right: L("dal muro di destra") } }
}
extension String {
    /// Il nome di un modello come nome di file: solo lettere e numeri. Vuoto se non ne ha.
    var fileName: String {
        var o = "", gap = true; for c in unicodeScalars { if (48...57).contains(c.value) || (65...90).contains(c.value) || (97...122).contains(c.value) { o.unicodeScalars.append(c); gap = false } else if !gap { o += "_"; gap = true } }
        return o.hasSuffix("_") ? String(o.dropLast()) : o
    }
}
extension Project {
    private static func one(_ v: Double) -> String { let q = Int((v * 10).rounded()); return q % 10 == 0 ? "\(q / 10)" : Lingua.point("\(q / 10).\(q % 10)") }
    /// Da che parte sta un muro per chi è seduto ad ascoltare.
    func side(_ k: Int) -> Side {
        let p = room.poly[k], q = room.poly[room.next(k)], m = Pt(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), a = angle(m)
        return abs(a) < 45 ? .front : abs(a) > 135 ? .back : a < 0 ? .left : .right
    }
    /// Come chiami una parete quando sei seduto: "Muro di sinistra". Se da quella parte ce n'è più di una, anche quanto è lunga.
    func wallName(_ k: Int) -> String {
        guard room.poly.indices.contains(k) else { return "" }; let s = side(k), n = s.name, t = n.prefix(1).uppercased() + n.dropFirst()
        return room.poly.indices.filter { side($0) == s && room.length($0) > 0.02 }.count > 1 ? L("\(t), lungo \(Self.one(room.length(k))) m") : t
    }
    /// Dove mettere un oggetto, col metro: la distanza dal suo bordo ai due muri che servono.
    func tape(_ i: Item) -> String { reach(i).map { v in let w = near(i, v.0); return v.1 < 0.03 ? L("attaccato: 0 cm \(w)") : L("\(Int((v.1 * 100).rounded())) cm \(w)") }.joined(separator: ", ") }
    /// Il muro dietro le casse e quello dietro di te sono due: nomi corti, ma mai uguali. Si capisce anche in tre parole; di lato basta dire da che parte.
    private func near(_ i: Item, _ s: Side) -> String {
        if s == .left { return L("da sinistra") }; if s == .right { return L("da destra") }
        if case .speaker = i, s == .front { return L("dal muro dietro") }; return i == .ear && s == .back ? L("dal muro alle tue spalle") : s.from
    }
    /// Le due casse in una riga sola, quando le distanze sono le stesse a specchio.
    private var pair: String? {
        guard speakers.count == 2 else { return nil }; let a = reach(.speaker(0)), b = reach(.speaker(1)); func cm(_ v: Double) -> Int { Int((v * 100).rounded()) }
        guard a.count == 2, b.count == 2, a[0].0 == b[0].0, abs(cm(a[0].1) - cm(b[0].1)) <= 1, a[1].0 != b[1].0, abs(cm(a[1].1) - cm(b[1].1)) <= 1 else { return nil }
        return L("\(cm(a[0].1)) cm \(near(.speaker(0), a[0].0)), \(cm(a[1].1)) cm di lato, tutte e due")
    }
    private func reach(_ i: Item) -> [(Side, Double)] {
        guard let q = position(i) else { return [] }; let (a, b) = half(i); var best: [(Side, Double)] = []
        for k in room.poly.indices {
            let p = room.poly[k], n = room.poly[room.next(k)], l = room.length(k); if l < 0.05 { continue }; let ex = (n.x - p.x) / l, ey = (n.y - p.y) / l, t = (q.x - p.x) * ex + (q.y - p.y) * ey; if t < -0.02 || t > l + 0.02 { continue }
            let far = abs((q.x - p.x) * ey - (q.y - p.y) * ex), body = i == .ear ? 0 : abs(ey) * a + abs(ex) * b, d = max(0, far - body), s = side(k)
            if let j = best.firstIndex(where: { $0.0 == s }) { if d < best[j].1 { best[j].1 = d } } else { best.append((s, d)) }
        }
        // Un muro per direzione: davanti o dietro, e di lato.
        func near(_ s: [Side]) -> (Side, Double)? { best.filter { s.contains($0.0) }.min { $0.1 < $1.1 } }
        return [near([.front, .back]), near([.left, .right])].compactMap { $0 }
    }
    /// Cosa è cambiato rispetto a prima, in ordine: prima si sposta, poi si monta, poi si regola.
    func steps(from old: Project) -> [Step] {
        var o: [Step] = []; let many = subs.count > 1
        func far(_ a: Pt?, _ b: Pt?) -> Bool { guard let a, let b else { return true }; return hypot(a.x - b.x, a.y - b.y) > 0.03 }
        let both = speakers.indices.allSatisfy { far(position(.speaker($0)), old.position(.speaker($0))) }
        // Una cassa spostata va anche girata: il voto la conta puntata verso di te, se non hai scelto altro.
        let turn = speakers.count > 1 && speaker.form != "b" && flush != true && (aim ?? .verso) == .verso
        if both, let t = pair { o.append(Step(id: "casse", what: L("Sposta le due casse"), how: t + (turn ? L(", girate verso di te") : ""))) } else { for n in speakers.indices where far(position(.speaker(n)), old.position(.speaker(n))) { o.append(Step(id: "cassa\(n)", what: angle(speakers[n]) < 0 ? L("Sposta la cassa sinistra") : L("Sposta la cassa destra"), how: tape(.speaker(n)) + (turn ? L(", girata verso di te") : ""))) } }
        if abs(base(.speaker(0)) - old.base(.speaker(0))) > 0.04, speaker.form != "f", support(.speaker(0)) == nil { o.append(Step(id: "altezza", what: old.base(.speaker(0)) < 0.2 ? L("Metti le casse sugli stand") : base(.speaker(0)) > old.base(.speaker(0)) ? L("Alza le casse") : L("Abbassa le casse"), how: L("La base a \(Int((base(.speaker(0)) * 100).rounded())) cm da terra: il tweeter guarda le orecchie"))) }
        for n in subs.indices { let new = !old.subs.indices.contains(n); if new || far(position(.sub(n)), old.position(.sub(n))) { o.append(Step(id: "sub\(n)", what: (new ? L("Metti ") : L("Sposta ")) + (many ? L("il sub \(n + 1)") : L("il sub")), how: tape(.sub(n)))) } }
        if far(ear, old.ear) { o.append(Step(id: "posto", what: L("Siediti qui"), how: L("Testa a ") + tape(.ear))) }
        for (i, g) in added(to: old).enumerated() {
            let same = room.panels.filter { p in p.name == g.pad.name && p.measure == g.pad.measure && !old.room.panels.contains { $0.id == p.id } }, on = Set(same.filter { !$0.kind.corner }.map { side($0.wall) }), at = Side.allCases.filter(on.contains).map(\.name).joined(separator: ", ")
            o.append(Step(id: "pad\(g.pad.kind.rawValue)\(i)", what: L("Monta \(g.n) × \(g.pad.name.lowercased())"), how: g.pad.measure + (g.pad.kind.corner ? L(", negli angoli da terra in su") : at.isEmpty ? "" : L(", sul \(at)"))))
        }
        let c = room.clouds.count - old.room.clouds.count; if c > 0 { o.append(Step(id: "soffitto", what: L("Appendi \(c) \(c == 1 ? L("pannello") : L("pannelli")) al soffitto"), how: L("A metà strada tra te e le casse"))) }
        if !subs.isEmpty, filter != old.filter || old.subs.isEmpty {
            var w: [String] = [L("taglio \(Int(filter.fc)) Hz")], k = [Knob(name: L("Taglio"), mark: "Crossover", value: "\(Int(filter.fc)) Hz")]; if abs(filter.gain - old.filter.gain) > 0.2 { k.append(Knob(name: L("Volume"), mark: "Level", value: (filter.gain > old.filter.gain ? "+" : "−") + Self.one(abs(filter.gain - old.filter.gain)) + " dB")); w.append(L("volume \(filter.gain > old.filter.gain ? L("più alto") : L("più basso")) di \(Self.one(abs(filter.gain - old.filter.gain))) dB")) }
            if abs(filter.delay - old.filter.delay) > 0.1 || filter.delay > 0.1 { k.append(Knob(name: L("Ritardo"), mark: "Delay", value: Self.one(filter.delay) + " ms")); w.append(L("ritardo \(Self.one(filter.delay)) ms")) }; if filter.invert != old.filter.invert { k.append(Knob(name: L("Fase"), mark: "Phase", value: filter.invert ? "180°" : "0°")); w.append(filter.invert ? L("fase a 180°") : L("fase a 0°")) }
            o.append(Step(id: "regola", what: L("Regola il sub"), how: w.joined(separator: ", ").prefix(1).uppercased() + w.joined(separator: ", ").dropFirst(), knobs: k))
        }
        if eqOn, eq != old.eq || !old.eqOn { o.append(Step(id: "eq", what: L("Scrivi \(eq.count == 1 ? L("questo filtro") : L("questi filtri")) nell'equalizzatore"), how: L("Nell'app del tuo ampli o del DSP, alla voce equalizzatore parametrico"), knobs: eq.map { Knob(name: "\(Self.one($0.f)) Hz", mark: "Q \(Self.one($0.q))", value: ($0.g < 0 ? "−" : "+") + Self.one(abs($0.g)) + " dB") })) }
        return o
    }
}
