import Foundation

// Gli apparecchi del rack: quanto sono grandi, a cosa servono, e le raccolte di dischi, CD e cassette.

extension Gear {
    /// Misure tipiche in metri: sono quelle di un apparecchio normale del suo genere, non di un modello preciso.
    var size: (w: Double, h: Double, d: Double) {
        switch self {
        case .vuoto: (0, 0, 0); case .giradischi: (0.43, 0.13, 0.35); case .cd: (0.435, 0.1, 0.31); case .ampli, .gemello: (0.435, 0.14, 0.35); case .vinili: (0.5, 0.315, 0.315)
        case .pre: (0.435, 0.1, 0.34); case .finale: (0.435, 0.155, 0.38); case .phono: (0.12, 0.05, 0.14); case .dac: (0.22, 0.055, 0.21); case .streamer: (0.435, 0.08, 0.3); case .tuner: (0.435, 0.09, 0.32)
        case .cassette: (0.435, 0.13, 0.29); case .bobine: (0.42, 0.42, 0.22); case .eq: (0.435, 0.11, 0.27); case .spettro: (0.435, 0.13, 0.24); case .vu: (0.435, 0.13, 0.24); case .cuffie: (0.215, 0.06, 0.22); case .corrente: (0.435, 0.085, 0.29)
        case .compact: (0.5, 0.125, 0.142); case .nastri: (0.5, 0.109, 0.07); case .minidisc: (0.435, 0.1, 0.28); case .video: (0.435, 0.06, 0.24); case .server: (0.17, 0.165, 0.22); case .lavadischi: (0.4, 0.2, 0.36); case .supporto: (0.17, 0.29, 0.13); case .orologio: (0.22, 0.095, 0.08); case .lume: (0.15, 0.165, 0.15); case .piantina: (0.14, 0.17, 0.14); case .mostra: (0.33, 0.335, 0.13)
        }
    }
    enum Group: String, CaseIterable, Identifiable { case fonti, potenza, strumenti, raccolte, belle; var id: String { rawValue }
        var name: String { switch self { case .fonti: L("Da dove arriva la musica"); case .potenza: L("Amplificazione"); case .strumenti: L("Da guardare e da regolare"); case .raccolte: L("Le tue raccolte"); case .belle: L("Per bellezza") } }
        var all: [Gear] { switch self { case .fonti: [.giradischi, .cd, .streamer, .tuner, .cassette, .bobine, .minidisc, .video, .server]; case .potenza: [.ampli, .gemello, .pre, .finale, .phono, .dac, .cuffie]; case .strumenti: [.spettro, .vu, .eq, .corrente, .lavadischi]; case .raccolte: [.vinili, .compact, .nastri]; case .belle: [.mostra, .supporto, .orologio, .lume, .piantina] } } }
    /// A cosa serve, in una riga.
    var say: String {
        switch self {
        case .vuoto: ""; case .giradischi: L("Fa girare i vinili."); case .cd: L("Legge i CD."); case .ampli: L("Volume, ingressi e potenza in un pezzo solo.")
        case .pre: L("Sceglie la sorgente e regola il volume. Da solo non muove le casse: gli serve un finale."); case .finale: L("Solo potenza per le casse. Volume e ingressi li mette il pre.")
        case .gemello: L("Uguale al primo: uno muove la cassa sinistra, uno la destra."); case .phono: L("Porta il segnale del giradischi al livello degli altri."); case .dac: L("Trasforma il segnale digitale in musica per l'ampli."); case .streamer: L("La musica in rete, senza telefono acceso."); case .tuner: L("La radio, con la sua scala luminosa.")
        case .cassette: L("Ascolta e registra le cassette."); case .bobine: L("Il nastro grande. Sta sul piano più alto."); case .eq: L("I cursori per alzare e abbassare le note.")
        case .spettro: L("Le barre che ballano. In Serata si muovono da sole, non ascoltano la musica vera."); case .vu: L("Le lancette. In Serata si muovono da sole, non ascoltano la musica vera."); case .cuffie: L("Per ascoltare di notte."); case .corrente: L("Tutte le spine in un posto solo.")
        case .minidisc: L("I dischetti di fine anni Novanta: ascolta e registra."); case .video: L("Film e concerti in Blu-ray, e anche i CD."); case .server: L("Tiene la tua musica e la dà al lettore di rete."); case .lavadischi: L("Lava i vinili e li asciuga: meno fruscio.")
        case .supporto: L("Le cuffie in vista."); case .orologio: L("Segna l'ora con le cifre luminose."); case .lume: L("Una luce calda, di sera si accende."); case .piantina: L("Cresce nei giorni in cui ascolti."); case .mostra: L("Il disco che stai ascoltando, in piedi sul suo supporto.")
        case .vinili, .compact, .nastri: L("Toccali per aprire la collezione.")
        }
    }
    /// Le raccolte non sono apparecchi: se ne possono avere quante se ne vuole.
    var media: Media? { switch self { case .vinili: .vinile; case .compact: .cd; case .nastri: .cassetta; default: nil } }
    /// Quelli arrivati dopo: entrano solo dove ci stanno davvero.
    /// Quelli che si scelgono neri, argento o oro.
    var tinted: Bool { switch self { case .cd, .pre, .finale, .phono, .dac, .streamer, .tuner, .cassette, .bobine, .eq, .spettro, .vu, .cuffie, .corrente, .minidisc, .video: true; default: false } }
    /// Il colore con cui nasce: 0 nero, 1 argento, 2 oro.
    var tone: Int { switch self { case .cd, .ampli, .gemello, .pre, .tuner, .cassette, .bobine, .dac, .cuffie: 1; default: 0 } }
    /// Niente cavi del segnale dietro.
    var mute: Bool { media != nil || self == .vuoto || Group.belle.all.contains(self) || self == .server || self == .lavadischi }
    static let more: [Gear] = [.pre, .finale, .phono, .dac, .streamer, .tuner, .cassette, .bobine, .eq, .spettro, .vu, .cuffie, .corrente, .compact, .nastri, .minidisc, .video, .server, .lavadischi, .supporto, .orologio, .lume, .piantina, .mostra]
}

