import Foundation

struct Pt: Codable, Equatable, Hashable { var x: Double; var y: Double }

enum CeilingKind: String, Codable, CaseIterable, Identifiable {
    case flat, slope, gable, press
    var id: String { rawValue }
    var name: String { switch self { case .flat: L("Piano"); case .slope: L("Mansarda"); case .gable: L("Due falde"); case .press: L("Da regia") } }
}
struct Ceiling: Codable, Equatable { var kind = CeilingKind.flat; var high = 3.0; var low = 1.6; var alongX = true
    /// Travi a vista: quante sono e di che colore. Corrono lungo la pendenza, o per il lato corto se il soffitto è piano.
    var beams: Int?; var beamColor: UInt32?
}

enum Look: String { case plain, wood, cloth, tile, brick, glass, open }
enum Mat: String, Codable, CaseIterable, Identifiable {
    case muro, mattone, gesso, vetro, legno, parquet, piastrelle, moquette, tenda, trappola, aperto, fonda, quadrotti
    var id: String { rawValue }
    var name: String {
        switch self {
        case .muro: L("Muro intonacato"); case .mattone: L("Mattone o cemento"); case .gesso: L("Cartongesso"); case .vetro: L("Finestra o vetro"); case .legno: L("Pannelli di legno"); case .parquet: L("Parquet")
        case .piastrelle: L("Piastrelle"); case .moquette: L("Moquette o tappeto"); case .tenda: L("Tenda pesante"); case .trappola: L("Pannelli per bassi"); case .aperto: L("Aperto"); case .fonda: L("Trappola profonda da studio"); case .quadrotti: L("Quadrotti da ufficio")
        }
    }
    var hex: UInt32 {
        switch self { case .muro: 0xF3F2EF; case .mattone: 0xC98F74; case .gesso: 0xEFEBE5; case .vetro: 0xCFE6F2; case .legno: 0xC79C6B; case .parquet: 0xC29C72; case .piastrelle: 0xE9EAE9; case .moquette: 0xCFD2D6; case .tenda: 0xB9C0CC; case .trappola: 0x7D848E; case .aperto: 0xFFFFFF; case .fonda: 0x5E5148; case .quadrotti: 0xECEAE4 }
    }
    var look: Look {
        switch self { case .muro, .gesso, .quadrotti: .plain; case .mattone: .brick; case .vetro: .glass; case .legno, .parquet: .wood; case .piastrelle: .tile; case .moquette, .tenda, .trappola, .fonda: .cloth; case .aperto: .open }
    }
}

enum FurnitureKind: String, Codable, CaseIterable, Identifiable {
    case letto, lettoDoppio, divano, poltrona, libreria, armadio, mobileTV, rack, comodino, scrivania, tavolo, tv, pianta, tappeto, quadro, lampada, sedia, pouf, stufa, termosifone, specchio, mensola, camino, piantana, applique, scala, batteria, elettronica, pianoforte, coda, tastiera, chitarra, combo
    var id: String { rawValue }
    var name: String { switch self { case .letto: L("Letto"); case .lettoDoppio: L("Letto doppio"); case .scrivania: L("Scrivania"); case .armadio: L("Armadio"); case .divano: L("Divano"); case .libreria: L("Libreria"); case .mobileTV: L("Mobile TV"); case .tappeto: L("Tappeto"); case .quadro: L("Quadro"); case .lampada: L("Lampada a soffitto"); case .poltrona: L("Poltrona"); case .comodino: L("Comodino"); case .tavolo: L("Tavolo"); case .tv: "TV"; case .pianta: L("Pianta"); case .sedia: L("Sedia"); case .pouf: L("Pouf"); case .stufa: L("Stufa"); case .rack: L("Rack hi-fi"); case .termosifone: L("Termosifone"); case .specchio: L("Specchio"); case .mensola: L("Mensola"); case .camino: L("Camino"); case .piantana: L("Lampada da terra"); case .applique: L("Applique"); case .scala: L("Scala"); case .batteria: L("Batteria"); case .elettronica: L("Batteria elettronica"); case .pianoforte: L("Pianoforte"); case .coda: L("Pianoforte a coda"); case .tastiera: L("Tastiera"); case .chitarra: L("Chitarra"); case .combo: L("Ampli da chitarra") } }
    var icon: String { switch self { case .letto, .lettoDoppio: "bed.double"; case .scrivania, .tavolo: "table.furniture"; case .armadio, .comodino: "cabinet"; case .mobileTV: "rectangle.split.3x1"; case .divano: "sofa"; case .poltrona: "chair.lounge"; case .libreria: "books.vertical"; case .tv: "tv"; case .pianta: "leaf"; case .tappeto: "rectangle"; case .quadro: "photo.artframe"; case .lampada: "lamp.ceiling"; case .sedia: "chair"; case .pouf: "square.fill"; case .stufa: "flame"; case .rack: "hifispeaker.and.appletv"; case .termosifone: "heater.vertical"; case .specchio: "oval.portrait"; case .mensola: "minus.rectangle"; case .camino: "fireplace"; case .piantana: "lamp.floor"; case .applique: "light.recessed"; case .scala: "stairs"; case .batteria, .elettronica: "music.quarternote.3"; case .pianoforte, .coda, .tastiera: "pianokeys"; case .chitarra: "guitars"; case .combo: "amplifier" } }
    /// Larghezza, profondità, altezza di partenza in metri.
    var size: (w: Double, d: Double, h: Double) { switch self { case .letto: (1, 2, 0.5); case .lettoDoppio: (1.7, 2.05, 0.5); case .scrivania: (1.3, 0.65, 0.74); case .armadio: (1.2, 0.6, 2.1); case .divano: (1.9, 0.9, 0.75); case .libreria: (0.9, 0.32, 1.9); case .mobileTV: (1.5, 0.42, 0.45); case .tappeto: (2, 1.4, 0.02); case .poltrona: (0.8, 0.85, 0.8); case .comodino: (0.45, 0.4, 0.5); case .tavolo: (1.4, 0.8, 0.75); case .tv: (1.23, 0.06, 0.71); case .pianta: (0.45, 0.45, 1.3); case .quadro: (0.9, 0.035, 0.65); case .lampada: (0.42, 0.42, 0.7); case .sedia: (0.46, 0.52, 0.88); case .pouf: (0.8, 0.6, 0.42); case .stufa: (0.5, 0.5, 2.7); case .rack: (0.6, 0.44, 0.838); case .termosifone: (0.8, 0.1, 0.6); case .specchio: (0.7, 0.03, 1.2); case .mensola: (0.9, 0.24, 0.04); case .camino: (1.2, 0.45, 1.15); case .piantana: (0.4, 0.4, 1.6); case .applique: (0.14, 0.13, 0.26); case .scala: (2.6, 0.85, 2.6); case .batteria: (1.7, 1.5, 1.25); case .elettronica: (1.2, 1.0, 1.15); case .pianoforte: (1.5, 0.6, 1.2); case .coda: (1.5, 1.7, 1.0); case .tastiera: (1.3, 0.35, 0.9); case .chitarra: (0.42, 0.36, 1.1); case .combo: (0.6, 0.28, 0.5) } }
    /// Attaccato al muro: scorre solo lungo la parete.
    var hung: Bool { switch self { case .tv, .quadro, .termosifone, .specchio, .mensola, .applique: true; default: false } }
    /// Non occupa posto a terra e non cambia il suono.
    var airy: Bool { switch self { case .quadro, .lampada, .specchio, .applique: true; default: false } }
    /// Grande e rigido: cambia i bassi.
    var solid: Bool { self == .armadio || self == .libreria || self == .mobileTV || self == .camino || self == .pianoforte || self == .coda }
    /// Quasi tutta aria: il suono ci passa in mezzo.
    var sparse: Bool { switch self { case .pianta, .batteria, .elettronica, .tastiera, .chitarra: true; default: false } }
    /// Ci si può appoggiare una cassa sopra.
    var flat: Bool { switch self { case .libreria, .armadio, .mobileTV, .comodino, .scrivania, .tavolo, .mensola, .camino: true; default: false } }
    /// Sotto è vuoto.
    var hollow: Bool { self == .scrivania || self == .tavolo }
    var painted: Bool { self != .pianta && self != .tv }
}
/// Quello che metti nel rack, un ripiano alla volta.
enum Gear: String, Codable, CaseIterable, Identifiable {
    case vuoto, giradischi, cd, ampli, vinili, pre, finale, phono, dac, streamer, tuner, cassette, bobine, eq, spettro, vu, cuffie, corrente, compact, nastri, minidisc, video, server, lavadischi, supporto, orologio, lume, piantina, mostra, gemello
    var id: String { rawValue }
    var name: String { switch self { case .vuoto: L("Niente"); case .giradischi: L("Giradischi"); case .cd: L("Lettore CD"); case .ampli: L("Amplificatore"); case .vinili: L("Vinili"); case .pre: L("Preamplificatore"); case .finale: L("Finale di potenza"); case .gemello: L("Secondo ampli"); case .phono: L("Pre phono"); case .dac: L("DAC"); case .streamer: L("Lettore di rete"); case .tuner: L("Radio FM"); case .cassette: L("Piastra a cassette"); case .bobine: L("Registratore a bobine"); case .eq: L("Equalizzatore"); case .spettro: L("Analizzatore di spettro"); case .vu: L("Indicatori a lancetta"); case .cuffie: L("Ampli per cuffie"); case .corrente: L("Multipresa filtrata"); case .compact: L("CD"); case .nastri: L("Cassette"); case .minidisc: L("MiniDisc"); case .video: L("Lettore Blu-ray"); case .server: L("Server musicale"); case .lavadischi: L("Lavadischi"); case .supporto: L("Cuffie sul supporto"); case .orologio: L("Orologio a tubi"); case .lume: L("Lampada"); case .piantina: L("Piantina"); case .mostra: L("Copertina in mostra") } }
    static let start: [Gear] = [.vuoto, .ampli, .vuoto, .vuoto]
}
/// Mobile con le sue misure. `z` è la distanza da terra, `low` l'altezza del vano in basso della libreria.
struct Furniture: Codable, Equatable, Identifiable {
    var id = UUID(); var kind: FurnitureKind; var x: Double; var y: Double; var turns = 0
    var w = 0.0, d = 0.0, h = 0.0, z = 0.0, shelves = 5, low = 0.0
    var color: UInt32?
    /// Banco da regia: il piano è inclinato e manda il rimbalzo sopra la testa. Fa comunque ombra a quello del pavimento.
    var raked: Bool?
    /// Tappeto, tavolo o specchio tondo.
    var round: Bool?
    var gear: [Gear]?
    /// Il colore degli apparecchi, se non è il loro.
    var tones: [String: Int]?
    /// Cosa c'è nella cornice: "foto:" e il file sul telefono, "disco" per quello in ascolto, "disco:" e quale. Vuoto: un disegno.
    var face: String?
    /// Che rack è. Vuoto: quello di sempre, a quattro piani.
    var cabinet: Cabinet?
    /// I posti di un mobile rifatto su misura che fa da rack: quote e larghezze sono già le sue.
    var spots: [Slot]?
    /// Modellato apposta dalle foto: il nome del pezzo. Se un pezzo unico vale per piu' mobili (una parete attrezzata), uno solo si disegna e gli altri, `quiet`, contano per il suono e le ombre.
    var made: String?; var quiet: Bool?
    /// Spessore del morbido in millimetri, e se è rivestito di pelle.
    var thick: Double?; var hide: Bool?
    /// Quanto è piena la libreria, da 0 a 1. Vuoto: piena.
    var fill: Double?
    /// Ripiani del rack pieni come li hai scelti tu.
    var racks: [Gear] { guard kind == .rack else { return [] }; let g = gear ?? Gear.start; return slots.indices.map { g.indices.contains($0) ? g[$0] : .vuoto } }
    init(id: UUID = UUID(), kind: FurnitureKind, x: Double, y: Double, turns: Int = 0) { self.id = id; self.kind = kind; self.x = x; self.y = y; self.turns = turns; let s = kind.size; w = s.w; d = s.d; h = s.h; z = kind == .tv ? 0.95 : kind == .quadro ? 1.3 : kind == .lampada ? 2 : kind == .termosifone ? 0.12 : kind == .specchio ? 0.75 : kind == .mensola ? 1.2 : kind == .applique ? 1.65 : 0 }
    init(from c: Decoder) throws {
        let k = try c.container(keyedBy: CodingKeys.self); self.init(id: try k.decode(UUID.self, forKey: .id), kind: try k.decode(FurnitureKind.self, forKey: .kind), x: try k.decode(Double.self, forKey: .x), y: try k.decode(Double.self, forKey: .y), turns: try k.decodeIfPresent(Int.self, forKey: .turns) ?? 0)
        cabinet = (try? k.decodeIfPresent(Cabinet.self, forKey: .cabinet)) ?? nil; w = try k.decodeIfPresent(Double.self, forKey: .w) ?? w; d = try k.decodeIfPresent(Double.self, forKey: .d) ?? d; h = try k.decodeIfPresent(Double.self, forKey: .h) ?? h; z = try k.decodeIfPresent(Double.self, forKey: .z) ?? z; shelves = try k.decodeIfPresent(Int.self, forKey: .shelves) ?? shelves; low = try k.decodeIfPresent(Double.self, forKey: .low) ?? low; color = try k.decodeIfPresent(UInt32.self, forKey: .color); thick = try k.decodeIfPresent(Double.self, forKey: .thick); fill = try k.decodeIfPresent(Double.self, forKey: .fill); hide = try k.decodeIfPresent(Bool.self, forKey: .hide); gear = try k.decodeIfPresent([String].self, forKey: .gear)?.map { Gear(rawValue: $0) ?? .vuoto }; tones = try k.decodeIfPresent([String: Int].self, forKey: .tones); round = try k.decodeIfPresent(Bool.self, forKey: .round); made = try k.decodeIfPresent(String.self, forKey: .made); quiet = try k.decodeIfPresent(Bool.self, forKey: .quiet); spots = (try? k.decodeIfPresent([Slot].self, forKey: .spots)) ?? nil
    }
    /// Vani della libreria dal basso: quota del ripiano e spazio libero sopra.
    var bays: [(y: Double, free: Double)] {
        guard kind == .libreria else { return [] }; let t = 0.022, base = 0.04, top: Double = h - t, n = max(1, shelves); var o: [(y: Double, free: Double)] = []
        if low > 0, n > 1 {
            let l: Double = min(low, top - base - t), rest: Double = (top - base - t - l) / Double(n - 1); o.append((z + base, l))
            for i in 0..<(n - 1) { let y: Double = z + base + l + t + Double(i) * rest; o.append((y, max(0.01, rest - t))) }
            return o
        }
        let s: Double = (top - base + t) / Double(n); for i in 0..<n { let y: Double = z + base + Double(i) * s; o.append((y, s - t)) }
        return o
    }
}
/// Dove poggia una cassa: ripiano 0, 1, 2… della libreria, -1 sopra, -2 sotto.
struct Rest: Codable, Equatable { var on: UUID; var level: Int }
/// Tenda davanti a una finestra: conta quanto è pesante e se è chiusa.
enum Curtain: String, Codable, CaseIterable, Identifiable {
    case leggera, media, pesante
    var id: String { rawValue }
    var name: String { switch self { case .leggera: L("Leggera"); case .media: L("Media"); case .pesante: L("Pesante") } }
}
/// Pannello orizzontale appeso sotto il soffitto.
struct Cloud: Codable, Equatable, Identifiable { var id = UUID(); var x: Double; var y: Double; var turned = false; static let size = (w: 1.2, d: 0.6, h: 0.05, gap: 0.1); var half: (Double, Double) { turned ? (0.3, 0.6) : (0.6, 0.3) } }
/// Un pezzo di soffitto più basso, con la sua pianta e il suo colore.
struct Drop: Codable, Equatable { var poly: [Pt]; var z: Double; var color: UInt32? }
/// Porta o finestra. `s` è il centro lungo la parete.
struct Opening: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable { case porta, finestra, varco; var id: String { rawValue }; var name: String { self == .varco ? L("Passaggio") : Ld(rawValue.capitalized) } }
    var id = UUID(); var kind = Kind.porta; var wall = 0; var s = 0.6; var w = 0.8; var h = 2.1; var z = 0.0; var open = false
    var curtain: Curtain?; var drawn: Bool?; var cloth: UInt32?
    /// Di quanto il vetro o la porta sta più indietro del muro, in metri.
    var deep: Double?
    /// Anta e tenda sono già in un pezzo ricostruito: qui si disegna solo il buco nel muro.
    var quiet: Bool?
    var closed: Bool { get { drawn ?? true } set { drawn = newValue } }
    var name: String { kind.name + (open && kind != .varco ? L(" aperta") : "") }
    var alpha: Double { open || kind == .varco ? 0.99 : kind == .porta ? 0.15 : min(0.35, 0.2 + (closed ? curtain.map { $0 == .pesante ? 0.1 : $0 == .media ? 0.05 : 0.03 } ?? 0 : 0)) }
}

