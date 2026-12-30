import Foundation

// Le cose da fare nelle stanze da visitare: niente domande, si gioca con gli oggetti di quella stanza.

/// Un gioco con le mani su un oggetto solo, visto da vicino.
enum Gioco: String, CaseIterable, Identifiable {
    case radio, singolo, bobina, matita, vhs, popcorn
    var id: String { rawValue }
    var steps: Int { switch self { case .radio, .singolo: 3; case .bobina, .matita: 2; case .vhs, .popcorn: 1 } }
    /// Cosa fare a ogni passo, e l'ultima riga quando è finito.
    func title(_ n: Int) -> String {
        switch (self, n) {
        case (.radio, 0): L("Gira la manopola"); case (.radio, 1): L("Trovane un'altra"); case (.radio, 2): L("L'ultima, in fondo alla scala"); case (.radio, _): L("Trovate tutte e tre")
        case (.singolo, 0): L("Metti l'adattatore sul perno"); case (.singolo, 1): L("Adesso il 45 giri"); case (.singolo, 2): L("Porta la puntina sul disco"); case (.singolo, _): L("Gira a 45")
        case (.bobina, 0): L("Metti la bobina vuota"); case (.bobina, 1): L("Infila il nastro"); case (.bobina, _): L("Il nastro scorre")
        case (.matita, 0): L("Infila la matita"); case (.matita, 1): L("Gira col dito"); case (.matita, _): L("Nastro salvato")
        case (.vhs, 0): L("Infila la videocassetta"); case (.vhs, _): L("Parte da sola")
        case (.popcorn, 0): L("Tieni il dito sulla padella"); case (.popcorn, _): L("Popcorn pronti")
        }
    }
    func say(_ n: Int) -> String {
        switch (self, n) {
        case (.radio, 0): L("Tra una stazione e l'altra si sente solo fruscio. Vai piano."); case (.radio, 1): L("Questa era il segnale orario: ci si regolavano gli orologi."); case (.radio, 2): L("Questo è codice Morse. Dice SALA."); case (.radio, _): L("La radio era il centro della casa. La FM arriva in Italia proprio negli anni 50.")
        case (.singolo, 0): L("I 45 giri hanno il buco grande, per i juke-box. A casa serviva questo."); case (.singolo, 1): L("Una canzone per lato, e via."); case (.singolo, 2): L("Lasciala sul bordo."); case (.singolo, _): L("Il fruscio prima della musica è la puntina che corre nel solco vuoto.")
        case (.bobina, 0): L("Raccoglie il nastro che esce dall'altra."); case (.bobina, 1): L("Prendi il capo e passa per i cerchi, davanti alle testine, fino alla bobina vuota."); case (.bobina, _): L("Le testine leggono il nastro mentre passa. Negli studi si registrava così.")
        case (.matita, 0): L("Il nastro è uscito. Con una matita si rimediava a tutto."); case (.matita, 1): L("Fai dei cerchi: il nastro rientra."); case (.matita, _): L("Adesso puoi metterla su.")
        case (.vhs, 0): L("Spingila nella fessura, dal lato giusto."); case (.vhs, _): L("Si riavvolgeva prima di riportarla al videonoleggio.")
        case (.popcorn, 0): L("Togli il dito quando gli scoppi rallentano, o si bruciano."); case (.popcorn, _): L("Adesso il film.")
        }
    }
}
/// Una cosa da fare in una stanza.
struct Cosa: Identifiable, Equatable {
    enum Fa: Equatable { case gioco(Gioco), disco(Media), lato, spazzola, film(FilmScene), banco, cavi, vesti, palloncino, microfono, accendi, scaffale }
    var id: String, title: String, say: String, icon: String, fa: Fa
}
extension Cosa {
    private static func c(_ id: String, _ t: String, _ s: String, _ i: String, _ f: Fa) -> Cosa { Cosa(id: id, title: t, say: s, icon: i, fa: f) }
    private static var scoppia: Cosa { c("palloncino", L("Scoppia un palloncino"), L("Senti l'eco di questa stanza"), "balloon", .palloncino) }
    /// `at` è il nome interno della stanza o del decennio.
    static func list(_ at: String) -> [Cosa] {
        if let r = Ready(rawValue: at) {
            switch r {
            case .settanta: return [c("lp", L("Metti su un LP"), L("Il disco, la puntina, poi il lato B"), "record.circle", .disco(.vinile)), c("lato", L("Gira il disco"), L("Venti minuti per lato"), "arrow.triangle.2.circlepath", .lato), scoppia]
            case .jazz: return [c("parete", L("Prendi un disco dalla parete"), L("Scegli la copertina e mettilo su"), "books.vertical", .disco(.vinile)), scoppia]
            case .cinema: return [c("popcorn", L("Fai i popcorn"), L("Senza bruciarli"), "popcorn", .gioco(.popcorn)), c("elicottero", L("Guarda la scena"), L("L'elicottero ti gira intorno"), "fanblades", .film(.elicottero)), scoppia]
            case .valvole: return [c("ampli", L("Costruisci un ampli a valvole"), L("Da zero: telaio, fili, saldature"), "wrench.and.screwdriver", .banco), c("accendi", L("Accendi l'impianto"), L("Le valvole si scaldano piano"), "power", .accendi), scoppia]
            case .negozio: return [c("scaffale", L("Prova le casse in negozio"), L("Le prendi dallo scaffale e senti il voto"), "hifispeaker.2", .scaffale), c("cavi", L("Collega l'impianto"), L("Spinotto per spinotto, dal retro"), "cable.connector", .cavi)]
            case .loft: return [c("vesti", L("Arreda il loft"), L("Tende e tappeti, e l'eco si spegne"), "curtains.closed", .vesti), scoppia]
            case .mansarda: return [c("pioggia", L("Metti un disco mentre piove"), L("Fuori c'è il temporale"), "cloud.rain", .disco(.vinile)), scoppia]
            case .monolocale: return [c("cavi", L("Collega l'impianto"), L("Spinotto per spinotto, dal retro"), "cable.connector", .cavi), scoppia]
            case .essenziale: return [c("accendi", L("Accendi l'impianto"), L("Un pezzo alla volta, nell'ordine giusto"), "power", .accendi), c("disco", L("Metti su un disco"), L("La puntina la posi tu"), "record.circle", .disco(.vinile)), scoppia]
            case .anecoica, .riverberante: return [scoppia]
            case .normata: return [c("microfono", L("Porta in giro il microfono"), L("Mezzo metro, e la curva cambia"), "mic", .microfono), scoppia]
            }
        }
        guard let d = Decade(rawValue: at) else { return [] }
        switch d {
        case .a50: return [c("radio", L("Cerca le stazioni alla radio"), L("Con la manopola, tra i fruscii"), "radio", .gioco(.radio)), scoppia]
        case .a60: return [c("singolo", L("Metti un 45 giri"), L("Con l'adattatore al centro"), "record.circle", .gioco(.singolo)), scoppia]
        case .a70: return [c("bobina", L("Infila il nastro"), L("Nel registratore a bobine"), "recordingtape.circle", .gioco(.bobina)), c("lp", L("Metti su un LP"), L("La puntina la posi tu"), "record.circle", .disco(.vinile)), scoppia]
        case .a80: return [c("matita", L("Riavvolgi la cassetta con la matita"), L("Il nastro è uscito tutto"), "pencil", .gioco(.matita)), c("cassetta", L("Metti su la cassetta"), L("Nella piastra, col dito"), "recordingtape", .disco(.cassetta)), scoppia]
        case .a90: return [c("vhs", L("Infila la videocassetta"), L("E parte la scena"), "play.rectangle", .gioco(.vhs)), scoppia]
        case .a00: return [c("cd", L("Metti un CD"), L("Nel cassettino, poi lo spingi dentro"), "opticaldisc", .disco(.cd)), scoppia]
        case .a10: return [c("spazzola", L("Pulisci il vinile"), L("Con la spazzola, mentre gira"), "sparkles", .spazzola), c("disco", L("Metti su un disco"), L("La puntina la posi tu"), "record.circle", .disco(.vinile)), scoppia]
        case .oggi: return [c("accendi", L("Accendi l'impianto"), L("Un pezzo alla volta, nell'ordine giusto"), "power", .accendi), scoppia]
        }
    }
    /// La cosa da mettere in vetrina per ogni posto: la prima, che non si ripete da un'altra parte.
    static let showcase: [(at: String, n: Int)] = [("valvole", 0), ("a50", 0), ("cinema", 0), ("a80", 0), ("a70", 0), ("riverberante", 0), ("a60", 0), ("negozio", 0), ("a90", 0), ("jazz", 0), ("loft", 0), ("normata", 0), ("monolocale", 0), ("a10", 0), ("a00", 0), ("oggi", 0)]
    static var count: Int { (Ready.allCases.map(\.rawValue) + Decade.allCases.map(\.rawValue)).reduce(0) { $0 + list($1).count } }
}
/// Dischi inventati da prendere dalla parete: di che epoca sono e con che colori.
struct Finto: Identifiable, Equatable { var id: Int, title: String, who: String, year: Int, a: UInt32, b: UInt32
    static func wall(_ at: String) -> [Finto] {
        switch at {
        case "jazz": [Finto(id: 0, title: "Mezzanotte blu", who: "Quartetto Corsari", year: 1959, a: 0x1F3A5F, b: 0xE4B85C), Finto(id: 1, title: "Tre passi", who: "Aldo Rinaldi Trio", year: 1961, a: 0xC9452F, b: 0xF4E9D2), Finto(id: 2, title: "Fumo e ottone", who: "I Notturni", year: 1957, a: 0x23262B, b: 0xC98A2D), Finto(id: 3, title: "Kissaten", who: "Mori & Ueda", year: 1964, a: 0x3E5B47, b: 0xEFE3C6), Finto(id: 4, title: "Contrabbasso solo", who: "Elio Fanti", year: 1962, a: 0x6B4A6E, b: 0xF0C22E)]
        case "settanta", "a70": [Finto(id: 0, title: "Orizzonte", who: "La Grande Onda", year: 1973, a: 0xE07A22, b: 0x2E4A5A), Finto(id: 1, title: "Specchi", who: "Quinta Stagione", year: 1975, a: 0x111214, b: 0xB9C6D2), Finto(id: 2, title: "Sabato pista", who: "Lucciole", year: 1978, a: 0x8E2B5B, b: 0xF0C22E), Finto(id: 3, title: "Terra rossa", who: "Vento del Sud", year: 1971, a: 0x9A4A2A, b: 0xEBD9B0)]
        case "mansarda": [Finto(id: 0, title: "Pioggia lenta", who: "Clara Venier", year: 1988, a: 0x31454B, b: 0xC8D5D8), Finto(id: 1, title: "Notturno", who: "Piano solo", year: 1983, a: 0x1B1C24, b: 0x8FA3D8), Finto(id: 2, title: "Lana", who: "Due Chitarre", year: 1991, a: 0x7C5A44, b: 0xF1E4CF)]
        default: [Finto(id: 0, title: "Marea", who: "Onde lunghe", year: 2014, a: 0x2F7F86, b: 0xF4F1E8), Finto(id: 1, title: "Cemento", who: "Periferie", year: 2018, a: 0x9FA3A6, b: 0x1B1C1F), Finto(id: 2, title: "Agrumi", who: "Nuova Scena", year: 2016, a: 0xE8A02C, b: 0x3B5E3A)]
        }
    }
}
extension Project {
    /// Il loft si arreda in tre mosse. Ognuna cambia l'eco davvero, col conto dell'app.
    static let dressing = 3
    mutating func dress(_ n: Int) {
        switch n {
        case 0: for k in room.openings.indices where room.openings[k].kind == .finestra { room.openings[k].quiet = nil; room.openings[k].curtain = .pesante }; for k in room.walls.indices where room.openings.contains(where: { $0.wall == k && $0.kind == .finestra }) { room.walls[k] = .tenda }
        case 1: var f = Furniture(kind: .tappeto, x: 3.2, y: 7.2, turns: 0); f.w = 3.6; f.d = 2.4; f.h = 0.02; f.thick = 20; f.color = 0xA8713A; room.furniture.append(f)
        default: var f = Furniture(kind: .tappeto, x: 5.6, y: 4.2, turns: 1); f.w = 2.6; f.d = 1.8; f.h = 0.02; f.thick = 20; f.color = 0x8C2F24; room.furniture.append(f)
        }
        tidy()
    }
    /// Le quattro coppie sullo scaffale del negozio.
    static var shelf: [SpeakerModel] { [("JBL", "4312G"), ("Klipsch", "Heresy IV"), ("JBL", "L100 Classic"), ("Wharfedale", "Linton")].compactMap { n in Catalog.speakers.first { $0.brand == n.0 && $0.name.hasPrefix(n.1) } } }
}
/// Uno scoppio sentito da due metri: il colpo e la coda, con l'eco che la stanza ha in ogni banda.
enum Scoppio {
    static func make(_ r: Room, _ fs: Double, far: Double = 2) -> (l: [Float], r: [Float]) {
        let T = r.echoes.map { min(8, max(0.02, $0)) }, n = Int(fs * min(7, 0.12 + (T.max() ?? 1) * 1.05)), hit = Int(fs * 0.004), pre = Int(fs * 0.004); var o = [[Double]](repeating: [Double](repeating: 0, count: n), count: 2), rng = Foley.Noise(s: 41)
        // Il colpo vale 1 di energia; la coda quanto dice la teoria: 16 pi r² diviso l'assorbimento.
        var hits = (0..<hit).map { rng.next() * exp(-Double($0) / Double(hit) * 3) }; let e = hits.reduce(0) { $0 + $1 * $1 }.squareRoot(); hits = hits.map { $0 / max(1e-9, e) }
        for i in 0..<min(hit, n) { o[0][i] = hits[i]; o[1][i] = hits[i] }
        for c in 0..<2 { for (k, f) in Bands.hz.enumerated() {
            let w = 2 * .pi * min(f, fs * 0.45) / fs, a = sin(w) / (2 * 1.41), b0 = a / (1 + a), a1 = -2 * cos(w) / (1 + a), a2 = (1 - a) / (1 + a); var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0, v = [Double](repeating: 0, count: n), p = 0.0
            for i in 0..<n { let x = rng.next(), y = b0 * (x - x2) - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; v[i] = y; p += y * y }
            let area = max(0.1, r.soaking(k).area), E = 16 * Double.pi * far * far / area / Double(Bands.hz.count), g = (E * 13.8 / (fs * T[k])).squareRoot() / max(1e-9, (p / Double(n)).squareRoot())
            for i in pre..<max(pre, n) { o[c][i] += v[i] * g * exp(-6.91 * Double(i - pre) / (fs * T[k])) }
        } }
        let top = max(1e-9, o.map { $0.map(abs).max() ?? 0 }.max() ?? 1), g = 0.85 / top; return (o[0].map { Float($0 * g) }, o[1].map { Float($0 * g) })
    }
}
/// I passi per costruire l'ampli da zero, nell'ordine vero: prima il ferro, poi i fili da sotto, il vetro per ultimo.
enum Passo: Hashable {
    case zoccolo(Int), trafo, uscita(Int), cond(Int), volume, giu, pezzo(Int), filo(Int), stagno(Int), su, valvola(Int), taratura
    static let all: [Passo] = {
        var l: [Passo] = []
        for k in 0..<6 { l.append(.zoccolo(k)) }
        l += [.trafo, .uscita(0), .uscita(1), .cond(0), .cond(1), .volume, .giu]
        for k in 0..<4 { l.append(.pezzo(k)) }
        for k in 0..<7 { l.append(.filo(k)); l.append(.stagno(k)) }
        l.append(.su)
        for k in 0..<6 { l.append(.valvola(k)) }
        l.append(.taratura); return l
    }()
    /// I capitoli della barra in alto.
    static let parts: [(name: String, from: Int)] = [(L("Zoccoli"), 0), (L("Pezzi pesanti"), 6), (L("Sotto il telaio"), 12), (L("Fili e saldature"), 17), (L("Valvole"), 31), (L("Prova"), 38)]
    var title: String {
        switch self {
        case .zoccolo(let n): n < 4 ? L("Zoccolo grande, \(n + 1) di 4") : L("Zoccolo piccolo, \(n - 3) di 2")
        case .trafo: L("Trasformatore di alimentazione"); case .uscita(let n): L("Trasformatore di uscita, \(n + 1) di 2"); case .cond(let n): L("Condensatore, \(n + 1) di 2"); case .volume: L("Volume")
        case .giu: L("Giralo a pancia in su"); case .pezzo(let n): n < 2 ? L("Resistenza, \(n + 1) di 2") : L("Condensatore a carta, \(n - 1) di 2")
        case .filo(let n): Filo.all[n].name; case .stagno: L("Salda"); case .su: L("Rigiralo"); case .valvola(let n): n < 2 ? L("Valvola piccola, \(n + 1) di 2") : L("Valvola finale, \(n - 1) di 4"); case .taratura: L("Taratura")
        }
    }
    var say: String {
        switch self {
        case .zoccolo(0): L("Le valvole si cambiano, quindi non si saldano: si infilano qui. Trascinalo nel suo foro."); case .zoccolo: L("Trascinalo nel suo foro.")
        case .trafo: L("Alza la tensione di casa a centinaia di volt. È il pezzo più pesante."); case .uscita(0): L("Cambia i tanti volt delle valvole nella corrente che vogliono le casse."); case .uscita: L("Uno per canale.")
        case .cond(0): L("Fa da serbatoio: tiene ferma la tensione."); case .cond: L("Se invecchiano, senti un ronzio."); case .volume: L("Decide quanto segnale far entrare.")
        case .giu: L("Il lavoro vero è sotto. Toccalo."); case .pezzo(0): L("Tiene la corrente al punto giusto."); case .pezzo(2): L("Lascia passare la musica e ferma la tensione continua."); case .pezzo: L("Posalo sulle sue due linguette.")
        case .filo(let n): Filo.all[n].say; case .stagno: L("Tieni il dito sul punto finché lo stagno si scioglie."); case .su: L("Sotto è finito. Toccalo.")
        case .valvola(0): L("I piedini entrano in un verso solo. Fa crescere il segnale."); case .valvola(2): L("Sono queste a spingere le casse."); case .valvola: L("Infilala nel suo zoccolo.")
        case .taratura: L("Gira la vite finché l'ago sta nel verde: così le valvole lavorano al punto giusto.")
        }
    }
}
/// I fili sotto il telaio, in decimetri: x a destra, y dal frontale verso chi guarda, z in su.
struct Filo { var name: String, say: String, hue: UInt32, path: [SIMD3<Double>]
    static let all: [Filo] = [
        Filo(name: L("Filo rosso: alta tensione"), say: L("Dal trasformatore al condensatore. Parti dal cerchio e tira il filo fino all'altro."), hue: 0xC9302A, path: [SIMD3(-0.20, 0.68, 0.19), SIMD3(-0.9, 0.36, 0.30), SIMD3(-1.52, -0.18, 0.16)]),
        Filo(name: L("Filo verde: i filamenti"), say: L("Pochi volt, per scaldare le valvole. È quello che le fa diventare arancioni."), hue: 0x3E8B4A, path: [SIMD3(0.20, 0.68, 0.19), SIMD3(0.35, 0.25, 0.28), SIMD3(0.45, -0.05, 0.22)]),
        Filo(name: L("Filo bianco: l'ingresso"), say: L("Qui entra la musica: dalla presa al volume."), hue: 0xF0EFEA, path: [SIMD3(0.62, 1.02, 0.38), SIMD3(1.5, 0.5, 0.40), SIMD3(1.30, -0.86, 0.30)]),
        Filo(name: L("Filo giallo: al primo stadio"), say: L("Dal volume alla valvola piccola."), hue: 0xF0C22E, path: [SIMD3(1.22, -0.86, 0.30), SIMD3(0.8, -1.02, 0.34), SIMD3(0.42, -0.85, 0.22)]),
        Filo(name: L("Filo blu: alle finali"), say: L("Il segnale cresciuto va alle valvole grandi."), hue: 0x2B5FA8, path: [SIMD3(-0.34, -0.76, 0.22), SIMD3(-0.62, -0.62, 0.32), SIMD3(-1.05, -0.32, 0.22)]),
        Filo(name: L("Filo rosso: all'uscita"), say: L("Dalle finali al trasformatore di uscita."), hue: 0xC9302A, path: [SIMD3(1.05, -0.05, 0.22), SIMD3(1.35, 0.25, 0.32), SIMD3(1.21, 0.68, 0.19)]),
        Filo(name: L("Filo nero: alle casse"), say: L("L'ultimo tratto: dal trasformatore ai morsetti."), hue: 0x1B1C1F, path: [SIMD3(-1.21, 0.68, 0.19), SIMD3(-1.12, 0.92, 0.30), SIMD3(-0.72, 1.06, 0.33)])]
    /// Dove stanno i quattro componenti sulla basetta: centro, e mezza lunghezza.
    static let pieces: [SIMD3<Double>] = [SIMD3(-0.63, -0.51, 0.17), SIMD3(0.63, -0.51, 0.17), SIMD3(-0.02, -0.30, 0.17), SIMD3(-0.02, 0.02, 0.17)]
}