/// Su cosa sta la musica.
enum Media: String, Codable, CaseIterable, Identifiable {
    case vinile, cd, cassetta
    var id: String { rawValue }
    var name: String { switch self { case .vinile: L("Vinili"); case .cd: L("CD"); case .cassetta: L("Cassette") } }
    var player: Gear { switch self { case .vinile: .giradischi; case .cd: .cd; case .cassetta: .cassette } }
    var shelf: Gear { switch self { case .vinile: .vinili; case .cd: .compact; case .cassetta: .nastri } }
    /// Quanto è larga la copertina rispetto all'altezza.
    var shape: Double { self == .cassetta ? 0.64 : 1 }
    var icon: String { switch self { case .vinile: "record.circle"; case .cd: "opticaldisc"; case .cassetta: "recordingtape" } }
}
/// Una foto della collezione: si tocca un dorso e si apre quel disco.
struct Wall: Codable, Equatable, Identifiable { var id = UUID(); var photo: String; var media: Media }

/// I dorsi letti in una foto. Qui c'è solo la parte che ragiona: le parole le legge il telefono.
enum Spines {
    /// Una scritta trovata nella foto, nel verso in cui si legge. Tutto da 0 a 1, con lo zero in alto a sinistra.
    struct Word: Equatable { var text: String, x: Double, y: Double, w: Double, h: Double }
    struct Found: Equatable { var artist: String, title: String, box: [Double] }
    /// Come è girata la foto per leggere: dritta, di un quarto a destra, di un quarto a sinistra.
    enum Turn: CaseIterable { case none, right, left }
    /// Dalla foto girata a quella vera: x, y, larghezza, altezza.
    static func back(_ b: [Double], _ t: Turn) -> [Double] { switch t { case .none: b; case .right: [b[1], 1 - b[0] - b[2], b[3], b[2]]; case .left: [1 - b[1] - b[3], b[0], b[3], b[2]] } }
    /// Mette insieme le scritte dello stesso dorso. Sullo stesso dorso stanno alla stessa altezza, una dopo l'altra.
    static func group(_ l: [Word], _ t: Turn, shape: Double = 1) -> [Found] {
        var rows: [[Word]] = []
        for q in l.filter({ $0.text.filter(\.isLetter).count >= 2 || $0.text.filter(\.isNumber).count >= 2 }).sorted(by: { $0.x < $1.x }) {
            var best: (Int, Double)?
            for (k, r) in rows.enumerated() {
                let e = r.last!, top = max(e.y, q.y), low = min(e.y + e.h, q.y + q.h), share = (low - top) / max(1e-6, min(e.h, q.h)), gap = q.x - (e.x + e.w)
                // Lo spazio tra autore e titolo può essere lungo, ma non quanto un altro ripiano.
                if share > 0.55, gap > -min(e.w, q.w) * 0.2, gap * shape < max(e.h, q.h) * 14, share > best?.1 ?? 0 { best = (k, share) }
            }
            if let b = best { rows[b.0].append(q) } else { rows.append([q]) }
        }
        return rows.compactMap { r in
            // Il numero di catalogo non è il titolo.
            let named = r.filter { w in let d = w.text.filter(\.isNumber).count, a = w.text.filter(\.isLetter).count; return a > d }, use = named.isEmpty ? r : named
            let x0 = r.map(\.x).min()!, y0 = r.map(\.y).min()!, x1 = r.map { $0.x + $0.w }.max()!, y1 = r.map { $0.y + $0.h }.max()!; var a = "", b = ""
            func clean(_ s: String) -> String { s.trimmingCharacters(in: CharacterSet(charactersIn: " -–—·•|.,:;*").union(.whitespacesAndNewlines)) }
            if use.count > 1 { a = clean(use[0].text); b = clean(use.dropFirst().map(\.text).joined(separator: " ")) }
            else { let s = use[0].text; if let c = [" - ", " – ", " — ", " • ", " / "].compactMap({ s.range(of: $0) }).first { a = clean(String(s[..<c.lowerBound])); b = clean(String(s[c.upperBound...])) } else { b = clean(s) } }
            guard (a + b).filter({ $0.isLetter || $0.isNumber }).count >= 3 else { return nil }; if b.isEmpty { b = a; a = "" }
            return Found(artist: a, title: b, box: back([x0, y0, x1 - x0, y1 - y0], t))
        }.sorted { abs($0.box[1] + $0.box[3] / 2 - $1.box[1] - $1.box[3] / 2) > 0.25 ? $0.box[1] < $1.box[1] : $0.box[0] < $1.box[0] }
    }
}

