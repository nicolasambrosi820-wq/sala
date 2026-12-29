import Foundation

// Quello che riguarda solo te: dischi, schede dei pezzi, cura. Sta in un file del telefono, mai dentro la stanza che mandi a un amico.

/// Un disco della tua libreria, con la foto della copertina fatta da te.
struct Record: Codable, Equatable, Identifiable {
    var id = UUID(), title = "", artist = "", cover: String?, hue: UInt32 = 0x7A4E31, added = Date.now, plays = 0, dusty = 0, last: Date?
    /// Vuoto: un vinile. `wall` e `spot` dicono in quale foto della collezione sta e dove.
    var media: Media?, wall: UUID?, spot: [Double]?
    /// Preferito, a chi l'hai prestato, anno e due righe tue.
    var loved: Bool?, lent: String?, year: Int?, note: String?
    var kind: Media { media ?? .vinile }
    /// Minuti dei due lati. Un LP sta di solito tra 35 e 50.
    var minutes = 40.0
    var name: String { title.isEmpty ? L("Senza titolo") : title }
}
/// Come è tagliata la punta: cambia quante ore dura. Ore dichiarate da Audio-Technica per le sue testine.
enum Tip: String, Codable, CaseIterable, Identifiable {
    case conica, ellittica, shibata, microlineare
    var id: String { rawValue }
    var name: String { switch self { case .conica: L("Conica"); case .ellittica: L("Ellittica"); case .shibata: L("Shibata"); case .microlineare: L("Microlineare") } }
    var hours: Double { switch self { case .conica: 500; case .ellittica: 300; case .shibata: 800; case .microlineare: 1000 } }
}
/// Un ascolto nel diario.
struct Spin: Codable, Equatable, Identifiable { var id = UUID(); var record: UUID; var at: Date }
/// Come si mettono in fila.
enum Order: String, CaseIterable, Identifiable { case nuovi, titolo, artista, ascoltati, riposati
    var id: String { rawValue }
    var name: String { switch self { case .nuovi: L("Ultimi aggiunti"); case .titolo: L("Titolo"); case .artista: L("Artista"); case .ascoltati: L("Più ascoltati"); case .riposati: L("Da riascoltare") } }
}
/// La scheda di un pezzo.
struct Passport: Codable, Equatable {
    var bought: Date?, price = 0.0, shop = "", warranty: Date?, photos: [String] = [], receipts: [String] = [], note = ""
    /// Ore di puntina o di valvole da quando sono nuove.
    var hours = 0.0, tip = Tip.ellittica
    /// Durata scelta da te, se quella normale non vale per il tuo.
    var limit: Double?
    /// Dischi suonati dall'ultima pulizia della puntina.
    var strokes: Int?
    var blank: Bool { self == Passport() }
}
/// Una cosa da curare, adesso o tra poco.
struct Due: Identifiable, Equatable {
    enum Kind: String { case puntina, valvole, garanzia, lavaggio, pulizia }
    var kind: Kind, piece: String?, title: String, say: String, now: Bool
    var id: String { kind.rawValue + (piece ?? "") }
}
struct Taccuino: Codable, Equatable {
    var records: [Record] = [], cards: [String: Passport] = [:], prices: [String: Double] = [:], washAfter = 20
    /// Ogni quanti dischi pulire la puntina.
    var brushAfter = 10
    /// Il disco sul piatto.
    var playing: UUID?
    /// L'ultima cosa messa su, anche un CD o una cassetta. E le foto della collezione.
    var on: UUID?, walls: [Wall] = [], diary: [Spin] = []
    /// Le cose fatte una volta nei giochi: lezioni, cavi, montaggi. Contano per i traguardi.
    var feats: Set<String> = []
    init() {}
    init(from c: Decoder) throws {
        let k = try c.container(keyedBy: CodingKeys.self); records = try k.decodeIfPresent([Record].self, forKey: .records) ?? []; cards = try k.decodeIfPresent([String: Passport].self, forKey: .cards) ?? [:]; prices = try k.decodeIfPresent([String: Double].self, forKey: .prices) ?? [:]; washAfter = try k.decodeIfPresent(Int.self, forKey: .washAfter) ?? 20; brushAfter = try k.decodeIfPresent(Int.self, forKey: .brushAfter) ?? 10; playing = try k.decodeIfPresent(UUID.self, forKey: .playing); on = try k.decodeIfPresent(UUID.self, forKey: .on); walls = try k.decodeIfPresent([Wall].self, forKey: .walls) ?? []; diary = try k.decodeIfPresent([Spin].self, forKey: .diary) ?? []; feats = try k.decodeIfPresent(Set<String>.self, forKey: .feats) ?? []
    }
    static let tubes = 2000.0
    func card(_ p: GearPiece) -> Passport { cards[p.id] ?? Passport() }
    func limit(_ p: GearPiece) -> Double { let c = card(p); return c.limit ?? (p.kind == .giradischi ? c.tip.hours : Taccuino.tubes) }
    /// Metti su un disco: contano le ore della puntina, quelle delle valvole e la polvere sul disco.
    mutating func play(_ id: UUID, with all: [GearPiece], tubes: Bool, at t: Date = .now) {
        guard let k = records.firstIndex(where: { $0.id == id }) else { return }; let vinyl = records[k].kind == .vinile; records[k].plays += 1; if vinyl { records[k].dusty += 1; playing = id }; records[k].last = t; on = id; diary.append(Spin(record: id, at: t)); if diary.count > 2000 { diary.removeFirst(diary.count - 2000) }; let h = records[k].minutes / 60
        for p in all where p.kind == .giradischi && vinyl || p.kind == .ampli && tubes { cards[p.id, default: Passport()].hours += h; if p.kind == .giradischi { let n = (cards[p.id]?.strokes ?? 0) + 1; cards[p.id]?.strokes = n } }
    }
    /// Quelli di un tipo, filtrati e in ordine. Le parole si cercano ovunque, senza badare a maiuscole e accenti.
    func pick(_ m: Media, _ words: String = "", _ o: Order = .nuovi, loved: Bool = false) -> [Record] {
        func plain(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
        let w = plain(words).split(separator: " "), l = records.enumerated().filter { let r = $0.element; guard r.kind == m, !loved || r.loved == true else { return false }; let t = plain([r.title, r.artist, r.note ?? "", r.lent ?? "", r.year.map(String.init) ?? ""].joined(separator: " ")); return w.allSatisfy { t.contains($0) } }
        // A parità resta l'ordine in cui li hai messi.
        func by(_ f: (Record, Record) -> Int) -> [Record] { l.sorted { let c = f($0.element, $1.element); return c == 0 ? $0.offset < $1.offset : c < 0 }.map(\.element) }
        func text(_ a: String, _ b: String) -> Int { let x = plain(a), y = plain(b); return x.isEmpty != y.isEmpty ? (x.isEmpty ? 1 : -1) : x < y ? -1 : x > y ? 1 : 0 }
        switch o {
        case .nuovi: return l.sorted { $0.offset > $1.offset }.map(\.element); case .titolo: return by { text($0.title, $1.title) }; case .artista: return by { let c = text($0.artist, $1.artist); return c == 0 ? text($0.title, $1.title) : c }
        case .ascoltati: return by { $1.plays - $0.plays }; case .riposati: return by { let a = $0.last ?? .distantPast, b = $1.last ?? .distantPast; return a < b ? -1 : a > b ? 1 : 0 }
        }
    }
    /// "Scegli tu": uno a caso tra quelli che non senti da più tempo, mai uno in prestito.
    func surprise(_ m: Media, roll: Double) -> Record? { let l = pick(m, "", .riposati).filter { ($0.lent ?? "").isEmpty }; guard !l.isEmpty else { return nil }; let n = max(1, Int((Double(l.count) * 0.4).rounded(.up))); return l[min(n - 1, Int(max(0, min(0.999999, roll)) * Double(n)))] }
    /// L'elenco da mandare o stampare, in ordine di artista.
    var list: String { Media.allCases.compactMap { m in let l = pick(m, "", .artista); return l.isEmpty ? nil : "\(m.name) (\(l.count))\n" + l.map { ($0.artist.isEmpty ? "" : $0.artist + " - ") + $0.name + ($0.year.map { " (\($0))" } ?? "") }.joined(separator: "\n") }.joined(separator: "\n\n") }
    /// Ore passate ad ascoltare.
    var listened: Double { records.reduce(0) { $0 + Double($1.plays) * $1.minutes / 60 } }
    mutating func wash(_ id: UUID) { if let k = records.firstIndex(where: { $0.id == id }) { records[k].dusty = 0 } }
    /// Cosa c'è da curare, prima quello che non può aspettare.
    func dues(_ all: [GearPiece], tubes: Bool, at t: Date = .now) -> [Due] {
        var o: [Due] = []; func h(_ v: Double) -> String { "\(Int(v.rounded()))" }
        for p in all {
            let c = card(p), m = limit(p)
            if p.kind == .giradischi, c.hours >= m * 0.9 { o.append(Due(kind: .puntina, piece: p.id, title: c.hours >= m ? L("Cambia la puntina") : L("La puntina è quasi finita"), say: L("\(h(c.hours)) ore su circa \(h(m)). Una punta consumata rovina i dischi."), now: c.hours >= m)) }
            if p.kind == .giradischi, let n = c.strokes, n >= brushAfter { o.append(Due(kind: .pulizia, piece: p.id, title: L("Pulisci la puntina"), say: L("\(n) dischi dall'ultima volta. Spazzolino asciutto, da dietro in avanti."), now: false)) }
            if p.kind == .ampli, tubes, c.hours >= m * 0.9 { o.append(Due(kind: .valvole, piece: p.id, title: c.hours >= m ? L("Fai controllare le valvole") : L("Valvole quasi a fine vita"), say: L("\(h(c.hours)) ore su circa \(h(m))."), now: c.hours >= m)) }
            if let w = c.warranty { let d = Int((w.timeIntervalSince(t) / 86400).rounded(.up)); if d >= 0, d <= 30 { o.append(Due(kind: .garanzia, piece: p.id, title: L("Garanzia in scadenza"), say: L("\(p.name): mancano \(d) giorni."), now: d <= 7)) } }
        }
        let dirty = records.filter { $0.dusty >= washAfter }; if !dirty.isEmpty { o.append(Due(kind: .lavaggio, piece: nil, title: dirty.count == 1 ? L("Un disco da pulire") : L("\(dirty.count) dischi da pulire"), say: dirty.prefix(3).map(\.name).joined(separator: ", "), now: false)) }
        return o.sorted { $0.now && !$1.now }
    }
    /// Il conto dei desideri: quanto fa, e quanti prezzi mancano. I prezzi li scrivi tu, l'app non li inventa.
    func bill(_ l: [GearPiece]) -> (sum: Double, blank: Int) { (l.reduce(0) { $0 + (prices[$1.id] ?? 0) }, l.filter { (prices[$0.id] ?? 0) <= 0 }.count) }
}
