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
    var cover: Furniture? { hidden.flatMap { $0.much > 0.5 ? $0.by : nil } }
    /// Quanto un mobile copre una cassa, da 0 a 1: sfiorarlo non è starci dietro. A 25 cm dentro è coperta del tutto.
    var hidden: (by: Furniture, much: Double)? {
        guard car == nil else { return nil }; var worst: (by: Furniture, much: Double)?
        for n in speakers.indices {
            let a = speakers[n], z0 = base(.speaker(n)) + body(.speaker(n)).h * 0.8, on = support(.speaker(n))?.id
            for f in room.furniture where f.id != on && !f.kind.hung && !f.kind.airy && f.kind != .tappeto && !f.kind.sparse {
                let (h, k) = half(.furniture(f.id)); if abs(ear.x - f.x) < h + 0.05, abs(ear.y - f.y) < k + 0.05 { continue }
                // Il tratto della linea che passa sopra il mobile, e a che altezza ci passa.
                let dx = ear.x - a.x, dy = ear.y - a.y; var t0 = 0.0, t1 = 1.0, out = false
                for (p, d, c, r) in [(a.x, dx, f.x, h), (a.y, dy, f.y, k)] { if abs(d) < 1e-9 { if abs(p - c) >= r { out = true } } else { let u = (c - r - p) / d, v = (c + r - p) / d; t0 = max(t0, min(u, v)); t1 = min(t1, max(u, v)) } }
                if out || t1 - t0 < 0.01 { continue }; let low = min(z0 + (earZ - z0) * t0, z0 + (earZ - z0) * t1), high = max(z0 + (earZ - z0) * t0, z0 + (earZ - z0) * t1), len = hypot(dx, dy), nx = -dy / max(0.01, len), ny = dx / max(0.01, len)
                // Di quanto bisogna spostarsi, di lato o in altezza, per rivedere la cassa.
                let side = abs(nx) * h + abs(ny) * k - abs((f.x - a.x) * nx + (f.y - a.y) * ny), much = min(1, max(0, min(side, min(f.z + f.h - low, high - f.z)) / 0.25)); if much > (worst?.much ?? 0) { worst = (f, much) }
            }
        }
        return worst
    }
    enum Wrong: Equatable { case covered, behind, side, near, narrow, wide, uneven
        /// Quanto pesa: prima si sistema il guaio più grosso, anche se ne resta uno piccolo.
        var weight: Int { switch self { case .behind: 6; case .side: 5; case .covered: 4; case .near, .uneven: 2; case .narrow, .wide: 1 } } }
    /// Quello che non va nella disposizione, dal più grave. Vuoto se è a posto.
    var wrong: Wrong? {
        if speakers.count == 1, car == nil { let v = look, s = speakers[0], t = (s.x - ear.x) * v.x + (s.y - ear.y) * v.y; return t < 0.15 ? .behind : cover != nil ? .covered : nil }
        guard speakers.count == 2, car == nil else { return nil }; let v = look, a = speakers[0], b = speakers[1], mx = (a.x + b.x) / 2 - ear.x, my = (a.y + b.y) / 2 - ear.y, m = hypot(mx, my), d0 = hypot(a.x - ear.x, a.y - ear.y), d1 = hypot(b.x - ear.x, b.y - ear.y), w = hypot(a.x - b.x, a.y - b.y)
        let ahead = [a, b].map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }; if ahead.min()! < 0.15 { return ahead.max()! < 0.3 || mx * v.x + my * v.y < 0 ? .behind : .side }
        if m > 0.3, (mx * v.x + my * v.y) / m < 0.8 { return .side }
        if cover != nil { return .covered }
        if min(d0, d1) < least - 0.25 { return .near }; if abs(d0 - d1) > 0.28 { return .uneven }
        let angle = acos(max(-1, min(1, (d0 * d0 + d1 * d1 - w * w) / (2 * d0 * d1)))) * 180 / .pi; return angle < 32 ? .narrow : angle > 88 ? .wide : nil
    }
    /// Il posto d'ascolto spostato lungo la direzione in cui guardi, col divano o la poltrona dietro. Vuoto se non ci sta.
    func sitting(_ a: Double) -> Project? {
        guard !keeps("divano") else { return nil }
        let v = look; var t = self; t.ear = Pt(x: ear.x + v.x * a, y: ear.y + v.y * a); guard t.fits(t.ear.x, t.ear.y, 0.2, 0.2) else { return nil }
        if let k = room.furniture.firstIndex(where: { ($0.kind == .divano || $0.kind == .poltrona) && hypot($0.x - ear.x, $0.y - ear.y) < 0.8 }) { t.room.furniture[k].x += v.x * a; t.room.furniture[k].y += v.y * a; let f = t.room.furniture[k], h = t.half(.furniture(f.id)); guard t.fits(f.x, f.y, h.0, h.1), !t.collides(.furniture(f.id), f.x, f.y), !blocksDoor(t) else { return nil } }
        return t
    }
    /// Tutti i posti sensati per le due casse davanti a te, col loro difetto: zero è il triangolo ideale. `room` toglie il limite di distanza se la stanza è piccola.
    func places(tight: Bool = false, near seed: Project? = nil) -> [(p: Project, cost: Double)] {
        guard speakers.count == 2 else { return [] }; let v = look, ux = -v.y, uy = v.x, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3, side = (speakers[1].x - speakers[0].x) * ux + (speakers[1].y - speakers[0].y) * uy >= 0 ? 1.0 : -1.0
        // La sinistra resta a sinistra anche se le casse arrivano da dietro.
        let order = wrong == .behind ? -side : side; var o: [(Project, Double)] = [], t0 = self; t0.rests = t0.rests.filter { !$0.key.hasPrefix("cassa") }; if speaker.form != "f", t0.speakerZ < 0.4, support(.speaker(0)) != nil { t0.speakerZ = 0.6 }
        var depths = Array(stride(from:0.7,through:6.0,by:0.1))
        var spans = Array(stride(from:0.5,through:2.0,by:0.1))
        if let seed, seed.speakers.count == 2 {
            let a = seed.speakers[0], b = seed.speakers[1]
            let center = ((a.x+b.x)/2-ear.x)*v.x + ((a.y+b.y)/2-ear.y)*v.y
            let half = hypot(a.x-b.x,a.y-b.y)/2
            let offsets = [-0.05,-0.025,0,0.025,0.05]
            depths = offsets.map { center+$0 }.filter { $0 >= 0.7 && $0 <= 6 }
            spans = offsets.map { half+$0 }.filter { $0 >= 0.5 && $0 <= 2 }
        }
        for a in depths where deep - a < 1.25 { for h in spans {
            let d = hypot(a, h); if d < (tight ? 0.9 : least) { continue }; var t = t0; let p = [-1.0, 1].map { k in Pt(x: ear.x + v.x * a + ux * h * k * order, y: ear.y + v.y * a + uy * h * k * order) }; t.speakers = p
            guard p.indices.allSatisfy({ let q = t.half(.speaker($0)); return t.fits(p[$0].x, p[$0].y, q.0, q.1) && !t.collides(.speaker($0), p[$0].x, p[$0].y) }), t.cover == nil, !blocksDoor(t) else { continue }
            let angle = 2 * atan2(h, a) * 180 / .pi; o.append((t, t.cramped * 4 + max(0, abs(angle - 58) - 8) * 0.09 + max(0, deep - a - 0.7) * 2 + (tight ? max(0, least - d) * 3 : 0)))
        } }
        // A pochi centimetri dal muro non passano nemmeno i cavi: si propone solo se nella stanza non c'è un altro posto.
        // Se così il triangolo viene troppo largo o storto, meglio vicino al muro.
        let free = o.filter { $0.0.airAround.back >= nearest }, all = free.contains { $0.0.wrong == nil } ? free : o
        // Se c'è un posto con l'angolo giusto non se ne propone uno che il controllo della scena boccia subito dopo.
        let good = all.filter { let q = $0.0, w = hypot(q.speakers[0].x - q.speakers[1].x, q.speakers[0].y - q.speakers[1].y), d = hypot(q.speakers[0].x - q.ear.x, q.speakers[0].y - q.ear.y), g = 2 * asin(min(1, w / 2 / d)) * 180 / .pi; return g >= 45 && g <= 68.4 && q.wrong == nil }; return good.isEmpty ? all : good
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
    /// In una stanza lunga, col divano in fondo, le casse ci stanno ma restano strette o finiscono addosso ai muri di lato: si prova anche a venire avanti, e si tiene quello col voto più alto.
    private func nearer(_ p: Project, _ s: Solution, _ fresh: (Project, Solution?) -> Solution?, _ pick: (Project, Solution, Bool) -> Project?) -> (p: Project, s: Solution, tight: Bool) {
        let v = look, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3; var best = (p: p, s: s, c: Score(p, p.curve(s)).exact - p.spread); guard deep > 4.5, p.spread > 1.5, !barred.contains("siediti") else { return (p, s, false) }
        for a in [0.8, 1.6, 2.4, 3.2] where deep - a > 2.4 { if let t = sitting(a), let q = fresh(t, nil), let u = pick(t, q, false), u.wrong == nil { let c = Score(u, u.curve(q)).exact - u.spread; if c > best.c + 1 { best = (u, q, c) } } }
        return (best.p, best.s, false)
    }
    func arranged(_ s: Solution) -> (p: Project, s: Solution, tight: Bool)? {
        func pick(_ t: Project, _ s: Solution, _ tight: Bool) -> Project? {
            var best: Project?, bf = Double.infinity
            func evaluate(_ q: (p: Project, cost: Double), margin: Double) {
                var u = q.p
                if !u.subs.isEmpty { u.filter = u.aligned(s) }
                let c = u.curve(s).placementCost + q.cost + (u.wrong == nil ? 0 : 20)
                if c < bf - margin { bf = c; best = u }
            }
            for q in t.places(tight:tight).sorted(by:{ $0.cost < $1.cost }).prefix(60) { evaluate(q,margin:0) }
            if let seed = best {
                for q in t.places(tight:tight,near:seed) where q.p.wrong == nil && q.p.heights == seed.heights {
                    if seed.airAround.back >= nearest && q.p.airAround.back < nearest { continue }
                    evaluate(q,margin:0.1)
                }
            }
            return best
        }
        // I bassi sono calcolati alle altezze di adesso: se scendendo dal mobile le casse cambiano quota si rifà il conto, o il voto promesso non è quello vero.
        func fresh(_ t: Project, _ had: Solution?) -> Solution? { guard let q = t.places().first?.p ?? t.places(tight: true).first?.p else { return had ?? Sim.solve(t) }; if let had, q.heights == t.heights { return had }; return Sim.solve(q) }
        // Se sono su un mobile restano lì, anche spostando un po' te. Solo se non basta vanno giù sugli stand.
        if let p = shelved(s) { return (p, s, false) }
        if support(.speaker(0)) != nil { for a in [-0.2, -0.4, -0.6, -0.8, 0.2, 0.4] { if let t = sitting(a), t.wrong != .behind, t.wrong != .side, let q = Sim.solve(t), let p = t.shelved(q) { return (p, q, false) } } }
        // Se il posto trovato lascia ancora le casse troppo larghe o strette, prima di accontentarsi si prova a spostare anche te.
        let s = fresh(self, s) ?? s; var spare: (p: Project, s: Solution, tight: Bool)?; if let p = pick(self, s, false) { if p.wrong == nil { return nearer(p, s, fresh, pick) }; spare = (p, s, false) }
        for a in [-0.2, -0.4, -0.6, -0.8, 0.3, 0.6, -1.1, -1.4] { if let t = sitting(a), t.places().contains(where: { $0.p.wrong == nil }), let q = fresh(t, nil), let p = pick(t, q, false), p.wrong == nil { return (p, q, false) } }
        // Stanza molto lunga: il divano può venire avanti di parecchio.
        let v = look, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3
        if deep > 4.5 { for a in [1.0, 1.6, 2.4, 3.2, 4.0] where deep - a > 2.4 { if let t = sitting(a), t.places().contains(where: { $0.p.wrong == nil }), let q = fresh(t, nil), let p = pick(t, q, false), p.wrong == nil { return (p, q, false) } } }
        // Alla scrivania le casse piccole stanno bene anche sopra, ai due lati.
        if speaker.form != "f", speaker.h <= 420, let d = room.furniture.first(where: { $0.kind == .scrivania && hypot($0.x - ear.x, $0.y - ear.y) < 1.4 }) {
            var t = self; for n in 0...1 { if let r = t.bestSeat(.speaker(n), on: d) { t.rests["cassa\(n)"] = r } }; let side = Pt(x: -v.y, y: v.x), k = (speakers[1].x - speakers[0].x) * side.x + (speakers[1].y - speakers[0].y) * side.y >= 0 ? 1.0 : -1.0
            if t.support(.speaker(0))?.id == d.id, t.support(.speaker(1))?.id == d.id { for n in 0...1 { let u = (n == 0 ? -0.4 : 0.4) * k; t.speakers[n] = Pt(x: d.x + side.x * u, y: d.y + side.y * u) }; if let q = Sim.solve(t), let p = t.shelved(q) { return (p, q, false) } }
        }
        if let q = spare { return q }
        let back = [-0.8, -0.6, -0.4, -0.2].lazy.compactMap { self.sitting($0) }.first; if let t = back, let q = fresh(t, nil), let p = pick(t, q, true) { return (p, q, true) }
        return pick(self, s, true).map { ($0, s, true) }
    }
}
extension Project {
    /// A che altezza della cassa stanno gli alti, in metri dalla sua base: il punto a metà se i tweeter sono più di uno.
    var brightAt: Double {
        let h = speaker.h / 1000, t = speaker.cones.filter { $0.kind != nil && $0.kind != .coax && $0.kind != .panel }, c = t.isEmpty ? speaker.cones.filter { $0.kind == .coax || $0.kind == .panel } : t
        return c.isEmpty ? h * 0.82 : c.map(\.y).reduce(0, +) / Double(c.count) * h
    }
    /// Di quanto i tweeter stanno sopra le orecchie (sotto, se negativo), in metri.
    /// Quota vera della base delle casse, anche quando stanno su un mobile.
    var stand: Double { speakers.isEmpty ? speakerZ : base(.speaker(0)) }
    var lift: Double { speakers.isEmpty ? 0 : base(.speaker(0)) + brightAt - earZ }
    /// Lo stesso visto da dove sei seduto, in gradi: da vicino pochi centimetri contano, da lontano no.
    var steep: Double { guard let d = speakers.map({ hypot($0.x - ear.x, $0.y - ear.y) }).min(), car == nil, flush != true else { return 0 }; return atan(abs(lift) / max(0.4, d)) * 180 / .pi }
    /// Le stesse casse con gli alti all'altezza delle orecchie. Vuoto se stanno già bene o se non si possono alzare.
    var level: Project? {
        // Su due mensole si spostano le mensole, casse comprese.
        if steep > 9, speaker.form != "f", let a = support(.speaker(0)), let b = support(.speaker(1)), a.kind == .mensola, b.kind == .mensola, a.id != b.id, a.made == nil || a.made != b.made {
            var t = self; let z = max(0.3, min(1.6, ((earZ - brightAt) * 20).rounded() / 20)); guard abs(z - base(.speaker(0))) > 0.09 else { return nil }
            for i in t.room.furniture.indices where t.room.furniture[i].id == a.id || t.room.furniture[i].id == b.id { t.room.furniture[i].z = z - t.room.furniture[i].h }
            t.speakerZ = z; t.tidy(); return t.support(.speaker(0)) != nil && t.steep < steep - 4 ? t : nil
        }
        guard steep > 9, speaker.form != "f", support(.speaker(0)) == nil, support(.speaker(1)) == nil else { return nil }
        var t = self; t.speakerZ = max(0, min(1.4, ((earZ - brightAt) * 20).rounded() / 20)); guard abs(t.speakerZ - speakerZ) > 0.09 else { return nil }; t.tidy(); return t.steep < steep - 4 ? t : nil
    }
}
extension Project.Wrong {
    var title: String { switch self { case .covered: L("Una cassa è coperta"); case .behind: L("Le casse sono dietro di te"); case .side: L("Le casse non sono davanti a te"); case .near: L("Sei troppo vicino alle casse"); case .narrow: L("Le casse sono troppo strette"); case .wide: L("Le casse sono troppo larghe"); case .uneven: L("Una cassa è più vicina dell'altra") } }
    var say: String { switch self {
        case .covered: L("C'è un mobile in mezzo: si sente chiusa, come con una mano davanti.")
        case .behind, .side: L("Prima mettiamole al posto giusto, ai bassi pensiamo dopo.")
        case .near: L("Da così vicino woofer e tweeter si sentono separati, non come un suono unico.")
        case .narrow: L("Destra e sinistra si confondono e la musica sembra venire da un punto solo.")
        case .wide: L("Al centro resta un buco: le voci non stanno più in mezzo.")
        case .uneven: L("Le voci tirano da una parte invece di stare in mezzo.") } }
}