extension Furniture {
    /// Sempre nello stesso ordine: serve a capire se il disegno è cambiato.
    var toneKey: String { (tones ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key)\($0.value)" }.joined() }
    func tone(_ q: Gear) -> Int { tones?[q.rawValue] ?? q.tone }
}
extension Project {
    /// Mette un apparecchio su un ripiano. Gli apparecchi sono uno per tipo: se sta già su un altro ripiano si sposta. Le raccolte no.
    mutating func put(_ q: Gear, rack id: UUID, at s: Int) {
        guard let k = room.furniture.firstIndex(where: { $0.id == id }) else { return }; var g = room.furniture[k].racks; guard g.indices.contains(s) else { return }
        if q != .vuoto, q.media == nil { for i in g.indices where g[i] == q { g[i] = .vuoto } }; g[s] = q; room.furniture[k].gear = g
    }
    /// Porta un apparecchio nel primo ripiano libero che lo accetta. Falso se non c'è posto.
    @discardableResult mutating func bring(_ q: Gear) -> Bool {
        if q == .giradischi { bringDeck(); return hasDeck }; let l = room.furniture.filter { $0.kind == .rack }; if l.contains(where: { $0.racks.contains(q) }) { return true }
        for f in l { if let n = f.racks.indices.first(where: { f.racks[$0] == .vuoto && f.choices($0).contains(q) }) { put(q, rack: f.id, at: n); return true } }
        return false
    }
}
