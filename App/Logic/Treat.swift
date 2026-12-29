import Foundation

/// Trappole e pannelli scelti coi calcoli: si provano tipi e misure diversi nella stanza vera e si tiene il più piccolo tra quelli che rendono di più.
extension Project {
    /// Un modo di trattare i bassi: quanto grandi gli angoli, di che tipo, e cosa appendere ai muri.
    struct BassPlan { var corner = 0.0; var tube = false; var tall: Double?; var flat: PanelKind?; var deep = 0.2; var count = 0; var hz: Double?; var side = 0 }
    /// Metri cubi di roba da mettere in casa.
    func bulk(_ old: Project) -> Double { room.panels.filter { q in !old.room.panels.contains { $0.id == q.id } }.reduce(0) { let k = $1.size; return $0 + k.w * k.h * k.d * ($1.kind == .trappola ? 0.5 : $1.kind == .tubo ? 0.79 : 1) } }
    /// Pannelli alti da terra per i bassi, vicino agli angoli: lì tutte le note spingono di più. Prima la parete dietro di te.
    mutating func addFlats(_ kind: PanelKind, deep: Double, count: Int, hz: Double? = nil) {
        let f = front, order = room.poly.indices.sorted { a, b in func back(_ i: Int) -> Double { let p = room.onWall(i, room.length(i) / 2); return (p.x - ear.x) * f.x + (p.y - ear.y) * f.y }; return back(a) < back(b) }
        let shapes: [(Double, Double)] = room.area < 12 ? [(0.6, 1.2)] : [(0.9, 1.8), (0.6, 1.8), (0.6, 1.2)]; var left = count
        for i in order where left > 0 {
            if room.walls.indices.contains(i), [.vetro, .aperto, .fonda, .trappola].contains(room.walls[i]) { continue }; let l = room.length(i)
            for near in [true, false] where left > 0 { for (W, H) in shapes {
                let half = W / 2; var q = AcousticPanel(kind: kind, wall: i); q.w = W; q.h = H; q.d = deep; q.hz = hz; q.z = H / 2 + 0.12
                let spots = Array(stride(from: half + 0.05, through: max(half + 0.05, l / 2), by: 0.1)); let at = spots.first { v in
                    q.s = near ? v : l - v; guard q.s - half > 0, q.s + half < l else { return false }; let e = room.onWall(i, q.s); guard room.height(e.x, e.y) > H + 0.2 else { return false }
                    if taken(q, room.panels) || room.panels.contains(where: { $0.kind.corner && ($0.wall == i && q.s - half < $0.size.w || $0.wall == room.next(i) && q.s + half > l - $0.size.w) }) { return false }
                    return !crowds(q)
                }
                if at != nil { room.panels.append(q); left -= 1; break }
            } }
        }
    }
    /// Il pannello finirebbe addosso a una cassa, a un sub o a te.
    private func crowds(_ q: AcousticPanel) -> Bool {
        let c = room.onWall(q.wall, q.s); return (speakers.indices.map { Item.speaker($0) } + subs.indices.map { Item.sub($0) } + [.ear]).contains { o in guard let at = position(o) else { return false }; let s = half(o); return hypot(max(0, abs(at.x - c.x) - s.0), max(0, abs(at.y - c.y) - s.1)) < q.size.d + 0.1 && hypot(at.x - c.x, at.y - c.y) < q.size.w / 2 + max(s.0, s.1) + q.size.d }
    }
    mutating func add(_ b: BassPlan) { if b.corner > 0 { addTraps(b.corner, tube: b.tube, tall: b.tall, side: b.side) }; if let k = b.flat { addFlats(k, deep: b.deep, count: b.count, hz: b.hz) } }
    /// Tutte le soluzioni da provare. Quella accordata solo se c'è una nota che rimbomba, ed è tagliata su quella.
    func plans(_ sound: Sound) -> [BassPlan] {
        let big = room.area < 12 ? 0.5 : room.area < 20 ? 0.6 : 0.7
        var o = [BassPlan(corner: big), BassPlan(corner: big - 0.2), BassPlan(corner: big, tube: true), BassPlan(corner: big, tall: 1.2), BassPlan(corner: 0.4, tube: true), BassPlan(flat: .profondo, deep: 0.3, count: 2), BassPlan(flat: .profondo, deep: 0.2, count: 4), BassPlan(corner: big, flat: .profondo, deep: 0.2, count: 2)]
        // Bastano due angoli? Con triangoli o cilindri, dietro di te o davanti.
        for side in [-1, 1] { o += [BassPlan(corner: big, side: side), BassPlan(corner: 0.5, tube: true, side: side)] }
        o += [BassPlan(corner: 0.5, tube: true, tall: 1.2), BassPlan(flat: .profondo, deep: 0.2, count: 2)]
        if let p = sound.peak, p.db > 4, p.f >= 32, p.f <= 120 { let h = p.f.rounded(); o += [BassPlan(flat: .accordato, deep: h < 50 ? 0.25 : 0.15, count: 2, hz: h), BassPlan(corner: big, flat: .accordato, deep: h < 50 ? 0.25 : 0.15, count: 2, hz: h)] }
        return o
    }
    /// La soluzione per i bassi: la meno ingombrante tra quelle entro tre punti dalla migliore: non si riempie la casa per una differenza che non si sente. `tried` dice quante ne ha provate.
    static let spare = 3.0
    func bassTreated(_ s: Solution, stop: Hunt? = nil) -> (p: Project, s: Solution, plan: BassPlan, tried: Int)? {
        var list: [(Project, BassPlan)] = []
        for b in plans(Sound(curve(s).sum)) { var q = self; q.add(b); if q.room.panels.count > room.panels.count, !list.contains(where: { same($0.0, q) }) { list.append((q, b)) } }
        let todo = list, lock = NSLock(); var done: [(p: Project, plan: BassPlan, v: Double)] = []
        // Per metterle in fila basta una griglia più larga; quella scelta si rifà precisa.
        Deep.each(todo.count) { k in
            if stop?.stop == true { return }; var q = todo[k].0; Calm.rest(); guard let t = Sim.tuned(q, fine: Sim.detail * 0.7, only: true) else { return }; if !q.subs.isEmpty { q.filter = q.aligned(t) }
            let v = Score(q, q.curve(t)).exact; lock.lock(); done.append((todo[k].0, todo[k].1, v)); lock.unlock()
        }
        guard let top = done.map(\.v).max(), let w = done.filter({ $0.v > top - Project.spare }).min(by: { let a = $0.p.bulk(self), b = $1.p.bulk(self); return a != b ? a < b : $0.v > $1.v }), let t = Sim.solve(w.p) else { return nil }
        var q = w.p; if !q.subs.isEmpty { q.filter = q.aligned(t) }; return (q, t, w.plan, done.count)
    }
    private func same(_ a: Project, _ b: Project) -> Bool { func k(_ p: Project) -> [String] { p.room.panels.map { "\($0.kind)\($0.wall) \($0.s) \($0.size)" }.sorted() }; return k(a) == k(b) }
    /// I pannelli sui rimbalzi: tipo ai lati, tipo dietro. Non serve rifare le onde, i bassi non cambiano.
    /// Conta il voto, che l'eco sia uguale sulle voci gravi e su quelle acute, e poi quanto ingombra.
    func reflectionsTreated(_ s: Solution) -> (p: Project, tried: Int) {
        let c = curve(s); var best = self, top = -Double.infinity, n = 0
        for side in [PanelKind.spesso, .sottile, .doghe, .diffusore] { for back in [PanelKind.profondo, .diffusore, .spesso, .doghe] {
            var q = self; q.addReflections(side: side, back: back); if q.room.panels.count == room.panels.count { continue }; n += 1
            let e = q.room.echoes, tilt: Double = max(0, log2(e[1] / max(0.05, e[3])) - 0.4), v: Double = Score(q, c).exact - 6 * tilt - 2 * q.bulk(self); if v > top { top = v; best = q }
        } }
        return (best, n)
    }
    /// Tutto il trattamento insieme, per il pulsante che li mette da soli.
    func treated(_ s: Solution) -> Project { Deep.run { var q = self.bassTreated(s)?.p ?? self; q = q.reflectionsTreated(s).p; q.addClouds(); q.tidy(); return q } }
}