/// Trattamento acustico appeso ai muri o messo negli angoli.
enum PanelKind: String, Codable, CaseIterable, Identifiable {
    case sottile, spesso, profondo, doghe, diffusore, trappola, tubo, accordato
    var id: String { rawValue }
    /// Sta in un angolo, da terra in su, e tocca due pareti.
    var corner: Bool { self == .trappola || self == .tubo }
    /// Lana o schiuma: quanto assorbe dipende solo dallo spessore.
    var wool: Bool { switch self { case .sottile, .spesso, .profondo, .trappola, .tubo: true; default: false } }
    var name: String { switch self { case .sottile: L("Pannello 5 cm"); case .spesso: L("Pannello 10 cm"); case .profondo: L("Bass trap piatta"); case .doghe: L("Doghe di legno"); case .diffusore: L("Diffusore"); case .trappola: L("Trappola d'angolo"); case .tubo: L("Bass trap a colonna"); case .accordato: L("Pannello accordato") } }
    var info: String { switch self {
        case .sottile: L("Toglie il rimbombo di voce e acuti"); case .spesso: L("Voce, acuti e un po' di medio-bassi"); case .profondo: L("Lana da 20 cm: sulla parete dietro di te arriva fino ai bassi")
        case .doghe: L("Listelli su feltro: calma le voci e si vede bene, sui bassi non fa niente"); case .diffusore: L("Non assorbe: rompe il rimbalzo in tanti pezzi e la stanza resta viva")
        case .trappola: L("Lana da 35 cm nell'angolo, per i bassi"); case .tubo: L("Cilindro di lana nell'angolo, si sposta senza forare i muri"); case .accordato: L("Cassa con membrana, tagliata su una risonanza") } }
    /// Larghezza, altezza e spessore di partenza, in metri.
    var size: (w: Double, h: Double, d: Double) { switch self { case .sottile: (0.6, 1.2, 0.05); case .spesso: (0.6, 1.2, 0.1); case .profondo: (0.6, 1.2, 0.2); case .doghe: (0.6, 2.4, 0.03); case .diffusore: (0.6, 1.2, 0.14); case .trappola: (0.5, 2.4, 0.35); case .tubo: (0.4, 1.8, 0.4); case .accordato: (0.6, 1.2, 0.15) } }
    /// Fin dove si può cambiare misura.
    var widths: ClosedRange<Double> { switch self { case .trappola: 0.25...0.9; case .tubo: 0.25...0.6; default: 0.3...2.4 } }
    var heights: ClosedRange<Double> { corner ? 0.6...3 : 0.3...2.8 }
    var depths: ClosedRange<Double>? { switch self { case .sottile, .spesso, .profondo: 0.03...0.4; case .diffusore: 0.07...0.3; case .accordato: 0.08...0.3; default: nil } }
}
/// Lana minerale contro un muro rigido: formule di Miki, resistenza al flusso 10 kPa·s/m², suono che arriva da tutte le direzioni.
enum Wool {
    static func alpha(_ f: Double, _ d: Double, gap: Double = 0, flow: Double = 10000) -> Double {
        let x: Double = f / min(50000, max(2000, flow)), a: Double = pow(x, -0.632), b: Double = pow(x, -0.618), z = Cx(1 + 0.070 * a, -0.107 * a), w: Double = 2 * Double.pi * f / 343 * d, k = Cx(w * (1 + 0.109 * b), -w * 0.160 * b)
        // cotangente di un numero complesso
        let s2: Double = sin(2 * k.re), h2: Double = sinh(2 * k.im), q: Double = cosh(2 * k.im) - cos(2 * k.re), cot = Cx(s2 / q, -h2 / q); var zs = Cx(0, -1) * z * cot, o = 0.0
        // Staccato dal muro: dietro la lana c'è aria, che la fa lavorare più in basso.
        if gap > 0.001 { let air = Cx(0, -1 / tan(max(1e-6, 2 * Double.pi * f / 343 * gap))), t = Cx(1) / cot, j = Cx(0, 1); zs = z * (air + j * z * t) / (z + j * air * t) }
        for i in 0..<24 { let t: Double = (Double(i) + 0.5) / 24 * Double.pi / 2, c: Double = cos(t), r = (zs * c + Cx(-1)) / (zs * c + Cx(1)); o += (1 - r.abs * r.abs) * sin(2 * t) }
        return o * Double.pi / 48
    }
}
/// `s` è la distanza del centro dall'inizio della parete; quelli d'angolo occupano l'angolo d'inizio.
struct AcousticPanel: Codable, Equatable, Identifiable {
    var id = UUID(); var kind: PanelKind; var wall: Int; var s = 0.0; var z = 1.1
    /// Misure cambiate da te; vuote valgono quelle di partenza. `hz` è la nota di quello accordato.
    var w: Double?; var h: Double?; var d: Double?; var hz: Double?
    /// Aria tra il pannello e il muro, in metri.
    var gap: Double?
    /// Solo per il calcolo: assorbimento imposto in una banda.
    var force: Double?
    var resistivity: Double?
    var testedBands: [Double]?
    var testMount: String?
    /// Il pannello preciso, da materiali.txt.
    var stuff: String?
    var size: (w: Double, h: Double, d: Double) { let k = kind.size, W = w ?? k.w; return (W, h ?? k.h, kind == .trappola ? W * 0.7 : kind == .tubo ? W : d ?? k.d) }
    /// Nell'angolo la lana è profonda in mezzo e sottile ai lati: conta quella media.
    var depth: Double { switch kind { case .trappola: size.d * 0.57; case .tubo: size.w * 0.6; default: size.d } }
    /// Larghezza per altezza, come la dici al falegname, più lo stacco dal muro.
    var measure: String { let c = { (x: Double) in Int((x * 100).rounded()) }; return "\(c(size.w)) × \(c(size.h)) cm" + ((gap ?? 0) > 0.004 ? L(", a \(c(gap ?? 0)) cm dal muro") : "") }
    var name: String { kind == .sottile || kind == .spesso ? L("Pannello \(Int((size.d * 100).rounded())) cm") : kind.name }
    func alpha(_ f: Double) -> Double {
        if testedBands == nil, let v = made { return f < 100 ? v.low : v.bands[Bands.hz.indices.min { abs(log(Bands.hz[$0] / f)) < abs(log(Bands.hz[$1] / f)) } ?? 2] }
        if let v = testedBands, v.count == Bands.hz.count, v.allSatisfy({ $0.isFinite && $0 >= 0 && $0 <= 1 }),
           let i = Bands.hz.firstIndex(where: { abs($0 - f) < 0.01 }) { return v[i] }
        switch kind {
        case .doghe: return f < 125 ? 0.03 : min(0.8, 0.03 + 0.38 * log2(f / 125))
        case .diffusore: return f < 250 ? 0.03 : 0.2
        case .accordato: let q: Double = log2(f / (hz ?? 60)) / 0.45; return 0.10 + 0.62 * exp(-q * q)
        default: return Wool.alpha(f, depth, gap: kind.corner ? 0 : gap ?? 0, flow: resistivity ?? 10000)
        }
    }
    /// Media tra 40 e 80 Hz e valore a 500 Hz. Un pannello piccolo assorbe più della sua superficie, per via dei bordi.
    var made: Stuff? { stuff.flatMap { Stuffs.table[$0] } }
    var low: Double { force ?? made?.low ?? [40.0, 50, 63, 80].map(alpha).reduce(0, +) / 4 }
    var mid: Double { testedBands != nil ? alpha(500) : kind == .accordato ? 0.15 : kind.wool ? min(1, alpha(500) * 1.7) : alpha(500) }
    /// Quanto smorza un rimbalzo verso di te: il diffusore non assorbe ma lo sparpaglia.
    var hush: Double { kind == .diffusore ? 0.72 : mid }
}

struct Room: Codable, Equatable {
    var poly = [Pt(x: 0, y: 0), Pt(x: 4, y: 0), Pt(x: 4, y: 3), Pt(x: 0, y: 3)]
    var ceiling = Ceiling()
    var walls: [Mat] = [.muro, .muro, .muro, .muro]
    /// I materiali precisi, per chi li dice: superficie e riga di materiali.txt.
    var made: [String: String]?
    var floor = Mat.parquet
    var top = Mat.muro
    var furniture = [Furniture(kind: .lettoDoppio, x: 2.96, y: 2.1, turns: 1), Furniture(kind: .mobileTV, x: 1.5, y: 0.28)]

