import Foundation

/// Il gemello digitale: quello che il disegno non dice, chiesto un pezzo alla volta e solo se cambia davvero il conto.
struct Query: Identifiable {
    struct Answer: Identifiable { var id: Int; var name: String; var on: Bool; var set: (inout Project) -> Void }
    var id: String, title: String, say: String, answers: [Answer]
    /// Di quanto cambia la durata del suono fra una risposta e l'altra: 0,2 vuol dire un quinto.
    var swing = 0.0
}
extension Project {
    private static let mark = "sa:"
    private func told(_ k: String) -> Bool { done.contains(Self.mark + k) }
    /// Le domande che restano, dalla più importante. Quelle che non spostano il conto di almeno il 2% non si fanno.
    var queries: [Query] {
        guard car == nil else { return [] }; var o: [Query] = []; let r = room
        func ask(_ id: String, _ title: String, _ say: String, _ a: [(String, Bool, (inout Project) -> Void)]) {
            guard !told(id) else { return }; o.append(Query(id: id, title: title, say: say, answers: a.enumerated().map { Query.Answer(id: $0.offset, name: $0.element.0, on: $0.element.1, set: $0.element.2) }))
        }
        let l = r.unsure
        if !l.isEmpty, !told("misti") {
            func all(_ m: Mat) -> (inout Project) -> Void { { p in for i in p.room.unsure { p.room.walls[i] = m }; p.room.knock = true } }
            ask("muri", L("Come suonano i muri?"), L("Bussa con le nocche in due o tre punti, lontano dagli angoli."), [(L("Pieni, fanno male alle dita"), false, all(.muro)), (L("Vuoti, di cartongesso"), false, all(.gesso)), (L("Alcuni pieni, altri vuoti"), false, { $0.done.append(Self.mark + "misti") })])
        }
        if told("misti") { for i in l {
            func one(_ m: Mat) -> (inout Project) -> Void { { p in p.room.walls[i] = m } }
            ask("muro\(i)", L("Bussa su: \(wallName(i))"), L("In due o tre punti, lontano dagli angoli."), [(L("Pieno"), false, one(.muro)), (L("Vuoto, di cartongesso"), false, one(.gesso))])
        } }
        if [.muro, .gesso, .legno].contains(r.top) { ask("soffitto", L("Com'è il soffitto?"), L("Se ha faretti incassati, di solito è cartongesso."), [(L("Pieno, intonacato"), r.top == .muro, { $0.room.top = .muro }), (L("Cartongesso"), r.top == .gesso, { $0.room.top = .gesso }), (L("Legno"), r.top == .legno, { $0.room.top = .legno })]) }
        ask("pavimento", L("Com'è il pavimento?"), L("Sotto al tappeto, se c'è."), [(L("Piastrelle o marmo"), r.floor == .piastrelle, { $0.room.floor = .piastrelle }), (L("Parquet o laminato"), r.floor == .parquet, { $0.room.floor = .parquet }), (L("Assi di legno su travi"), r.floor == .legno, { $0.room.floor = .legno }), (L("Moquette"), r.floor == .moquette, { $0.room.floor = .moquette })])
        func change(_ ids: [UUID], _ f: @escaping (inout Furniture) -> Void) -> (inout Project) -> Void { { p in for k in p.room.furniture.indices where ids.contains(p.room.furniture[k].id) { f(&p.room.furniture[k]) } } }
        let rugs = r.furniture.filter { $0.kind == .tappeto }, sofas = r.furniture.filter { $0.kind == .divano }
        for f in rugs { ask("t\(f.id)", rugs.count > 1 ? L("Quanto è spesso il tappeto da \(Units.area(f.w, f.d))?") : L("Quanto è spesso il tappeto?"), L("Schiaccialo con un dito vicino al bordo."), Furniture.piles.map { mm in (Pile.say(mm), f.plush == mm, change([f.id]) { $0.thick = mm }) }) }
        func padded(_ id: String, _ t: String, _ g: [Furniture], leather: Bool) {
            guard let f = g.first else { return }; let ids = g.map(\.id), h = f.hide == true
            func pad(_ mm: Double, _ skin: Bool) -> (inout Project) -> Void { change(ids) { $0.thick = mm; $0.hide = skin ? true : nil } }
            ask(id, t, leather ? L("Guarda quanto affondi quando ti siedi.") : L("Conta il materasso."), [(leather ? L("Stoffa, molto imbottito") : L("Alto, più di 20 cm"), !h && f.plush == 250, pad(250, false)), (leather ? L("Stoffa, normale") : L("Normale"), !h && f.plush == 150, pad(150, false)), (leather ? L("Stoffa, sottile") : L("Sottile"), !h && f.plush == 80, pad(80, false))] + (leather ? [(L("Pelle o finta pelle"), h, pad(150, true))] : []))
        }
        for f in sofas { padded("d\(f.id)", sofas.count > 1 ? L("Com'è il divano da \(Units.area(f.w, f.d))?") : L("Com'è il divano?"), [f], leather: true) }
        padded("poltrone", L("Come sono le poltrone?"), r.furniture.filter { $0.kind == .poltrona }, leather: true)
        padded("letti", L("Com'è il letto?"), r.furniture.filter { $0.kind == .letto || $0.kind == .lettoDoppio }, leather: false)
        let books = r.furniture.filter { $0.kind == .libreria }
        if let f = books.first { ask("libri", books.count > 1 ? L("Quanto sono piene le librerie?") : L("Quanto è piena la libreria?"), L("Conta libri, dischi e scatole."), [(L("Piena"), f.stuffed == 1, 1.0), (L("A metà"), f.stuffed == 0.5, 0.5), (L("Quasi vuota"), f.stuffed == 0.15, 0.15)].map { t in (t.0, t.1, change(books.map(\.id)) { $0.fill = t.2 }) }) }
        let glass = r.openings.filter { $0.kind == .finestra }
        if let w = glass.first {
            func drape(_ c: Curtain?) -> (inout Project) -> Void { { p in for k in p.room.openings.indices where p.room.openings[k].kind == .finestra { if let c { p.room.openings[k].curtain = c; p.room.openings[k].closed = true } else { p.room.openings[k].closed = false } } } }
            let shut = w.curtain != nil && w.closed; ask("tende", glass.count > 1 ? L("Che tende hanno le finestre?") : L("Che tenda ha la finestra?"), L("Contano quelle che chiudi quando ascolti."), [(L("Nessuna, o restano aperte"), !shut, drape(nil))] + Curtain.allCases.map { c in (c.weight, shut && w.curtain == c, drape(c)) })
        }
        for k in o.indices {
            if o[k].id == "muri" || o[k].id.hasPrefix("muro") { o[k].swing += 1 } // Dei muri si decide per primi: da lì dipendono i bassi.
            let t = o[k].answers.map { a -> (Double, Double) in var p = self; p.room.extra = nil; a.set(&p); return (log(p.room.reverb), log(p.room.rumble)) }
            func gap(_ v: [Double]) -> Double { (v.max() ?? 0) - (v.min() ?? 0) }; o[k].swing += max(gap(t.map(\.0)), gap(t.map(\.1)))
        }
        return o.enumerated().filter { $0.element.swing >= 0.02 }.sorted { ($1.element.swing, $0.offset) < ($0.element.swing, $1.offset) }.map(\.element)
    }
    /// `pick` vuoto è "Non lo so": resta il valore tipico e la domanda non torna.
    mutating func reply(_ q: Query, _ pick: Int?) {
        let was = room; if let a = q.answers.first(where: { $0.id == pick }) { a.set(&self) }; if !told(q.id) { done.append(Self.mark + q.id) }
        if told("misti"), q.id.hasPrefix("muro"), !room.unsure.contains(where: { !told("muro\($0)") }), pick != nil { room.knock = true }
        // L'eco misurata è quella vera: sapere meglio di che cosa è fatta non la cambia.
        if let e = was.extra { var a = was, b = room; a.extra = nil; b.extra = nil; room.extra = e.indices.map { k in k == 0 ? 0 : e[k] + a.soaking(k).area - b.soaking(k).area } }
    }
    /// Torna alla domanda di prima. Falso se era la prima.
    mutating func unreply() -> Bool {
        guard let k = done.lastIndex(where: { $0.hasPrefix(Self.mark) }) else { return false }; let id = done.remove(at: k); if id.hasPrefix(Self.mark + "mur") { room.knock = nil }
        if id == Self.mark + "muri" { done.removeAll { $0 == Self.mark + "misti" } }; return true
    }
    mutating func forget() { if done.contains(where: { $0.hasPrefix(Self.mark + "mur") }) { room.knock = nil }; done.removeAll { $0.hasPrefix(Self.mark) } }

