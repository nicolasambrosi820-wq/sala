import Foundation

// Da spendere meno: una stanza vuota, un cliente e dei soldi. Si compra tutto, si mette dove si vuole, e il voto lo fa il motore.

/// Numeri a caso ma sempre gli stessi: con lo stesso seme la stanza è uguale su ogni telefono.
struct Seme {
    private var s: UInt64
    init(_ n: Int) { s = UInt64(bitPattern: Int64(n)) &* 0x9E3779B97F4A7C15 &+ 0x5A1A }
    mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
    /// Con passi di 5 cm, come si misura una stanza.
    mutating func real(_ a: Double, _ b: Double) -> Double { let n = Int(((b - a) / 0.05).rounded()); return a + Double(int(n + 1)) * 0.05 }
    mutating func pick<T>(_ l: [T]) -> T { l[int(l.count)] }
    /// Un numero fisso per una parola: quello di Swift cambia a ogni avvio.
    static func hash(_ t: String, _ seed: Int) -> Int { var h: UInt64 = 1469598103934665603 ^ UInt64(bitPattern: Int64(seed)); for b in t.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }; h ^= h >> 31; return Int(h % 1_000_003) }
}

/// Il listino: una riga per modello in prezzi.txt. Le casse sono a coppia, i sub e gli ampli l'uno.
enum Listino {
    enum Fonte: String, Codable { case visto = "v", stima = "s", fuori = "f" }
    struct Voce: Equatable { var euro: Int, fonte: Fonte }
    static let all: [String: Voce] = (Bundle.main.url(forResource: "prezzi", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/prezzi.txt") ? URL(fileURLWithPath: "App/prezzi.txt") : nil)).flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(parse) ?? [:]
    static func parse(_ t: String) -> [String: Voce] {
        var o: [String: Voce] = [:]
        for l in t.split(whereSeparator: \.isNewline) { let c = l.split(separator: ";").map(String.init); if c.count >= 2, let e = Int(c[1]), e > 0 { o[c[0]] = Voce(euro: e, fonte: c.count > 2 ? Fonte(rawValue: c[2]) ?? .stima : .visto) } }
        return o
    }
}

/// Una cosa che si compra.
struct Articolo: Identifiable, Equatable {
    enum Reparto: String, CaseIterable, Identifiable {
        case casse, sub, ampli, sorgenti, altri, cavi, mobili, stanza
        var id: String { rawValue }
        var name: String { switch self { case .casse: L("Casse"); case .sub: L("Sub"); case .ampli: L("Ampli"); case .sorgenti: L("Sorgenti"); case .altri: L("Pre e DAC"); case .cavi: L("Cavi"); case .mobili: L("Mobili"); case .stanza: L("Per la stanza") } }
    }
    /// Cosa fa nella stanza.
    enum Cosa: Equatable { case casse(SpeakerModel), sub(SpeakerModel), ampli(AmpModel), deck(Deck), unit(Unit), bluetooth, cavo, stativi, rack(Cabinet), mobile(FurnitureKind, String?, Double, Double, Double), tappeto(String?, Double, Double), tende(Curtain), pannello(PanelKind) }
    var id: String, brand: String, name: String, reparto: Reparto, price: Int, fonte: Listino.Fonte, cosa: Cosa, say = ""
    var label: String { brand.isEmpty ? name : Ld(brand) + " " + Ld(name) }
    static func == (a: Articolo, b: Articolo) -> Bool { a.id == b.id }

    private static func m(_ id: String, _ n: String, _ p: Int, _ k: FurnitureKind, _ made: String?, _ w: Double, _ d: Double, _ h: Double) -> Articolo { Articolo(id: "m." + id, brand: "", name: n, reparto: .mobili, price: p, fonte: .stima, cosa: .mobile(k, made.map { "sc_" + $0 }, w, d, h)) }
    private static func x(_ id: String, _ n: String, _ p: Int, _ c: Cosa, _ r: Reparto = .stanza, _ s: String = "") -> Articolo { Articolo(id: "x." + id, brand: "", name: n, reparto: r, price: p, fonte: .stima, cosa: c, say: s) }
    private static func tag(_ m: SpeakerModel, _ r: Reparto) -> Articolo? { guard let v = Listino.all[m.full] else { return nil }; return Articolo(id: "c." + m.id, brand: m.brand, name: m.name, reparto: r, price: v.euro, fonte: v.fonte, cosa: r == .sub ? .sub(m) : .casse(m)) }
    static let all: [Articolo] = {
        var o: [Articolo] = [], had = Set<String>()
        for s in Catalog.built where s.brand != "Generica" && s.form != "c" && s.form != "b" { if had.insert(s.full).inserted, let a = tag(s, s.form == "u" ? .sub : .casse) { o.append(a) } }
        for a in Amps.built { if let v = Listino.all[a.full] { o.append(Articolo(id: "a." + a.id, brand: a.brand, name: a.name, reparto: .ampli, price: v.euro, fonte: v.fonte, cosa: .ampli(a))) } }
        let decks: [String: (Int, Listino.Fonte)] = ["semplice": (150, .stima), "sl1200": (1999, .visto), "lp120": (300, .visto), "planar3": (1049, .visto), "evo": (549, .stima), "td1601": (2990, .stima)]
        for d in Deck.all { if let p = decks[d.id] { o.append(Articolo(id: "d." + d.id, brand: d.brand, name: d.brand.isEmpty ? L("Giradischi semplice") : d.name, reparto: .sorgenti, price: p.0, fonte: p.1, cosa: .deck(d))) } }
        let units: [String: (Int, Listino.Fonte)] = ["adi2": (1099, .stima), "qutest": (1499, .visto), "dm200": (399, .visto), "d90iii": (899, .stima), "ares12": (850, .stima), "wiimultra": (429, .visto), "dmpa6": (899, .visto), "cxn100": (1049, .visto), "a100": (3500, .stima), "ls8": (1500, .fuori), "cd6007": (499, .stima), "fonomm": (390, .visto), "alvaduo": (349, .visto), "phonos3b": (299, .stima), "rc1572": (1399, .visto)]
        for u in Unit.all { if let p = units[u.id] { o.append(Articolo(id: "u." + u.id, brand: u.brand, name: u.name, reparto: [.streamer, .cd].contains(u.gear) ? .sorgenti : .altri, price: p.0, fonte: p.1, cosa: .unit(u), say: u.gear.name)) } }
        o.append(x("bluetooth", L("Ricevitore Bluetooth"), 30, .bluetooth, .sorgenti, L("La musica arriva dal telefono")))
        o += [x("cavo15", L("Cavo per casse da 1,5 mm², 10 metri"), 15, .cavo, .cavi, L("Basta per quasi tutte le stanze")), x("cavo25", L("Cavo per casse da 2,5 mm², 10 metri"), 25, .cavo, .cavi, L("Per fili lunghi o casse da 4 ohm")), x("cavo40", L("Cavo per casse da 4 mm², con spinotti"), 90, .cavo, .cavi, L("Più comodo da attaccare")), x("cavolux", L("Cavo di lusso in tessuto"), 600, .cavo, .cavi, L("Bello da vedere"))]
        for c in Cabinet.allCases { o.append(Articolo(id: "r." + c.rawValue, brand: "", name: L("Rack hi-fi") + ": " + c.name.lowercased(), reparto: .mobili, price: [Cabinet.basso: 60, .classico: 180, .largo: 320, .torre: 260, .vetro: 350, .doppio: 590][c] ?? 200, fonte: .stima, cosa: .rack(c))) }
        o += [x("stativi", L("Coppia di stativi da 60 cm"), 90, .stativi, .mobili, L("Portano le casse piccole all'altezza delle orecchie")),
              m("sacco", L("Pouf a sacco"), 45, .poltrona, "sacco", 0.96, 1.0, 0.84), m("due", L("Divano a due posti"), 220, .divano, nil, 1.7, 0.88, 0.75), m("lungo", L("Divano largo di oggi"), 890, .divano, "divano_oggi", 2.4, 1.06, 0.76), m("sessanta", L("Divano anni sessanta"), 750, .divano, "divano60", 2.1, 0.82, 0.81), m("settanta", L("Divano in velluto"), 1200, .divano, "divano70", 2.49, 0.97, 0.74), m("pelle", L("Divano in pelle con bottoni"), 2400, .divano, "chesterfield", 2.3, 0.95, 0.75),
              m("club", L("Poltrona in pelle"), 590, .poltrona, "club", 0.84, 0.86, 0.8), m("berger", L("Poltrona con le orecchie"), 480, .poltrona, "berger", 0.96, 0.88, 1.14), m("tonda", L("Poltrona curva"), 350, .poltrona, "poltrona10", 0.76, 0.72, 0.91),
              m("libreria", L("Libreria piena di libri"), 190, .libreria, nil, 1.2, 0.32, 1.9), m("tavolino", L("Tavolino"), 120, .tavolo, "tavolino90", 1.0, 0.6, 0.41), m("pianta", L("Ulivo in vaso"), 110, .pianta, "ulivo", 0.5, 0.5, 1.96)]
        o += [x("tappeto", L("Tappeto semplice 2 × 1,4 m"), 60, .tappeto(nil, 2, 1.4)), x("tappeto2", L("Tappeto a pelo alto 2,4 × 1,7 m"), 180, .tappeto("tappeto_mansarda", 2.4, 1.7)), x("persiano", L("Tappeto persiano 3 × 2 m"), 650, .tappeto("persiano", 2.96, 2.06)),
              x("tende", L("Tende medie"), 60, .tende(.media)), x("tendoni", L("Tende pesanti"), 130, .tende(.pesante)),
              x("sottile", L("Due pannelli da 5 cm"), 90, .pannello(.sottile), .stanza, PanelKind.sottile.info), x("spesso", L("Due pannelli da 10 cm"), 150, .pannello(.spesso), .stanza, PanelKind.spesso.info), x("profondo", L("Due pannelli da 20 cm"), 260, .pannello(.profondo), .stanza, PanelKind.profondo.info),
              x("trappola", L("Due trappole d'angolo"), 320, .pannello(.trappola), .stanza, PanelKind.trappola.info), x("tubo", L("Due colonne per i bassi"), 280, .pannello(.tubo), .stanza, PanelKind.tubo.info), x("diffusore", L("Due diffusori di legno"), 240, .pannello(.diffusore), .stanza, PanelKind.diffusore.info), x("doghe", L("Due pannelli a doghe"), 180, .pannello(.doghe), .stanza, PanelKind.doghe.info)]
        return o
    }()
    static let table = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
}

/// Quello che può avere una cosa usata.
enum Guasto: String, Codable {
    case sospensioni, condensatori, manopola, puntina, lente
    var title: String { switch self { case .sospensioni: L("Le sospensioni dei woofer si sbriciolano"); case .condensatori: L("I condensatori sono gonfi"); case .manopola: L("Il volume gracchia"); case .puntina: L("La puntina è consumata"); case .lente: L("La lente non legge i dischi") } }
    var say: String { switch self { case .sospensioni: L("La gomma intorno al cono è marcia: a basso volume non si nota, poi raschia."); case .condensatori: L("Ronza e si scalda. Vanno cambiati prima di usarlo."); case .manopola: L("C'è sporco dentro: si apre e si pulisce."); case .puntina: L("Così rovina i dischi. Si cambia la testina."); case .lente: L("Si apre e si pulisce con alcol.") } }
    /// Quanto costano i pezzi se lo fai tu, e quanto chiede un laboratorio.
    var hand: Int { switch self { case .sospensioni: 30; case .condensatori: 25; case .manopola: 10; case .puntina: 40; case .lente: 5 } }
    var shop: Int { switch self { case .sospensioni: 140; case .condensatori: 130; case .manopola: 60; case .puntina: 70; case .lente: 50 } }
    static func of(_ r: Articolo.Cosa, _ n: Int) -> Guasto? { switch r { case .casse, .sub: .sospensioni; case .ampli: n % 2 == 0 ? .condensatori : .manopola; case .deck: .puntina; case .unit(let u): u.gear == .cd ? .lente : nil; default: nil } }
}

/// Dove vanno i pannelli.
enum Dove: String, CaseIterable, Identifiable {
    case lati, dietro, davanti, angoliDavanti, angoliDietro
    var id: String { rawValue }
    var name: String { switch self { case .lati: L("Ai lati, dove rimbalza la voce"); case .dietro: L("Dietro di te"); case .davanti: L("Dietro le casse"); case .angoliDavanti: L("Negli angoli davanti"); case .angoliDietro: L("Negli angoli dietro") } }
    static func all(_ k: PanelKind) -> [Dove] { k.corner ? [.angoliDavanti, .angoliDietro] : [.lati, .dietro, .davanti] }
}

/// Cosa chiede il cliente.
enum Voglia: Hashable, Codable {
    case posto, divano, dischi, rete, piccole, niente(Int), muri, voto(Int), volume
    var say: String { switch self { case .posto: L("Un posto dove sedersi"); case .divano: L("Un divano, non una poltrona"); case .dischi: L("Vuole i vinili"); case .rete: L("Musica dal telefono"); case .piccole: L("Niente casse da terra"); case .niente: L("Niente sub"); case .muri: L("Niente buchi nei muri"); case .voto(let n): L("Voto almeno \(n)"); case .volume: L("Deve poter suonare forte") } }
}
enum Chi: String, Codable, CaseIterable, Identifiable {
    case studente, famiglia, audiofilo, vicini
    var id: String { rawValue }
    var title: String { switch self { case .studente: L("Uno studente"); case .famiglia: L("Una famiglia"); case .audiofilo: L("Un audiofilo"); case .vicini: L("Chi ha vicini sotto") } }
    var say: String { switch self { case .studente: L("Camera in affitto: i muri non si toccano."); case .famiglia: L("Salotto per tutti, con un bimbo che gira."); case .audiofilo: L("Vuole i dischi, il volume e un voto alto."); case .vicini: L("Bassi sì, ma senza far tremare il piano di sotto.") } }
    /// Sotto questa cifra quello che chiede non ci sta.
    var least: Int { switch self { case .studente, .vicini: 300; case .famiglia, .audiofilo: 500 } }
    func wants(_ seed: Int, _ budget: Int?) -> [Voglia] {
        switch self { case .studente: [.posto, (budget ?? 9999) > 500 && Seme.hash("s", seed) % 2 == 0 ? .dischi : .rete, .muri]; case .famiglia: [.divano, .rete, .piccole]; case .audiofilo: [.posto, .dischi, .volume, .voto((budget ?? 99999) <= 500 ? 35 : (budget ?? 99999) <= 1000 ? 45 : (budget ?? 99999) <= 2500 ? 55 : 62)]; case .vicini: [.posto, .rete, .niente(0)] }
    }
}
/// Quello che succede a metà lavoro.
enum Imprevisto: String, Codable, CaseIterable {
    case divano, bimbo, taglio, muri, vicino, regalo
    var title: String { switch self { case .divano: L("Il divano non si sposta più"); case .bimbo: L("È in arrivo un bimbo"); case .taglio: L("Si è rotta la caldaia"); case .muri: L("Il padrone di casa dice no"); case .vicino: L("Il vicino ha bussato"); case .regalo: L("Un regalo dello zio") } }
    func say(_ n: Int) -> String { switch self { case .divano: L("Dietro ci hanno montato un armadio. Da adesso si lavora intorno."); case .bimbo: L("Niente casse da terra che si possono tirare giù."); case .taglio: L("Ci sono \(n) € in meno da spendere."); case .muri: L("Niente buchi: i pannelli sui muri tornano in negozio, con i soldi indietro."); case .vicino: L("Niente sub in questa casa."); case .regalo: L("Ci sono \(n) € in più da spendere.") } }
}

struct Acquisto: Codable, Equatable, Identifiable {
    var id = UUID(); var art: String; var paid: Int; var used = false; var guasto: Guasto?; var fixed = 0
    /// Quello che ha messo nella stanza, per poterlo togliere.
    var things: [UUID] = []
    var dove: String?
    var item: Articolo? { Articolo.table[art] }
    var broken: Bool { guasto != nil && fixed == 0 }
}
/// Quello che si manda a un amico: la stessa stanza, gli stessi soldi e il punteggio da battere.
struct Invito: Codable, Equatable { var seed: Int; var chi: Chi; var budget: Int?; var mark: Int?; var spent: Int?; var week: Int? }

struct Gara: Codable, Equatable {
    static let fasce: [Int?] = [300, 500, 1000, 2500, 5000, 10000, 25000, nil]
    var seed: Int, chi: Chi, budget: Int?, week: Int?
    var project: Project
    var buys: [Acquisto] = []
    /// Soldi persi rendendo cose usate.
    var lost = 0
    var extra: [Voglia] = []
    var event: Imprevisto?, swing = 0
    var rival: Invito?
    /// Il tuo miglior risultato in questa stanza.
    var top: Int?

    init(seed: Int, chi: Chi, budget: Int?, week: Int? = nil) { self.seed = seed; self.chi = chi; self.budget = budget; self.week = week; project = Self.empty(seed, chi) }
    init(_ i: Invito) { self.init(seed: i.seed, chi: i.chi, budget: i.budget, week: i.week); if i.mark != nil { rival = i } }
    var invito: Invito { Invito(seed: seed, chi: chi, budget: budget, mark: top, spent: spent, week: week) }

    /// La settimana dell'anno, uguale per tutti: il lunedì cambia la stanza.
    static func week(_ d: Date = .now) -> Int { var c = Calendar(identifier: .iso8601); c.timeZone = TimeZone(identifier: "UTC")!; let q = c.dateComponents([.yearForWeekOfYear, .weekOfYear], from: d); return (q.yearForWeekOfYear ?? 2027) * 100 + (q.weekOfYear ?? 1) }
    static func weekly(_ d: Date = .now) -> Gara { let w = week(d); var k = Seme(w); let c = k.pick(Chi.allCases), b = k.pick([500, 1000, 2500, 5000]); return Gara(seed: w, chi: c, budget: b, week: w) }

    /// La stanza vuota: misure, muri, porta e finestre cambiano col seme.
    static func empty(_ seed: Int, _ chi: Chi) -> Project {
        var k = Seme(seed &* 31 &+ (Chi.allCases.firstIndex(of: chi) ?? 0)); let w: Double, l: Double
        switch chi { case .studente: w = k.real(2.9, 3.6); l = k.real(3.7, 4.6); case .famiglia: w = k.real(4.2, 5.2); l = k.real(5.0, 6.4); case .audiofilo: w = k.real(3.7, 4.9); l = k.real(4.9, 6.4); case .vicini: w = k.real(3.5, 4.4); l = k.real(4.3, 5.6) }
        let hue: UInt32 = k.pick([0xE9E4DA, 0xD8DFD9, 0xDCE2E8, 0xEBDCD0, 0xF1EFEA, 0xC9D3CB, 0xE6DDE2]), floor = k.pick([Mat.parquet, .parquet, .piastrelle, .moquette]), wall = k.pick([Mat.muro, .muro, .mattone, .gesso])
        var m = Monta(w, l, k.real(2.55, 3.0), wall == .mattone ? 0xE6E1D8 : hue, floor, wall == .mattone ? .muro : wall)
        let win = k.pick([1, 3]), ww = k.real(1.1, 1.8); m.finestra(win, l * (0.35 + Double(k.int(4)) * 0.1), ww, 1.35, 0.9); m.porta(2, k.int(2) == 0 ? 0.7 : w - 0.7)
        var p = m.p; p.room = m.r; let half = min(1.2, max(0.75, w / 2 - 0.65)); p.speaker = Catalog.first; p.speakers = [Pt(x: w / 2 - half, y: 0.6), Pt(x: w / 2 + half, y: 0.6)]; p.ear = Pt(x: w / 2, y: min(l - 0.9, 0.6 + half * 1.85)); p.speakerZ = 0; p.unsold = true; p.tidy(); return p
    }

    var wants: [Voglia] { var o = chi.wants(seed, budget); for e in extra where !o.contains(e) { o.append(e) }; return o }
    var cap: Int? { budget.map { $0 + swing } }
    var spent: Int { buys.reduce(0) { $0 + $1.paid + $1.fixed } + lost }
    var left: Int? { cap.map { $0 - spent } }
    /// Il ricevitore Bluetooth: piccolo, sta dietro l'ampli e non si disegna.
    var blue: Bool { buys.contains { $0.art == "x.bluetooth" } }
    func has(_ r: Articolo.Reparto) -> Bool { buys.contains { $0.item?.reparto == r } }

    // MARK: Usato
    /// Questa settimana, in questa stanza, l'usato offre sempre le stesse cose. Quello fuori produzione si trova solo qui.
    func used(_ a: Articolo) -> Int? {
        switch a.reparto { case .casse, .sub, .ampli, .sorgenti, .altri: break; default: return nil }
        let h = Seme.hash(a.id, seed); if a.fonte == .fuori { return Self.round(Double(a.price) * (0.85 + Double(h % 31) / 100)) }
        return h % 5 < 2 && a.price >= 100 ? Self.round(Double(a.price) * (0.52 + Double(h % 17) / 100)) : nil
    }
    /// Una cosa usata su tre ha qualcosa da sistemare. Non si sa finché non è a casa.
    func fault(_ a: Articolo) -> Guasto? { let h = Seme.hash("g" + a.id, seed); return h % 3 == 0 ? Guasto.of(a.cosa, h / 3) : nil }
    private static func round(_ v: Double) -> Int { Int((v / 5).rounded()) * 5 }
    func price(_ a: Articolo, used u: Bool) -> Int? { u ? used(a) : a.fonte == .fuori ? nil : a.price }

    // MARK: Comprare e rendere
    enum No: Error, Equatable { case soldi, rack, posto, finestra, finito }
    static func say(_ n: No) -> String { switch n { case .soldi: L("Non bastano i soldi."); case .rack: L("Prima serve un mobile libero dove appoggiarlo."); case .posto: L("Qui non ci sta."); case .finestra: L("Non c'è una finestra da coprire."); case .finito: L("Non è in vendita.") } }
    /// Compra e mette subito nella stanza. Casse, sub, ampli, rack, tappeto e tende si scambiano con quelli di prima.
    mutating func buy(_ a: Articolo, used u: Bool = false, dove: Dove? = nil) -> No? {
        guard let p = price(a, used: u) else { return .finito }; var g = self
        for b in g.buys { guard let i = b.item, Self.swaps(i.cosa, a.cosa) else { continue }; g.giveBack(b.id, swapping: true) }
        if let c = g.left, c < p { return .soldi }; var n = Acquisto(art: a.id, paid: p, used: u, dove: dove?.rawValue); if u { n.guasto = g.fault(a) }
        if let no = g.install(a, &n, dove) { return no }; g.buys.append(n); g.project.tidy(); self = g; return nil
    }
    func tradeIn(_ a: Articolo) -> Int {
        buys.reduce(0) { total, purchase in
            guard let item = purchase.item, Self.swaps(item.cosa, a.cosa) else { return total }
            return total + refund(purchase)
        }
    }
    private static func swaps(_ a: Articolo.Cosa, _ b: Articolo.Cosa) -> Bool { switch (a, b) { case (.casse, .casse), (.sub, .sub), (.ampli, .ampli), (.deck, .deck), (.cavo, .cavo), (.stativi, .stativi), (.rack, .rack), (.bluetooth, .bluetooth), (.tappeto, .tappeto), (.tende, .tende): true; case (.unit(let x), .unit(let y)): x.gear == y.gear; default: false } }
    private mutating func install(_ a: Articolo, _ n: inout Acquisto, _ dove: Dove?) -> No? {
        switch a.cosa {
        case .casse(let m): project.speaker = m; project.unsold = nil; project.speakerFinish = .nero; raise(); return nil
        case .sub(let m): let b = project.room.bounds; project.subModel = m; project.subs = [Sub(x: b.x1, y: b.y0)]; project.filter.on = true; project.tidy(); if let s = Sim.solve(project) { project.filter = project.aligned(s) }; return nil
        case .ampli(let m): project.pick(m); if project.room.furniture.contains(where: { $0.kind == .rack }) { _ = project.bring(.ampli) }; return nil
        case .deck(let d): guard project.room.furniture.contains(where: { $0.kind == .rack }) else { return .rack }; project.bringDeck(); guard project.hasDeck else { return .rack }; project.deck = d.id; project.deckHue = nil; return nil
        case .unit(let u): guard project.bring(u.gear) else { return .rack }; project.choose(u, for: u.gear); return nil
        case .cavo, .bluetooth: return nil
        case .stativi: project.done.append("stativi"); raise(); return nil
        case .rack(let c):
            if let k = project.room.furniture.firstIndex(where: { $0.kind == .rack }) { let was = project.room.furniture[k]; guard project.room.furniture[k].change(c).isEmpty else { project.room.furniture[k] = was; return .posto }; n.things = [was.id]; return nil }
            let id = UUID(); project.add(.rack, id: id); guard let k = project.room.furniture.firstIndex(where: { $0.id == id }) else { return .posto }; project.room.furniture[k].gear = Array(repeating: .vuoto, count: 4); project.room.furniture[k].change(c); n.things = [id]
            // Davanti, fra le casse, è dove lo si guarda e i cavi sono corti.
            let b = project.room.bounds, d = project.room.furniture[k].d, t = Pt(x: (b.x0 + b.x1) / 2, y: b.y0 + d / 2 + 0.04); project.room.furniture[k].turns = 0; project.move(.furniture(id), to: project.placed(.furniture(id), t)); if project.amp.model != nil { _ = project.bring(.ampli) }; return nil
        case .mobile(let kind, let made, let w, let d, let h):
            let id = UUID(), seat = kind == .divano || kind == .poltrona, first = seat && !project.room.furniture.contains { $0.kind == .divano || $0.kind == .poltrona }
            if first {
                var q = Furniture(id: id, kind: kind, x: project.ear.x, y: project.ear.y + d / 2 - 0.3, turns: 2); q.w = w; q.d = d; q.h = h; q.made = made; let b = project.room.bounds; guard w < b.x1 - b.x0 else { return .posto }; q.x = min(b.x1 - w / 2, max(b.x0 + w / 2, q.x)); q.y = min(b.y1 - d / 2, q.y); project.room.furniture.append(q)
            } else {
                project.add(kind, id: id); guard let k = project.room.furniture.firstIndex(where: { $0.id == id }) else { return .posto }; project.room.furniture[k].w = w; project.room.furniture[k].d = d; project.room.furniture[k].h = h; project.room.furniture[k].made = made; let f = project.room.furniture[k]; project.move(.furniture(id), to: project.placed(.furniture(id), Pt(x: f.x, y: f.y)))
            }
            n.things = [id]; return nil
        case .tappeto(let made, let w, let d):
            let id = UUID(), b = project.room.bounds, wide = b.x1 - b.x0 - 0.2, near = project.speakers.map(\.y).reduce(0, +) / Double(max(1, project.speakers.count)); var q = Furniture(id: id, kind: .tappeto, x: project.ear.x, y: (near + project.ear.y) / 2); q.w = min(w, wide); q.d = d; q.made = made.map { "sc_" + $0 }; q.y = min(b.y1 - d / 2, max(b.y0 + d / 2, q.y)); q.x = min(b.x1 - q.w / 2, max(b.x0 + q.w / 2, q.x)); project.room.furniture.insert(q, at: 0); n.things = [id]; return nil
        case .tende(let c): let l = project.room.openings.indices.filter { project.room.openings[$0].kind == .finestra }; guard !l.isEmpty else { return .finestra }; for k in l { project.room.openings[k].curtain = c; project.room.openings[k].closed = true }; return nil
        case .pannello(let k): let l = project.hang(k, dove ?? Dove.all(k)[0]); guard !l.isEmpty else { return .posto }; n.things = l; return nil
        }
    }
    /// Le casse piccole senza stativi stanno per terra: si può, ma si sente.
    private mutating func raise() { let f = project.speaker.form == "f", up = project.done.contains("stativi"); project.speakerZ = f ? 0 : up ? 0.6 : 0 }
    /// Il nuovo torna indietro a prezzo pieno; dall'usato si riprendono quattro quinti.
    func refund(_ b: Acquisto) -> Int { b.used ? b.paid * 4 / 5 : b.paid }
    mutating func giveBack(_ id: UUID, swapping: Bool = false) {
        guard let n = buys.firstIndex(where: { $0.id == id }), let a = buys[n].item else { return }; let b = buys.remove(at: n); lost += b.paid - refund(b) + b.fixed
        switch a.cosa {
        case .casse: if !swapping { project.unsold = true }
        case .sub: project.subs = []; project.subModel = nil; project.filter.on = false
        case .ampli: clear(.ampli); project.amp.model = nil
        case .deck: clear(.giradischi); project.deck = nil
        case .unit(let u): clear(u.gear); project.choose(nil, for: u.gear)
        case .cavo, .bluetooth: break
        case .stativi: project.done.removeAll { $0 == "stativi" }; raise()
        case .rack:
            guard !swapping else { break }
            // Senza mobile quello che c'era sopra torna in negozio con lui.
            for o in buys { if let i = o.item { switch i.cosa { case .deck, .unit: giveBack(o.id); default: break } } }; project.room.furniture.removeAll { b.things.contains($0.id) }
        case .mobile, .tappeto: project.room.furniture.removeAll { b.things.contains($0.id) }
        case .tende: for k in project.room.openings.indices { project.room.openings[k].curtain = nil }
        case .pannello: project.room.panels.removeAll { b.things.contains($0.id) }
        }
        if !swapping { project.tidy() }
    }
    private mutating func clear(_ q: Gear) { for k in project.room.furniture.indices where project.room.furniture[k].kind == .rack { project.room.furniture[k].gear = project.room.furniture[k].racks.map { $0 == q ? .vuoto : $0 } } }
    /// Ripara. Falso se i soldi non bastano.
    @discardableResult mutating func fix(_ id: UUID, hand: Bool) -> Bool { guard let n = buys.firstIndex(where: { $0.id == id }), let g = buys[n].guasto, buys[n].broken else { return false }; let c = hand ? g.hand : g.shop; if let l = left, l < c { return false }; buys[n].fixed = c; return true }

    // MARK: Il cliente è contento?
    func met(_ v: Voglia, mark: Int? = nil) -> Bool? {
        let f = project.room.furniture, g = Set(f.flatMap(\.racks))
        switch v {
        case .posto: return f.contains { $0.kind == .divano || $0.kind == .poltrona }
        case .divano: return f.contains { $0.kind == .divano }
        case .dischi: return g.contains(.giradischi)
        case .rete: return blue || g.contains(.streamer) || Self.network(project.amp.model) || Self.online(project.speaker) && project.unsold != true
        case .piccole: return project.unsold == true ? nil : project.speaker.form != "f"
        case .niente: return project.subs.isEmpty
        case .muri: return !project.room.panels.contains { !$0.kind.corner || $0.kind == .trappola }
        case .voto(let n): return mark.map { $0 >= n }
        case .volume: guard project.unsold != true, project.speaker.active || project.amp.model != nil else { return nil }; return project.speaker.active || (project.ampVerdict.map { $0.level != .bad } ?? false)
        }
    }
    /// Ampli con la musica di rete già dentro, secondo la scheda del costruttore.
    static func network(_ m: AmpModel?) -> Bool { guard let m else { return false }; return m.kind == .av || ["WiiM", "Sonos"].contains(m.brand) || ["PM7000N", "MODEL 40n", "MODEL 50", "NR1200", "C 338", "C 3050", "M10", "EVO 75", "EVO 150", "DRA-900H", "PMA-900HNE", "Omnia", "H95", "H120", "H190", "Uniti Atom"].contains(m.name) && m.name != "MODEL 50" }
    static func online(_ m: SpeakerModel) -> Bool { ["Sonos", "Apple", "Amazon", "Google", "Devialet"].contains(m.brand) || ["LS50 Wireless II", "LSX II", "S3000Pro", "Home Speaker 500"].contains(m.name) && m.name != "S3000Pro" }
    /// Cosa manca perché suoni. Vuoto quando è a posto.
    var missing: String? {
        guard project.unsold != true else { return L("Mancano le casse.") }; let on = project.speaker.active, m = project.amp.model, g = Set(project.room.furniture.flatMap(\.racks))
        if !on, m == nil { return L("Queste casse vogliono un ampli.") }; if m?.kind == .finale, !g.contains(.pre) { return L("Un finale da solo non basta: serve un preamplificatore.") }
        if !on, !has(.cavi) { return L("Manca il cavo per le casse.") }
        if !g.contains(.giradischi), !g.contains(.cd), !g.contains(.streamer), !blue, !Self.network(m), !Self.online(project.speaker) { return L("Manca da dove esce la musica.") }
        if let b = buys.first(where: \.broken), let a = b.item { return L("\(a.label): c'è un guasto da sistemare.") }
        if on, !g.contains(.phono), g.contains(.giradischi), project.deck != "semplice", project.deck != "lp120" { return L("Il giradischi vuole un pre phono.") }
        if !on, project.deck != "semplice", project.deck != "lp120", let t = project.accords.first(where: { $0.bad && ["phono", "mc"].contains($0.id) }) { return t.title }
        if let l = left, l < 0 { return L("Sono \(-l) € di troppo.") }; return nil
    }
    /// Cosa succede a metà lavoro: dipende dal seme, così è uguale per chi fa la stessa stanza.
    var surprise: Imprevisto {
        let f = project.room.furniture, ok = Imprevisto.allCases.filter { e in switch e { case .divano: f.contains { $0.kind == .divano || $0.kind == .poltrona }; case .bimbo: !wants.contains(.piccole); case .taglio, .regalo: budget != nil; case .muri: !wants.contains(.muri) && chi != .audiofilo; case .vicino: !wants.contains(.niente(0)) } }
        return ok[Seme.hash("caso", seed) % max(1, ok.count)]
    }
    mutating func strike() {
        guard event == nil else { return }; let e = surprise; event = e
        switch e {
        case .divano: for f in project.room.furniture where f.kind == .divano || f.kind == .poltrona { project.keep(f.id.uuidString, true) }; project.keep("ear", true)
        case .bimbo: extra.append(.piccole)
        case .taglio: swing = -Self.round(Double(budget ?? 0) * 0.12)
        case .regalo: swing = Self.round(Double(budget ?? 0) * 0.1)
        case .muri: extra.append(.muri); for b in buys { if case .pannello(let k)? = b.item?.cosa, k != .tubo { giveBack(b.id) } }
        case .vicino: extra.append(.niente(0)); for b in buys { if case .sub? = b.item?.cosa { giveBack(b.id) } }
        }
    }

    // MARK: Il risultato
    struct Valore: Identifiable, Equatable { var id: String, name: String, euro: Int, points: Double }
    struct Esito: Equatable { var mark: Int, spent: Int, left: Int?, happy: Int, of: Int, worth: [Valore] }
    static func mark(_ p: Project) -> Double { var q = p; q.tidy(); return Sim.solve(q).map { Score(q, q.curve($0)).exact } ?? 0 }
    /// Quanto è valsa ogni spesa: la stanza rifatta senza quella cosa. Per le casse, con la coppia nuova che costa meno.
    func worth(_ now: Double) -> [Valore] {
        let least = Articolo.all.filter { $0.reparto == .casse && $0.fonte != .fuori }.min { ($0.price, $0.id) < ($1.price, $1.id) }
        let l = buys.filter { b in switch b.item?.cosa { case .casse, .sub, .stativi, .tappeto, .tende, .pannello: true; case .mobile(let k, _, _, _, _): k == .libreria || k == .divano || k == .poltrona; default: false } }
        let half = NSLock(); var o: [Valore] = []
        Deep.each(l.count) { k in
            let b = l[k]; guard let a = b.item else { return }; var g = self; if case .casse = a.cosa { guard let c = least, c.id != a.id, case .casse(let m) = c.cosa else { return }; g.project.speaker = m; g.raise() } else { g.giveBack(b.id) }
            let v = Valore(id: b.id.uuidString, name: a.label, euro: b.paid, points: now - Self.mark(g.project)); half.lock(); o.append(v); half.unlock()
        }
        return o.sorted { ($1.points, $0.id) < ($0.points, $1.id) }
    }
    /// La spesa migliore trovata dall'app con gli stessi soldi e le stesse richieste: compra con le stesse regole, solo roba nuova, e prova tutto col motore.
    func best() -> (gara: Gara, mark: Double)? {
        var g = Gara(seed: seed, chi: chi, budget: budget, week: week); g.extra = extra; g.swing = swing; let w = g.wants
        func art(_ id: String) -> Articolo { Articolo.table[id]! }
        // Prima il necessario, al prezzo più basso.
        if g.buy(art(w.contains(.divano) ? "m.due" : "m.sacco")) != nil { return nil }
        if w.contains(.dischi) { guard g.buy(art("r.basso")) == nil, g.buy(art("d.semplice")) == nil else { return nil } }
        let free = g.left ?? 60000, net = w.contains(.rete), stream = art("x.bluetooth")
        // Ogni coppia di casse con l'ampli più piccolo che basta.
        struct Coppia { var s: Articolo, a: Articolo?, more: Int, mark: Double }
        var all: [Coppia] = []; let amps = Articolo.all.filter { a in if case .ampli(let m) = a.cosa { return a.fonte != .fuori && m.kind != .finale && m.channels == 2 }; return false }.sorted { ($0.price, $0.id) < ($1.price, $1.id) }
        for form in ["s", "f"] where form == "s" || !w.contains(.piccole) {
            let l = Articolo.all.filter { a in if case .casse(let m) = a.cosa { return a.fonte != .fuori && a.price <= free && (form == "f" ? m.form == "f" : m.form != "f") }; return false }; guard let one = l.first, case .casse(let m0) = one.cosa else { continue }
            func fitted(_ m: SpeakerModel) -> Project { var q = g.project; q.unsold = nil; q.speaker = m; q.speakerZ = form == "f" ? 0 : 0.6; q.amp.model = nil; return q }
            guard let s = Sim.solve({ var q = fitted(m0); q.tidy(); return q }()) else { continue }; let half = NSLock()
            Deep.each(l.count) { k in
                guard case .casse(let m) = l[k].cosa else { return }; var q = fitted(m), cost = l[k].price + (form == "s" ? 90 : 0), amp: Articolo?
                if !m.active {
                    cost += 15; guard let a = amps.first(where: { x in guard case .ampli(let y) = x.cosa, cost + x.price + (net && !Self.network(y) ? stream.price : 0) <= free else { return false }; var t = q; t.pick(y); return t.ampVerdict.map { $0.level != .bad } ?? false }) else { return }; amp = a; if case .ampli(let y) = a.cosa { q.pick(y); cost += a.price; if net, !Self.network(y) { cost += stream.price } }
                } else if net, !Self.online(m) { cost += stream.price }
                guard cost <= free else { return }; let v = Score(q, q.curve(s)).exact; half.lock(); all.append(Coppia(s: l[k], a: amp, more: cost, mark: v)); half.unlock()
            }
        }
        var top: (Gara, Double)?
        // Non tutto in casse: si prova anche a tenere da parte qualcosa per la stanza.
        let rank = all.sorted { ($1.mark, $0.more, $0.s.id) < ($0.mark, $1.more, $1.s.id) }; var line: [Coppia] = []; for keep in [0, 190, free * 3 / 10, free * 11 / 20, max(0, free - 1100)] { if let c = rank.first(where: { $0.more <= free - keep }), !line.contains(where: { $0.s.id == c.s.id }) { line.append(c) } }
        for c in line {
            var q = g; guard q.buy(c.s) == nil else { continue }; if case .casse(let m) = c.s.cosa, m.form != "f", q.buy(art("x.stativi")) != nil { continue }
            if let a = c.a { guard q.buy(a) == nil, q.buy(art("x.cavo15")) == nil else { continue } }
            if q.met(.rete) != true, net { guard q.buy(stream) == nil else { continue } }
            guard q.missing == nil else { continue }; var v = Self.mark(q.project)
            // Poi si spostano le casse e si aggiunge quello che rende, finché rende.
            func push() { if let s = Sim.solve(q.project), let n = q.project.pushed(s) { let x = Self.mark(n); if x > v { q.project = n; v = x } } }
            push(); let pads = w.contains(.muri) ? [("x.tubo", Dove.angoliDavanti), ("x.tubo", .angoliDietro)] : [("x.spesso", Dove.lati), ("x.profondo", .dietro), ("x.trappola", .angoliDavanti), ("x.trappola", .angoliDietro)]
            var tries: [(String, Dove?)] = [("x.tappeto", nil), ("x.tendoni", nil)] + pads.map { ($0.0, $0.1) }
            var round = 0; while !tries.isEmpty {
                let half = NSLock(); var got: [(Int, Gara, Double)] = []
                Deep.each(tries.count) { k in var t = q; guard t.buy(art(tries[k].0), dove: tries[k].1) == nil else { return }; let x = Self.mark(t.project); half.lock(); got.append((k, t, x)); half.unlock() }; round += 1
                guard let b = got.max(by: { ($0.2, $1.0) < ($1.2, $0.0) }), b.2 > v + 0.5 else { break }; q = b.1; v = b.2; // Dopo il primo giro restano in gara solo le tre che rendevano di più.
                tries = got.filter { $0.0 != b.0 && $0.2 > 0 }.sorted { ($1.2, $0.0) < ($0.2, $1.0) }.prefix(round == 1 ? 3 : 9).map { tries[$0.0] }
            }
            push(); if top == nil || v > top!.1 { top = (q, v) }
        }
        return top.map { ($0.0, $0.1) }
    }
    func outcome() -> Esito { Deep.run {
        let now = Self.mark(project), m = Int(now.rounded()), w = wants
        return Esito(mark: m, spent: spent, left: left, happy: w.filter { met($0, mark: m) == true }.count, of: w.count, worth: worth(now))
    } }

    // MARK: Salvare
    private static var file: URL { let f = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]; try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true); return f.appendingPathComponent("sfida.json") }
    static func load() -> Gara? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Gara.self, from: $0) } }
    static func save(_ g: Gara?) { if let g { try? JSONEncoder().encode(g).write(to: file, options: .atomic) } else { try? FileManager.default.removeItem(at: file) } }
}