    var panels: [AcousticPanel] = []
    var openings: [Opening] = []
    var clouds: [Cloud] = []
    /// Dove il soffitto è ribassato.
    var drops: [Drop]?
    /// Colori scelti da te, al posto di quello del materiale.
    var wallColor: UInt32?
    /// Una parete di colore diverso dalle altre: numero della parete e colore.
    var tints: [Int: UInt32]?
    func paint(_ i: Int) -> UInt32? { tints?[i] ?? wallColor }
    var floorColor: UInt32?
    /// Quanto assorbono i muri veri rispetto al manuale. Lo decide la misura.
    var damp = 1.0
    /// Metri quadri di assorbimento in più (o in meno) trovati dalla misura, sulle sei bande: libri, vestiti e tutto quello che nel disegno non c'è.
    var extra: [Double]?
    var airCelsius: Double?
    var listeners: Int?
    var soundSpeed: Double {
        guard let t = airCelsius, t.isFinite else { return 343 }
        return 331.3 + 0.606 * min(40, max(0, t))
    }
    var occupants: Int { min(20, max(0, listeners ?? 1)) }
    /// Sai già di che cosa sono i muri: l'hai detto tu o l'ha detto la misura.
    var knock: Bool?

    var bounds: (x0: Double, y0: Double, x1: Double, y1: Double) {
        let xs = poly.map(\.x), ys = poly.map(\.y); return (xs.min() ?? 0, ys.min() ?? 0, xs.max() ?? 1, ys.max() ?? 1)
    }
    func contains(_ x: Double, _ y: Double) -> Bool { Room.holds(poly, x, y) }
    static func holds(_ poly: [Pt], _ x: Double, _ y: Double) -> Bool {
        var r = false; var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > y) != (b.y > y), x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x { r.toggle() }
            j = i
        }
        return r
    }
    func height(_ x: Double, _ y: Double) -> Double { lowered(x, y).map { min($0, vault(x, y)) } ?? vault(x, y) }
    /// La quota del ribassamento sopra questo punto, se c'è.
    func lowered(_ x: Double, _ y: Double) -> Double? { drops?.filter { Room.holds($0.poly, x, y) }.map(\.z).min() }
    private func vault(_ x: Double, _ y: Double) -> Double {
        let c = ceiling, b = bounds
        if c.kind == .flat { return c.high }
        // Alto sopra i monitor, scende verso chi ascolta e poi resta basso: le regie degli anni 70.
        if c.kind == .press { let u = min(1, (y - b.y0) / max(0.01, b.y1 - b.y0) / 0.66); return c.high + (c.low - c.high) * max(0, u) }
        let t = c.alongX ? (x - b.x0) / max(0.01, b.x1 - b.x0) : (y - b.y0) / max(0.01, b.y1 - b.y0)
        return c.kind == .slope ? c.low + (c.high - c.low) * t : c.low + (c.high - c.low) * (1 - abs(2 * t - 1))
    }
    /// Le falde del soffitto come piani z = x·gx + y·gy + z0.
    var slopes: [SIMD3<Double>] {
        let c = ceiling, b = bounds, W = max(0.01, b.x1 - b.x0), D = max(0.01, b.y1 - b.y0)
        func plane(_ z0: Double, _ z1: Double, _ t0: Double, _ t1: Double) -> SIMD3<Double> { let g = (z1 - z0) / (t1 - t0); return c.alongX ? SIMD3(g / W, 0, z0 - g * t0 - g / W * b.x0) : SIMD3(0, g / D, z0 - g * t0 - g / D * b.y0) }
        switch c.kind {
        case .flat: return [SIMD3(0, 0, c.high)]
        case .slope: return [plane(c.low, c.high, 0, 1)]
        case .gable: return [plane(c.low, c.high, 0, 0.5), plane(c.high, c.low, 0.5, 1)]
        case .press: let g = (c.low - c.high) / 0.66 / D; return [SIMD3(0, g, c.high - g * b.y0), SIMD3(0, 0, c.low)]
        }
    }
    func slope(at x: Double, _ y: Double) -> Int {
        let b = bounds, u = (x - b.x0) / max(0.01, b.x1 - b.x0), v = (y - b.y0) / max(0.01, b.y1 - b.y0)
        switch ceiling.kind { case .flat, .slope: return 0; case .gable: return (ceiling.alongX ? u : v) < 0.5 ? 0 : 1; case .press: return v < 0.66 ? 0 : 1 }
    }
    func next(_ i: Int) -> Int { (i + 1) % poly.count }
    func length(_ i: Int) -> Double { let a = poly[i], b = poly[next(i)]; return hypot(b.x - a.x, b.y - a.y) }
    /// La pianta non deve incrociarsi né sparire.
    static func valid(_ p: [Pt]) -> Bool {
        let n = p.count; guard n >= 3 else { return false }
        func side(_ a: Pt, _ b: Pt, _ c: Pt) -> Double { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        var area = 0.0
        for i in 0..<n { let q = p[(i + 1) % n]; area += p[i].x * q.y - q.x * p[i].y; if hypot(q.x - p[i].x, q.y - p[i].y) < 0.15 { return false } }
        if abs(area) / 2 < 1.5 { return false }
        for i in 0..<n { for j in (i + 1)..<max(i + 1, n) where j != i + 1 && !(i == 0 && j == n - 1) {
            let a = p[i], b = p[(i + 1) % n], c = p[j], d = p[(j + 1) % n]
            if side(a, b, c) * side(a, b, d) < 0, side(c, d, a) * side(c, d, b) < 0 { return false }
        } }
        return true
    }
}
enum RoomShape: String, CaseIterable, Identifiable {
    case rettangolo, elle, ti, trapezio, taglio
    var id: String { rawValue }
    var name: String { switch self { case .rettangolo: L("Rettangolo"); case .elle: L("A L"); case .ti: L("A T"); case .trapezio: L("Trapezio"); case .taglio: L("Angolo tagliato") } }
    func points(_ a: Double, _ b: Double) -> [Pt] {
        let r: [(Double, Double)]
        switch self {
        case .rettangolo: r = [(0, 0), (1, 0), (1, 1), (0, 1)]
        case .elle: r = [(0, 0), (1, 0), (1, 0.55), (0.55, 0.55), (0.55, 1), (0, 1)]
        case .ti: r = [(0, 0), (1, 0), (1, 0.5), (0.72, 0.5), (0.72, 1), (0.28, 1), (0.28, 0.5), (0, 0.5)]
        case .trapezio: r = [(0, 0), (1, 0), (0.8, 1), (0, 1)]
        case .taglio: r = [(0, 0), (1, 0), (1, 0.7), (0.75, 1), (0, 1)]
        }
        return r.map { Pt(x: $0.0 * a, y: $0.1 * b) }
    }
}

struct Cone: Codable, Equatable, Hashable {
    enum Kind: String, Codable { case dome, horn, ribbon, coax, panel, guide }
    var mm: Double; var y: Double
    /// Da sinistra a destra, 0.5 al centro. `kind` vuoto: cupola se è piccolo, cono se è grande.
    var x: Double? = nil; var kind: Kind? = nil
    /// Diametro della piastra o della conca intorno al tweeter, in mm.
    var plate: Double? = nil
}
struct SpeakerModel: Codable, Equatable, Hashable, Identifiable {
    var brand: String; var name: String; var h: Double; var w: Double; var d: Double; var f3: Double; var order = 2; var cones: [Cone]
    /// s scaffale, f pavimento, m monitor, c centrale, u sub.
    var form: String? = nil
    /// Come è fatta: `f=` frontale, `c=` mobile, `g=` griglia, `s=` forma, `b=` sbocco reflex davanti (tondo, due, fessura), più `guance` e `piede`.
    var look: String? = nil
    /// Misure controllate su una scheda tecnica.
    var seen: Bool? = nil
    /// Sensibilità e impedenza, solo quando due fonti concordano.
    var db: Double? = nil; var ohm: Double? = nil
    /// Il limite in basso è quello a -3 dB in camera anecoica, dichiarato dal produttore (nel file ha un = davanti).
    var sure: Bool? = nil
    /// Il limite in basso dichiarato di solito è già 6 dB sotto il resto, non 3: confrontando 117 casse misurate cade circa il 18% più in alto. KEF dichiara quello vero.
    var knee: Double { f3 * (sure != true && order == 4 && ["s", "f", "m"].contains(form ?? "") && !["", "KEF", "Generica"].contains(brand) ? 1.18 : 1) }
    var id: String { brand + name }
    var full: String { brand.isEmpty ? name : brand + " " + name }
    /// Come si legge a schermo: marche e modelli veri restano uguali, i nomi generici seguono la lingua.
    var label: String { brand.isEmpty ? Ld(name) : Ld(brand) + " " + Ld(name) }
}
enum Finish: String, Codable, CaseIterable, Identifiable { case nero, bianco, legno; var id: String { rawValue }; var name: String { Ld(rawValue.capitalized) } }

