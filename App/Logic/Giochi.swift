import Foundation

// Due giochi che usano il motore vero: una stanza con un difetto da trovare, e cinquecento euro da spendere bene.

/// Una stanza che suona male per una cosa sola. Tre mosse tra cui scegliere: il voto prima e dopo lo fa il motore, non è scritto qui.
enum Caso: String, CaseIterable, Identifiable {
    case angolo, lontano, alte, lato, strette
    var id: String { rawValue }
    struct Mossa { var name: String, why: String, f: (inout Project) -> Void }
    var name: String { L("Stanza \(Self.allCases.firstIndex(of: self)! + 1)") }
    var hint: String {
        switch self {
        case .lontano: L("La voce è lontana e impastata.")
        case .angolo: L("Da una parte rimbomba, dall'altra no.")
        case .lato: L("Il cantante sta tutto da una parte.")
        case .strette: L("Sembra una cassa sola: niente larghezza.")
        case .alte: L("La voce arriva dal soffitto, sottile.")
        }
    }
    private static func sofa(_ p: inout Project, x: Double = 2.1, y: Double) { let d = y - p.ear.y, e = x - p.ear.x; p.ear = Pt(x: x, y: y); if let k = p.room.furniture.firstIndex(where: { $0.kind == .divano }) { p.room.furniture[k].x += e; p.room.furniture[k].y += d } }
    private static func casse(_ p: inout Project, _ a: Pt, _ b: Pt) { p.speakers = [a, b] }
    static let good = (l: Pt(x: 1.05, y: 0.85), r: Pt(x: 3.15, y: 0.85), y: 2.7)
    /// Cinque stanze diverse, tutte già curate: resta un difetto solo, quello da trovare.
    private var sana: Project {
        var m: Monta
        func base(_ hue: UInt32, _ floor: UInt32, _ wall: Mat = .muro) -> Monta { var q = Monta(4.2, 5.2, 2.7, hue, .moquette, wall); q.r.floorColor = floor; q.finestra(1, 2.4, 1.4, 1.3, 0.9, .pesante); q.porta(2, 0.7); return q }
        let ear = Pt(x: 2.1, y: Self.good.y), sy = Self.good.y + 0.2
        switch self {
        case .angolo:
            m = base(0xCFDAD3, 0xB9A27E); m.f(.tappeto, 2.1, 1.95, 0, 2.6, 1.8, 0.02, 0xB07A3A); m.rack(.largo, 2.1, 0.36, [.vinili, .ampli, .giradischi, .tuner], 0x7A4B2A); m.s("divano60", .divano, 2.1, sy, 2, 2.1, 0.82, 0.81); m.muro("orologio_sole", 2.1, 0.02, 0, 0.78, 0.4, z: 1.75)
        case .lontano:
            m = base(0x59635A, 0x8F867A); m.f(.tappeto, 2.1, 1.95, 0, 2.6, 1.8, 0.02, 0xC9B79C); m.rack(.basso, 2.1, 0.34, [.ampli, .giradischi], 0x2B2724); m.s("divano_oggi", .divano, 2.1, sy, 2, 2.4, 1.06, 0.76); m.muro("tela", 2.1, 0.02, 0, 1.84, 1.22, z: 1.2)
        case .alte:
            m = base(0xE7D3C8, 0x9A8F96); m.f(.tappeto, 2.1, 1.95, 0, 2.6, 1.8, 0.02, 0x2B7F79); m.rack(.vetro, 2.1, 0.38, [.cd, .phono, .vuoto, .ampli]); m.s("divano80", .divano, 2.1, sy, 2, 2.39, 0.83, 0.77); m.muro("poster90", 2.1, 0.02, 0, 1.9, 0.93, z: 1.5)
        case .lato:
            m = base(0xD9A566, 0x7D5236); m.s("persiano", .tappeto, 2.1, 1.95, 0, 2.96, 2.06, 0.014); m.rack(.largo, 2.1, 0.36, [.vinili, .vinili, .giradischi, .ampli], 0x6B4226); m.s("divano70", .divano, 2.1, sy, 2, 2.49, 0.97, 0.74); m.su("arco", 1.2, 4.6, 2.07, 0)
        case .strette:
            m = base(0xEDEFF2, 0xA9B0B8); m.f(.tappeto, 2.1, 1.95, 0, 2.6, 1.8, 0.02, 0x5B3E48); m.rack(.basso, 2.1, 0.34, [.ampli, .giradischi], 0xEDEBE6); m.s("divano90", .divano, 2.1, sy, 2, 2.42, 1.02, 0.79); m.muro("macrame", 2.1, 0.02, 0, 0.8, 0.91, z: 1.3)
        }
        m.f(.pianta, 0.35, 2.9, 0, 0.4, 0.4, 1.1, 0x4E6B45)
        for y in [1.3, 3.9] { m.zitto(1, [y], 0.9, 1.6, z: 1.3) }; m.zitto(3, [3.9, 2.6, 1.3], 0.9, 1.6, z: 1.3); m.zitto(2, [1.8, 3.0], 1.0, 1.8, z: 1.3, .profondo)
        let s: (String, String, Finish, String) = switch self { case .angolo: ("Wharfedale", "Diamond 12.1", .legno, "A-S501"); case .lontano: ("KEF", "LS50 Meta", .nero, "Amp Ultra"); case .alte: ("JBL", "Stage A130", .nero, "PM6007"); case .lato: ("Klipsch", "RP-600M", .legno, "PMA-600NE"); case .strette: ("Dali", "Spektor 2", .nero, "Brio") }
        m.suona(s.0, s.1, s.2, z: 0.6, half: 1.05, y: 0.85, ear: ear, amp: s.3); return m.p
    }
    var project: Project {
        var p = sana
        switch self {
        case .lontano: Self.sofa(&p, y: 4.1)
        case .angolo: Self.casse(&p, Pt(x: 0.28, y: 0.3), Self.good.r)
        case .lato: Self.sofa(&p, x: 3.05, y: Self.good.y)
        case .strette: Self.casse(&p, Pt(x: 1.75, y: 0.85), Pt(x: 2.45, y: 0.85))
        case .alte: p.speakerZ = 1.5
        }
        p.tidy(); return p
    }
    /// La prima è quella giusta; in che ordine si vedono lo decide `order`.
    var moves: [Mossa] {
        func plant() -> Mossa { Mossa(name: L("Sposta la pianta nell'altro angolo"), why: L("Una pianta è bella, ma per il suono non fa quasi niente.")) { p in if let k = p.room.furniture.firstIndex(where: { $0.kind == .pianta }) { p.room.furniture[k].x = 3.85; p.room.furniture[k].y = 4.85 } } }
        func rug() -> Mossa { Mossa(name: L("Avvicina il tappeto alle casse"), why: L("Il tappeto serve, ma stava già nel posto che conta: fra te e le casse.")) { p in if let k = p.room.furniture.firstIndex(where: { $0.kind == .tappeto }) { p.room.furniture[k].y = 1.75 } } }
        switch self {
        case .lontano: return [Mossa(name: L("Porta il divano avanti"), why: L("Da lontano senti più la stanza che le casse. Più vicino la voce torna davanti a te.")) { Self.sofa(&$0, y: Self.good.y) }, plant(), rug()]
        case .angolo: return [Mossa(name: L("Togli la cassa dall'angolo"), why: L("Nell'angolo tre superfici spingono i bassi. E con una cassa più lontana il centro si sposta.")) { Self.casse(&$0, Self.good.l, Self.good.r) }, rug(), plant()]
        case .lato: return [Mossa(name: L("Rimetti il divano al centro"), why: L("La cassa più vicina arriva prima e più forte: l'orecchio crede che tutto venga da lì.")) { Self.sofa(&$0, y: Self.good.y) }, plant(), rug()]
        case .strette: return [Mossa(name: L("Allontana le casse tra loro"), why: L("Casse e orecchie devono fare un triangolo con i lati quasi uguali.")) { Self.casse(&$0, Self.good.l, Self.good.r) }, rug(), plant()]
        case .alte: return [Mossa(name: L("Abbassa le casse all'altezza delle orecchie"), why: L("Gli acuti vanno dritti come una torcia: se passano sopra la testa, li senti di meno.")) { $0.speakerZ = 0.6 }, rug(), plant()]
        }
    }
    var order: [Int] { let k = Self.allCases.firstIndex(of: self)! % 3; return [[1, 0, 2], [0, 2, 1], [2, 1, 0]][k] }
    func after(_ n: Int) -> Project { var p = project; moves[n].f(&p); p.tidy(); return p }
    static func mark(_ p: Project) -> Int { Sim.solve(p).map { Score(p, p.curve($0)).total } ?? 0 }
    /// Il voto adesso e dopo ognuna delle tre mosse.
    var marks: (now: Int, then: [Int]) { (Self.mark(project), moves.indices.map { Self.mark(after($0)) }) }
}