// MARK: aria intorno alle casse
extension Project {
    /// Quanto manca al muro da un punto, andando dritti in una direzione.
    func ray(_ p: Pt, _ u: (x: Double, y: Double)) -> Double {
        var best = 99.0; for i in room.poly.indices { let a = room.poly[i], b = room.poly[room.next(i)], ex = b.x - a.x, ey = b.y - a.y, k = u.x * ey - u.y * ex; guard abs(k) > 1e-9 else { continue }
            let ax: Double = a.x - p.x, ay: Double = a.y - p.y; let t: Double = (ax * ey - ay * ex) / k, v: Double = (ax * u.y - ay * u.x) / k; if t > 1e-6, v >= -1e-6, v <= 1 + 1e-6 { best = min(best, t) } }
        return best
    }
    /// Spazio libero dietro e al lato più vicino, dal mobile della cassa al muro.
    var airAround: (back: Double, side: Double) {
        let v = look, b = body(.speaker(0)); var back = 99.0, side = 99.0
        // Dietro si guarda in un ventaglio di 40 gradi: vicino a un angolo una linea sola salta da un muro all'altro.
        let fan = [-20.0, -10, 0, 10, 20].map { d -> (x: Double, y: Double, k: Double) in let t = d * .pi / 180; return (v.x * cos(t) - v.y * sin(t), v.x * sin(t) + v.y * cos(t), cos(t)) }
        for s in speakers { let r: Double = fan.reduce(0) { $0 + min(1.2 + b.d / 2, ray(s, ($1.x, $1.y)) * $1.k) } / 5, q: Double = ray(s, (-v.y, v.x)), z: Double = ray(s, (v.y, -v.x)); back = min(back, r - b.d / 2); side = min(side, min(q, z) - b.w / 2) }
        return (max(0, back), max(0, side))
    }
    /// Chi le fa dice di tenerle vicino a muri e angoli (`muro` nel catalogo, solo se sta scritto nel manuale): lì non si chiede aria. I bassi li giudica comunque la simulazione.
    var wallMade: Bool { speaker.look?.split(separator: " ").contains("muro") == true }
    private var nearest: Double { wallMade ? 0.08 : 0.18 }
    /// Quanta aria serve: mezzo metro per una torre, meno per le casse piccole, pochissima per i monitor attivi. In una stanza piccola si chiede quello che si può.
    var airNeed: (back: Double, side: Double) {
        guard speakers.count == 2, car == nil, flush != true, support(.speaker(0)) == nil else { return (0, 0) }; let v = look, deep = ray(ear, v) + ray(ear, (-v.x, -v.y)), wide = ray(ear, (-v.y, v.x)) + ray(ear, (v.y, -v.x))
        if wallMade { return (0.1, 0.1) }; let w: Double = speaker.active && speaker.form != "f" ? 0.15 : speaker.form == "f" ? 0.5 : speaker.h > 320 ? 0.35 : 0.25; return (min(w, deep * 0.12), min(speaker.form == "f" ? 0.5 : 0.35, wide * 0.1))
    }
    /// Da 0, c'è tutta l'aria che serve, a 1, appoggiate al muro. Dietro conta di più.
    var cramped: Double {
        let n = airNeed, a = airAround; guard n.back > 0 else { return 0 }; func miss(_ have: Double, _ want: Double) -> Double { max(0, 1 - (have + 0.02) / want) }; return min(1, miss(a.back, n.back) * 0.7 + miss(a.side, n.side) * 0.3)
    }
    /// La nota che il muro dietro cancella: il suono che torna indietro ha fatto mezza onda in più.
    var backNull: Double { let v = look, half: Double = body(.speaker(0)).d / 2; var d = 0.0; for s in speakers { d += ray(s, v) + half }; d /= Double(max(1, speakers.count)); return room.soundSpeed / (4 * max(0.05, d)) }
    /// Spazio tra la testa e il muro alle spalle.
    var behindHead: Double { let v = look; return ray(ear, (-v.x, -v.y)) }
    /// Le risonanze tra due pareti opposte, dalla più bassa: nome, nota e quanto sei vicino al punto in cui raddoppia (1) o sparisce (0).
    var modes: [(name: String, hz: Double, here: Double)] {
        let b = room.bounds, w = b.x1 - b.x0, l = b.y1 - b.y0, h = room.ceiling.high; var o: [(name: String, hz: Double, here: Double)] = []
        for n in 1...3 { let k = Double(n); let fx: Double = room.soundSpeed * k / (2 * w), fy: Double = room.soundSpeed * k / (2 * l), px: Double = cos(k * Double.pi * (ear.x - b.x0) / w), py: Double = cos(k * Double.pi * (ear.y - b.y0) / l); o.append((L("larghezza"), fx, abs(px))); o.append((L("profondità"), fy, abs(py))) }
        if room.ceiling.kind == .flat { o.append((L("altezza"), room.soundSpeed / (2 * h), abs(cos(.pi * earZ / h)))) }
        return o.filter { $0.hz < 130 }.sorted { $0.hz < $1.hz }
    }
}

extension Project {
    /// Porta le due casse a filo della parete che hanno alle spalle, o le lascia libere.
    mutating func embed(_ on: Bool) {
        guard on, speakers.count == 2 else { flush = nil; tuned = nil; tidy(); return }
        let m = Pt(x: (speakers[0].x + speakers[1].x) / 2, y: (speakers[0].y + speakers[1].y) / 2), b = room.bounds, v = Pt(x: m.x - ear.x, y: m.y - ear.y), gap = speaker.d / 2000 + 0.01
        for i in 0...1 { if abs(v.y) >= abs(v.x) { speakers[i].y = v.y < 0 ? b.y0 + gap : b.y1 - gap } else { speakers[i].x = v.x < 0 ? b.x0 + gap : b.x1 - gap } }
        flush = true
    }
}
