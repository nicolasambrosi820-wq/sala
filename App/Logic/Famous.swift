import Foundation

/// Studi veri ricostruiti da foto, articoli e descrizioni di chi li ha progettati. Le misure esatte non sono pubbliche: sono stime, e si dice.
enum Famous: String, CaseIterable, Identifiable {
    case angeles, lago, londra, cameretta
    var id: String { rawValue }
    var name: String {
        switch self { case .angeles: L("Regia di Los Angeles, 1982"); case .lago: L("Regia sul lago, 1978"); case .londra: L("Regia di Londra, anni 60"); case .cameretta: L("Cameretta con studio, 2019") }
    }
    var icon: String { switch self { case .angeles: "slider.vertical.3"; case .lago: "mountain.2"; case .londra: "dial.medium"; case .cameretta: "bed.double" } }

    /// Monitor da parete degli anni 70: due woofer da 38 cm e una tromba.
    static var wall: SpeakerModel {
        SpeakerModel(brand: "", name: "Monitor da regia", h: 787, w: 1143, d: 500, f3: 38, order: 4, cones: [Cone(mm: 380, y: 0.35, x: 0.28), Cone(mm: 380, y: 0.35, x: 0.72), Cone(mm: 250, y: 0.78, x: 0.5, kind: .horn)], form: "m", look: "f=nero c=noce")
    }
    /// Armadio con un coassiale da 38 cm, appoggiato quasi a terra.
    static var cabinet: SpeakerModel {
        SpeakerModel(brand: "", name: "Monitor coassiale", h: 930, w: 660, d: 460, f3: 50, order: 4, cones: [Cone(mm: 380, y: 0.6, x: 0.5, kind: .coax)], form: "m", look: "f=grigio c=grigio")
    }
    var project: Project {
        func f(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ w: Double, _ d: Double, _ h: Double, _ z: Double = 0) -> Furniture { var q = Furniture(kind: k, x: x, y: y, turns: t); q.w = w; q.d = d; q.h = h; q.z = z; return q }
        var p = Project(), r = Room(); r.furniture = []; r.openings = []; p.subs = []; p.filter.on = false
        switch self {
        case .angeles, .lago:
            // Pianta che si allarga, monitor a filo sopra il vetro, soffitto duro che scende fino a 2,13 m, fondo assorbente.
            let area = self == .angeles ? 47.0 : 38.0, k = (area / 45.85).squareRoot(), wf = 5.4 * k, wr = 7.0 * k, len = 7.2 * k, sv = 2.6 * k, o = (wr - wf) / 2, cx = wr / 2, ey = 3.05 * k
            r.poly = [Pt(x: o, y: 0), Pt(x: o + wf, y: 0), Pt(x: wr, y: sv), Pt(x: wr, y: len), Pt(x: 0, y: len), Pt(x: 0, y: sv)]
            r.walls = [self == .angeles ? .legno : .mattone, .legno, .trappola, .fonda, .trappola, .legno]; r.floor = .moquette; r.top = .legno; r.ceiling = Ceiling(kind: .press, high: self == .angeles ? 3.1 : 2.7, low: 2.13)
            r.openings = [Opening(kind: .finestra, wall: 0, s: wf / 2, w: 2.4, h: 0.75, z: 0.9)]
            var desk = f(.tavolo, cx, ey - 0.78, 0, self == .angeles ? 3.6 : 3.0, 0.95, 0.85); desk.raked = true; desk.color = 0x2C2F35
            r.furniture = [desk, f(.divano, cx, len - 0.75, 2, 2.6, 0.95, 0.8), f(.sedia, cx, ey + 0.05, 2, 0.6, 0.6, 1.0)]
            if self == .angeles {
                // Rack degli effetti ai lati del divano, diffusori sul fondo e pannelli morbidi di fianco al banco.
                for s in [-1.0, 1] { var q = f(.rack, cx + s * 1.95, len - 0.42, 2, 0.6, 0.5, 1.15); q.gear = [.ampli, .cd, .ampli, .vuoto]; r.furniture.append(q) }
                func pad(_ kind: PanelKind, _ wall: Int, _ s: Double, _ w: Double, _ h: Double, _ z: Double) { var q = AcousticPanel(kind: kind, wall: wall); q.s = s; q.w = w; q.h = h; q.z = z; r.panels.append(q) }
                for s in [-0.95, 0, 0.95] { pad(.diffusore, 3, wr / 2 + s, 0.9, 1.1, 1.65) }
                let l = hypot(o, sv); for q in [0.42, 0.75] { pad(.spesso, 1, l * q, 0.6, 1.2, 1.25); pad(.spesso, 5, l * (1 - q), 0.6, 1.2, 1.25) }
            }
            p.room = r; p.speaker = Self.wall; p.speakerZ = 1.45; let half = 1.68 * k; p.speakers = [Pt(x: cx - half, y: 0.27), Pt(x: cx + half, y: 0.27)]; p.ear = Pt(x: cx, y: ey); p.earZ = 1.2; p.flush = true; p.speakerFinish = .legno
            // In quelle regie l'equalizzatore era parte dell'impianto.
            p.tuned = true; p.eqOn = true; p.eq = self == .angeles ? [Band(f: 46.3, g: -6, q: 2.1), Band(f: 120.7, g: -5, q: 6.1)] : [Band(f: 50.2, g: -6.5, q: 1.6)]
        case .londra:
            let w = 5.2, len = 4.9, cx = w / 2, ey = 2.3
            r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: len), Pt(x: 0, y: len)]; r.walls = [.gesso, .gesso, .tenda, .gesso]; r.floor = .parquet; r.top = .tenda; r.ceiling.high = 2.9
            r.openings = [Opening(kind: .finestra, wall: 0, s: cx, w: 2.0, h: 1.0, z: 1.1), Opening(kind: .porta, wall: 1, s: len - 0.8)]
            var desk = f(.tavolo, cx, ey - 0.7, 0, 1.8, 0.8, 0.85); desk.raked = true; desk.color = 0x7F8C84
            r.furniture = [desk, f(.armadio, w - 0.32, len * 0.5, 1, 1.4, 0.6, 1.4), f(.sedia, cx, ey + 0.05, 2, 0.5, 0.5, 0.9)]
            p.room = r; p.speaker = Self.cabinet; p.speakerZ = 0.5; p.speakers = [Pt(x: cx - 1.35, y: 0.35), Pt(x: cx + 1.35, y: 0.35)]; p.ear = Pt(x: cx, y: ey); p.earZ = 1.2
        case .cameretta:
            let w = 3.4, len = 3.8, cx = w / 2
            r.poly = [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: len), Pt(x: 0, y: len)]; r.walls = [.gesso, .gesso, .gesso, .gesso]; r.floor = .parquet; r.top = .gesso; r.ceiling.high = 2.45
            r.openings = [Opening(kind: .finestra, wall: 3, s: 1.6, w: 1.1, h: 1.1, z: 1.0, curtain: .pesante), Opening(kind: .porta, wall: 2, s: 0.6)]
            r.furniture = [f(.tappeto, cx, 1.75, 0, 2.0, 1.5, 0.01), f(.scrivania, cx, 0.38, 0, 1.5, 0.7, 0.74), f(.letto, w - 0.55, len - 1.0, 2, 1.0, 1.9, 0.55), f(.libreria, 0.42, 0.17, 0, 0.7, 0.3, 1.9), f(.armadio, w - 0.31, 1.35, 1, 1.45, 0.6, 1.25), f(.sedia, cx, 1.2, 2, 0.55, 0.55, 0.95)]
            p.room = r; p.speaker = Catalog.speakers.first { $0.name == "HS5" } ?? Catalog.first; p.speakerZ = 0.86; p.speakers = [Pt(x: cx - 0.55, y: 0.28), Pt(x: cx + 0.55, y: 0.28)]; p.ear = Pt(x: cx, y: 1.15); p.earZ = 1.15
            p.subs = [Sub(x: 0.3, y: 0.62)]; p.subModel = Catalog.all.first { $0.name == "HS8S" }; p.filter.on = true; p.filter.fc = 90
            // Le casse stanno sulla scrivania.
            if let d = p.room.furniture.first(where: { $0.kind == .scrivania }) { for n in 0...1 { if let r = p.bestSeat(.speaker(n), on: d) { p.seat(.speaker(n), r) } }; p.speakers = [Pt(x: cx - 0.55, y: 0.24), Pt(x: cx + 0.55, y: 0.24)] }
        }
        return p
    }
}