extension Project {
    /// Appende due pannelli nel punto chiesto. Torna quelli messi davvero: uno solo se per l'altro non c'è posto.
    mutating func hang(_ kind: PanelKind, _ dove: Dove) -> [UUID] {
        let had = Set(room.panels.map(\.id)), f = front
        func ahead(_ i: Int) -> Double { let a = room.poly[i], b = room.poly[room.next(i)], l = max(0.01, room.length(i)); return ((b.y - a.y) * f.x - (b.x - a.x) * f.y) / l }
        if kind.corner {
            for i in room.poly.indices { let c = room.poly[i], on = (c.x - ear.x) * f.x + (c.y - ear.y) * f.y > 0; guard on == (dove == .angoliDavanti), !room.panels.contains(where: { $0.kind.corner && $0.wall == i }) else { continue }
                var q = AcousticPanel(kind: kind, wall: i); let h = min(kind.size.h, room.height(c.x, c.y) - 0.05); q.h = h; q.z = h / 2; if taken(q, room.panels) || !room.suitableTreatment(q) { continue }; room.panels.append(q) }
        } else if dove == .lati {
            for s in speakers { for i in room.poly.indices where abs(ahead(i)) < 0.5 {
                // Lo specchio della cassa nel muro: dove la riga verso di te lo buca, lì rimbalza la voce.
                let a = room.poly[i], b = room.poly[room.next(i)], l = max(0.01, room.length(i)), nx = (b.y - a.y) / l, ny = -(b.x - a.x) / l, d = abs((s.x - a.x) * nx + (s.y - a.y) * ny), e = abs((ear.x - a.x) * nx + (ear.y - a.y) * ny), o = speakers.first { $0 != s }.map { abs(($0.x - a.x) * nx + ($0.y - a.y) * ny) } ?? 9; guard d < o, d + e > 0.01 else { continue }
                let t = d / (d + e), x = s.x + (ear.x - s.x) * t, y = s.y + (ear.y - s.y) * t, v = (x - a.x) * (b.x - a.x) / l + (y - a.y) * (b.y - a.y) / l; place(kind, i, v)
            } }
        } else if let i = room.poly.indices.max(by: { ahead($0) * (dove == .davanti ? 1 : -1) < ahead($1) * (dove == .davanti ? 1 : -1) }) { let l = room.length(i); for s in [-0.5, 0.5] { place(kind, i, l / 2 + s) } }
        return room.panels.filter { !had.contains($0.id) }.map(\.id)
    }
    /// Il posto libero più vicino a quello chiesto, mai sopra porte e finestre.
    private mutating func place(_ kind: PanelKind, _ i: Int, _ at: Double) {
        let l = room.length(i), w = kind.size.w / 2, h = min(kind.size.h, room.ceiling.high - 0.1)
        for o in stride(from: 0.0, through: 1.2, by: 0.1) { for g in o == 0 ? [1.0] : [1.0, -1] {
            let v = at + o * g; guard v > w + 0.02, v < l - w - 0.02 else { continue }; var q = AcousticPanel(kind: kind, wall: i, s: v, z: max(h / 2 + 0.02, min(room.ceiling.high - h / 2 - 0.03, max(h / 2 + 0.1, earZ)))); q.h = h; if kind == .spesso || kind == .sottile { q.gap = 0.05 }; if taken(q, room.panels) || !room.suitableTreatment(q) { continue }; room.panels.append(q); return
        } }
    }
}
