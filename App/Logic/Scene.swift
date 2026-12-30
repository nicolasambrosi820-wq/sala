import Foundation

// Le stanze da visitare, montate una per una. Ogni stanza ha la sua forma, i suoi arredi modellati apposta (i pezzi "sc_") e un impianto suo.

/// Il banco di montaggio: una stanza vuota in cui si mettono i pezzi.
struct Monta {
    var p = Project(), r = Room()
    init(_ poly: [(Double, Double)], _ h: Double, _ hue: UInt32, _ floor: Mat = .parquet, _ wall: Mat = .muro) {
        r.poly = poly.map { Pt(x: $0.0, y: $0.1) }; r.ceiling.high = h; r.walls = Array(repeating: wall, count: poly.count); r.floor = floor; r.wallColor = hue; r.furniture = []; r.openings = []; p.subs = []; p.filter.on = false; p.visit = true
    }
    init(_ w: Double, _ l: Double, _ h: Double, _ hue: UInt32, _ floor: Mat = .parquet, _ wall: Mat = .muro) { self.init([(0, 0), (w, 0), (w, l), (0, l)], h, hue, floor, wall) }
    /// Un mobile di quelli dell'app.
    mutating func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, _ c: UInt32? = nil) { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.color = c; r.furniture.append(q) }
    /// Un pezzo modellato apposta: `k` dice come conta per il suono, le misure sono quelle vere.
    mutating func s(_ n: String, _ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, z: Double? = nil, tondo: Bool = false) { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.made = "sc_" + n; if let z { q.z = z }; if tondo { q.round = true }; r.furniture.append(q) }
    /// Appeso al soffitto, oppure alto da terra al soffitto.
    mutating func su(_ n: String, _ x: Double, _ y: Double, _ h: Double, _ t: Int = 0, w: Double = 0.4, d: Double = 0.4) { s(n, .lampada, x, y, t, w, d, h, z: r.ceiling.high - h) }
    /// Attaccato al muro, senza peso per il suono.
    mutating func muro(_ n: String, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ h: Double, z: Double = 0, d: Double = 0.03) { s(n, .quadro, x, y, t, w, d, h, z: z) }
    mutating func rack(_ c: Cabinet, _ x: Double, _ y: Double, _ g: [Gear], _ hue: UInt32? = nil, _ t: Int = 0) { var q = Furniture(kind: .rack, x: x, y: y, turns: t); q.change(c); q.gear = g; q.color = hue; r.furniture.append(q) }
    mutating func porta(_ wall: Int, _ s: Double) { r.openings.append(Opening(kind: .porta, wall: wall, s: s)) }
    mutating func finestra(_ wall: Int, _ s: Double, _ w: Double, _ h: Double, _ z: Double, _ c: Curtain? = nil) { r.openings.append(Opening(kind: .finestra, wall: wall, s: s, w: w, h: h, z: z, curtain: c)) }
    /// Tendone pesante su tutta una parete, e pannelli dietro a chi ascolta: è quello che fa suonare bene una stanza vera.
    mutating func tendone(_ wall: Int) { r.walls[wall] = .tenda }
    mutating func zitto(_ wall: Int, _ all: [Double], _ w: Double = 1.1, _ h: Double = 1.8, z: Double = 1.35, _ k: PanelKind = .spesso) { for s in all { var a = AcousticPanel(kind: k, wall: wall); a.s = s; a.w = w; a.h = h; a.z = z; r.panels.append(a) } }
    /// L'impianto: casse col loro mobile, ampli e giradischi. I nomi devono esistere nel catalogo: lo controlla una prova.
    mutating func suona(_ brand: String, _ name: String, _ look: Finish, z: Double, half: Double, y: Double, ear: Pt, amp: String, deck: String? = nil) {
        p.room = r; p.speaker = Catalog.all.first { $0.brand == brand && $0.name == name } ?? Catalog.first; p.speakerFinish = look; p.speakerZ = z; p.speakers = [Pt(x: ear.x - half, y: y), Pt(x: ear.x + half, y: y)]; p.ear = ear; if let deck { p.deck = deck }; if let a = Amps.all.first(where: { $0.name == amp }) { p.pick(a) }
    }
    func fatta(_ m: Mood? = nil) -> Project { var q = p; if let m { q.mood = m }; q.tidy(); return q }
}