struct Woofer: Codable, Equatable { var name = "Eminence LAB 12"; var fs = 22.0; var qts = 0.38; var qes = 0.39; var vas = 125.2; var re = 4.29; var sd = 506.7; var xmax = 13.0; var pe = 400.0
    /// Più coni uguali visti come uno solo. Due o tre in parallelo, quattro a coppie: così il carico resta quello di uno.
    func times(_ n: Int) -> Woofer { guard n > 1 else { return self }; var w = self; let k = Double(n); w.sd *= k; w.vas *= k; w.pe *= k; w.re = n == 4 ? re : re / k; return w }
}
enum BoxKind: String, Codable, CaseIterable, Identifiable {
    case chiusa, reflex, passabanda, labirinto, tromba
    var id: String { rawValue }
    var name: String { Ld(rawValue.capitalized) }
    var info: String { switch self { case .chiusa: L("Semplice e precisa. Scende piano, sbagliare è difficile."); case .reflex: L("Un tubo la fa suonare più forte in basso. Sotto l'accordo serve un filtro."); case .passabanda: L("L'altoparlante è nascosto, suona solo il tubo. Forte in una banda stretta."); case .labirinto: L("Un condotto lungo piegato dentro la cassa rinforza le note più basse. Grande, ma scende senza soffiare."); case .tromba: L("La più forte di tutte, ma enorme se deve scendere.") } }
}
/// Cosa c'è sul retro.
enum Back: String, Codable, CaseIterable, Identifiable {
    case vaschetta, piastra, passante
    var id: String { rawValue }
    var name: String { switch self { case .vaschetta: L("Vaschetta coi morsetti"); case .piastra: L("Ampli a piastra"); case .passante: L("Cavo passante") } }
    var info: String { switch self { case .vaschetta: L("Due morsetti e un cavo dall'ampli esterno. Semplice e a tenuta."); case .piastra: L("Ampli dentro la cassa, spesso già col DSP. Chiudilo in uno scomparto suo: l'aria del cono lo farebbe vibrare."); case .passante: L("Un pressacavo e basta. Per l'auto o per prove.") } }
    /// Foro in cm e litri che porta via.
    var cut: (w: Double, h: Double) { switch self { case .vaschetta: (7.5, 7.5); case .piastra: (23, 23); case .passante: (1.2, 1.2) } }
    var litres: Double { switch self { case .vaschetta: 0.2; case .piastra: 4; case .passante: 0 } }
    var round: Bool { self != .piastra }
}
/// Come si uniscono rinforzi e fianchi.
enum Joint: String, Codable, CaseIterable, Identifiable {
    case liscia, fresata
    var id: String { rawValue }
    var name: String { self == .liscia ? L("Appoggiati") : L("In fresata") }
}
struct Box: Codable, Equatable {
    var kind = BoxKind.chiusa
    /// Passabanda: parte del volume dietro il cono. Tromba: gola e bocca in cm², lunghezza in metri.
    var rear = 0.5; var throat = 350.0; var mouth = 2500.0; var horn = 2.2
    var wood = Wood.betulla; var braces = 1; var ports = 1
    /// Tubo tondo svasato oppure feritoia larga quanto la cassa, alta `slot` cm.
    var slotted = false; var slot = 3.0
    var back = Back.vaschetta; var joint = Joint.fresata
    /// Svasatura per il bordo del cono, in cm. Misure dell'altoparlante in mm, 0 se la scheda non le dà.
    var sink = 0.6; var hole = 0.0; var rim = 0.0; var depth = 0.0
    /// Fin dove farlo scendere col DSP. 0 = spento.
    var reach = 0.0
    /// Quanti woofer uguali sul frontale. Passabanda e tromba ne hanno sempre uno.
    var woofers: Int?
    /// Labirinto: quante volte il condotto passa su e giù dietro l'altoparlante.
    var folds: Int?
    /// Foro e piastra del tweeter in mm, dalla scheda. Vuoti: le misure più comuni.
    var tweeterHole: Double?, tweeterRim: Double?
    /// Le stesse in cm. La piastra copre sempre il foro.
    var dome: (hole: Double, rim: Double) { let r = tweeterRim.map { $0 / 10 } ?? 10.4, h = tweeterHole.map { $0 / 10 } ?? min(7.2, r - 1.6); return (min(h, r - 0.6), r) }
    var channels: Int { max(2, min(6, folds ?? 3)) }
    /// Il condotto piegato: profondità di un canale (cm), sezione (cm²), lunghezza al centro (m) e nota che rinforza.
    var maze: (deep: Double, area: Double, long: Double, note: Double) {
        let n = Double(channels), a: Double = max(1, (d - (n + 1) * t) / n), s: Double = max(1, w - 2 * t) * a, run: Double = n * (h - 2 * t) + (n - 1) * t, l: Double = max(0.1, run / 100), r: Double = (s / 1e4 / Double.pi).squareRoot(), note: Double = 343 / (4 * (l + 0.85 * r)); return (a, s, l, note)
    }
    /// La nota di accordo, qualunque sia il tipo.
    var tune: Double { kind == .labirinto ? maze.note : fb }
    var ribs: Int { kind == .labirinto ? 0 : braces }
    var single: Bool { kind == .passabanda || kind == .tromba || kind == .labirinto }
    var count: Int { single ? 1 : max(1, min(4, woofers ?? 1)) }
    var reflex: Bool { kind == .reflex }; var w = 40.0; var h = 45.0; var d = 40.0; var t = 2.2; var loss = 5.0; var fb = 22.0; var port = 10.0; var watt = 200.0
    /// Volume vero: tolti altoparlante, rinforzi, retro e condotto a feritoia.
    var litres: Double { if kind == .labirinto { return max(1, maze.area * maze.long / 10) }; return max(1, max(0, (w - 2 * t) * (h - 2 * t) * (d - 2 * t) / 1000) - loss - back.litres) }
    /// Area totale dei condotti in cm².
    var mouthArea: Double { kind == .labirinto ? maze.area : slotted ? max(1, w - 2 * t) * slot : Double(ports) * .pi * port * port / 4 }
}
enum Slope: String, Codable, CaseIterable, Identifiable { case bw1, lr2, bw3, lr4; var id: String { rawValue }; var name: String { switch self { case .bw1: "6 dB"; case .lr2: "12 dB"; case .bw3: "18 dB"; case .lr4: "24 dB" } } }
struct SubFilter: Codable, Equatable { var on = true; var slope = Slope.lr4; var fc = 80.0; var gain = 0.0; var delay = 0.0; var invert = false }
/// Curva misurata di un altoparlante su un pannello grande: il file .frd dei produttori, frequenza e livello.
struct Trace: Codable, Equatable {
    var driver = ""; var f: [Double]; var db: [Double]
    /// Legge le colonne separate da spazi, tabulazioni, virgole o punti e virgola; salta titoli e commenti.
    init?(_ text: String, driver d: String) {
        var o: [(Double, Double)] = []
        for l in text.split(whereSeparator: \.isNewline) {
            let semi = l.contains(";"), p = l.split { $0 == " " || $0 == "\t" || $0 == ";" || (!semi && $0 == ",") }.map { semi ? $0.replacingOccurrences(of: ",", with: ".") : String($0) }
            guard p.count >= 2, let a = Double(p[0]), let b = Double(p[1]), a >= 5, a <= 60000, b.isFinite, abs(b) < 200 else { continue }; o.append((a, b))
        }
        o.sort { $0.0 < $1.0 }; var q: [(Double, Double)] = []; for x in o where x.0 > (q.last?.0 ?? 0) * 1.0001 { q.append(x) }
        guard q.count >= 12, let lo = q.first?.0, let hi = q.last?.0, hi > lo * 4 else { return nil }; driver = d
        // Bastano 48 punti per ottava: il resto è rumore e pesa nel progetto.
        f = []; db = []; var i = 0; while i < q.count { var s = 0.0, m = 0.0, n = 0.0; let end = q[i].0 * pow(2, 1.0 / 48); while i < q.count, q[i].0 < end || n == 0 { s += q[i].1; m += log(q[i].0); n += 1; i += 1 }; f.append(exp(m / n)); db.append(s / n) }
    }
    /// Livello a una frequenza; fuori dalla misura cala di 12 dB per ottava.
    func level(_ x: Double) -> Double {
        guard let a = f.first, let b = f.last else { return 0 }; if x <= a { return db[0] - 12 * log2(a / x) }; if x >= b { return db[db.count - 1] - 12 * log2(x / b) }
        var l = 0, h = f.count - 1; while h - l > 1 { let m = (l + h) / 2; if f[m] <= x { l = m } else { h = m } }; return db[l] + (db[h] - db[l]) * log(x / f[l]) / log(f[h] / f[l])
    }
    func mean(_ lo: Double, _ hi: Double) -> Double { let n = 24; return (0...n).map { level(lo * pow(hi / lo, Double($0) / Double(n))) }.reduce(0, +) / Double(n + 1) }
    /// Ampiezza e fase minima, quella che un altoparlante ha davvero, sulle frequenze chieste.
    static func minimum(_ g: [Double], at fs: [Double], level: (Double) -> Double) -> [Cx] {
        let n = 700, us = (0..<n).map { 5 * pow(400000, (Double($0) + 0.5) / Double(n)) }, ls = us.map { level($0) * log(10) / 20 }, du = log(400000) / Double(n)
        return zip(fs, g).map { x, d in let a: Double = d * log(10) / 20; var s = 0.0; for (u, l) in zip(us, ls) where abs(u / x - 1) > 0.012 { s += (l - a) * u / (u * u - x * x) * du }; let ph: Double = 2 * x / Double.pi * s, m: Double = pow(10, d / 20); return Cx(m * cos(ph), m * sin(ph)) }
    }
}
struct Passive: Codable, Equatable { var slope = Slope.lr2; var fc = 2500.0; var ohm = 8.0
    /// Di quanti dB rialzare i bassi che il mobile fa perdere; vuoto non compensa.
    var step: Double?
    /// Bobina (mH) e resistenza (ohm) in parallelo tra loro, in serie al woofer.
    func baffle(_ hz: Double) -> (mH: Double, ohm: Double)? { guard let d = step, d > 0 else { return nil }; let g: Double = pow(10, d / 20), r: Double = ohm * (g - 1); return (1000 * r / (2 * Double.pi * hz * g.squareRoot()), r) }
}
struct Band: Codable, Equatable, Hashable { var f: Double; var g: Double; var q: Double }

enum Wood: String, Codable, CaseIterable, Identifiable {
    case mdf, betulla, truciolare, osb, rovere
    var id: String { rawValue }
    var name: String { switch self { case .mdf: "MDF"; case .betulla: L("Multistrato di betulla"); case .truciolare: L("Truciolare"); case .osb: "OSB"; case .rovere: L("Rovere massello") } }
    /// Kg per metro cubo.
    var density: Double { switch self { case .mdf: 750; case .betulla: 680; case .truciolare: 650; case .osb: 620; case .rovere: 710 } }
    var info: String { switch self { case .mdf: L("Il più usato: sordo, preciso, economico. Teme l'acqua."); case .betulla: L("Leggero e rigidissimo, regge le viti. Costa di più."); case .truciolare: L("Economico, bordi fragili."); case .osb: L("Robusto ma ruvido, per prove e cantina."); case .rovere: L("Bello, ma si muove con l'umidità: meglio impiallacciare.") } }
}
struct Sub: Codable, Equatable { var x: Double; var y: Double; var turns = 0
    /// Girato da te: resta com'è. Altrimenti il woofer guarda sempre la stanza.
    var hand: Bool? }
struct Project: Codable, Equatable {
    var measurementSource: Data?
    var survey: RoomSurvey?
    var room = Room()
    var speaker: SpeakerModel = Catalog.base[0] { didSet { guard speaker.id != oldValue.id else { return }; if let v = speaker.db { sens = v }; if let o = speaker.ohm { amp.ohm = o < 5 ? 4 : o < 7 ? 6 : 8; if let m = amp.model { amp.watt = m.watt(amp.ohm) } } } }
    var speakerZ = 0.6
    var rests: [String: Rest] = [:]
    var speakerFinish: Finish = .nero
    var speakers = [Pt(x: 0.4, y: 0.35), Pt(x: 2.6, y: 0.35)]
    var subModel: SpeakerModel?
    var subFinish: Finish = .legno
    var subs = [Sub(x: 3.7, y: 0.35)]
    var ear = Pt(x: 1.5, y: 2.3)
    var earZ = 1.05
    var woofer = Woofer()
    var box = Box()
    var filter = SubFilter()
    var passive = Passive()
    /// Le curve misurate dal produttore, caricate da te. Valgono solo per l'altoparlante per cui le hai caricate.
    var lowTrace: Trace?; var highTrace: Trace?
    var eqOn = false
    var eq: [Band] = []
    /// Cassa principale costruita da te.
    var mainBox = Box(w: 21, h: 36, d: 28, t: 1.9, loss: 1.2, fb: 48, port: 5, watt: 50)
    var mainWoofer = Woofer(name: L("Woofer da 6,5 pollici"), fs: 45, qts: 0.38, qes: 0.42, vas: 25, re: 5.8, sd: 135, xmax: 5, pe: 60)
    var tweeter = L("Tweeter da 1 pollice")
    var lowCut = 18.0
    /// Limite basso delle casse rispetto a quello dichiarato. Lo decide la misura.
    var low = 1.0
    var stepSub = 0
    /// A che punto sei nel percorso di Costruisci.
    var phaseSub = 0, phaseMain = 0
    var sizeSub: Int?, sizeMain: Int?
    /// Domanda iniziale a cui sei arrivato. Vuoto quando hai finito.
    var ask: Int?
    /// L'ultima proposta accettata in Costruisci: se la cassa di adesso è diversa, l'hai cambiata tu.
    var madeSub: Made?, madeMain: Made?
    /// Le domande iniziali sono state riaperte su una stanza già pronta: chiudendole non si butta via niente.
    var redo: Bool?
    /// Mosse a cui hai risposto "Non posso", e i posti che il sub non può occupare.
    var cant: [String]?
    var cantSpots: [Pt]?
    /// Quanto sei disposto a cambiare la stanza (vedi `limits`) e cosa deve restare dov'è.
    var reach: Int?
    var still: [String]?
    /// Che tipo di casse stai costruendo e come sono girate quelle in stanza.
    var style: Style?
    var aim: Aim?
    var aimAngle: Double?
    /// Passi della guida già fatti o saltati.
    var done: [String] = []
    var car: Car?
    var stepMain = 0
    var format = Format.stereo
    var extras: [Extra] = []
    var amp = Amp()
    /// Senza centrale: le voci le fanno sinistra e destra.
    /// Casse incassate nella parete dietro, a filo e inclinate verso chi ascolta, come nelle regie.
    var flush: Bool?
    /// Impianto da studio tarato con un equalizzatore a terzi d'ottava su tutta la gamma.
    var tuned: Bool?
    var phantom = false
    var surround = Surround()
    var sens = 87.0
    var prices: [String: Double] = [:]
    /// Quello che resta da fare a mano nella stanza vera, dopo un consiglio.
    var plan: [Step] = []
    /// Il giradischi scelto e il suo colore.
    var deck: String?, deckHue: Int?
    /// La testina del giradischi: magnete mobile o bobina mobile. Vuoto: non detto.
    var head: Head?
    /// I modelli veri scelti per gli altri apparecchi: tipo e quale.
    var units: [String: String]?
    /// L'altro impianto: quello dei sogni quando guardi il tuo, il tuo quando guardi il sogno.
    var other: Impianto?, dreaming: Bool?
    var mood: Mood?
    /// Gli apparecchi che hai spento. Niente qui dentro: è tutto acceso.
    var off: [String]?
    /// Che cavi hai scelto, per ogni collegamento. L'asterisco vale per tutti gli altri.
    var cords: [String: Cord]?
    /// Una stanza pronta che stai solo visitando: uscendo si butta.
    var visit: Bool?
    /// Nella sfida: le casse non le hai ancora comprate, quindi non si vedono.
    var unsold: Bool?

    /// Le casse costruite, come modello da mettere nella stanza.
    var mainLook: SpeakerModel { let k = Project.grow(mainBox); return SpeakerModel(brand: "", name: L("Le tue casse"), h: mainBox.h * 10 * k, w: mainBox.w * 10 * k, d: mainBox.d * 10 * k, f3: max(15, Audio.f3(mainWoofer, mainBox).rounded()), order: mainBox.kind == .chiusa ? 2 : 4, cones: { let f = Build.front(mainBox, mainWoofer, main: true); return [Cone(mm: 25, y: f.tweeter / mainBox.h)] + Build.cones(mainBox, mainWoofer, main: true).reversed().map { Cone(mm: (mainWoofer.sd / .pi).squareRoot() * 22, y: $0 / mainBox.h) } }(), form: mainBox.h > 70 ? "f" : "s", look: "c=betulla") }
    /// La tromba ripiegata ingrandisce la cassa: il suo volume si aggiunge a quello della camera.
    static func grow(_ b: Box) -> Double { b.kind == .tromba ? cbrt((b.w * b.h * b.d / 1000 + Build.hornLitres(b) * 1.25) / (b.w * b.h * b.d / 1000)) : 1 }
    /// Il sub da disegnare: modello scelto o cassa progettata.
    var subLook: SpeakerModel {
        subModel ?? SpeakerModel(brand: "", name: L("La tua cassa"), h: box.h * 10 * Project.grow(box), w: box.w * 10 * Project.grow(box), d: box.d * 10 * Project.grow(box), f3: 0, cones: box.kind == .passabanda ? [] : Build.cones(box, woofer, main: false).map { Cone(mm: (woofer.sd / .pi).squareRoot() * 2 * 10 * 1.1, y: $0 / box.h) }, look: "c=betulla")
    }
}