    /// Quanto sei disposto a cambiare: 0 solo spostare, 1 anche pannelli, altrimenti tutto. E cosa resta dov'è.
    var limits: [String] {
        var o: [String] = []; let new = subs.isEmpty ? ["posto"] : []
        if reach == 0 { o += ["trappole", "pannelli", "dsp", "due", "tutto"] + new; if stand < 0.2 { o.append("altezza") } }
        if reach == 1 { o += ["due", "tutto"] + new }
        if keeps("casse") { o += ["casse", "assetto", "altezza"] }; if keeps("divano") { o.append("siediti") }; if keeps("sub"), !subs.isEmpty { o.append("posto") }
        if !(still ?? []).isEmpty { o.append("tutto") }; return o
    }
    func keeps(_ k: String) -> Bool { still?.contains(k) == true }
    mutating func keep(_ k: String, _ on: Bool) { var s = Set(still ?? []); if on { s.insert(k) } else { s.remove(k) }; still = s.isEmpty ? nil : s.sorted() }
    /// Le mosse che non vuoi o non puoi fare.
    var barred: [String] { (cant ?? []) + limits }

    /// Di quanti centimetri puoi sbagliare ogni posizione prima di perdere più di due punti di voto. Zero: contano anche cinque centimetri.
    func slack() -> [String: Int] { Deep.run {
        guard speakers.count == 2, car == nil, let s = Sim.solve(self) else { return [:] }; let top = Score(self, curve(s)).exact, v = front, l = max(0.01, hypot(v.x, v.y)), f = Pt(x: v.x / l, y: v.y / l), r = Pt(x: -f.y, y: f.x)
        func holds(_ q: Project, _ t: Solution) -> Bool { Score(q, q.curve(t)).exact > top - 2 }
        func widest(_ ok: (Double) -> Bool) -> Int { var best = 0; for c in [5, 10, 15, 20] { guard ok(Double(c) / 100) else { break }; best = c }; return best }
        let ways = [f, Pt(x: -f.x, y: -f.y), r, Pt(x: -r.x, y: -r.y)]; var o: [String: Int] = [:]
        if support(.speaker(0)) == nil, flush != true { o["casse"] = widest { d in ways.allSatisfy { w in var q = self; q.speakers = q.speakers.map { Pt(x: $0.x + w.x * d, y: $0.y + w.y * d) }; return holds(q, s) } } }
        for n in subs.indices { o["sub\(n)"] = widest { d in ways.allSatisfy { w in var q = self; q.subs[n].x += w.x * d; q.subs[n].y += w.y * d; return holds(q, s) } } }
        o["posto"] = widest { d in let lock = NSLock(); var good = true; Deep.each(4) { k in Calm.rest(); var q = self; q.ear = Pt(x: ear.x + ways[k].x * d, y: ear.y + ways[k].y * d); let ok = Sim.solve(q).map { holds(q, $0) } ?? false; if !ok { lock.lock(); good = false; lock.unlock() } }; return good }
        return o
    } }
}
extension Learn {
    /// L'eco vera di voci e acuti, dal decadimento ascoltato dal microfono: quanti metri quadri di assorbimento mancano (o avanzano) in ogni banda rispetto al disegno.
    /// Il conto usa la stanza com'era quel giorno, così quello che aggiungi dopo pesa per intero.
    static func echo(_ p: Project, _ takes: [Take]) -> (extra: [Double], before: Double, after: Double)? {
        var rows = [[Double]](repeating: [], count: 6)
        for t in takes where t.trains { guard let d = t.decay else { continue }; var r = t.setup?.room ?? p.room; r.extra = nil
            for k in 1...5 { guard let b = d.results.first(where: { $0.hz == Int(Bands.hz[k]) }), let s = b.t30 ?? b.t20, s > 0.1, s < 6 else { continue }; let a = r.soaking(k); rows[k].append(max(-0.7 * a.area, 0.161 * a.air / s - a.area)) } }
        guard !rows[2].isEmpty || !rows[3].isEmpty else { return nil }; let have = (1...5).filter { !rows[$0].isEmpty }
        // Una banda che il microfono non ha letto prende il valore di quella più vicina.
        let e = (0...5).map { k -> Double in guard k > 0 else { return 0 }; let v = rows[have.min { abs($0 - k) < abs($1 - k) }!].sorted(), m = v.count / 2; return v.count % 2 == 1 ? v[m] : (v[m - 1] + v[m]) / 2 }
        var a = p.room, b = p.room; a.extra = nil; b.extra = e; return (e, a.reverb, b.reverb)
    }
}