extension Ready {
    var project: Project {
        switch self {
        case .settanta:
            var m = Monta(4.8, 5.4, 2.7, 0xE4D3B4); m.muro("parato70", 2.4, 0.01, 0, 4.76, 2.6)
            m.s("tondo70", .tappeto, 2.4, 2.95, 0, 2.5, 2.5, 0.03, tondo: true); m.rack(.largo, 2.4, 0.36, [.vinili, .vinili, .giradischi, .ampli], 0x6B4226); m.s("divano70", .divano, 2.4, 4.4, 2, 2.49, 0.97, 0.74); m.s("tavolino70", .tavolo, 2.4, 2.95, 0, 0.94, 0.94, 0.38, tondo: true)
            m.su("arco", 1.5, 4.95, 2.07, 0); m.s("pavone", .poltrona, 4.0, 2.75, 1, 1.0, 0.67, 1.45); m.muro("macrame", 4.78, 4.25, 1, 0.8, 0.91, z: 1.2); m.f(.pianta, 4.4, 5.0, 0, 0.45, 0.45, 1.2)
            m.r.floor = .moquette; m.r.floorColor = 0x9A6A3E; m.tendone(2); m.finestra(1, 1.35, 1.4, 1.3, 0.9, .pesante); m.porta(3, 0.8); m.suona("JBL", "L100 Classic", .legno, z: 0.3, half: 1.3, y: 0.75, ear: Pt(x: 2.4, y: 4.15), amp: "MODEL 40n", deck: "td1601"); return m.fatta(Mood(sky: .tramonto))
        case .essenziale:
            var m = Monta(5.2, 5.0, 2.8, 0xF7F6F3); m.muro("tela", 2.6, 0.02, 0, 1.84, 1.22, z: 1.2); m.f(.tappeto, 2.6, 2.7, 0, 3.0, 2.0, 0.02, 0xE8E4DB); m.rack(.largo, 2.6, 0.36, [.vuoto, .vuoto, .giradischi, .ampli], 0xEDEBE6); m.f(.divano, 2.6, 4.15, 2, 2.3, 0.95, 0.72, 0xD9D5CC)
            m.s("panca_lunga", .mensola, 0.2, 2.6, 3, 3.9, 0.38, 0.1, z: 0.3); m.s("ulivo", .pianta, 4.75, 0.6, 0, 0.5, 0.5, 1.96); m.su("lanterna", 1.3, 3.6, 1.0); m.s("fungo", .comodino, 4.35, 4.3, 0, 0.48, 0.48, 0.61)
            m.finestra(3, 2.4, 2.8, 1.5, 0.75, .pesante); m.zitto(1, [1.4, 2.7, 4.0]); m.zitto(2, [2.2, 3.4]); m.porta(2, 0.7); m.suona("Q Acoustics", "Concept 300", .bianco, z: 0.62, half: 1.25, y: 0.85, ear: Pt(x: 2.6, y: 3.9), amp: "EVO 150", deck: "planar3"); m.p.deckHue = 1; return m.fatta()
        case .valvole:
            var m = Monta(5.0, 5.8, 2.9, 0x35453E); m.muro("boiserie", 2.5, 0.02, 0, 4.9, 1.15); m.muro("boiserie", 0.02, 2.9, 3, 4.9, 1.15)
            m.s("persiano", .tappeto, 2.5, 3.0, 0, 2.96, 2.06, 0.014); m.rack(.vetro, 2.5, 0.38, [.cd, .phono, .vuoto, .ampli]); m.rack(.classico, 0.4, 2.0, [.vinili, .vuoto, .vuoto, .giradischi], 0x5A3425, 3); m.s("berger", .poltrona, 2.5, 4.4, 2, 0.96, 0.88, 1.14)
            m.s("vetrina_valvole", .libreria, 0.24, 3.8, 3, 1.36, 0.38, 1.95); m.s("tavolino_valvole", .tavolo, 3.4, 4.25, 0, 0.56, 0.56, 0.55, tondo: true); m.f(.piantana, 0.5, 5.1, 0, 0.4, 0.4, 1.6); m.f(.piantana, 4.6, 0.45, 0, 0.4, 0.4, 1.6); m.f(.quadro, 2.5, 0.02, 0, 1.1, 0.03, 0.8); m.tendone(2); m.zitto(1, [1.6, 3.0, 4.4], 1.1, 1.5, z: 2.0); m.porta(2, 0.8)
            m.suona("Tannoy", "Canterbury GR", .legno, z: 0, half: 1.5, y: 0.8, ear: Pt(x: 2.5, y: 4.3), amp: "EVO 300", deck: "sl1200"); return m.fatta(Mood(sky: .sera))
        case .cinema:
            var m = Monta(5.4, 6.0, 2.6, 0x2B2C31, .moquette); m.s("schermo_cinema", .tv, 2.7, 0.03, 0, 3.12, 0.05, 1.42, z: 0.9); m.muro("parete_cine", 0.02, 3.0, 3, 5.4, 2.45); m.muro("parete_cine", 5.38, 3.0, 1, 5.4, 2.45)
            m.rack(.largo, 2.7, 0.36, [.video, .ampli, .vuoto, .vuoto], 0x1B1C1F); m.s("fila_cinema", .divano, 2.7, 4.2, 2, 2.98, 0.92, 1.05); m.s("popcorn", .comodino, 0.5, 5.4, 3, 0.52, 0.44, 1.29); m.f(.tappeto, 2.7, 2.4, 0, 3.4, 2.0, 0.02, 0x4A2226); m.tendone(2); m.r.walls[1] = .tenda; m.r.walls[3] = .tenda; m.porta(2, 0.8)
            m.p.subs = [Sub(x: 4.9, y: 0.5)]; m.p.subModel = Catalog.subs.first { $0.name == "SB-2000 Pro" }; m.p.filter.on = true; m.suona("Monitor Audio", "Silver 500 7G", .legno, z: 0, half: 1.85, y: 0.65, ear: Pt(x: 2.7, y: 4.0), amp: "AVR-X3800H"); m.p.apply(.s51); return m.fatta(Mood(sky: .sera, strip: 0xFF8A3D))
        case .jazz:
            var m = Monta(4.6, 8.4, 2.8, 0x4A3226, .parquet, .legno); m.r.top = .legno; let dark: UInt32 = 0x4A2D1C
            m.rack(.doppio, 2.3, 0.4, [.ampli, .phono, .cassette, .giradischi, .vinili, .tuner, .vuoto, .vuoto], dark); m.muro("locandine", 2.3, 0.02, 0, 2.6, 0.9, z: 1.65); m.s("dischi_muro", .libreria, 0.2, 2.35, 3, 2.62, 0.36, 2.5); m.s("dischi_muro", .libreria, 4.4, 3.0, 1, 2.62, 0.36, 2.5); m.s("dischi_muro", .libreria, 4.4, 5.8, 1, 2.62, 0.36, 2.5)
            m.muro("bottiglie", 0.14, 6.0, 3, 2.8, 1.28, z: 1.1, d: 0.26); m.s("bancone", .tavolo, 1.25, 6.0, 1, 3.2, 0.7, 1.08); for y in [5.0, 6.0, 7.0] { m.s("sgabello_bar", .sedia, 1.95, y, 1, 0.42, 0.42, 0.95) }; for y in [5.0, 6.0, 7.0] { m.su("pendente_jazz", 1.25, y, 1.0, w: 0.3, d: 0.3) }
            m.f(.tappeto, 2.3, 3.3, 0, 2.2, 1.7, 0.02, 0x5B2A22); m.s("club", .poltrona, 2.3, 4.0, 2, 0.84, 0.86, 0.8); m.s("tavolino_jazz", .tavolo, 3.1, 4.0, 0, 0.5, 0.5, 0.6, tondo: true); m.s("club", .poltrona, 3.4, 5.4, 1, 0.84, 0.86, 0.8); m.porta(2, 0.9)
            m.suona("JBL", "4367", .nero, z: 0, half: 1.42, y: 0.6, ear: Pt(x: 2.3, y: 3.9), amp: "MA8950", deck: "td1601"); return m.fatta(Mood(sky: .sera))
        case .loft:
            var m = Monta(7, 9, 4.2, 0xB4674A, .parquet, .mattone); m.f(.tappeto, 3.5, 3.4, 0, 4.0, 3.0, 0.02, 0x3E4A56); m.rack(.largo, 3.5, 0.4, [.vinili, .ampli, .giradischi, .vuoto], 0x2A2B2E); m.s("chesterfield", .divano, 3.5, 5.3, 2, 2.3, 0.95, 0.75); m.s("scaffale_ferro", .libreria, 1.05, 0.25, 0, 2.0, 0.4, 2.4)
            for y in [2.3, 4.6, 6.9] { m.muro("vetrata", 6.96, y, 1, 2.0, 2.9, z: 0.5, d: 0.08); m.r.openings.append(Opening(kind: .finestra, wall: 1, s: y, w: 1.8, h: 2.7, z: 0.6)); m.r.openings[m.r.openings.count - 1].quiet = true }
            m.s("isola", .tavolo, 3.2, 7.7, 0, 2.2, 0.9, 0.92); for x in [2.5, 3.2, 3.9] { m.s("sgabello_loft", .sedia, x, 6.95, 2, 0.4, 0.4, 0.9) }; m.su("tubi", 6.4, 4.5, 0.6, 1); m.su("pilastro", 1.0, 6.2, 2.1, w: 0.35, d: 0.35); m.f(.pianta, 6.3, 0.6, 0, 0.6, 0.6, 1.9); m.f(.poltrona, 5.5, 4.0, 1, 0.8, 0.8, 0.8, 0x33424A); m.zitto(3, [2.0, 3.6, 5.2, 6.8], 1.2, 2.4, z: 2.0); m.zitto(2, [1.4, 2.8], 1.2, 2.4, z: 2.0); m.tendone(0); m.porta(2, 5.6)
            m.suona("Focal", "Kanta N2", .legno, z: 0, half: 1.5, y: 1.0, ear: Pt(x: 3.5, y: 5.0), amp: "H95", deck: "sl1200"); return m.fatta(Mood(sky: .tramonto))
        case .mansarda:
            var m = Monta(4.4, 6.4, 2.9, 0xEFE8DB, .parquet, .gesso); m.r.top = .legno; m.r.ceiling = Ceiling(kind: .gable, high: 2.9, low: 1.5); m.r.ceiling.beams = 4; m.muro("capriata", 2.2, 0.06, 0, 0.6, 1.4, d: 0.1); m.muro("oblo", 2.2, 0.03, 0, 0.4, 0.83, z: 1.72)
            m.s("tappeto_mansarda", .tappeto, 2.2, 2.5, 0, 2.4, 1.7, 0.02); m.rack(.basso, 2.2, 0.4, [.ampli, .giradischi]); m.f(.divano, 2.2, 3.75, 2, 1.9, 0.9, 0.72, 0x5D6B5A); m.s("panca_tetto", .mobileTV, 0.24, 2.7, 3, 3.42, 0.44, 0.56); m.s("letto_basso", .lettoDoppio, 3.2, 5.3, 2, 1.64, 2.0, 0.42); m.f(.pianta, 0.5, 5.6, 0, 0.4, 0.4, 0.9)
            m.porta(2, 3.0); m.suona("Sonus faber", "Electa Amator III", .legno, z: 0.62, half: 1.05, y: 0.75, ear: Pt(x: 2.2, y: 3.5), amp: "Elex Mk4", deck: "planar3"); return m.fatta(Mood(sky: .giorno, out: .pioggia))
        case .monolocale:
            var m = Monta(4.0, 6.4, 2.7, 0xF1EEE7); m.muro("quadri_mono", 2.0, 0.02, 0, 0.91, 0.98, z: 1.35); m.rack(.basso, 2.0, 0.34, [.ampli, .giradischi], 0xE8E2D6); m.f(.tappeto, 2.0, 1.75, 0, 2.4, 1.6, 0.02, 0x7C8F95); m.f(.divano, 2.0, 2.75, 2, 1.7, 0.85, 0.72, 0xD9B79C)
            m.s("cucinino", .mobileTV, 0.36, 4.85, 3, 2.4, 0.67, 1.3); m.s("divisorio", .libreria, 3.12, 3.55, 0, 1.7, 0.32, 1.95); m.muro("bici", 0.16, 2.6, 3, 1.74, 0.94, z: 1.3, d: 0.3); m.s("tavolo_mono", .tavolo, 1.45, 4.6, 0, 0.76, 0.76, 0.74, tondo: true); m.f(.sedia, 1.45, 5.35, 2, 0.44, 0.46, 0.86, 0xC59A66); m.f(.lettoDoppio, 3.2, 5.3, 2, 1.5, 2.0, 0.5, 0xC9774D)
            m.finestra(3, 5.35, 1.3, 1.5, 0.8, .leggera); m.porta(2, 2.6); m.suona("Dali", "Menuet", .nero, z: 0.75, half: 0.9, y: 0.6, ear: Pt(x: 2.0, y: 2.5), amp: "Uniti Atom", deck: "evo"); return m.fatta()
        case .negozio:
            var m = Monta(6, 8, 3, 0x9B6B42, .moquette, .legno); m.muro("insegna", 3, 0.03, 0, 1.72, 0.72, z: 1.75); m.rack(.largo, 3, 0.4, [.ampli, .cassette, .giradischi, .tuner], 0x5A3425); m.s("muro_casse", .libreria, 0.23, 4.2, 3, 4.43, 0.42, 2.6); m.s("muro_radio", .libreria, 5.77, 4.0, 1, 3.43, 0.4, 2.3)
            m.f(.tappeto, 3, 2.9, 0, 3.2, 2.2, 0.02, 0xA8713A); for x in [1.9, 3.0, 4.1] { m.f(.poltrona, x, 4.3, 2, 0.8, 0.82, 0.78, 0xB5672E) }; m.s("banco_negozio", .tavolo, 3.4, 6.7, 2, 2.02, 0.56, 0.97); m.f(.pianta, 5.5, 0.6, 0, 0.45, 0.45, 1.3)
            m.finestra(2, 1.6, 2.4, 2.0, 0.5); m.porta(2, 4.8); m.suona("JBL", "4312G", .nero, z: 0.45, half: 1.35, y: 0.8, ear: Pt(x: 3, y: 4.15), amp: "A-S1200", deck: "sl1200"); return m.fatta()
        case .anecoica:
            var m = Monta(5, 6, 4, 0x4A4D52, .fonda, .fonda); m.r.top = .fonda; m.muro("cunei_a", 2.5, 0.28, 0, 4.98, 1.9, z: 2, d: 0.55); m.muro("cunei_a", 2.5, 5.72, 2, 4.98, 1.9, z: 2, d: 0.55); m.muro("cunei_b", 0.28, 3, 3, 4.85, 1.9, z: 2, d: 0.55); m.muro("cunei_b", 4.72, 3, 1, 4.85, 1.9, z: 2, d: 0.55); m.s("rete", .tappeto, 2.5, 3, 0, 3.86, 4.86, 0.02)
            m.f(.sedia, 2.5, 3.9, 2, 0.46, 0.52, 0.88, 0x2A2C31); m.s("mic", .comodino, 2.5, 2.9, 0, 0.3, 0.3, 1.1); m.s("carrello_misure", .comodino, 1.0, 4.2, 3, 0.71, 0.47, 0.95); m.rack(.basso, 3.9, 4.3, [.dac, .ampli], 0x1B1C1F, 1)
            m.suona("KEF", "Reference 1 Meta", .nero, z: 0.6, half: 1.05, y: 1.6, ear: Pt(x: 2.5, y: 3.9), amp: "M10"); return m.fatta()
        case .riverberante:
            var m = Monta([(0, 0), (6.4, 0), (5.7, 7.6), (0, 6.7)], 4.6, 0xDFE3E4, .piastrelle, .mattone); m.r.top = .mattone; m.su("vele", 2.9, 3.6, 1.74, w: 0.6, d: 0.6); m.s("dodeca", .comodino, 4.3, 4.9, 0, 0.6, 0.6, 1.68); m.s("campione", .tappeto, 1.5, 5.2, 1, 1.85, 1.55, 0.055)
            m.muro("porta_pesante", 0.1, 1.7, 3, 1.24, 2.56, d: 0.17); m.s("mic_alto", .comodino, 1.2, 3.4, 0, 0.3, 0.3, 1.75); m.s("carrello_misure", .comodino, 3.0, 0.45, 0, 0.71, 0.47, 0.95); m.f(.sedia, 3.0, 4.4, 2, 0.46, 0.52, 0.88, 0x33424A); m.rack(.basso, 4.9, 0.45, [.vuoto, .ampli], 0xDAD9D4)
            m.suona("JBL", "4309", .nero, z: 0.75, half: 1.3, y: 1.2, ear: Pt(x: 3.0, y: 4.4), amp: "A14 MKII"); return m.fatta()
        case .normata:
            var m = Monta(5.4, 7.2, 2.8, 0xC9CDC8, .moquette, .gesso); m.r.top = .quadrotti; m.r.walls = [.tenda, .gesso, .tenda, .gesso]; m.muro("doghe", 2.7, 0.03, 0, 5.3, 2.7, d: 0.06); m.muro("qrd", 0.12, 5.4, 3, 2.44, 1.9, z: 0.45, d: 0.2); m.su("nuvole", 2.7, 5.0, 0.3, w: 0.6, d: 0.6)
            m.s("poltrona_lab", .poltrona, 2.7, 4.35, 2, 0.86, 0.91, 1.13); m.rack(.vetro, 2.7, 0.45, [.cd, .dac, .vuoto, .ampli]); m.f(.tappeto, 2.7, 2.9, 0, 2.6, 1.8, 0.02, 0x8FA3A8); m.porta(2, 0.8)
            func pad(_ wall: Int, _ s: Double) { var a = AcousticPanel(kind: .spesso, wall: wall); a.s = s; a.w = 1.1; a.h = 2.0; a.z = 1.35; m.r.panels.append(a) }; for s in [1.6, 3.0, 5.2] { pad(1, s) }; for s in [1.6, 3.0] { pad(3, 7.2 - s) }
            m.suona("B&W", "800 D2", .legno, z: 0, half: 1.4, y: 1.35, ear: Pt(x: 2.7, y: 4.2), amp: "E-280"); return m.fatta()
        }
    }
}