/// Cinquecento euro. Prezzi visti in negozi italiani a fine dicembre 2026 e arrotondati; tappeto e tende a spanne.
struct Merce: Identifiable, Equatable { enum Kind: String, CaseIterable { case casse, ampli, sorgente, stanza }
    var id: String, name: String, kind: Kind, price: Int
    static let all: [Merce] = [
        Merce(id: "R1280DB", name: "Edifier R1280DB", kind: .casse, price: 110), Merce(id: "R1700BT", name: "Edifier R1700BT", kind: .casse, price: 140), Merce(id: "Stage A130", name: "JBL Stage A130", kind: .casse, price: 240), Merce(id: "Spektor 2", name: "Dali Spektor 2", kind: .casse, price: 290), Merce(id: "Diamond 12.1", name: "Wharfedale Diamond 12.1", kind: .casse, price: 340),
        Merce(id: "A-S201", name: "Yamaha A-S201", kind: .ampli, price: 215), Merce(id: "Amp", name: "WiiM Amp", kind: .ampli, price: 370),
        Merce(id: "telefono", name: L("Il telefono che hai già"), kind: .sorgente, price: 0), Merce(id: "piatto", name: L("Giradischi semplice"), kind: .sorgente, price: 150), Merce(id: "lp120", name: "Audio-Technica AT-LP120X", kind: .sorgente, price: 300),
        Merce(id: "tappeto", name: L("Tappeto grande"), kind: .stanza, price: 60), Merce(id: "tende", name: L("Tende pesanti"), kind: .stanza, price: 80)]
    static func find(_ i: String) -> Merce { all.first { $0.id == i } ?? all[0] }
}
/// Chi compra e cosa vuole.
enum Cliente: String, CaseIterable, Identifiable {
    case dischi, telefono, grande
    var id: String { rawValue }
    var title: String { switch self { case .dischi: L("Vuole i vinili"); case .telefono: L("Ascolta dal telefono"); case .grande: L("Ha un salotto grande") } }
    var say: String { switch self { case .dischi: L("Camera di 14 metri quadri. Il giradischi ci deve essere."); case .telefono: L("Camera di 14 metri quadri. Niente dischi, solo che suoni bene."); case .grande: L("Salotto di 30 metri quadri: deve anche riempirsi.") } }
    var room: Project {
        var p = Project(), r = Room(); let big = self == .grande, w = big ? 5.0 : 3.4, l = big ? 6.0 : 4.2, cx = w / 2; r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: l), Pt(x: 0, y: l)]; r.ceiling.high = 2.7; r.floor = .parquet
        var s = Furniture(kind: .divano, x: cx, y: l * 0.66 + 0.2, turns: 2); s.w = big ? 2.2 : 1.7; r.furniture = [s]; r.openings = [Opening(kind: .finestra, wall: 1, s: l * 0.45, w: 1.5, h: 1.4, z: 0.9), Opening(kind: .porta, wall: 2, s: 0.7)]
        p.room = r; p.subs = []; p.filter.on = false; p.speakerZ = 0.6; let h = big ? 1.25 : 0.9; p.speakers = [Pt(x: cx - h, y: 0.7), Pt(x: cx + h, y: 0.7)]; p.ear = Pt(x: cx, y: l * 0.66); return p
    }
}
struct Spesa: Equatable {
    static let cap = 500
    var who: Cliente, picks: Set<String> = []
    var items: [Merce] { Merce.all.filter { picks.contains($0.id) } }
    var sum: Int { items.reduce(0) { $0 + $1.price } }
    func one(_ k: Merce.Kind) -> Merce? { items.first { $0.kind == k } }
    /// Una sola coppia di casse, un ampli, una sorgente; per la stanza quello che vuoi.
    mutating func toggle(_ m: Merce) { if picks.contains(m.id) { picks.remove(m.id); return }; if m.kind != .stanza { for q in Merce.all where q.kind == m.kind { picks.remove(q.id) } }; picks.insert(m.id) }
    private var speaker: SpeakerModel? { one(.casse).flatMap { m in Catalog.speakers.first { $0.name == m.id } } }
    /// Cosa manca perché suoni. Vuoto quando è a posto.
    var missing: String? {
        guard let s = speaker else { return L("Mancano le casse.") }
        if !s.active, one(.ampli) == nil { return L("Queste casse vogliono un ampli.") }
        guard let q = one(.sorgente) else { return L("Manca da dove esce la musica.") }
        if who == .dischi, q.id == "telefono" { return L("Voleva i vinili: serve un giradischi.") }
        // Il WiiM non ha l'ingresso per la puntina e nemmeno le Edifier: il giradischi semplice ce l'ha dentro, come l'AT-LP120X.
        if sum > Self.cap { return L("Sono \(sum - Self.cap) € di troppo.") }
        return nil
    }
    /// Soldi buttati: un ampli per casse che ce l'hanno già dentro.
    var waste: String? { if let s = speaker, s.active, one(.ampli) != nil { return L("Queste casse hanno già l'ampli dentro: quello in più non serve.") }; return nil }
    var project: Project {
        var p = who.room; if let s = speaker { p.speaker = s }; p.amp.model = nil; if let a = one(.ampli), let m = Amps.all.first(where: { $0.name == a.id }), !p.speaker.active { p.pick(m) }
        if picks.contains("tappeto") { var t = Furniture(kind: .tappeto, x: p.ear.x, y: p.ear.y * 0.62); t.w = 2.3; t.d = 1.6; p.room.furniture.append(t) }
        if picks.contains("tende") { for k in p.room.openings.indices where p.room.openings[k].kind == .finestra { p.room.openings[k].curtain = .pesante } }
        p.tidy(); return p
    }
    var mark: Double { let p = project; return Sim.solve(p).map { Score(p, p.curve($0)).exact } ?? 0 }
    /// Tutte le spese che stanno nei soldi e funzionano.
    static func all(_ w: Cliente) -> [Spesa] {
        var o: [Spesa] = []; let m = Merce.all, c = m.filter { $0.kind == .casse }, a: [Merce?] = [nil] + m.filter { $0.kind == .ampli }, s = m.filter { $0.kind == .sorgente }
        let extra: [Set<String>] = [[], ["tappeto"], ["tende"], ["tappeto", "tende"]]
        for x in c { for y in a { for z in s { for t in extra {
            var ids: Set<String> = t; ids.insert(x.id); ids.insert(z.id); if let y { ids.insert(y.id) }
            let q = Spesa(who: w, picks: ids); if q.missing == nil, q.waste == nil { o.append(q) }
        } } } }
        return o
    }
    /// La migliore. Il piatto non cambia il voto della stanza, quindi a pari voto vince chi spende meno.
    static func best(_ w: Cliente) -> (Spesa, Double)? {
        func key(_ q: Spesa) -> Set<String> { q.picks.filter { Merce.find($0).kind != .sorgente } }
        let l = all(w); var seen: [Set<String>: Double] = [:]; for q in l { let k = key(q); if seen[k] == nil { seen[k] = q.mark } }
        var top: (Spesa, Double)?
        for q in l { let v: Double = seen[key(q)] ?? 0; guard let b = top else { top = (q, v); continue }; if v > b.1 + 0.05 || abs(v - b.1) <= 0.05 && q.sum < b.0.sum { top = (q, v) } }
        return top
    }
}
