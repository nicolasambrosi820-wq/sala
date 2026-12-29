import Foundation

/// Impianti pronti da visitare: dodici stanze inventate da noi, con pezzi veri. Si gira, si guarda, si copia quello che piace.
enum Ready: String, CaseIterable, Identifiable {
    case settanta, essenziale, valvole, cinema, jazz, loft, mansarda, monolocale, negozio, anecoica, riverberante, normata
    var id: String { rawValue }
    var name: String { switch self { case .settanta: L("Salotto anni 70"); case .essenziale: L("Essenziale"); case .valvole: L("Sala delle valvole"); case .cinema: L("Cinema in casa"); case .jazz: L("Jazz bar giapponese"); case .loft: L("Loft a New York"); case .mansarda: L("Mansarda"); case .monolocale: L("Monolocale"); case .negozio: L("Negozio hi-fi anni 70"); case .anecoica: L("Camera anecoica"); case .riverberante: L("Camera riverberante"); case .normata: L("Sala d'ascolto da laboratorio") } }
    var say: String { switch self { case .settanta: L("Legno, dischi e casse grandi"); case .essenziale: L("Bianco, pochi pezzi scelti"); case .valvole: L("Luce calda e casse ad alta resa"); case .cinema: L("Cinque casse, sub e schermo grande"); case .jazz: L("Pareti di dischi, e si sta zitti"); case .loft: L("Mattoni, vetrate e tanto spazio"); case .mansarda: L("Travi, tetto basso e pioggia fuori"); case .monolocale: L("Un impianto vero in 23 metri quadri"); case .negozio: L("Il sabato pomeriggio a provare casse"); case .anecoica: L("La stanza senza eco"); case .riverberante: L("La stanza che non smette mai"); case .normata: L("Dove si giudicano le casse") } }
    var icon: String { switch self { case .settanta: "record.circle"; case .essenziale: "square"; case .valvole: "lightbulb"; case .cinema: "popcorn"; case .jazz: "music.note.house"; case .loft: "building.2"; case .mansarda: "house"; case .monolocale: "bed.double"; case .negozio: "storefront"; case .anecoica: "speaker.slash"; case .riverberante: "waveform"; case .normata: "ruler" } }
    var project: Project {
        func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, _ c: UInt32? = nil) -> Furniture { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.color = c; return q }
        func rack(_ c: Cabinet, _ x: Double, _ y: Double, _ g: [Gear], _ hue: UInt32? = nil) -> Furniture { var q = Furniture(kind: .rack, x: x, y: y); q.change(c); q.gear = g; q.color = hue; return q }
        func box(_ w: Double, _ l: Double, _ h: Double) -> Room { var r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: l), Pt(x: 0, y: l)]; r.ceiling.high = h; r.furniture = []; r.openings = []; return r }
        func box(_ b: String, _ n: String) -> SpeakerModel { Catalog.all.first { $0.brand == b && $0.name == n } ?? Catalog.first }
        func amp(_ n: String) -> AmpModel? { Amps.all.first { $0.name == n } }
        var p = Project(); p.subs = []; p.filter.on = false; p.visit = true
        switch self {
        case .jazz, .loft, .mansarda, .monolocale, .negozio, .anecoica, .riverberante, .normata: return Ready.more(self)
        case .settanta:
            var r = box(4.8, 5.4, 2.7); r.wallColor = 0xE4D3B4; r.floor = .parquet; let sofa = f(.divano, 2.4, 4.45, 2, 2.3, 0.95, 0.8, 0x9A5B33)
            r.furniture = [f(.tappeto, 2.4, 2.9, 0, 3.0, 2.2, 0.02, 0xB5673A), rack(.largo, 2.4, 0.33, [.vinili, .vinili, .giradischi, .ampli]), sofa, f(.libreria, 4.62, 3.9, 1, 1.4, 0.32, 1.9), f(.piantana, 0.4, 4.4, 0, 0.4, 0.4, 1.6), f(.pianta, 4.35, 0.45, 0, 0.45, 0.45, 1.2)]
            r.openings = [Opening(kind: .finestra, wall: 1, s: 2.2, w: 1.5, h: 1.3, z: 0.9, curtain: .leggera), Opening(kind: .porta, wall: 3, s: 0.8)]
            p.room = r; p.speaker = box("JBL", "L100 Classic"); p.speakerFinish = .legno; p.speakerZ = 0.3; p.speakers = [Pt(x: 1.1, y: 0.75), Pt(x: 3.7, y: 0.75)]; p.ear = Pt(x: 2.4, y: 4.2); p.deck = "td1601"; amp("MODEL 40n").map { p.pick($0) }; p.mood = Mood(sky: .tramonto)
        case .essenziale:
            var r = box(4.2, 4.8, 2.7); r.wallColor = 0xF7F6F3; let sofa = f(.divano, 2.1, 3.95, 2, 2.1, 0.92, 0.75, 0xD9D5CC)
            r.furniture = [f(.tappeto, 2.1, 2.6, 0, 2.6, 1.8, 0.02, 0xE8E4DB), rack(.basso, 2.1, 0.33, [.ampli, .giradischi], 0xEDEBE6), sofa, f(.pianta, 3.8, 0.45, 0, 0.45, 0.45, 1.3)]
            r.openings = [Opening(kind: .finestra, wall: 1, s: 2.0, w: 1.8, h: 1.5, z: 0.7, curtain: .leggera), Opening(kind: .porta, wall: 3, s: 0.7)]
            p.room = r; p.speaker = box("KEF", "LS50 Meta"); p.speakerFinish = .bianco; p.speakerZ = 0.66; p.speakers = [Pt(x: 0.95, y: 0.75), Pt(x: 3.25, y: 0.75)]; p.ear = Pt(x: 2.1, y: 3.7); p.deck = "planar3"; p.deckHue = 1; amp("Brio").map { p.pick($0) }
        case .valvole:
            var r = box(5.0, 5.8, 2.9); r.wallColor = 0x4B5A52; let sofa = f(.poltrona, 2.5, 4.4, 2, 0.95, 0.95, 0.95, 0x6B3B22)
            r.furniture = [f(.tappeto, 2.5, 3.0, 0, 2.8, 2.0, 0.02, 0x7A3B2C), rack(.vetro, 2.5, 0.35, [.cd, .vuoto, .vuoto, .ampli]), rack(.classico, 4.62, 2.9, [.vinili, .vuoto, .vuoto, .giradischi], 0x5A3425), sofa, f(.piantana, 0.45, 4.6, 0, 0.4, 0.4, 1.6), f(.libreria, 0.18, 3.0, 3, 1.6, 0.32, 2.0, 0x5A3425)]
            r.furniture[2].turns = 1
            r.openings = [Opening(kind: .finestra, wall: 1, s: 4.7, w: 1.1, h: 1.4, z: 0.9, curtain: .pesante), Opening(kind: .porta, wall: 2, s: 0.8)]
            p.room = r; p.speaker = box("Klipsch", "Cornwall IV"); p.speakerFinish = .legno; p.speakerZ = 0; p.speakers = [Pt(x: 1.0, y: 0.8), Pt(x: 4.0, y: 0.8)]; p.ear = Pt(x: 2.5, y: 4.3); p.deck = "sl1200"; amp("CS600X").map { p.pick($0) }; p.mood = Mood(sky: .sera)
        case .cinema:
            var r = box(4.8, 5.6, 2.6); r.wallColor = 0x3A4048; r.floor = .moquette; var tv = f(.tv, 2.4, 0.03, 0, 1.9, 0.05, 1.09); tv.z = 0.75; let sofa = f(.divano, 2.4, 4.1, 2, 2.6, 1.0, 0.82, 0x3E4148)
            r.furniture = [tv, f(.mobileTV, 2.4, 0.28, 0, 1.9, 0.46, 0.45), f(.tappeto, 2.4, 2.4, 0, 3.0, 2.0, 0.02, 0x565B63), sofa]
            r.openings = [Opening(kind: .porta, wall: 1, s: 5.0)]
            p.room = r; p.speaker = box("Klipsch", "RP-8000F"); p.speakerFinish = .nero; p.speakerZ = 0; p.speakers = [Pt(x: 0.95, y: 0.7), Pt(x: 3.85, y: 0.7)]; p.ear = Pt(x: 2.4, y: 3.9); p.subs = [Sub(x: 4.4, y: 0.45)]; p.subModel = Catalog.subs.first { $0.name == "SB-2000 Pro" }; p.filter.on = true; amp("AVR-X3800H").map { p.pick($0) }; p.apply(.s51); p.mood = Mood(sky: .sera, strip: 0x4F7BFF)
        }
        p.tidy(); return p
    }
}