extension Decade {
    /// Ogni decennio ha una casa sua: misure, muri e mobili diversi.
    var project: Project {
        switch self {
        case .a50:
            var m = Monta(4.2, 4.6, 2.6, 0xE8DFC8); m.muro("parato50", 2.1, 0.01, 0, 4.16, 2.56); m.rack(.largo, 2.1, 0.36, [.vinili, .ampli, .giradischi, .tuner], 0x7A4526); m.s("radiomobile", .mobileTV, 0.25, 2.1, 3, 1.35, 0.42, 0.9); m.s("frigo50", .comodino, 0.36, 3.75, 3, 0.62, 0.62, 1.42); m.s("tv50", .comodino, 3.8, 2.55, 1, 0.58, 0.44, 1.02)
            m.f(.tappeto, 2.1, 2.2, 0, 2.2, 1.6, 0.02, 0x8FC1B5); m.s("poltrona50", .poltrona, 2.1, 3.5, 2, 0.8, 0.73, 0.94); m.s("poltrona50", .poltrona, 3.3, 3.5, 2, 0.8, 0.73, 0.94); m.su("sputnik", 2.1, 2.2, 0.8); m.tendone(2); m.zitto(1, [3.6]); m.porta(2, 0.7)
            m.suona("Klipsch", "Heresy IV", .legno, z: 0, half: 1.15, y: 0.65, ear: Pt(x: 2.1, y: 3.3), amp: "L-505Z", deck: "td1601"); return m.fatta(Mood(sky: .tramonto))
        case .a60:
            var m = Monta(5.0, 4.7, 2.6, 0xCFDAD3); m.muro("orologio_sole", 2.5, 0.02, 0, 0.78, 0.4, z: 1.75); m.rack(.largo, 2.5, 0.36, [.vinili, .ampli, .giradischi, .tuner], 0x7A4B2A); m.muro("paravento60", 0.05, 3.2, 3, 1.64, 2.5, d: 0.06); m.s("uovo", .poltrona, 0.75, 2.0, 3, 0.83, 0.76, 1.14)
            m.f(.tappeto, 2.6, 2.3, 0, 2.6, 1.8, 0.02, 0xB07A3A); m.s("divano60", .divano, 2.5, 3.8, 2, 2.1, 0.82, 0.81); m.f(.piantana, 0.5, 4.3, 0, 0.35, 0.35, 1.6); m.f(.pianta, 4.6, 0.5, 0, 0.45, 0.45, 1.3); m.r.floor = .moquette; m.r.floorColor = 0xB9A27A; m.tendone(2); m.zitto(1, [1.6, 3.0]); m.porta(2, 0.7)
            m.suona("Wharfedale", "Linton Heritage", .legno, z: 0.42, half: 1.25, y: 0.75, ear: Pt(x: 2.5, y: 3.55), amp: "C 3050", deck: "td1601"); return m.fatta()
        case .a70:
            var m = Monta(5.6, 5.6, 2.7, 0xD9A566); m.muro("altare", 2.8, 0.21, 0, 3.8, 2.2, d: 0.41); m.rack(.largo, 2.8, 0.36, [.bobine, .ampli, .giradischi, .cassette], 0x7A4526); m.s("tondo70", .tappeto, 2.8, 3.0, 0, 2.5, 2.5, 0.03, tondo: true); m.f(.divano, 2.8, 4.6, 2, 2.4, 0.98, 0.76, 0x8A4B2A)
            m.s("pavone", .poltrona, 0.75, 3.4, 3, 1.0, 0.67, 1.45); m.muro("macrame", 0.02, 4.7, 3, 0.8, 0.91, z: 1.2); m.f(.pianta, 0.5, 1.9, 0, 0.5, 0.5, 1.5); m.s("tavolino70", .tavolo, 2.8, 3.0, 0, 0.94, 0.94, 0.38, tondo: true); m.r.floor = .moquette; m.r.floorColor = 0x7A5230; m.tendone(2); m.zitto(1, [1.7, 3.2]); m.porta(2, 0.8)
            m.suona("Acoustic Research", "AR-LST", .legno, z: 0.55, half: 1.6, y: 0.95, ear: Pt(x: 2.8, y: 4.35), amp: "A-S801", deck: "sl1200"); return m.fatta(Mood(sky: .tramonto))
        case .a80:
            var m = Monta(4.4, 5.6, 2.6, 0xE1DFE6); m.muro("parato80", 2.2, 0.01, 0, 4.36, 2.55); m.s("neon80", .lampada, 2.2, 0.07, 0, 2.0, 0.06, 1.25, z: 1.25); m.rack(.doppio, 2.2, 0.4, [.ampli, .cassette, .eq, .giradischi, .vinili, .cd, .tuner, .spettro], 0x141517); m.s("tv80", .mobileTV, 0.3, 2.3, 3, 1.13, 0.48, 1.16); m.s("totem80", .libreria, 0.3, 3.75, 3, 1.0, 0.4, 1.95)
            m.f(.tappeto, 2.4, 2.7, 0, 2.4, 1.7, 0.02, 0x2B7F79); m.s("divano80", .divano, 2.3, 4.6, 2, 2.39, 0.83, 0.77); m.r.floor = .moquette; m.r.floorColor = 0x8C8A9C; m.tendone(2); m.zitto(1, [1.7, 3.2]); m.porta(2, 0.7)
            m.suona("B&W", "Matrix 801 S2", .legno, z: 0, half: 1.4, y: 0.8, ear: Pt(x: 2.2, y: 4.35), amp: "PMA-1700NE", deck: "sl1200"); return m.fatta(Mood(sky: .sera, strip: 0xFF4FA0))
        case .a90:
            var m = Monta(5.0, 5.8, 2.7, 0xC9BFA8, .moquette); m.s("tv90", .mobileTV, 2.5, 0.36, 0, 1.24, 0.6, 1.38); m.muro("poster90", 2.5, 0.01, 0, 1.9, 0.93, z: 1.6); m.rack(.classico, 0.4, 1.9, [.ampli, .cd, .minidisc, .video], 0x26272A, 3); m.s("mensola_vhs", .libreria, 0.17, 3.3, 3, 1.12, 0.26, 2.0)
            m.f(.tappeto, 2.5, 2.7, 0, 2.8, 2.0, 0.02, 0x5B3E48); m.s("tavolino90", .tavolo, 2.5, 2.9, 0, 1.0, 0.6, 0.41); m.s("divano90", .divano, 2.5, 4.4, 2, 2.42, 1.02, 0.79); m.f(.piantana, 0.4, 4.9, 0, 0.35, 0.35, 1.6); m.tendone(2); m.zitto(1, [1.7, 3.2]); m.porta(2, 0.8)
            m.p.subs = [Sub(x: 4.6, y: 0.5)]; m.p.subModel = Catalog.subs.first { $0.name == "SB-1000 Pro" }; m.p.filter.on = true; m.suona("KEF", "105/3", .legno, z: 0, half: 1.4, y: 0.7, ear: Pt(x: 2.5, y: 4.15), amp: "RX-A2A"); m.p.apply(.s51); return m.fatta(Mood(sky: .sera))
        case .a00:
            var m = Monta(3.8, 4.4, 2.6, 0xD5E3EA); m.muro("mensole00", 1.9, 0.12, 0, 1.75, 1.23, z: 1.2, d: 0.24); m.rack(.basso, 1.9, 0.34, [.cd, .ampli], 0xE8E8E6); m.s("scrivania00", .scrivania, 0.36, 2.6, 3, 1.4, 0.64, 0.74); m.s("sedia00", .sedia, 1.0, 2.6, 1, 0.56, 0.56, 1.05)
            m.s("torre_cd", .comodino, 0.4, 0.12, 0, 0.2, 0.18, 1.75); m.s("torre_cd", .comodino, 3.4, 0.12, 0, 0.2, 0.18, 1.75); m.f(.tappeto, 2.2, 2.0, 0, 1.8, 1.3, 0.02, 0x9AA3AD); m.s("sacco", .poltrona, 1.9, 3.5, 2, 0.96, 1.0, 0.84); m.r.floor = .moquette; m.r.floorColor = 0x8FA0AE; m.tendone(2); m.zitto(1, [1.5]); m.porta(2, 0.6)
            m.suona("B&W", "685", .nero, z: 0.6, half: 1.05, y: 0.6, ear: Pt(x: 1.9, y: 3.3), amp: "PM6007"); return m.fatta()
        case .a10:
            var m = Monta(5.4, 4.8, 2.9, 0xC9B7A2, .parquet, .mattone); m.rack(.largo, 2.7, 0.38, [.vinili, .ampli, .giradischi, .dac], 0xB98B57); m.s("scala_piante", .pianta, 0.32, 2.0, 3, 0.96, 0.5, 1.65); m.s("poltrona10", .poltrona, 0.75, 3.5, 3, 0.76, 0.72, 0.91); m.s("bancali", .tavolo, 2.7, 2.6, 0, 1.2, 0.8, 0.25); m.f(.tappeto, 2.7, 2.5, 0, 2.8, 1.9, 0.02, 0xB3A78F)
            m.f(.divano, 2.7, 4.0, 2, 2.2, 0.92, 0.76, 0x4E5D52); m.su("giungla", 2.7, 0.55, 1.18); m.su("lampadine", 2.7, 2.6, 0.75); m.zitto(1, [1.5, 2.9]); m.tendone(2); m.porta(2, 0.7)
            m.suona("KEF", "LS50", .nero, z: 0.66, half: 1.2, y: 0.85, ear: Pt(x: 2.7, y: 3.75), amp: "Brio", deck: "evo"); return m.fatta(Mood(sky: .tramonto))
        case .oggi:
            var m = Monta(6.0, 5.2, 2.8, 0xD9CFC0); m.muro("nicchia", 3.0, 0.01, 0, 4.4, 2.6); m.rack(.largo, 3.0, 0.38, [.vuoto, .vuoto, .giradischi, .ampli], 0x8A5F40); m.f(.tappeto, 3.0, 2.8, 0, 3.4, 2.4, 0.02, 0xE8E0D2); m.s("divano_oggi", .divano, 3.0, 4.2, 2, 2.4, 1.06, 0.76); m.s("sassi", .tavolo, 3.0, 2.8, 0, 1.11, 0.68, 0.44)
            m.s("fungo", .comodino, 1.45, 4.5, 0, 0.48, 0.48, 0.61); m.finestra(3, 2.6, 2.4, 2.2, 0.2, .pesante); m.zitto(1, [1.6, 3.0, 4.4]); m.zitto(2, [2.4, 3.8]); m.porta(2, 0.8)
            m.suona("Sonus faber", "Lumina II", .legno, z: 0.62, half: 1.3, y: 0.85, ear: Pt(x: 3.0, y: 4.0), amp: "Amp Ultra", deck: "planar3"); return m.fatta()
        }
    }
}
