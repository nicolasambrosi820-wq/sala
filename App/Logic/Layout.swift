import Foundation

/// Prima dei bassi viene la disposizione: casse davanti, alla distanza giusta, a triangolo con te.
extension Project {
    /// Da che parte guardi quando ascolti: verso la TV, se no come è girato il divano, se no verso le casse.
    var look: (x: Double, y: Double) {
        func unit(_ x: Double, _ y: Double) -> (x: Double, y: Double)? { let l = hypot(x, y); return l < 0.3 ? nil : (x / l, y / l) }
        if let t = room.furniture.first(where: { $0.kind == .tv }), let u = unit(t.x - ear.x, t.y - ear.y) { return abs(u.x) > abs(u.y) ? (u.x > 0 ? 1 : -1, 0) : (0, u.y > 0 ? 1 : -1) }
        if let q = room.furniture.first(where: { ($0.kind == .divano || $0.kind == .poltrona) && hypot($0.x - ear.x, $0.y - ear.y) < 0.8 }) { let a = -Double(q.turns) * .pi / 2; return (sin(a), cos(a)) }
        return front
    }
    /// Quanto stare lontani: sotto questa distanza woofer e tweeter si sentono separati.
    var least: Double { speaker.form == "m" || speaker.h < 260 ? 0.8 : speaker.h <= 420 && support(.speaker(0))?.kind == .scrivania ? 1.0 : speaker.form == "f" || speaker.h > 700 ? 1.9 : 1.4 }
    /// Il mobile che sta tra le tue orecchie e una delle due casse, all'altezza del tweeter.
    var cover: Furniture? {
        guard car == nil else { return nil }
        for n in speakers.indices {
            let a = speakers[n], z0 = base(.speaker(n)) + body(.speaker(n)).h * 0.8, on = support(.speaker(n))?.id
            for f in room.furniture where f.id != on && !f.kind.hung && !f.kind.airy && f.kind != .tappeto && f.kind != .pianta {
                let (h, k) = half(.furniture(f.id)); if abs(ear.x - f.x) < h + 0.05, abs(ear.y - f.y) < k + 0.05 { continue }
                // Il tratto della linea che passa sopra il mobile, e a che altezza ci passa.
                let dx = ear.x - a.x, dy = ear.y - a.y; var t0 = 0.0, t1 = 1.0, out = false
                for (p, d, c, r) in [(a.x, dx, f.x, h), (a.y, dy, f.y, k)] { if abs(d) < 1e-9 { if abs(p - c) >= r { out = true } } else { let u = (c - r - p) / d, v = (c + r - p) / d; t0 = max(t0, min(u, v)); t1 = min(t1, max(u, v)) } }
                if out || t1 - t0 < 0.01 { continue }; let low = min(z0 + (earZ - z0) * t0, z0 + (earZ - z0) * t1); if f.z + f.h > low, f.z < max(z0, earZ) { return f }
            }
        }
        return nil
    }
    enum Wrong: Equatable { case covered, behind, side, near, narrow, wide, uneven
        /// Quanto pesa: prima si sistema il guaio più grosso, anche se ne resta uno piccolo.
        var weight: Int { switch self { case .behind: 6; case .side: 5; case .covered: 4; case .near, .uneven: 2; case .narrow, .wide: 1 } } }
    /// Quello che non va nella disposizione, dal più grave. Vuoto se è a posto.
    var wrong: Wrong? {
        guard speakers.count == 2, car == nil else { return nil }; let v = look, a = speakers[0], b = speakers[1], mx = (a.x + b.x) / 2 - ear.x, my = (a.y + b.y) / 2 - ear.y, m = hypot(mx, my), d0 = hypot(a.x - ear.x, a.y - ear.y), d1 = hypot(b.x - ear.x, b.y - ear.y), w = hypot(a.x - b.x, a.y - b.y)
        let ahead = [a, b].map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }; if ahead.min()! < 0.15 { return ahead.max()! < 0.3 || mx * v.x + my * v.y < 0 ? .behind : .side }
        if m > 0.3, (mx * v.x + my * v.y) / m < 0.8 { return .side }
        if cover != nil { return .covered }
        if min(d0, d1) < least - 0.25 { return .near }; if abs(d0 - d1) > 0.28 { return .uneven }
        let angle = acos(max(-1, min(1, (d0 * d0 + d1 * d1 - w * w) / (2 * d0 * d1)))) * 180 / .pi; return angle < 32 ? .narrow : angle > 88 ? .wide : nil
    }
    /// Il posto d'ascolto spostato lungo la direzione in cui guardi, col divano o la poltrona dietro. Vuoto se non ci sta.
    func sitting(_ a: Double) -> Project? {
        let v = look; var t = self; t.ear = Pt(x: ear.x + v.x * a, y: ear.y + v.y * a); guard t.fits(t.ear.x, t.ear.y, 0.2, 0.2) else { return nil }
        if let k = room.furniture.firstIndex(where: { ($0.kind == .divano || $0.kind == .poltrona) && hypot($0.x - ear.x, $0.y - ear.y) < 0.8 }) { t.room.furniture[k].x += v.x * a; t.room.furniture[k].y += v.y * a; let f = t.room.furniture[k], h = t.half(.furniture(f.id)); guard t.fits(f.x, f.y, h.0, h.1), !t.collides(.furniture(f.id), f.x, f.y) else { return nil } }
        return t
    }
    /// Tutti i posti sensati per le due casse davanti a te, col loro difetto: zero è il triangolo ideale. `room` toglie il limite di distanza se la stanza è piccola.
    func places(tight: Bool = false) -> [(p: Project, cost: Double)] {
        guard speakers.count == 2 else { return [] }; let v = look, ux = -v.y, uy = v.x, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3, side = (speakers[1].x - speakers[0].x) * ux + (speakers[1].y - speakers[0].y) * uy >= 0 ? 1.0 : -1.0
        // La sinistra resta a sinistra anche se le casse arrivano da dietro.
        let order = wrong == .behind ? -side : side; var o: [(Project, Double)] = [], t0 = self; t0.rests = t0.rests.filter { !$0.key.hasPrefix("cassa") }; if speaker.form != "f", t0.speakerZ < 0.4, support(.speaker(0)) != nil { t0.speakerZ = 0.6 }
        for a in stride(from: 0.7, through: 6.0, by: 0.1) where deep - a < 1.25 { for h in stride(from: 0.5, through: 2.0, by: 0.1) {
            let d = hypot(a, h); if d < (tight ? 0.9 : least) { continue }; var t = t0; let p = [-1.0, 1].map { k in Pt(x: ear.x + v.x * a + ux * h * k * order, y: ear.y + v.y * a + uy * h * k * order) }; t.speakers = p
            guard p.indices.allSatisfy({ let q = t.half(.speaker($0)); return t.fits(p[$0].x, p[$0].y, q.0, q.1) && !t.collides(.speaker($0), p[$0].x, p[$0].y) }), t.cover == nil else { continue }
            let angle = 2 * atan2(h, a) * 180 / .pi; o.append((t, max(0, abs(angle - 58) - 8) * 0.09 + max(0, deep - a - 0.7) * 2 + (tight ? max(0, least - d) * 3 : 0)))
        } }
        return o
    }
    /// Il posto migliore restando sul mobile dove sono già appoggiate. Vuoto se lì non possono andare bene.
    func shelved(_ s: Solution) -> Project? {
        guard speakers.count == 2, speaker.form != "f", let f = support(.speaker(0)), support(.speaker(1))?.id == f.id, let r = rests["cassa0"], r.level != -2 else { return nil }
        let a = -Double(f.turns) * .pi / 2, rx = cos(a), ry = -sin(a), s0 = (speakers[0].x - f.x) * rx + (speakers[0].y - f.y) * ry, s1 = (speakers[1].x - f.x) * rx + (speakers[1].y - f.y) * ry, k = s0 <= s1 ? 1.0 : -1.0; var best: Project?, bf = Double.infinity
        for half in stride(from: body(.speaker(0)).w / 2 + 0.02, through: f.w / 2, by: 0.05) { for mid in [0.0, -0.1, 0.1, -0.2, 0.2] {
            var t = self; for n in 0...1 { let u = mid + (n == 0 ? -half : half) * k, q = seated(.speaker(n), Pt(x: f.x + rx * u, y: f.y + ry * u), f, r.level); t.speakers[n] = q }
            guard t.wrong == nil, (0...1).allSatisfy({ !t.collides(.speaker($0), t.speakers[$0].x, t.speakers[$0].y) }) else { continue }
            if !t.subs.isEmpty { t.filter = t.aligned(s) }; let c = t.curve(s).flat + t.placeCost + abs(mid) * 2; if c < bf - 0.01 { bf = c; best = t }
        } }
        return best
    }
    /// La disposizione giusta: prima provo a muovere solo le casse, poi anche dove ti siedi, e solo alla fine accetto una stanza troppo piccola.
    func arranged(_ s: Solution) -> (p: Project, s: Solution, tight: Bool)? {
        func pick(_ t: Project, _ s: Solution, _ tight: Bool) -> Project? {
            var best: Project?, bf = Double.infinity; for q in t.places(tight: tight).sorted(by: { $0.cost < $1.cost }).prefix(60) { var u = q.p; if !u.subs.isEmpty { u.filter = u.aligned(s) }; let c = u.curve(s).flat + q.cost + (u.wrong == nil ? 0 : 20); if c < bf { bf = c; best = u } }; return best
        }
        // Se sono su un mobile restano lì, anche spostando un po' te. Solo se non basta vanno giù sugli stand.
        if let p = shelved(s) { return (p, s, false) }
        if support(.speaker(0)) != nil { for a in [-0.2, -0.4, -0.6, -0.8, 0.2, 0.4] { if let t = sitting(a), t.wrong != .behind, t.wrong != .side, let q = Sim.solve(t), let p = t.shelved(q) { return (p, q, false) } } }
        // Se il posto trovato lascia ancora le casse troppo larghe o strette, prima di accontentarsi si prova a spostare anche te.
        var spare: (p: Project, s: Solution, tight: Bool)?; if let p = pick(self, s, false) { if p.wrong == nil { return (p, s, false) }; spare = (p, s, false) }
        for a in [-0.2, -0.4, -0.6, -0.8, 0.3, 0.6, -1.1, -1.4] { if let t = sitting(a), t.places().contains(where: { $0.p.wrong == nil }), let q = Sim.solve(t), let p = pick(t, q, false), p.wrong == nil { return (p, q, false) } }
        // Stanza molto lunga: il divano può venire avanti di parecchio.
        let v = look, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3
        if deep > 4.5 { for a in [1.0, 1.6, 2.4, 3.2, 4.0] where deep - a > 2.4 { if let t = sitting(a), t.places().contains(where: { $0.p.wrong == nil }), let q = Sim.solve(t), let p = pick(t, q, false), p.wrong == nil { return (p, q, false) } } }
        // Alla scrivania le casse piccole stanno bene anche sopra, ai due lati.
        if speaker.form != "f", speaker.h <= 420, let d = room.furniture.first(where: { $0.kind == .scrivania && hypot($0.x - ear.x, $0.y - ear.y) < 1.4 }) {
            var t = self; for n in 0...1 { if let r = t.bestSeat(.speaker(n), on: d) { t.rests["cassa\(n)"] = r } }; let side = Pt(x: -v.y, y: v.x), k = (speakers[1].x - speakers[0].x) * side.x + (speakers[1].y - speakers[0].y) * side.y >= 0 ? 1.0 : -1.0
            if t.support(.speaker(0))?.id == d.id, t.support(.speaker(1))?.id == d.id { for n in 0...1 { let u = (n == 0 ? -0.4 : 0.4) * k; t.speakers[n] = Pt(x: d.x + side.x * u, y: d.y + side.y * u) }; if let p = t.shelved(s) { return (p, s, false) } }
        }
        if let q = spare { return q }
        let back = [-0.8, -0.6, -0.4, -0.2].lazy.compactMap { self.sitting($0) }.first; if let t = back, let q = Sim.solve(t), let p = pick(t, q, true) { return (p, q, true) }
        return pick(self, s, true).map { ($0, s, true) }
    }
}
extension Project.Wrong {
    var title: String { switch self { case .covered: "Una cassa è coperta"; case .behind: "Le casse sono dietro di te"; case .side: "Le casse non sono davanti a te"; case .near: "Sei troppo vicino alle casse"; case .narrow: "Le casse sono troppo strette"; case .wide: "Le casse sono troppo larghe"; case .uneven: "Una cassa è più vicina dell'altra" } }
    var say: String { switch self {
        case .covered: "C'è un mobile in mezzo: si sente chiusa, come con una mano davanti."
        case .behind, .side: "Prima mettiamole al posto giusto, ai bassi pensiamo dopo."
        case .near: "Da così vicino woofer e tweeter si sentono separati, non come un suono unico."
        case .narrow: "Destra e sinistra si confondono e la musica sembra venire da un punto solo."
        case .wide: "Al centro resta un buco: le voci non stanno più in mezzo."
        case .uneven: "Le voci tirano da una parte invece di stare in mezzo." } }
}
