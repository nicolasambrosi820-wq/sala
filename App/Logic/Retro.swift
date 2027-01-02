import Foundation

// Il retro degli apparecchi. Per i modelli visti in foto le prese stanno dove sono davvero; per gli altri il numero è quello vero e il posto è quello tipico.

/// Un attacco sul pannello. `at` è rispetto alla base dell'apparecchio, in metri; da dietro la destra è la sinistra.
struct Presa: Equatable {
    /// Cosa si vede sul pannello.
    enum Look: String { case rca, morsetto, massa, corrente, ottica, xlr, coax, usb, usbb, hdmi, lan, ant, jack, rs, sw, volt, fuse, slot, cavo, cavo8, post, rc }
    var key: String, look: Look, at: SIMD2<Double>, tips: [Tip], label = ""
    struct Tip: Equatable { var part: Spinotto.Part, by: SIMD2<Double> }
    func shift(_ p: Spinotto.Part) -> SIMD2<Double> { tips.first { $0.part == p }?.by ?? tips.first?.by ?? SIMD2(0, 0) }
    // Quota del corpo dello spinotto rispetto alla faccia del pannello.
    var seatDepth: Double {
        switch look {
        case .morsetto: return 0.0216
        case .rca: return 0.003
        case .ottica, .corrente: return 0.0036
        default: return 0
        }
    }
    /// Ci si attacca qualcosa col dito.
    var live: Bool { !tips.isEmpty }
}
/// Cosa c'è dietro un ampli vero.
struct Retro: Equatable {
    enum Fono: String { case no, mm, mc, opt, fin }
    // Solo tavole ricontrollate nei manuali. Le quote sono stime dal disegno.
    static let documented: Set<String> = ["Yamaha A-S301", "Yamaha A-S501", "Yamaha A-S701", "WiiM Amp Pro", "Yamaha A-S801", "Onkyo A-9110"]
    /// `seen`: la disposizione viene dalle foto di quel modello.
    var seen = false, phono = Fono.no, lines = 0, out = false, main = false, sub = false, xlr = false, rec = false, digital = "", items: [Substring] = []
    static let all: [String: Retro] = {
        guard let u = Bundle.main.url(forResource: "retro", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/retro.txt") ? URL(fileURLWithPath: "App/retro.txt") : nil), let t = try? String(contentsOf: u, encoding: .utf8) else { return [:] }; var o: [String: Retro] = [:], same: [(String, String)] = []
        for l in t.split(separator: "\n") { guard let e = l.firstIndex(of: "=") else { continue }; let n = String(l[..<e]), v = l[l.index(after: e)...]; if v.first == "@" { same.append((n, String(v.dropFirst()))) } else { o[n] = Retro(v) } }
        for (a, b) in same { o[a] = o[b] }; return o
    }()
    static func of(_ m: AmpModel?) -> Retro? { m.flatMap { q in q.mine.map { mine($0.plan, q.h / 1000) } ?? all[q.full] } }
    init?(_ v: Substring) {
        if v.first == "~" {
            let p = v.dropFirst().split(separator: " "); guard p.count >= 3, let f = Fono(rawValue: String(p[0])), let n = Int(p[1]) else { return nil }; phono = f; lines = n; let s = p[2]; rec = s.contains("r"); out = s.contains("p"); main = s.contains("m"); sub = s.contains("s"); xlr = s.contains("x"); if p.count > 3 { digital = String(p[3]) } else if p.count == 3, s.contains("h") || s.contains("o") { digital = String(s) }; return
        }
        seen = true; items = v.split(separator: ";"); let keys = items.compactMap { $0.split(separator: " ").dropFirst().first.map(String.init) }
        phono = items.contains("!mc") ? .mc : keys.contains("phono") ? .mm : .no; lines = keys.filter(Socket.line).count; out = keys.contains("out"); main = keys.contains("main"); sub = keys.contains("sub"); xlr = keys.contains("xlr"); rec = keys.contains("rec"); digital = items.compactMap { $0.split(separator: " ").first }.contains { ["opt", "coax"].contains($0) } ? "o" : ""
    }
    private static let up = SIMD2(0, 0.0075), side = SIMD2(0.0075, 0), red = Spinotto.Part.rosso, white = Spinotto.Part.bianco
    /// Le prese con le misure di questo apparecchio. `w` e `h` in metri.
    func jacks(_ w: Double, _ h: Double) -> [Presa] {
        items.compactMap { i in
            let p = i.split(separator: " ").map(String.init); guard p.count >= 4, let x = Double(p[2]), let y = Double(p[3]) else { return nil }; let at = SIMD2(w * (0.5 - x / 100), h * y / 100), say = p.dropFirst(4).joined(separator: " ")
            func rca(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Presa { Presa(key: p[1], look: .rca, at: at, tips: [.init(part: Self.white, by: a), .init(part: Self.red, by: b)], label: say) }
            func post(_ a: SIMD2<Double>, _ b: SIMD2<Double>, _ c: SIMD2<Double>? = nil, _ t: String? = nil) -> Presa { Presa(key: p[1], look: .morsetto, at: c ?? at, tips: [.init(part: .piu, by: a), .init(part: .meno, by: b)], label: t ?? say) }
            switch p[0] {
            case "v": return rca(Self.up, -Self.up); case "V": return rca(-Self.up, Self.up)
            case "h": return rca(-Self.side, Self.side); case "H": return rca(Self.side, -Self.side)
            case "1": return Presa(key: p[1], look: .rca, at: at, tips: [.init(part: .solo, by: SIMD2(0, 0))], label: say)
            case "|": return post(SIMD2(0, 0.010), SIMD2(0, -0.010))
            case "+-": return post(SIMD2(0.010, 0), SIMD2(-0.010, 0)); case "-+": return post(SIMD2(-0.010, 0), SIMD2(0.010, 0))
            case "+-w": return post(SIMD2(0.016, 0), SIMD2(-0.016, 0)); case "-+w": return post(SIMD2(-0.016, 0), SIMD2(0.016, 0))
            case "+/-", "-/+":
                guard p.count >= 6, let x2 = Double(p[4]), let y2 = Double(p[5]) else { return nil }; let b = SIMD2(w * (0.5 - x2 / 100), h * y2 / 100), c = (at + b) / 2, t = p.dropFirst(6).joined(separator: " "); return p[0] == "+/-" ? post(at - c, b - c, c, t) : post(b - c, at - c, c, t)
            case "gnd": return Presa(key: "gnd", look: .massa, at: at, tips: [.init(part: .solo, by: SIMD2(0, 0))], label: "GND")
            case "iec": return Presa(key: "ac", look: .corrente, at: at, tips: [.init(part: .solo, by: SIMD2(0, 0))], label: "230 V")
            case "rca": return Presa(key: p[1], look: .coax, at: at, tips: [], label: say)
            default: let real = p[0] == "opt" ? "ottica" : p[0] == "xlrv" ? "xlr" : p[0]; return Presa.Look(rawValue: real).map { Presa(key: p[0] == "xlrv" ? "xlrv" : p[1], look: $0, at: at, tips: [], label: say) }
            }
        }
    }
}
extension Project {
    /// Le prese di un apparecchio, coi loro fori.
    func jacks(_ q: Gear) -> [Presa] {
        let b = bulk(q); if q.power, amp.model?.bare != true || amp.model?.mine != nil, let r = Retro.of(amp.model), r.seen {
            let l = r.jacks(b.w, b.h); guard twin, amp.model?.bare == true else { return l }
            // Due finali da un canale: ognuno ha il suo ingresso e la sua cassa.
            return l.map { j in var j = j; if j.key == "in" { j.tips = [.init(part: q == .ampli ? .bianco : .rosso, by: SIMD2(0, 0))] } else if j.key == "cassa0", q == .gemello { j.key = "cassa1" }; return j }
        }
        if q.power, amp.model?.full == Self.classic { return classicJacks(q) }
        return sockets(q).map { k, at in
            let n = Socket.shape(k); var t = Socket.parts(k).map { Presa.Tip(part: $0, by: Socket.shift($0)) }
            if k == "in", q.power, twin, amp.model?.bare == true { t = [.init(part: q == .ampli ? .bianco : .rosso, by: SIMD2(0, 0))] }
            return Presa(key: k, look: n == .rca ? .rca : n == .morsetto ? .morsetto : n == .massa ? .massa : n == .ottica ? .ottica : .corrente, at: at, tips: t)
        } + extras(q)
    }
    func jack(_ q: Gear, _ k: String) -> Presa? { jacks(q).first { $0.key == k } }
    static let classic = "Audio Research Classic 120 (2 mono)"
    /// Il suo retro è già modellato: una presa d'ingresso e la morsettiera 0, 4, 8, 16 ohm. Qui si usa l'uscita da 8.
    private func classicJacks(_ q: Gear) -> [Presa] {
        let b = bulk(q); func at(_ x: Double, _ y: Double) -> SIMD2<Double> { SIMD2(b.w * (0.5 - x / 100), b.h * y / 100) }
        let zero = at(10.9, 24), eight = at(18.5, 24), c = (zero + eight) / 2
        return [Presa(key: "in", look: .rca, at: at(39.2, 28), tips: [.init(part: q == .ampli ? .bianco : .rosso, by: SIMD2(0, 0))]), Presa(key: q == .ampli ? "cassa0" : "cassa1", look: .morsetto, at: c, tips: [.init(part: .piu, by: eight - c), .init(part: .meno, by: zero - c)]), Presa(key: "ac", look: .corrente, at: at(84.3, 19), tips: [.init(part: .solo, by: SIMD2(0, 0))])]
    }
    /// Le prese digitali tipiche, sopra le altre: si vedono, e dicono cosa c'è.
    private func extras(_ q: Gear) -> [Presa] {
        guard q.power, let r = Retro.of(amp.model), !r.digital.isEmpty else { return [] }; let b = bulk(q); guard b.h > 0.115 else { return [] }
        var l: [Presa.Look] = [], last = Presa.Look.ottica; for c in r.digital { switch c { case "o": last = .ottica; l.append(last); case "c": last = .coax; l.append(last); case "2": l.append(last); case "3": l += [last, last]; case "u": l.append(.usbb); case "h": l.append(.hdmi); case "l": l.append(.lan); default: break } }
        return l.enumerated().map { Presa(key: "dig\($0.offset)", look: $0.element, at: SIMD2(b.w * 0.40 - Double($0.offset) * 0.024, b.h - 0.026), tips: []) }
    }
}

/// Un consiglio sui collegamenti: cosa non va d'accordo e come si risolve.
struct Intesa: Identifiable, Equatable { var id: String, bad: Bool, title: String, say: String, add: Gear? = nil }
extension Project {
    /// Tutto quello che nell'impianto non si parla, dal più grave. Solo cose sicure: se di un ampli non si sanno le prese, lo si dice.
    var accords: [Intesa] {
        let g = Set(room.furniture.flatMap(\.racks)), m = amp.model, r = Retro.of(m), first = g.contains(.pre), name = m.map { Ld($0.name) } ?? ""; var o: [Intesa] = []
        func put(_ id: String, _ bad: Bool, _ t: String, _ s: String, _ q: Gear? = nil) { o.append(Intesa(id: id, bad: bad, title: t, say: s, add: q)) }
        if let t = missing { put("pezzo", true, L("Manca un pezzo"), t, g.contains(.pre) ? (m == nil ? .finale : nil) : .pre) }
        if g.contains(.giradischi), !g.contains(.phono) {
            if first { if unit(.pre) != nil { put("phono", true, L("Il giradischi si sentirà pianissimo"), L("Questo preamplificatore non ha l'ingresso Phono. Metti un pre phono in mezzo."), .phono) } }
            else if let r { switch r.phono { case .no: put("phono", true, L("Il giradischi si sentirà pianissimo"), L("\(name) non ha l'ingresso Phono. Metti un pre phono in mezzo."), .phono); case .opt: put("phono", false, L("Phono solo con la scheda"), L("Su \(name) l'ingresso Phono è una scheda a parte. Se non ce l'hai, metti un pre phono."), .phono); default: break } }
            else if m?.bare != true, m != nil { put("phono", false, L("Guarda se hai l'ingresso Phono"), L("Non so se \(name) ce l'ha. Se dietro non c'è scritto Phono, serve un pre phono."), .phono) }
        }
        if let h = head, h == .mc, g.contains(.giradischi) {
            let ok = g.contains(.phono) ? unit(.phono)?.mc ?? true : first ? true : r.map { $0.phono == .mc || $0.phono == .no } ?? true
            if !ok { put("mc", true, L("La testina MC vuole un ingresso MC"), L("Il suo segnale è circa dieci volte più piccolo: qui l'ingresso è solo MM e si sente pianissimo. Serve un pre phono MM/MC."), .phono) }
        }
        // Gli ingressi: quante sorgenti entrano nell'ampli e quante prese ci sono.
        if let r, !first, m?.bare != true {
            let n = wires.filter { $0.kind == .segnale && $0.to == .gear(.ampli) && !$0.taps && $0.id != "phono" }.count; if n > r.lines { put("ingressi", true, r.lines == 1 ? L("C'è un ingresso solo") : L("Gli ingressi sono finiti"), L("Hai \(n) sorgenti e \(name) ha \(r.lines) ingressi di linea. Serve un preamplificatore con più ingressi, o una sorgente in meno."), .pre) }
        }
        if let r, !subs.isEmpty, !first, m?.bare != true, !r.sub, !r.out { put("sub", true, L("Non c'è un'uscita per il sub"), L("\(name) non ha Sub Out né Pre Out. Usa gli ingressi ad alto livello del sub: due fili dai morsetti delle casse.")) }
        if let r, m?.bare != true, !r.out, !first, g.contains(.finale) || twin { put("preout", true, L("Non si può aggiungere un finale"), L("\(name) non ha Pre Out: il segnale già regolato non esce. Serve un preamplificatore."), .pre) }
        if let r, m?.bare != true, first, !r.main { put("main", false, L("L'ampli resta un ampli intero"), L("\(name) non ha l'ingresso Main In: entra in una linea e lascia il suo volume fermo, sempre allo stesso punto.")) }
        if let r, !first, m?.bare != true, !r.rec, g.contains(where: { [.spettro, .vu, .cuffie, .eq].contains($0) }) { put("rec", false, L("Manca l'uscita per registrare"), L("\(name) non ha Rec Out: lo strumento che guarda il segnale non ha dove attaccarsi. Serve un preamplificatore."), .pre) }
        if speaker.active, m != nil { put("attive", true, L("Queste casse hanno già l'ampli dentro"), L("Non collegarle ai morsetti di un altro ampli: si rompono. Vanno col cavo di segnale.")) }
        if g.contains(.dac), !g.contains(.streamer), !g.contains(.cd), !g.contains(.server) { put("dac", false, L("Il DAC non ha niente da convertire"), L("Gli serve una sorgente digitale: uno streamer o un lettore CD con l'uscita digitale."), .streamer) }
        if g.contains(.phono), !g.contains(.giradischi) { put("fono", false, L("Il pre phono è solo"), L("Serve solo a un giradischi.")) }
        if m?.kind == .av, g.contains(.finale), let r, !r.out { put("av", false, L("Il sintoampli non ha le uscite pre"), L("Il finale non si può collegare.")) }
        return o.sorted { ($0.bad ? 0 : 1) < ($1.bad ? 0 : 1) }
    }
    /// Mette nel rack il pezzo che manca; se non c'è un ripiano libero prende un mobile più grande. Falso se non basta.
    @discardableResult mutating func settle(_ q: Gear) -> Bool {
        if !room.furniture.contains(where: { $0.kind == .rack }) { add(.rack); if let k = room.furniture.lastIndex(where: { $0.kind == .rack }) { room.furniture[k].gear = [.vuoto, .vuoto, .vuoto, .vuoto] } }
        if !bring(q) { guard let k = room.furniture.firstIndex(where: { $0.kind == .rack }) else { return false }; var f = room.furniture[k]; for c in [Cabinet.torre, .doppio] where c.slots.count > f.slots.count { guard f.change(c).isEmpty else { f = room.furniture[k]; continue }; room.furniture[k] = f; if bring(q) { break } } }
        tidy(); guard room.furniture.contains(where: { $0.racks.contains(q) }) else { return false }
        // Una testina MC vuole un pre phono che la accetti.
        if q == .phono, head == .mc, unit(.phono)?.mc != true { choose(Unit.of(.phono).first { $0.mc }, for: .phono) }; return true
    }
}
enum Head: String, Codable, CaseIterable { case mm, mc; var name: String { self == .mm ? L("MM, la più comune") : L("MC, segnale piccolissimo") } }
