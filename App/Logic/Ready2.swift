import Foundation

// Altre otto stanze da visitare: tre dove il suono si studia, e cinque dove si ascolta. Inventate da noi, con pezzi veri.

extension Ready {
    /// Le stanze dei laboratori: ci si va per capire, non per copiare.
    static let labs: [Ready] = [.anecoica, .riverberante, .normata]
    /// La cosa da notare quando ci entri. Vuoto per le stanze che si guardano e basta.
    var learn: String? {
        switch self {
        case .anecoica: L("Qui il suono parte e non torna: niente eco. Serve a misurare le casse da sole, non ad ascoltare musica.")
        case .riverberante: L("Tutto duro: il suono resta in giro per secondi. Qui si misura quanto assorbe un materiale.")
        case .normata: L("Eco breve e uguale in ogni nota, casse a pari distanza: così si confrontano le casse alla pari.")
        case .jazz: L("Casse a tromba, pareti di dischi e silenzio in sala. I dischi rompono i rimbalzi meglio di un muro liscio.")
        case .loft: L("Tanto spazio aiuta i bassi, ma mattoni e vetro allungano l'eco: servono tappeti e tende.")
        case .mansarda: L("Il tetto inclinato manda i rimbalzi altrove. I bassi no: quelli dipendono ancora da quanto è lunga e larga la stanza.")
        case .monolocale: L("Casse piccole vicino a te: senti più loro e meno la stanza.")
        case .negozio: L("Moquette, legno e divani: qui l'eco è più corta che in tante case. Per questo la stessa cassa, a casa tua, suona diversa.")
        default: nil
        }
    }
    static func more(_ r: Ready) -> Project {
        func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, _ c: UInt32? = nil) -> Furniture { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.color = c; return q }
        func rack(_ c: Cabinet, _ x: Double, _ y: Double, _ g: [Gear], _ hue: UInt32? = nil) -> Furniture { var q = Furniture(kind: .rack, x: x, y: y); q.change(c); q.gear = g; q.color = hue; return q }
        func room(_ w: Double, _ l: Double, _ h: Double, _ wall: Mat, _ floor: Mat, _ hue: UInt32) -> Room { var r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: l), Pt(x: 0, y: l)]; r.ceiling.high = h; r.walls = Array(repeating: wall, count: 4); r.floor = floor; r.wallColor = hue; r.furniture = []; r.openings = []; return r }
        func box(_ b: String, _ n: String) -> SpeakerModel { Catalog.all.first { $0.brand == b && $0.name == n } ?? Catalog.first }
        var p = Project(); p.subs = []; p.filter.on = false; p.visit = true
        func amp(_ n: String) { if let a = Amps.all.first(where: { $0.name == n }) { p.pick(a) } }
        func pair(_ s: SpeakerModel, _ z: Double, _ half: Double, _ y: Double, _ ear: Pt) { p.speaker = s; p.speakerZ = z; p.speakers = [Pt(x: ear.x - half, y: y), Pt(x: ear.x + half, y: y)]; p.ear = ear }
        switch r {
        case .anecoica:
            var q = room(5.0, 6.0, 4.0, .fonda, .fonda, 0x4A4D52); q.top = .fonda; q.furniture = [f(.sedia, 2.5, 3.7, 2, 0.46, 0.52, 0.88), rack(.basso, 2.5, 5.4, [.ampli, .cd], 0x1B1C1F)]; p.room = q; pair(box("KEF", "LS50 Meta"), 0.75, 1.05, 1.7, Pt(x: 2.5, y: 3.7)); amp("Brio")
        case .riverberante:
            var q = room(6.0, 7.2, 4.6, .mattone, .piastrelle, 0xDAD9D4); q.top = .mattone; q.furniture = [f(.sedia, 3.0, 4.6, 2, 0.46, 0.52, 0.88), rack(.basso, 3.0, 0.4, [.ampli, .cd], 0xDAD9D4)]; q.openings = [Opening(kind: .porta, wall: 3, s: 1.0)]; p.room = q; pair(box("KEF", "LS50 Meta"), 0.75, 1.3, 1.2, Pt(x: 3.0, y: 4.6)); amp("Brio")
        case .normata:
            var q = room(5.4, 7.2, 2.8, .gesso, .moquette, 0xC9CDC8); q.top = .quadrotti; q.walls = [.tenda, .gesso, .tenda, .gesso]; q.furniture = [f(.poltrona, 2.7, 4.35, 2, 0.8, 0.85, 0.95, 0x3F4A55), rack(.vetro, 2.7, 0.4, [.cd, .dac, .vuoto, .ampli])]; q.openings = [Opening(kind: .porta, wall: 2, s: 0.8)]
            func pad(_ k: PanelKind, _ wall: Int, _ s: Double, _ w: Double, _ h: Double) { var a = AcousticPanel(kind: k, wall: wall); a.s = s; a.w = w; a.h = h; a.z = 1.35; q.panels.append(a) }
            for s in [1.8, 3.0, 5.2] { pad(.spesso, 1, s, 1.1, 2.0); pad(.spesso, 3, 7.2 - s, 1.1, 2.0) }; for s in [1.5, 2.7, 3.9] { pad(.diffusore, 2, s + 0.35, 0.9, 1.2) }
            p.room = q; pair(box("KEF", "LS50 Meta"), 0.75, 1.25, 1.35, Pt(x: 2.7, y: 4.2)); amp("Brio")
        case .jazz:
            var q = room(4.6, 8.4, 2.8, .legno, .parquet, 0x5B4030); q.top = .legno; let dark: UInt32 = 0x4A2D1C
            q.furniture = [rack(.doppio, 2.3, 0.4, [.ampli, .phono, .cassette, .giradischi, .vinili, .tuner, .vuoto, .vuoto], dark), f(.libreria, 4.43, 3.2, 1, 2.6, 0.32, 2.3, dark), f(.libreria, 4.43, 6.0, 1, 2.6, 0.32, 2.3, dark), f(.tavolo, 0.45, 5.6, 1, 3.2, 0.6, 1.05, dark), f(.sedia, 1.15, 4.7, 3, 0.42, 0.42, 0.95, dark), f(.sedia, 1.15, 5.6, 3, 0.42, 0.42, 0.95, dark), f(.sedia, 1.15, 6.5, 3, 0.42, 0.42, 0.95, dark), f(.poltrona, 2.45, 4.6, 2, 0.8, 0.85, 0.8, 0x6B2F22), f(.piantana, 3.9, 7.7, 0, 0.4, 0.4, 1.6)]
            q.openings = [Opening(kind: .porta, wall: 2, s: 0.9)]; p.room = q; pair(box("Klipsch", "Cornwall IV"), 0, 1.45, 0.6, Pt(x: 2.45, y: 4.5)); p.speakerFinish = .legno; p.deck = "td1601"; amp("CS600X"); p.mood = Mood(sky: .sera)
        case .loft:
            var q = room(7.0, 9.0, 4.2, .mattone, .parquet, 0xB4674A); q.furniture = [f(.tappeto, 3.5, 3.4, 0, 4.0, 3.0, 0.02, 0x3E4A56), rack(.largo, 3.5, 0.4, [.vinili, .ampli, .giradischi, .vuoto], 0x2A2B2E), f(.divano, 3.5, 5.3, 2, 2.6, 1.0, 0.75, 0x6E5A47), f(.tavolo, 2.2, 7.8, 0, 2.2, 0.95, 0.75), f(.sedia, 1.7, 7.0, 2, 0.46, 0.52, 0.88), f(.sedia, 2.7, 7.0, 2, 0.46, 0.52, 0.88), f(.pianta, 6.5, 0.5, 0, 0.6, 0.6, 1.9), f(.libreria, 0.17, 4.2, 3, 2.0, 0.32, 2.2), f(.piantana, 5.4, 5.6, 0, 0.4, 0.4, 1.7)]
            q.openings = [2.0, 4.4, 6.8].map { Opening(kind: .finestra, wall: 1, s: $0, w: 1.6, h: 2.4, z: 0.8, curtain: .pesante) } + [Opening(kind: .porta, wall: 2, s: 1.0)]; p.room = q; pair(box("JBL", "L100 Classic"), 0.3, 1.45, 0.95, Pt(x: 3.5, y: 5.0)); p.speakerFinish = .legno; p.deck = "sl1200"; amp("MODEL 40n"); p.mood = Mood(sky: .tramonto)
        case .mansarda:
            var q = room(4.4, 5.2, 2.9, .gesso, .parquet, 0xEFE8DB); q.top = .legno; q.ceiling = Ceiling(kind: .gable, high: 2.9, low: 1.5); q.ceiling.beams = 4; q.furniture = [f(.tappeto, 2.2, 2.7, 0, 2.4, 1.8, 0.02, 0xA3603F), rack(.basso, 2.2, 0.36, [.ampli, .giradischi]), f(.divano, 2.2, 4.2, 2, 1.9, 0.9, 0.72, 0x5D6B5A), f(.pianta, 0.5, 4.7, 0, 0.4, 0.4, 0.9), f(.pouf, 3.8, 3.1, 0, 0.6, 0.5, 0.4)]
            q.openings = [Opening(kind: .porta, wall: 2, s: 0.8)]; p.room = q; pair(box("KEF", "LS50 Meta"), 0.6, 1.0, 0.75, Pt(x: 2.2, y: 3.95)); p.deck = "planar3"; amp("Brio"); p.mood = Mood(sky: .giorno, out: .pioggia)
        case .monolocale:
            var q = room(3.6, 6.4, 2.7, .muro, .parquet, 0xF1EEE7); q.furniture = [rack(.basso, 1.8, 0.33, [.ampli, .giradischi], 0xE8E2D6), f(.tappeto, 1.8, 1.7, 0, 2.6, 1.8, 0.02, 0x7C8F95), f(.divano, 1.8, 2.75, 2, 1.7, 0.85, 0.72, 0xC9B79C), f(.lettoDoppio, 2.65, 5.2, 0, 1.5, 2.0, 0.5), f(.tavolo, 0.45, 4.3, 1, 0.9, 0.6, 0.75), f(.armadio, 0.32, 5.7, 3, 1.2, 0.6, 2.2)]
            q.openings = [Opening(kind: .finestra, wall: 1, s: 1.8, w: 1.5, h: 1.5, z: 0.8, curtain: .pesante), Opening(kind: .porta, wall: 3, s: 3.0)]; p.room = q; pair(box("Dynaudio", "Menuet"), 0.75, 0.85, 0.6, Pt(x: 1.8, y: 2.5)); p.deck = "evo"; amp("Brio")
        default:
            var q = room(6.0, 8.0, 3.0, .legno, .moquette, 0x9B6B42); q.furniture = [rack(.largo, 3.0, 0.4, [.ampli, .cassette, .giradischi, .tuner], 0x5A3425), f(.divano, 3.0, 4.4, 2, 2.2, 0.95, 0.75, 0xB5672E), f(.tappeto, 3.0, 2.8, 0, 2.8, 1.9, 0.02, 0xC98A3C), rack(.torre, 0.4, 5.2, [.vinili, .pre, .cassette, .tuner, .bobine], 0x5A3425), rack(.torre, 0.4, 6.4, [.vinili, .cd, .eq, .spettro, .vuoto], 0x5A3425), f(.tavolo, 4.6, 7.0, 0, 1.8, 0.7, 1.0, 0x5A3425), f(.libreria, 5.83, 4.6, 1, 2.4, 0.32, 1.9, 0x5A3425)]
            for k in q.furniture.indices where q.furniture[k].kind == .rack && q.furniture[k].x < 1 { q.furniture[k].turns = 3 }
            q.openings = [Opening(kind: .finestra, wall: 2, s: 2.0, w: 2.6, h: 2.0, z: 0.5), Opening(kind: .porta, wall: 2, s: 4.8)]; p.room = q; pair(box("JBL", "L82 Classic"), 0.4, 1.35, 0.85, Pt(x: 3.0, y: 4.1)); p.speakerFinish = .legno; p.deck = "sl1200"; amp("MODEL 40n")
        }
        p.tidy(); return p
    }
}