/// Come sono girate le casse: dritte come il muro, verso chi ascolta, o con un angolo scelto da te.
enum Aim: String, Codable, CaseIterable, Identifiable {
    case dritte, verso, angolo
    var id: String { rawValue }
    var name: String { switch self { case .dritte: L("Dritte"); case .verso: L("Verso di te"); case .angolo: L("Angolo") } }
    var info: String { switch self { case .dritte: L("Scena più larga, voci meno a fuoco."); case .verso: L("Voci più a fuoco, il punto giusto è uno solo."); case .angolo: L("Una via di mezzo: di solito 10 o 20 gradi.") } }
}
enum Item: Hashable { case speaker(Int), sub(Int), extra(String), furniture(UUID), ear
    /// L'amplificatore: si guarda da vicino come una cassa, ma non si trascina.
    static let amp = Item.extra("ampli") }

extension Project {
    /// Verso dove guarda la cassa, in radianti. Zero è verso il basso della pianta, come per i mobili.
    func yaw(_ k: Int) -> Double {
        guard speakers.indices.contains(k) else { return 0 }; let s = speakers[k], to = atan2(ear.x - s.x, ear.y - s.y), f = front, flat = (atan2(-f.x, -f.y) / (.pi / 2)).rounded() * .pi / 2
        if flush == true { return flat } // incassata: sta dritta nella parete
        switch aim ?? .verso { case .verso: return to; case .dritte: return flat; case .angolo: let d = atan2(sin(to - flat), cos(to - flat)), a = (aimAngle ?? 15) * .pi / 180; return flat + (d < 0 ? -a : a) }
    }
    func position(_ i: Item) -> Pt? {
        switch i {
        case .ear: ear
        case .amp: ampBox?.p
        case .extra(let c): extras.first { $0.id == c }.map { Pt(x: $0.x, y: $0.y) }
        case .speaker(let n): speakers.indices.contains(n) ? speakers[n] : nil
        case .sub(let n): subs.indices.contains(n) ? Pt(x: subs[n].x, y: subs[n].y) : nil
        case .furniture(let id): room.furniture.first { $0.id == id }.map { Pt(x: $0.x, y: $0.y) }
        }
    }
    mutating func move(_ i: Item, to p: Pt) {
        switch i {
        case .ear: ear = p
        case .extra(let c): if let k = extras.firstIndex(where: { $0.id == c }) { extras[k].x = p.x; extras[k].y = p.y; extras[k].z = extraZ(extras[k]) }
        case .speaker(let n): if speakers.indices.contains(n) { speakers[n] = p }
        case .sub(let n): if subs.indices.contains(n) { subs[n].x = p.x; subs[n].y = p.y; faceSub(n) }
        case .furniture(let id):
            guard let k = room.furniture.firstIndex(where: { $0.id == id }) else { return }; let dx = p.x - room.furniture[k].x, dy = p.y - room.furniture[k].y; room.furniture[k].x = p.x; room.furniture[k].y = p.y
            // Un pezzo unico si sposta tutto insieme, con quello che ci sta sopra.
            if room.furniture[k].quiet != true { for m in mates(id) { if let q = position(.furniture(m)) { move(.furniture(m), to: Pt(x: q.x + dx, y: q.y + dy)) } } }
            for n in speakers.indices where rests["cassa\(n)"]?.on == id { speakers[n].x += dx; speakers[n].y += dy }
            for n in subs.indices where rests["sub\(n)"]?.on == id { subs[n].x += dx; subs[n].y += dy }
            for n in extras.indices where rests["altra-\(extras[n].id)"]?.on == id { extras[n].x += dx; extras[n].y += dy }
        }
    }
    /// Gli altri mobili dello stesso pezzo su misura.
    func mates(_ id: UUID) -> [UUID] { guard let f = room.furniture.first(where: { $0.id == id }), let m = f.made, !m.hasPrefix("sc_") else { return [] }; return room.furniture.filter { $0.made == m && $0.id != id }.map(\.id) }
    /// Fin dove arriva in alto, tutto il pezzo compreso.
    func top(_ f: Furniture) -> Double { mates(f.id).reduce(f.z + f.h) { t, m in max(t, room.furniture.first { $0.id == m }.map { $0.z + $0.h } ?? 0) } }
    /// Un quarto di giro: il pezzo su misura gira intero attorno al mobile principale.
    mutating func spin(_ id: UUID) {
        guard let k = room.furniture.firstIndex(where: { $0.id == id }) else { return }; let c = room.furniture[k]; room.furniture[k].turns = (c.turns + 1) % 4
        for m in mates(id) { if let n = room.furniture.firstIndex(where: { $0.id == m }) { let dx = room.furniture[n].x - c.x, dy = room.furniture[n].y - c.y; room.furniture[n].x = c.x - dy; room.furniture[n].y = c.y + dx; room.furniture[n].turns = (room.furniture[n].turns + 1) % 4 } }
    }
    mutating func drop(furniture id: UUID) { let m = Set(mates(id) + [id]); room.furniture.removeAll { m.contains($0.id) } }
    /// Metà ingombro in pianta.
    func half(_ i: Item) -> (Double, Double) {
        switch i {
        case .ear: return (0.12, 0.12)
        case .extra(let c): if let f = support(i) { let b = body(i); return f.turns % 2 == 1 ? (b.d / 2, b.w / 2) : (b.w / 2, b.d / 2) }; guard c == "c" else { return (0.11, 0.11) }; let s = centreSize, f = front; return abs(f.y) >= abs(f.x) ? (s.w / 2, s.d / 2) : (s.d / 2, s.w / 2)
        case .speaker(let n): if let f = support(i) { return f.turns % 2 == 1 ? (speaker.d / 2000, speaker.w / 2000) : (speaker.w / 2000, speaker.d / 2000) }; _ = n; if flush == true || speaker.form == "b" { let v = front; return abs(v.y) >= abs(v.x) ? (speaker.w / 2000, speaker.d / 2000) : (speaker.d / 2000, speaker.w / 2000) }; let r = max(speaker.w, speaker.d) / 2000; return (r, r)
        case .sub(let n): let m = subLook, t = support(i).map { $0.turns % 2 } ?? (subs.indices.contains(n) ? subs[n].turns % 2 : 0); return t == 1 ? (m.d / 2000, m.w / 2000) : (m.w / 2000, m.d / 2000)
        case .furniture(let id):
            guard let f = room.furniture.first(where: { $0.id == id }) else { return (0.1, 0.1) }
            let s = (w: f.w, d: f.d); return f.turns % 2 == 1 ? (s.d / 2, s.w / 2) : (s.w / 2, s.d / 2)
        }
    }
    func fits(_ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Bool {
        let e = 0.004
        for i in -4...4 {
            let u = Double(i) / 4
            if !room.contains(x + u * (a - e), y - b + e) || !room.contains(x + u * (a - e), y + b - e) || !room.contains(x - a + e, y + u * (b - e)) || !room.contains(x + a - e, y + u * (b - e)) { return false }
        }
        return true
    }
    /// Da terra a dove arriva, per sapere cosa si tocca davvero.
    private func span(_ i: Item) -> (Double, Double)? {
        switch i {
        case .ear: return nil
        case .extra(let c): guard let e = extras.first(where: { $0.id == c }), !e.ch.top else { return nil }; if support(i) != nil { let b = base(i); return (b, b + body(i).h) }; let r = e.ch == .c ? centreSize.h / 2 : 0.15; return (e.z - r, e.z + r)
        case .speaker: let b = base(i); return (support(i) == nil ? 0 : b, b + speaker.h / 1000)
        case .sub: let b = base(i); return (b, b + subLook.h / 1000)
        case .furniture(let id): guard let f = room.furniture.first(where: { $0.id == id }), f.kind != .tappeto else { return nil }; return (f.z, f.z + f.h)
        }
    }
    // MARK: appoggi
    func restKey(_ i: Item) -> String? { switch i { case .speaker(let n): "cassa\(n)"; case .sub(let n): "sub\(n)"; case .amp: nil; case .extra(let c): c.hasPrefix("t") ? nil : "altra-\(c)"; default: nil } }
    /// Da una chiave degli appoggi alla cassa.
    func item(_ k: String) -> Item { k.hasPrefix("sub") ? .sub(Int(k.dropFirst(3)) ?? 0) : k.hasPrefix("altra-") ? .extra(String(k.dropFirst(6))) : .speaker(Int(k.dropFirst(5)) ?? 0) }
    func support(_ i: Item) -> Furniture? { if i == .amp { return ampBox?.on }; guard let k = restKey(i), let r = rests[k] else { return nil }; return room.furniture.first { $0.id == r.on } }
    /// Quota della base della cassa.
    func base(_ i: Item) -> Double {
        if i == .amp { return ampBox?.z ?? 0 }; let free: Double; if case .speaker = i { free = speakerZ } else { free = 0 }
        guard let k = restKey(i), let r = rests[k], let f = support(i) else { return free }
        if r.level == -1 { return f.z + f.h }; if r.level == -2 { return 0 }; let b = f.bays; return b.isEmpty ? f.z + f.h : b[min(r.level, b.count - 1)].y
    }
    func body(_ i: Item) -> (w: Double, h: Double, d: Double) { if i == .amp { let m = amp.model; return ((m?.w ?? 430) / 1000, (m?.h ?? 120) / 1000, (m?.d ?? 350) / 1000) }; if case .sub = i { let m = subLook; return (m.w / 1000, m.h / 1000, m.d / 1000) }; if case .extra(let c) = i { if c == "c" { return centreSize }; let m = surround.model; return ((m?.w ?? 170) / 1000, (m?.h ?? 280) / 1000, (m?.d ?? 160) / 1000) }; return (speaker.w / 1000, speaker.h / 1000, speaker.d / 1000) }
    struct Seat: Equatable { var rest: Rest; var name: String; var fits: Bool }
    /// Tutti i posti possibili su un mobile. Dentro serve aria: 2 cm ai lati e 3 sopra.
    func seats(_ i: Item, on f: Furniture) -> [Seat] {
        guard restKey(i) != nil, f.kind.flat else { return [] }; let c = body(i), wide = c.w + 0.04 <= f.w - 0.05, deep = c.d <= f.d + 0.12; var o: [Seat] = []
        for (n, b) in f.bays.enumerated() { o.append(Seat(rest: Rest(on: f.id, level: n), name: n == 0 ? L("Nel vano in basso") : L("Ripiano \(n + 1)"), fits: wide && deep && c.h + 0.03 <= b.free)) }
        if f.kind.hollow { o.append(Seat(rest: Rest(on: f.id, level: -2), name: L("Sotto"), fits: c.h + 0.03 <= f.z + f.h - 0.05 && c.w + 0.1 <= f.w)) }
        o.append(Seat(rest: Rest(on: f.id, level: -1), name: L("Sopra"), fits: c.w <= f.w + 0.02 && c.d <= f.d + 0.12 && f.z + f.h + c.h < room.height(f.x, f.y) - 0.02)); return o
    }
    /// Sub in basso, casse all'altezza delle orecchie.
    func bestSeat(_ i: Item, on f: Furniture) -> Rest? {
        let ok = seats(i, on: f).filter(\.fits).map(\.rest); if case .sub = i { return ok.first { $0.level >= 0 } ?? ok.first { $0.level == -2 } ?? ok.first { $0.level == -1 && f.h < 1 } }
        func gap(_ r: Rest) -> Double { let y = r.level == -1 ? f.z + f.h : r.level == -2 ? -9 : f.bays[r.level].y; return abs(y + body(i).h * 0.75 - earZ) }
        return ok.filter { $0.level != -2 }.min { gap($0) < gap($1) }
    }
    /// Dentro il bordo del mobile, davanti a filo, con un po' d'aria dietro.
    func seated(_ i: Item, _ p: Pt, _ f: Furniture, _ level: Int) -> Pt {
        let c = body(i), a = -Double(f.turns) * .pi / 2, rx = cos(a), ry = -sin(a), fx = sin(a), fy = cos(a) // destra e davanti del mobile in pianta
        let u = (p.x - f.x) * rx + (p.y - f.y) * ry, lim = max(0, f.w / 2 - c.w / 2 - (level == -1 ? 0 : 0.045)), s = min(lim, max(-lim, u)), deep = (p.x - f.x) * fx + (p.y - f.y) * fy, room_ = (f.d - c.d) / 2, v: Double = level == -2 ? 0 : level == -1 && room_ > 0 ? min(room_, max(-room_, deep)) : max(0, -room_ + 0.02)
        return Pt(x: f.x + rx * s + fx * v, y: f.y + ry * s + fy * v)
    }
    /// Trascinando sopra un mobile la cassa ci si appoggia, uscendo torna a terra.
    mutating func drop(_ i: Item, at p: Pt) -> Pt {
        guard let k = restKey(i) else { return placed(i, p) }
        if let f = support(i), let r = rests[k] { let (a, b) = half(.furniture(f.id)); if abs(p.x - f.x) < a + 0.08, abs(p.y - f.y) < b + 0.08 { return placed(i, p) }; _ = r; rests[k] = nil }
        for f in room.furniture where f.kind.flat { let (a, b) = half(.furniture(f.id)); if abs(p.x - f.x) < a, abs(p.y - f.y) < b, let r = bestSeat(i, on: f) { rests[k] = r; let q = seated(i, p, f, r.level); if !collides(i, q.x, q.y) { return q }; rests[k] = nil } }
        return placed(i, p)
    }
    mutating func seat(_ i: Item, _ r: Rest?) { guard let k = restKey(i) else { return }; rests[k] = r; if let r, let f = room.furniture.first(where: { $0.id == r.on }) { move(i, to: seated(i, Pt(x: f.x, y: f.y), f, r.level)) }; tidy() }
    /// Allarga la libreria quanto basta per farci stare la cassa in basso.
    mutating func adapt(_ id: UUID, to i: Item) { guard let n = room.furniture.firstIndex(where: { $0.id == id }) else { return }; let c = body(i); room.furniture[n].low = max(room.furniture[n].low, c.h + 0.05); room.furniture[n].w = max(room.furniture[n].w, c.w + 0.12); room.furniture[n].d = max(room.furniture[n].d, c.d + 0.04); room.furniture[n].h = max(room.furniture[n].h, room.furniture[n].low + 0.4); seat(i, Rest(on: id, level: 0)) }
    var items: [Item] { speakers.indices.map { .speaker($0) } + subs.indices.map { .sub($0) } + room.furniture.map { .furniture($0.id) } + extras.map { .extra($0.id) } }
    /// Spazio fino al soffitto nel punto più basso sopra l'oggetto.
    func clearance(_ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Double { [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { room.height(x + $0.0 * a, y + $0.1 * b) }.min() ?? room.ceiling.high }
    func under(_ i: Item, _ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Bool { guard room.ceiling.kind != .flat, case .furniture(let id) = i, let f = room.furniture.first(where: { $0.id == id }), f.kind != .tappeto, f.kind != .lampada else { return true }; return f.z + f.h <= clearance(x, y, a, b) + 0.001 }
    private func tucks(_ a: Item, _ b: Item) -> Bool { guard case .furniture(let m) = a, case .furniture(let n) = b, let f = room.furniture.first(where: { $0.id == m }), f.kind == .sedia || f.kind == .pouf, let g = room.furniture.first(where: { $0.id == n }) else { return false }; return g.kind.hollow }
    /// Vero se il pannello entrerebbe in un mobile, nella TV, in una porta o in un altro pannello.
    func taken(_ q: AcousticPanel, _ others: [AcousticPanel]) -> Bool {
        guard room.poly.indices.contains(q.wall) else { return true }
        let p = room.poly[q.wall], e = room.poly[room.next(q.wall)], l = max(0.01, room.length(q.wall)), ex = (e.x - p.x) / l, ey = (e.y - p.y) / l, w = q.size.w / 2, h = q.size.h / 2, deep = q.size.d
        if others.contains(where: { $0.wall == q.wall && !$0.kind.corner && abs($0.s - q.s) < $0.size.w / 2 + w - 0.005 && abs($0.z - q.z) < $0.size.h / 2 + h - 0.005 }) { return true }
        if room.openings.contains(where: { $0.wall == q.wall && abs($0.s - q.s) < $0.w / 2 + w && $0.z < q.z + h && $0.z + $0.h > q.z - h }) { return true }
        return room.furniture.contains { f in
            if f.kind == .tappeto || f.kind == .lampada || f.z >= q.z + h || f.z + f.h <= q.z - h { return false }; let (a, b) = half(.furniture(f.id)), u = (f.x - p.x) * ex + (f.y - p.y) * ey, d = abs((f.x - p.x) * ey - (f.y - p.y) * ex)
            return abs(u - q.s) < w + abs(ex) * a + abs(ey) * b + 0.02 && d - abs(ey) * a - abs(ex) * b < deep + 0.01
        }
    }
    /// Vero se una cassa a terra sta dove passa l'anta di una porta.
    /// Una trappola d'angolo occupa il pavimento come un mobile: niente casse o sub lì dentro.
    func trapped(_ q: AcousticPanel, _ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Bool {
        guard q.kind.corner, room.poly.indices.contains(q.wall) else { return false }; let n = room.poly.count, c = room.poly[q.wall], e = room.poly[room.next(q.wall)], f = room.poly[(q.wall + n - 1) % n], w = q.size.w, air = 0.03
        let le = max(0.01, hypot(e.x - c.x, e.y - c.y)), lf = max(0.01, hypot(f.x - c.x, f.y - c.y)), ex = (e.x - c.x) / le, ey = (e.y - c.y) / le, fx = (f.x - c.x) / lf, fy = (f.y - c.y) / lf, det = ex * fy - ey * fx; guard abs(det) > 0.2 else { return false }
        if q.kind == .tubo { let r = w / 2 + 0.03, px = c.x + (ex + fx) * r, py = c.y + (ey + fy) * r; return hypot(max(0, abs(px - x) - a), max(0, abs(py - y) - b)) < w / 2 + air }
        // Il lato lungo della trappola va da un muro all'altro: conta l'angolo dell'oggetto che ci arriva più vicino.
        return [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].contains { s in let dx = x + a * s.0 - c.x, dy = y + b * s.1 - c.y, u = (dx * fy - dy * fx) / det, v = (ex * dy - ey * dx) / det; return u > -0.1 && v > -0.1 && u + v < w + air * 1.42 }
    }
    /// Il woofer verso la parte libera della stanza, e tra due uguali verso di te.
    mutating func faceSub(_ n: Int) {
        guard subs.indices.contains(n), subs[n].hand != true, support(.sub(n)) == nil else { return }; let s = subs[n], l = max(0.1, hypot(ear.x - s.x, ear.y - s.y)); var best = subs[n].turns, top = -Double.infinity
        for t in 0..<4 {
            let dx = [0.0, 1, 0, -1][t], dy = [1.0, 0, -1, 0][t]; var free = 0.0; while free < 1.5, room.contains(s.x + dx * (free + 0.1), s.y + dy * (free + 0.1)) { free += 0.1 }
            let v = free + 0.6 * ((ear.x - s.x) * dx + (ear.y - s.y) * dy) / l; if v > top + 1e-6 { top = v; best = t }
        }
        subs[n].turns = best
    }
    func jams(_ i: Item, _ x: Double, _ y: Double, _ a: Double, _ b: Double) -> Bool {
        switch i { case .furniture, .ear: return false; case .extra(let c): if c.hasPrefix("t") || c != "c" && surround.mount != .piedistallo { return false }; default: break }
        guard support(i) == nil else { return false }; if room.panels.contains(where: { trapped($0, x, y, a, b) }) { return true }
        for o in room.openings where o.kind == .porta && room.poly.indices.contains(o.wall) {
            let p = room.poly[o.wall], q = room.poly[room.next(o.wall)], l = max(0.01, room.length(o.wall)), ex = (q.x - p.x) / l, ey = (q.y - p.y) / l; var nx = -ey, ny = ex
            let c = room.onWall(o.wall, o.s); if !room.contains(c.x + nx * 0.1, c.y + ny * 0.1) { nx = -nx; ny = -ny }
            let hx = p.x + ex * (o.s - o.w / 2), hy = p.y + ey * (o.s - o.w / 2)
            for j in 0...4 { for k in 0...4 { let u = x + a * (Double(j) / 2 - 1) - hx, v = y + b * (Double(k) / 2 - 1) - hy, m = u * ex + v * ey, n = u * nx + v * ny; if m > -0.02, n > -0.02, m * m + n * n < o.w * o.w { return true } } }
        }
        return false
    }
    /// Vero se in quel punto entrerebbe dentro un altro oggetto.
    func collides(_ i: Item, _ x: Double, _ y: Double, against: [Item]? = nil) -> Bool {
        guard let s = span(i) else { return false }; let (a, b) = half(i)
        if jams(i, x, y, a, b) { return true }; var own: Set<UUID> = []; if case .furniture(let id) = i { own = Set(mates(id)) }
        return (against ?? items).contains { o in
            guard o != i, let t = span(o), let q = position(o) else { return false }; let (c, d) = half(o)
            if case .furniture(let id) = o, own.contains(id) { return false }
            // Quello che è appoggiato su un mobile non si scontra col mobile stesso.
            if case .furniture(let id) = o, support(i)?.id == id { return false }
            if case .furniture(let id) = i, support(o)?.id == id { return false }
            // Sedie e pouf entrano sotto tavoli e scrivanie.
            if tucks(i, o) || tucks(o, i) { return false }
            if t.0 >= s.1 - 0.005 || s.0 >= t.1 - 0.005 { return false }
            // Il sub non tocca i mobili: se si appoggia li fa vibrare e ronzano.
            var air = -0.005; switch (i, o) { case (.sub, .furniture), (.furniture, .sub): if support(i) == nil, support(o) == nil { air = 0.05 }; default: break }
            return abs(x - q.x) < a + c + air && abs(y - q.y) < b + d + air
        }
    }
    /// La TV resta attaccata al muro: se il posto è occupato scorre di lato, non viene in avanti.
    func onWall(_ i: Item, _ p: Pt, flush: Bool = false) -> Pt {
        let (a, b) = half(i), B = room.bounds; guard case .furniture(let id) = i, let f = room.furniture.first(where: { $0.id == id }) else { return p }; let side = f.turns % 2 == 1
        /// Il muro a cui dà la schiena in quel punto: in una stanza a L o con una nicchia è quello più vicino, non il più lontano.
        func edge(_ v: Double) -> Double {
            let k = f.turns % 4, far: Double = k == 0 ? B.y0 : k == 1 ? B.x1 : k == 2 ? B.y1 : B.x0; guard room.poly.count > 4 else { return far }
            let back: Double = k == 1 || k == 2 ? 1 : -1, now: Double = side ? p.x + back * a : p.y + back * b; var best = far, miss = Double.infinity
            for n in room.poly.indices {
                let u = room.poly[n], w = room.poly[room.next(n)], c: Double = side ? u.x : u.y, c1: Double = side ? w.x : w.y, v0: Double = side ? u.y : u.x, v1: Double = side ? w.y : w.x
                guard abs(c - c1) < 0.001, v > min(v0, v1), v < max(v0, v1), abs(c - now) < miss else { continue }
                let q: Double = c - back * 0.03; if side ? room.contains(q, v) : room.contains(v, q) { best = c; miss = abs(c - now) }
            }
            return best
        }
        /// Se dietro c'è un mobile alto, la TV gli sta davanti invece di essere cacciata via.
        func out(_ v: Double) -> Double {
            guard f.kind == .tv else { return 0 }; return room.furniture.filter { $0.id != id && !$0.kind.hung && $0.kind != .tappeto && $0.z + $0.h > f.z + 0.02 && $0.z < f.z + f.h }.map { q -> Double in
                let (c, d) = half(.furniture(q.id)); if side { guard abs(q.y - v) < b + d - 0.01 else { return 0 }; let gap = f.turns % 4 == 1 ? edge(v) - q.x - c : q.x - c - edge(v); return gap < 0.35 ? gap + 2 * c + 0.005 : 0 }
                guard abs(q.x - v) < a + c - 0.01 else { return 0 }; let gap = f.turns % 4 == 0 ? q.y - d - edge(v) : edge(v) - q.y - d; return gap < 0.35 ? gap + 2 * d + 0.005 : 0 }.max() ?? 0
        }
        func at(_ v: Double) -> Pt { let e = out(v); return side ? Pt(x: f.turns % 4 == 1 ? edge(v) - a - e : edge(v) + a + e, y: v) : Pt(x: v, y: f.turns % 4 == 0 ? edge(v) + b + e : edge(v) - b - e) }
        let lo = side ? B.y0 + b : B.x0 + a, hi = side ? B.y1 - b : B.x1 - a, v = max(min(lo, hi), min(max(lo, hi), side ? p.y : p.x)); var free: Pt?
        for k in 0...200 { for s in k == 0 ? [1.0] : [1.0, -1] { let u = v + s * Double(k) * 0.04, q = at(u); if u < lo - 0.001 || u > hi + 0.001 || !fits(q.x, q.y, a, b) || flush && out(u) > 0 { continue }; if !collides(i, q.x, q.y) { return q }; if free == nil { free = q } } }
        return flush ? onWall(i, p) : free ?? placedFree(i, p)
    }
    /// Il punto valido più vicino a quello chiesto.
    func placed(_ i: Item, _ p: Pt, against: [Item]? = nil) -> Pt {
        if case .furniture(let id) = i, let f = room.furniture.first(where: { $0.id == id }), f.kind.hung {
            // Vicino a un altro muro ci passa sopra solo se è girata per quello.
            return onWall(i, p)
        }
        return placedFree(i, p, against: against)
    }
    private func placedFree(_ i: Item, _ p: Pt, against: [Item]? = nil) -> Pt {
        if let f = support(i), let k = restKey(i), let r = rests[k] {
            let q = seated(i, p, f, r.level); if !collides(i, q.x, q.y, against: against) { return q }
            for n in 0...40 { let t = Double(n) / 20 - 1, a = -Double(f.turns) * .pi / 2, q = seated(i, Pt(x: f.x + cos(a) * t * f.w / 2, y: f.y - sin(a) * t * f.w / 2), f, r.level); if !collides(i, q.x, q.y, against: against) { return q } }
            return q
        }
        let (a, b) = half(i), B = room.bounds
        func lim(_ v: Double, _ lo: Double, _ hi: Double) -> Double { lo > hi ? (lo + hi) / 2 : min(hi, max(lo, v)) }
        var o = Pt(x: lim(p.x, B.x0 + a, B.x1 - a), y: lim(p.y, B.y0 + b, B.y1 - b))
        // Vicino al muro si appoggia.
        if case .furniture = i { if o.x - B.x0 - a < 0.1 { o.x = B.x0 + a } else if B.x1 - a - o.x < 0.1 { o.x = B.x1 - a }; if o.y - B.y0 - b < 0.1 { o.y = B.y0 + b } else if B.y1 - b - o.y < 0.1 { o.y = B.y1 - b } }
        func ok(_ x: Double, _ y: Double) -> Bool { fits(x, y, a, b) && !collides(i, x, y, against: against) && under(i, x, y, a, b) }
        if ok(o.x, o.y) { return o }
        var r = 0.04
        while r < 8 { for k in 0..<36 { let t = Double(k) * .pi / 18, x = o.x + r * cos(t), y = o.y + r * sin(t); if ok(x, y) { return Pt(x: x, y: y) } }; r += 0.04 }
        r = 0; while r < 8 { for k in 0..<36 { let t = Double(k) * .pi / 18, x = o.x + r * cos(t), y = o.y + r * sin(t); if fits(x, y, a, b) { return Pt(x: x, y: y) } }; r += 0.04 }
        return o
    }
    /// Un mobile con le ante attaccato al muro dà la schiena al muro: altrimenti si vede il dietro, e l'ampli che ci sta sopra è girato pure lui.
    mutating func faceRoom(_ k: Int) {
        let f = room.furniture[k]; guard [.mobileTV, .rack, .libreria, .armadio, .comodino].contains(f.kind) else { return }
        let a = -Double(f.turns) * .pi / 2, x = sin(a), y = cos(a), r = f.d / 2 + 0.3
        func open(_ s: Double) -> Bool { room.contains(f.x + x * s, f.y + y * s) }
        if !open(r), open(-r) { room.furniture[k].turns = (f.turns + 2) % 4 }
    }
    mutating func tidy() {
        // Un mobile spostato può liberare o prendere il posto di un altro: si ripete finché non si muove più niente.
        for _ in 0..<8 { let was = self; settle(); if self == was { return } }
    }
    private mutating func settle() {
        room.panels = room.panels.filter { room.poly.indices.contains($0.wall) }.map { q in var p = q; if !p.kind.corner { let l = room.length(p.wall); if p.size.w > l - 0.02 { p.w = max(0.3, l - 0.02) }; if p.size.h > room.ceiling.high - 0.04 { p.h = max(0.3, room.ceiling.high - 0.04) }; let w = p.size.w / 2, h = p.size.h / 2 + 0.02; p.s = min(max(w, l - w), max(w, p.s)); p.z = min(max(h, room.ceiling.high - h), max(h, p.z)) }; return p }
        room.openings = room.openings.filter { room.poly.indices.contains($0.wall) }.map { q in var o = q; let l = room.length(o.wall); o.w = min(o.w, max(0.3, l - 0.1)); o.s = min(max(o.w / 2, l - o.w / 2), max(o.w / 2, o.s)); let top = [o.s - o.w / 2, o.s, o.s + o.w / 2].map { v -> Double in let q = room.onWall(o.wall, v); return room.height(q.x, q.y) }.min() ?? room.ceiling.high; o.z = min(o.z, max(0, top - 0.35)); o.h = min(o.h, max(0.3, top - o.z - 0.02)); return o }
        room.clouds = room.clouds.compactMap { q in var c = q; let (a, b) = c.half, B = room.bounds; c.x = min(max(B.x0 + a, B.x1 - a), max(B.x0 + a, c.x)); c.y = min(max(B.y0 + b, B.y1 - b), max(B.y0 + b, c.y)); return room.contains(c.x, c.y) ? c : nil }
        rests = rests.filter { k, r in guard let f = room.furniture.first(where: { $0.id == r.on }) else { return false }; let i = item(k); return position(i) != nil && seats(i, on: f).contains { $0.rest == r && $0.fits } }
        for k in room.furniture.indices where room.furniture[k].quiet != true {
            room.furniture[k].z = min(room.furniture[k].z, max(0, room.ceiling.high - room.furniture[k].h))
            let done = room.furniture[..<k].map { Item.furniture($0.id) }, i = Item.furniture(room.furniture[k].id), p = Pt(x: room.furniture[k].x, y: room.furniture[k].y); var q = placed(i, p, against: done); let h = half(i)
            if !fits(q.x, q.y, h.0, h.1) { room.furniture[k].turns += 1; q = placed(i, p, against: done); let n = half(i); if !fits(q.x, q.y, n.0, n.1) { room.furniture[k].turns -= 1 } }
            move(i, to: q); faceRoom(k)
            if room.furniture[k].kind == .lampada { let top = room.height(q.x, q.y); if room.furniture[k].made == nil { room.furniture[k].h = min(room.furniture[k].h, max(0.2, top - 0.5)) }; room.furniture[k].z = top - room.furniture[k].h; continue }
            // Se sotto lo spiovente non c'è posto da nessuna parte, il mobile si abbassa.
            let n = half(i), top = clearance(q.x, q.y, n.0, n.1); if room.furniture[k].kind != .tappeto, room.furniture[k].z + room.furniture[k].h > top { room.furniture[k].z = min(room.furniture[k].z, max(0, top - room.furniture[k].h)); if room.furniture[k].h > top { room.furniture[k].h = max(0.2, top - 0.02) } }
        }
        var done = room.furniture.map { Item.furniture($0.id) }
        for n in speakers.indices { speakers[n] = placed(.speaker(n), speakers[n], against: done); if support(.speaker(n)) != nil, let k = restKey(.speaker(n)), collides(.speaker(n), speakers[n].x, speakers[n].y, against: done) { rests[k] = nil; speakers[n] = placed(.speaker(n), speakers[n], against: done) }; done.append(.speaker(n)) }
        for n in subs.indices { faceSub(n); let q = placed(.sub(n), Pt(x: subs[n].x, y: subs[n].y), against: done); subs[n].x = q.x; subs[n].y = q.y; faceSub(n); done.append(.sub(n)) }
        // Una surround sopra un mobile ci si appoggia: niente stand piantato in mezzo.
        for e in extras where !e.ch.top && surround.mount == .piedistallo && support(.extra(e.id)) == nil { for f in room.furniture where f.kind.flat { let (a, b) = half(.furniture(f.id)); if abs(e.x - f.x) < a, abs(e.y - f.y) < b, let r = seats(.extra(e.id), on: f).last(where: { $0.fits && $0.rest.level == -1 }), let k = restKey(.extra(e.id)) { rests[k] = r.rest; break } } }
        for e in extras {
            let i = Item.extra(e.id); var q = placed(i, Pt(x: e.x, y: e.y)); move(i, to: q)
            // Sul mobile tra le due casse non c'è posto: scende, invece di entrarci dentro.
            if support(i) != nil, let k = restKey(i), collides(i, q.x, q.y) { rests[k] = nil; q = placed(i, q); move(i, to: q) }
        }
        // I pannelli girano intorno a TV, mobili e porte: se non c'è posto lì vicino, si tolgono.
        var hung: [AcousticPanel] = []
        for q in room.panels {
            if q.kind.corner || !taken(q, hung) { hung.append(q); continue }; let w = q.size.w / 2, l = room.length(q.wall); var free: AcousticPanel?
            for k in 1...24 where free == nil { for s in [1.0, -1] where free == nil { for up in [0.0, 0.3, 0.6] where free == nil { var t = q; t.s += s * Double(k) * 0.05; t.z += up; if t.s >= w, t.s <= l - w, t.z + 0.6 <= room.ceiling.high - 0.02, !taken(t, hung) { free = t } } } }
            if let free { hung.append(free) }
        }
        room.panels = hung
        if speaker.form == "b", speakers.count > 1 || format.parts[0] != 1 { format = .mono; extras = []; line(1) } // la soundbar è un pezzo solo
        if speaker.form == "f", speakerZ > 0, support(.speaker(0)) == nil { speakerZ = 0 } // una torre sta per terra
        ear = placed(.ear, ear); earZ = min(earZ, max(0.4, room.height(ear.x, ear.y) - 0.1))
    }
}

extension Project {
    /// La stanza da cui si parte: un salotto già arredato, con te seduto sul divano.
    static var start: Project {
        var p = Project(), r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: 3.9, y: 0), Pt(x: 3.9, y: 4.0), Pt(x: 0, y: 4.0)]; r.ceiling.high = 2.6
        func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double) -> Furniture { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; return q }
        var tv = f(.tv, 1.85, 0.03, 0, 1.45, 0.06, 0.83); tv.z = 0.88
        r.furniture = [f(.tappeto, 1.85, 2.05, 0, 2.7, 1.95, 0.02), f(.mobileTV, 1.85, 0.28, 0, 1.8, 0.46, 0.5), tv, f(.divano, 1.85, 3.3, 2, 2.4, 1.0, 0.82)]
        r.openings = [Opening(kind: .finestra, wall: 1, s: 2.0, w: 1.6, h: 1.4, z: 0.8, open: false, curtain: .leggera, drawn: false)]
        p.room = r; p.speakers = [Pt(x: 0.7, y: 0.5), Pt(x: 3.0, y: 0.5)]; p.speakerZ = 0.66; p.subs = [Sub(x: 3.6, y: 0.72, turns: 0)]; p.subFinish = .nero; p.speaker = Catalog.first; p.speakerFinish = .bianco; p.ear = Pt(x: 1.85, y: 3.15); p.earZ = 1.02; p.tidy(); return p
    }
}
extension Project {
    /// Mette un mobile nuovo contro il primo tratto di muro libero, con la schiena al muro.
    mutating func add(_ kind: FurnitureKind, id: UUID = UUID()) {
        let b = room.bounds, cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2; room.furniture.append(Furniture(id: id, kind: kind, x: cx, y: cy)); let k = room.furniture.count - 1, i = Item.furniture(id)
        if kind == .tv { let f = front; room.furniture[k].turns = abs(f.x) > abs(f.y) ? (f.x > 0 ? 1 : 3) : (f.y > 0 ? 2 : 0); move(i, to: onWall(i, Pt(x: ear.x + f.x * 20, y: ear.y + f.y * 20), flush: true)); return }
        if kind.hung { // il muro più libero: prima di lato, poi alle spalle
            let f = front, ahead = abs(f.x) > abs(f.y) ? (f.x > 0 ? 1 : 3) : (f.y > 0 ? 2 : 0)
            for t in [ahead + 1, ahead + 3, ahead + 2, ahead] {
                room.furniture[k].turns = t % 4; let (w, _) = half(i), (_, d) = half(i), side = t % 2 == 1, a = side ? b.y0 + d : b.x0 + w, c = side ? b.y1 - d : b.x1 - w
                for s in [0.5, 0.35, 0.65, 0.2, 0.8, 0.05, 0.95] { let v = a + (c - a) * s, q = onWall(i, side ? Pt(x: 0, y: v) : Pt(x: v, y: 0)); if fits(q.x, q.y, half(i).0, half(i).1), !collides(i, q.x, q.y), !room.window(near: q, reach: max(w, d)) { move(i, to: q); return } }
            }
            move(i, to: onWall(i, Pt(x: cx, y: cy))); return
        }
        if kind == .stufa || kind == .scala { room.furniture[k].h = room.ceiling.high }
        if kind == .lampada { move(i, to: placed(i, Pt(x: cx, y: cy))); tidy(); return }
        if kind == .pianta || kind == .tavolo || kind == .pouf || kind == .sedia || kind == .piantana { move(i, to: placed(i, kind != .pianta && kind != .piantana ? Pt(x: cx, y: cy) : Pt(x: b.x0, y: b.y0))); return }
        if kind != .tappeto { for t in [0, 3, 1, 2] {
            room.furniture[k].turns = t; let (w, d) = half(i), along = t % 2 == 0, lo = along ? b.x0 + w : b.y0 + d, hi = along ? b.x1 - w : b.y1 - d; if lo > hi { continue }
            for s in stride(from: 0.0, through: 1, by: 0.05) { let v = lo + (hi - lo) * s, p = along ? Pt(x: v, y: t == 0 ? b.y0 + d : b.y1 - d) : Pt(x: t == 3 ? b.x0 + w : b.x1 - w, y: v); if fits(p.x, p.y, w, d), !collides(i, p.x, p.y), under(i, p.x, p.y, w, d) { move(i, to: p); return } }
        }; room.furniture[k].turns = 0 }
        move(i, to: placed(i, Pt(x: cx, y: cy)))
    }
}

enum Catalog {
    private static func s(_ b: String, _ n: String, _ h: Double, _ w: Double, _ d: Double, _ f: Double, _ c: [(Double, Double)]) -> SpeakerModel { SpeakerModel(brand: b, name: n, h: h, w: w, d: d, f3: f, order: 4, cones: c.map { Cone(mm: $0.0, y: $0.1) }) }
    private static func u(_ b: String, _ n: String, _ h: Double, _ w: Double, _ d: Double, _ f: Double, _ inch: Double, _ o: Int = 2) -> SpeakerModel { SpeakerModel(brand: b, name: n, h: h, w: w, d: d, f3: f, order: o, cones: [Cone(mm: inch * 25.4, y: 0.5)]) }
    /// Misure in mm e limite basso dichiarato dal produttore. Hanno tutte il reflex.
    static let base: [SpeakerModel] = [
        s("B&W", "685 S2", 345, 190, 324, 52, [(25, 0.82), (165, 0.42)]), s("B&W", "686 S2", 315, 160, 229, 62, [(25, 0.82), (130, 0.5)]), s("B&W", "683 S2", 985, 190, 364, 52, [(25, 0.93), (150, 0.8), (165, 0.6), (165, 0.4)]),
        s("B&W", "685", 340, 198, 331, 49, [(25, 0.82), (165, 0.42)]), s("B&W", "686", 265, 170, 284, 55, [(25, 0.82), (130, 0.42)]), s("B&W", "684", 985, 198, 340, 44, [(25, 0.93), (165, 0.79), (165, 0.59)]), s("B&W", "703 S2", 990, 200, 300, 46, [(25, 0.93), (150, 0.8), (165, 0.6), (165, 0.4)]),
        s("KEF", "Q150", 303, 180, 278, 51, [(130, 0.5)]), s("KEF", "Q350", 358, 210, 306, 63, [(165, 0.5)]), s("KEF", "Q550", 873, 180, 278, 58, [(130, 0.75), (130, 0.92), (130, 0.58), (130, 0.41)]), s("KEF", "Q750", 923, 210, 306, 48, [(165, 0.7), (165, 0.89), (165, 0.51), (165, 0.32)]), s("KEF", "LS50 Meta", 302, 200, 280, 58, [(130, 0.5)]),
        s("Yamaha", "HS5", 285, 170, 222, 74, [(25, 0.8), (127, 0.38)]), s("Yamaha", "HS7", 332, 210, 284, 55, [(25, 0.8), (165, 0.38)]), s("Yamaha", "HS8", 390, 250, 334, 47, [(25, 0.82), (203, 0.37)]),
        s("Generica", "Da scaffale piccola", 260, 160, 200, 70, [(25, 0.82), (130, 0.38)]), s("Generica", "Da scaffale grande", 380, 220, 300, 48, [(25, 0.83), (165, 0.4)]), s("Generica", "Da pavimento", 1000, 200, 320, 40, [(25, 0.93), (165, 0.79), (165, 0.6)]),
    ]
    /// La cassa di partenza, con il suo vestito quando il catalogo c'è.
    static var first: SpeakerModel { speakers.first { $0.name == "685 S2" } ?? base[0] }
    private static let baseSubs: [SpeakerModel] = [
        u("SVS", "SB-1000 Pro", 343, 330, 353, 20, 11), u("SVS", "PB-1000 Pro", 480, 381, 488, 17, 12, 4), u("SVS", "SB-2000 Pro", 371, 361, 396, 19, 12), u("SVS", "SB-3000", 396, 386, 452, 18, 13),
        u("B&W", "ASW610XP", 310, 310, 373, 25, 10), u("Yamaha", "HS8S", 350, 300, 389, 30, 8, 4), u("Generica", "Sub da 10 pollici", 380, 340, 380, 30, 10),
    ]
    /// Il catalogo grande: una riga per modello in casse.txt.
    static let built: [SpeakerModel] = (Bundle.main.url(forResource: "casse", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/casse.txt") ? URL(fileURLWithPath: "App/casse.txt") : nil)).flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(parse) ?? []
    static var all: [SpeakerModel] { Guests.now.speakers.isEmpty ? built : built + Guests.now.speakers }
    static var speakers: [SpeakerModel] { Guests.now.speakers.isEmpty ? own : own + Guests.now.speakers.filter { $0.form != "u" && $0.form != "c" } }
    private static let own: [SpeakerModel] = { let v = built.filter { $0.form != "u" && $0.form != "c" }; return v.isEmpty ? base : v }()
    static var centres: [SpeakerModel] { all.filter { $0.form == "c" } }
    static var subs: [SpeakerModel] { Guests.now.speakers.isEmpty ? ownSubs : ownSubs + Guests.now.speakers.filter { $0.form == "u" } }
    private static let ownSubs: [SpeakerModel] = { let v = built.filter { $0.form == "u" }; return v.isEmpty ? baseSubs : v }()
    private static let sealed = ["LS3/5a", "P3ESR", "NS-10M", "MixCubes", "5C", "SCM7", "SCM19", "SCM11", "1961", "AR-LST", "T1030"], vented = ["PB", "R-1", "SPL-", "PSW", "VTF", "SUB-1", "HS8S", "NS-SW", "LSR", "7040A", "7050C", "KH 750", "T10S", "S10", "Monolith", "SA-CS9", "3060S", "17.8"]
    static func parse(_ t: String) -> [SpeakerModel] {
        t.split(separator: "\n").compactMap { l in
            let p = l.split(separator: ";", omittingEmptySubsequences: false).map(String.init); guard p.count >= 8, let h = Double(p[3]), let w = Double(p[4]), let d = Double(p[5]), let f = Double(p[6].replacingOccurrences(of: "=", with: "")) else { return nil }
            let sub = p[2] == "u", open = sub ? vented.contains { p[1].hasPrefix($0) } : !sealed.contains { p[1].hasPrefix($0) }
            return SpeakerModel(brand: p[0], name: p[1], h: h, w: w, d: d, f3: f, order: open ? 4 : 2, cones: arranged(p, h, w), form: p[2], look: p.count > 8 && !p[8].isEmpty ? p[8] : nil, seen: p.count > 9 && p[9] == "v" ? true : nil, db: p.count > 10 ? Double(p[10]) : nil, ohm: p.count > 11 ? Double(p[11].prefix { $0.isNumber }) : nil, sure: p[6].hasPrefix("=") ? true : nil)
        }
    }
    /// Mette gli altoparlanti in fila sul frontale, dall'alto in basso o da sinistra a destra, con lo spazio che hanno davvero.
    /// Dal catalogo: quanto è grande la piastra del tweeter, se tutto sta in alto, se il tweeter è sopra il mobile.
    private static func arranged(_ p: [String], _ h: Double, _ w: Double) -> [Cone] {
        let look = p.count > 8 ? p[8].split(separator: " ").map(String.init) : [], vent = look.contains { $0.hasPrefix("b=") }, high = look.contains("su") ? 0.1 : p[0] == "B&W" || vent ? 0.16 : 0.3, plate = look.first { $0.hasPrefix("p=") }.flatMap { Double($0.dropFirst(2).split(separator: ":")[0]) } ?? (p[2] == "f" ? 44 : 50), top = look.contains("cima")
        var list = p[7].split(separator: ",").map(String.init); if top { list.removeAll { $0.hasPrefix("t") } }; var o = lay(list, h - (top ? 55 : 0), w, p[2], high, plate); if top { let k = (h - 55) / h; o = o.map { var c = $0; c.y *= k; return c } }
        // Altezze misurate sulle foto del modello vero.
        if let at = look.first(where: { $0.hasPrefix("y=") })?.dropFirst(2).split(separator: ",").compactMap({ Double($0) }), at.count == o.count { for i in o.indices { if w > h * 1.25 { o[i].x = at[i] } else { o[i].y = at[i] } }; return w > h * 1.25 ? o : trimmed(o, h, w) }
        if p[2] == "u", vent, o.count == 1 { o[0].y = 1 - (o[0].mm * 0.6 + 30) / h }; return w > h * 1.25 || top ? o : trimmed(o, h, w)
    }
    /// Il piattello del tweeter sta dentro il frontale e non copre mai l'altoparlante accanto: se serve si rimpicciolisce e si centra nello spazio che c'è.
    static func trimmed(_ o: [Cone], _ h: Double, _ w: Double) -> [Cone] {
        var o = o; func r(_ c: Cone) -> Double { max(c.plate ?? 0, c.mm * (c.kind == nil || c.kind == .coax ? 1.13 : 1)) / 2 }
        for i in o.indices { guard var p = o[i].plate, o[i].kind == .dome || o[i].kind == .guide || o[i].kind == .ribbon else { continue }
            let x = (o[i].x ?? 0.5) * w; p = min(p, 2 * min(x, w - x) * 0.96); var up = h - 4, low = 4.0, y = o[i].y * h
            for j in o.indices where j != i && abs((o[j].x ?? 0.5) * w - x) < r(o[j]) + p / 2 { let q = o[j].y * h; if q > y { up = min(up, q - r(o[j]) - 1) } else { low = max(low, q + r(o[j]) + 1) } }
            let room = up - low; if room < o[i].mm * 1.1 { o[i].plate = min(p, o[i].mm * 1.1); continue }
            p = min(p, room); y = min(up - p / 2, max(low + p / 2, y)); o[i].plate = p; o[i].y = y / h
        }
        return o
    }
    static func lay(_ list: [String], _ h: Double, _ w: Double, _ form: String, _ high: Double = 0.3, _ plate: Double = 50) -> [Cone] {
        let c: [(k: Cone.Kind?, mm: Double)] = list.compactMap { s in
            switch s.first { case "t", "i": Double(s.dropFirst()).map { (.dome, $0) }; case "h": Double(s.dropFirst()).map { (.horn, $0) }; case "r": Double(s.dropFirst()).map { (.ribbon, $0) }; case "g": Double(s.dropFirst()).map { (.guide, $0) }; case "x": Double(s.dropFirst()).map { (.coax, $0) }; case "p": Double(s.dropFirst()).map { (.panel, $0) }; default: Double(s).map { (nil, $0) } }
        }
        let flat = w > h * 1.25, long = flat ? w : h, side = flat ? h : w; if c.contains(where: { $0.k == .panel }) { return [Cone(mm: c[0].mm, y: 0.52, x: 0.5, kind: .panel)] }
        func around(_ mm: Double) -> Double { min(side * 0.94, max(mm * (mm > 40 ? 1.5 : 2.1), side * plate / 100)) }
        func size(_ q: (k: Cone.Kind?, mm: Double)) -> Double { switch q.k { case .dome, .guide: around(q.mm); case .horn: q.mm > 30 ? side * 0.42 : min(side * 0.55, 110); case .ribbon: max(46, q.mm * 1.5); default: min(q.mm * 1.13, side * 0.94) } }
        let s = c.map(size), sum = s.reduce(0, +), free = long - sum, n = Double(c.count), gap = min(free / (n + 1), form == "f" ? 14 : 16), rest = free - gap * (n - 1), k = min(1, long * 0.97 / max(1, sum))
        // Le torri hanno tutto in alto, le altre stanno quasi al centro.
        var at = flat || n == 1 ? rest / 2 : form == "f" ? min(26, rest / 2) : rest * high; if k < 1 { at = long * 0.015 }
        return zip(c, s).map { q, z in let mid = (at + z * k / 2) / long; at += z * k + max(0, gap); return Cone(mm: q.mm * k, y: flat ? 0.5 : 1 - mid, x: flat ? mid : 0.5, kind: q.k, plate: q.k == .dome || q.k == .guide ? around(q.mm) : q.k == .ribbon ? side * plate / 100 : nil) }
    }
}
