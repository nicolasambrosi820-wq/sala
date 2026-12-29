import Foundation

/// Il museo: una sala per decennio. Gli apparecchi sono quelli che l'app ha in 3D, scelti per ricordare l'epoca: non sono i modelli di allora.
enum Decade: String, CaseIterable, Identifiable {
    case a50, a60, a70, a80, a90, a00, a10, oggi
    var id: String { rawValue }
    var name: String { switch self { case .a50: L("Anni 50"); case .a60: L("Anni 60"); case .a70: L("Anni 70"); case .a80: L("Anni 80"); case .a90: L("Anni 90"); case .a00: L("Anni 2000"); case .a10: L("Anni 2010"); case .oggi: L("Oggi, in salotto") } }
    var say: String { switch self { case .a50: L("Quando bastava una cassa"); case .a60: L("Arrivano in due"); case .a70: L("Il mobile diventa un altare"); case .a80: L("Cassette e dischi d'argento"); case .a90: L("Il cinema entra in casa"); case .a00: L("La musica diventa un file"); case .a10: L("Tornano i dischi"); case .oggi: L("Pochi pezzi, tutto in rete") } }
    var learn: String {
        switch self {
        case .a50: L("Si ascoltava in mono: di casse ne bastava una, qui ne vedi due. I dischi stereo arrivano nei negozi nel 1958.")
        case .a60: L("Lo stereo entra nelle case: due casse, e la voce compare in mezzo dove non c'è niente. Nel 1963 nasce la cassetta.")
        case .a70: L("Ampli grandi, bobine, lancette e casse da pavimento. L'impianto si mette in mostra.")
        case .a80: L("Nel 1982 arriva il CD: niente fruscio e niente puntina. Intanto tutti copiano cassette.")
        case .a90: L("Cinque casse e un sub: i film si sentono intorno. Nel 1992 esce il MiniDisc.")
        case .a00: L("Migliaia di canzoni in tasca. Tanti impianti finiscono in cantina.")
        case .a10: L("Il vinile torna a crescere ogni anno, insieme allo streaming: uno per il gesto, l'altro per la comodità.")
        case .oggi: L("Un apparecchio solo fa da lettore e da ampli. La differenza la fa la stanza, come nel 1958.")
        }
    }
    static func find(_ n: String) -> Decade? { allCases.first { n.hasPrefix($0.name) } }
    var project: Project {
        func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, _ c: UInt32? = nil) -> Furniture { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.color = c; return q }
        func rack(_ c: Cabinet, _ g: [Gear], _ hue: UInt32) -> Furniture { var q = Furniture(kind: .rack, x: 2.4, y: 0.34); q.change(c); q.gear = g; q.color = hue; return q }
        var p = Project(); p.subs = []; p.filter.on = false; p.visit = true; p.mood = Mood(sky: self == .a90 ? .sera : .tramonto)
        var r = Room(); r.poly = [Pt(x: 0, y: 0), Pt(x: 4.8, y: 0), Pt(x: 4.8, y: 5.4), Pt(x: 0, y: 5.4)]; r.ceiling.high = 2.8; r.openings = [Opening(kind: .finestra, wall: 1, s: 2.4, w: 1.5, h: 1.3, z: 0.9, curtain: .leggera), Opening(kind: .porta, wall: 3, s: 0.8)]; r.floor = .parquet
        func set(_ wall: UInt32, _ rug: UInt32, _ sofa: UInt32, _ q: Furniture) { r.wallColor = wall; r.furniture = [f(.tappeto, 2.4, 2.8, 0, 2.8, 2.0, 0.02, rug), q, f(.divano, 2.4, 4.4, 2, 2.1, 0.92, 0.78, sofa), f(.piantana, 0.4, 4.6, 0, 0.4, 0.4, 1.6)] }
        func box(_ b: String, _ n: String, _ z: Double, legno: Bool = false) { p.speaker = Catalog.all.first { $0.brand == b && $0.name == n } ?? Catalog.first; p.speakerZ = z; if legno { p.speakerFinish = .legno } }
        func amp(_ n: String) { if let a = Amps.all.first(where: { $0.name == n }) { p.pick(a) } }
        switch self {
        case .a50: set(0xD8CDB2, 0x6D7F5C, 0x7B4A32, rack(.largo, [.vinili, .ampli, .giradischi, .tuner], 0x6B4226)); box("Klipsch", "Cornwall IV", 0, legno: true); amp("CS600X"); p.deck = "td1601"
        case .a60: set(0xCFDAD3, 0xC7893B, 0x3F6B6B, rack(.largo, [.vinili, .ampli, .giradischi, .tuner], 0x7A4B2A)); box("Klipsch", "Heresy IV", 0, legno: true); amp("CS600X"); p.deck = "td1601"
        case .a70: set(0xD9A566, 0x8E3B1F, 0x9A5B33, rack(.doppio, [.ampli, .tuner, .cassette, .giradischi, .vinili, .eq, .vu, .bobine], 0x5A3425)); box("JBL", "L100 Classic", 0.3, legno: true); amp("MODEL 40n"); p.deck = "sl1200"
        case .a80: set(0xE6E6E8, 0x3C4250, 0x2A2C31, rack(.doppio, [.ampli, .cd, .cassette, .giradischi, .vinili, .tuner, .eq, .spettro], 0x141517)); box("JBL", "L82 Classic", 0.4); amp("PM6007"); p.deck = "sl1200"
        case .a90: set(0xC9BFA8, 0x5B3E48, 0x3E4660, rack(.classico, [.ampli, .cd, .minidisc, .video], 0x26272A)); var tv = f(.tv, 2.4, 0.03, 0, 1.2, 0.06, 0.7); tv.z = 1.25; r.furniture.append(tv); box("Klipsch", "RP-8000F", 0); amp("AVR-X3800H"); p.subs = [Sub(x: 4.4, y: 0.45)]; p.subModel = Catalog.subs.first { $0.name == "SB-2000 Pro" }; p.filter.on = true
        case .a00: set(0xF2F2F0, 0x9AA3AD, 0x55585E, rack(.basso, [.ampli, .server], 0xE8E8E6)); box("B&W", "685", 0.6); amp("PMA-600NE")
        case .a10: set(0xEDE7DC, 0x7E8C6A, 0xB99B6B, rack(.largo, [.vinili, .ampli, .giradischi, .dac], 0xB98B57)); box("Wharfedale", "Diamond 12.1", 0.6, legno: true); amp("Brio"); p.deck = "evo"
        case .oggi: set(0xF4F2EE, 0xD8CFC0, 0x8C9A92, rack(.basso, [.ampli, .giradischi], 0xEDEBE6)); box("KEF", "LS50 Meta", 0.64); amp("Amp Ultra"); p.deck = "planar3"
        }
        p.room = r; p.speakers = [Pt(x: 1.05, y: 0.8), Pt(x: 3.75, y: 0.8)]; p.ear = Pt(x: 2.4, y: 4.15); if self == .a90 { p.apply(.s51) }
        p.tidy(); return p
    }
}
