import Foundation

struct Pt: Codable, Equatable, Hashable { var x: Double; var y: Double }

enum CeilingKind: String, Codable, CaseIterable, Identifiable {
    case flat, slope, gable
    var id: String { rawValue }
    var name: String { switch self { case .flat: "Piano"; case .slope: "Mansarda"; case .gable: "Due falde" } }
}
struct Ceiling: Codable, Equatable { var kind = CeilingKind.flat; var high = 3.0; var low = 1.6; var alongX = true }

enum Look: String { case plain, wood, cloth, tile, brick, glass, open }
enum Mat: String, Codable, CaseIterable, Identifiable {
    case muro, mattone, gesso, vetro, legno, parquet, piastrelle, moquette, tenda, trappola, aperto
    var id: String { rawValue }
    var name: String {
        switch self {
        case .muro: "Muro intonacato"; case .mattone: "Mattone o cemento"; case .gesso: "Cartongesso"; case .vetro: "Finestra o vetro"; case .legno: "Pannelli di legno"; case .parquet: "Parquet"
        case .piastrelle: "Piastrelle"; case .moquette: "Moquette o tappeto"; case .tenda: "Tenda pesante"; case .trappola: "Pannelli per bassi"; case .aperto: "Aperto"
        }
    }
    /// Assorbimento tipico a 125 Hz, valori da manuale.
    var alpha: Double {
        switch self { case .muro: 0.02; case .mattone: 0.01; case .gesso: 0.25; case .vetro: 0.2; case .legno: 0.28; case .parquet: 0.12; case .piastrelle: 0.01; case .moquette: 0.04; case .tenda: 0.1; case .trappola: 0.6; case .aperto: 0.99 }
    }
    /// Assorbimento a 500 Hz: serve per il rimbombo.
    var mid: Double { switch self { case .muro: 0.03; case .mattone: 0.03; case .gesso: 0.05; case .vetro: 0.06; case .legno: 0.1; case .parquet: 0.07; case .piastrelle: 0.015; case .moquette: 0.2; case .tenda: 0.5; case .trappola: 0.9; case .aperto: 1 } }
    var hex: UInt32 {
        switch self { case .muro: 0xFAF8F4; case .mattone: 0xC98F74; case .gesso: 0xFBFBFA; case .vetro: 0xCFE6F2; case .legno: 0xC79C6B; case .parquet: 0xDCC3A0; case .piastrelle: 0xE9EAE9; case .moquette: 0xCFD2D6; case .tenda: 0xB9C0CC; case .trappola: 0x7D848E; case .aperto: 0xFFFFFF }
    }
    var look: Look {
        switch self { case .muro, .gesso: .plain; case .mattone: .brick; case .vetro: .glass; case .legno, .parquet: .wood; case .piastrelle: .tile; case .moquette, .tenda, .trappola: .cloth; case .aperto: .open }
    }
}

enum FurnitureKind: String, Codable, CaseIterable, Identifiable {
    case letto, lettoDoppio, scrivania, armadio, divano, libreria, mobileTV, tappeto
    var id: String { rawValue }
    var name: String { switch self { case .letto: "Letto"; case .lettoDoppio: "Letto doppio"; case .scrivania: "Scrivania"; case .armadio: "Armadio"; case .divano: "Divano"; case .libreria: "Libreria"; case .mobileTV: "Mobile TV"; case .tappeto: "Tappeto" } }
    var icon: String { switch self { case .letto, .lettoDoppio: "bed.double"; case .scrivania: "table.furniture"; case .armadio: "cabinet"; case .divano: "sofa"; case .libreria: "books.vertical"; case .mobileTV: "tv"; case .tappeto: "rectangle" } }
    /// Larghezza, profondità, altezza in metri.
    var size: (w: Double, d: Double, h: Double) { switch self { case .letto: (1, 2, 0.5); case .lettoDoppio: (1.7, 2.05, 0.5); case .scrivania: (1.3, 0.65, 0.74); case .armadio: (1.2, 0.6, 2.1); case .divano: (1.9, 0.9, 0.75); case .libreria: (0.9, 0.32, 1.9); case .mobileTV: (1.5, 0.42, 0.45); case .tappeto: (2, 1.4, 0.02) } }
    /// Grande e rigido: cambia i bassi.
    var solid: Bool { self == .armadio || self == .libreria || self == .mobileTV }
}
struct Furniture: Codable, Equatable, Identifiable { var id = UUID(); var kind: FurnitureKind; var x: Double; var y: Double; var turns = 0 }

/// Trattamento acustico appeso ai muri o messo negli angoli.
enum PanelKind: String, Codable, CaseIterable, Identifiable {
    case sottile, spesso, trappola, accordato
    var id: String { rawValue }
    var name: String { switch self { case .sottile: "Pannello 5 cm"; case .spesso: "Pannello 10 cm"; case .trappola: "Trappola d'angolo"; case .accordato: "Pannello accordato" } }
    var info: String { switch self { case .sottile: "Toglie il rimbombo di voce e acuti"; case .spesso: "Voce, acuti e un po' di medio-bassi"; case .trappola: "Lana da 35 cm nell'angolo, per i bassi"; case .accordato: "Cassa con membrana, tagliata su una risonanza" } }
    /// Valori tipici: sotto gli 80 Hz e a 500 Hz.
    var low: Double { switch self { case .sottile: 0.04; case .spesso: 0.12; case .trappola: 0.4; case .accordato: 0.5 } }
    var mid: Double { switch self { case .sottile: 0.85; case .spesso: 1; case .trappola: 0.95; case .accordato: 0.15 } }
    /// Larghezza, altezza e spessore in metri.
    var size: (w: Double, h: Double, d: Double) { switch self { case .sottile: (0.6, 1.2, 0.05); case .spesso: (0.6, 1.2, 0.1); case .trappola: (0.5, 2.4, 0.35); case .accordato: (0.6, 1.2, 0.15) } }
}
/// `s` è la distanza del centro dall'inizio della parete; la trappola occupa l'angolo d'inizio.
struct AcousticPanel: Codable, Equatable, Identifiable { var id = UUID(); var kind: PanelKind; var wall: Int; var s = 0.0; var z = 1.1 }

struct Room: Codable, Equatable {
    var poly = [Pt(x: 0, y: 0), Pt(x: 4, y: 0), Pt(x: 4, y: 3), Pt(x: 0, y: 3)]
    var ceiling = Ceiling()
    var walls: [Mat] = [.muro, .muro, .muro, .muro]
    var floor = Mat.parquet
    var top = Mat.muro
    var furniture = [Furniture(kind: .lettoDoppio, x: 2.96, y: 2.1, turns: 1), Furniture(kind: .mobileTV, x: 1.5, y: 0.28)]

    var panels: [AcousticPanel] = []

    var bounds: (x0: Double, y0: Double, x1: Double, y1: Double) {
        let xs = poly.map(\.x), ys = poly.map(\.y); return (xs.min() ?? 0, ys.min() ?? 0, xs.max() ?? 1, ys.max() ?? 1)
    }
    func contains(_ x: Double, _ y: Double) -> Bool {
        var r = false; var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > y) != (b.y > y), x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x { r.toggle() }
            j = i
        }
        return r
    }
    func height(_ x: Double, _ y: Double) -> Double {
        let c = ceiling, b = bounds
        if c.kind == .flat { return c.high }
        let t = c.alongX ? (x - b.x0) / max(0.01, b.x1 - b.x0) : (y - b.y0) / max(0.01, b.y1 - b.y0)
        return c.kind == .slope ? c.low + (c.high - c.low) * t : c.low + (c.high - c.low) * (1 - abs(2 * t - 1))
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
    var name: String { switch self { case .rettangolo: "Rettangolo"; case .elle: "A L"; case .ti: "A T"; case .trapezio: "Trapezio"; case .taglio: "Angolo tagliato" } }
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

struct Cone: Codable, Equatable, Hashable { var mm: Double; var y: Double }
struct SpeakerModel: Codable, Equatable, Hashable, Identifiable {
    var brand: String; var name: String; var h: Double; var w: Double; var d: Double; var f3: Double; var order = 2; var cones: [Cone]
    var id: String { brand + name }
    var full: String { brand.isEmpty ? name : brand + " " + name }
}
enum Finish: String, Codable, CaseIterable, Identifiable { case nero, bianco, legno; var id: String { rawValue }; var name: String { rawValue.capitalized } }

struct Woofer: Codable, Equatable { var name = "Eminence LAB 12"; var fs = 22.0; var qts = 0.38; var qes = 0.39; var vas = 125.2; var re = 4.29; var sd = 506.7; var xmax = 13.0; var pe = 400.0 }
enum BoxKind: String, Codable, CaseIterable, Identifiable {
    case chiusa, reflex, passabanda, tromba
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var info: String { switch self { case .chiusa: "Semplice e precisa. Scende piano, sbagliare è difficile."; case .reflex: "Un tubo la fa suonare più forte in basso. Sotto l'accordo serve un filtro."; case .passabanda: "L'altoparlante è nascosto, suona solo il tubo. Forte in una banda stretta."; case .tromba: "La più forte di tutte, ma enorme se deve scendere." } }
}
struct Box: Codable, Equatable {
    var kind = BoxKind.chiusa
    /// Passabanda: parte del volume dietro il cono. Tromba: gola e bocca in cm², lunghezza in metri.
    var rear = 0.5; var throat = 350.0; var mouth = 2500.0; var horn = 2.2
    var wood = Wood.mdf; var braces = 1; var ports = 1
    var reflex: Bool { kind == .reflex }; var w = 40.0; var h = 45.0; var d = 40.0; var t = 2.2; var loss = 5.0; var fb = 22.0; var port = 10.0; var watt = 200.0
    var litres: Double { max(1, max(0, (w - 2 * t) * (h - 2 * t) * (d - 2 * t) / 1000) - loss) }
}
enum Slope: String, Codable, CaseIterable, Identifiable { case bw1, lr2, bw3, lr4; var id: String { rawValue }; var name: String { switch self { case .bw1: "6 dB"; case .lr2: "12 dB"; case .bw3: "18 dB"; case .lr4: "24 dB" } } }
struct SubFilter: Codable, Equatable { var on = true; var slope = Slope.lr4; var fc = 80.0; var gain = 0.0; var delay = 0.0; var invert = false }
struct Passive: Codable, Equatable { var slope = Slope.lr2; var fc = 2500.0; var ohm = 8.0 }
struct Band: Codable, Equatable, Hashable { var f: Double; var g: Double; var q: Double }

enum Wood: String, Codable, CaseIterable, Identifiable {
    case mdf, betulla, truciolare, osb, rovere
    var id: String { rawValue }
    var name: String { switch self { case .mdf: "MDF"; case .betulla: "Multistrato di betulla"; case .truciolare: "Truciolare"; case .osb: "OSB"; case .rovere: "Rovere massello" } }
    /// Kg per metro cubo.
    var density: Double { switch self { case .mdf: 750; case .betulla: 680; case .truciolare: 650; case .osb: 620; case .rovere: 710 } }
    var info: String { switch self { case .mdf: "Il più usato: sordo, preciso, economico. Teme l'acqua."; case .betulla: "Leggero e rigidissimo, regge le viti. Costa di più."; case .truciolare: "Economico, bordi fragili."; case .osb: "Robusto ma ruvido, per prove e cantina."; case .rovere: "Bello, ma si muove con l'umidità: meglio impiallacciare." } }
}
struct Sub: Codable, Equatable { var x: Double; var y: Double; var turns = 0 }
struct Project: Codable, Equatable {
    var room = Room()
    var speaker: SpeakerModel = Catalog.speakers[0]
    var speakerZ = 0.6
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
    var eqOn = false
    var eq: [Band] = []
    /// Cassa principale costruita da te.
    var mainBox = Box(w: 21, h: 36, d: 28, t: 1.9, loss: 1.2, fb: 48, port: 5, watt: 50)
    var mainWoofer = Woofer(name: "Woofer da 6,5 pollici", fs: 45, qts: 0.38, qes: 0.42, vas: 25, re: 5.8, sd: 135, xmax: 5, pe: 60)
    var tweeter = "Tweeter da 1 pollice"
    var lowCut = 18.0
    var stepSub = 0
    var stepMain = 0
    var format = Format.stereo
    var extras: [Extra] = []
    var amp = Amp()
    var sens = 87.0
    var prices: [String: Double] = [:]

    /// Le casse costruite, come modello da mettere nella stanza.
    var mainLook: SpeakerModel { let k = Project.grow(mainBox); return SpeakerModel(brand: "", name: "Le tue casse", h: mainBox.h * 10 * k, w: mainBox.w * 10 * k, d: mainBox.d * 10 * k, f3: max(15, Audio.f3(mainWoofer, mainBox).rounded()), cones: [Cone(mm: 25, y: 0.83), Cone(mm: (mainWoofer.sd / .pi).squareRoot() * 22, y: 0.38)]) }
    /// La tromba ripiegata ingrandisce la cassa: il suo volume si aggiunge a quello della camera.
    static func grow(_ b: Box) -> Double { b.kind == .tromba ? cbrt((b.w * b.h * b.d / 1000 + Build.hornLitres(b) * 1.25) / (b.w * b.h * b.d / 1000)) : 1 }
    /// Il sub da disegnare: modello scelto o cassa progettata.
    var subLook: SpeakerModel {
        subModel ?? SpeakerModel(brand: "", name: "La tua cassa", h: box.h * 10 * Project.grow(box), w: box.w * 10 * Project.grow(box), d: box.d * 10 * Project.grow(box), f3: 0, cones: box.kind == .passabanda ? [] : [Cone(mm: (woofer.sd / .pi).squareRoot() * 2 * 10 * 1.1, y: box.kind == .chiusa ? 0.5 : 0.62)])
    }
}

enum Item: Hashable { case speaker(Int), sub(Int), extra(String), furniture(UUID), ear }

extension Project {
    func position(_ i: Item) -> Pt? {
        switch i {
        case .ear: ear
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
        case .sub(let n): if subs.indices.contains(n) { subs[n].x = p.x; subs[n].y = p.y }
        case .furniture(let id): if let k = room.furniture.firstIndex(where: { $0.id == id }) { room.furniture[k].x = p.x; room.furniture[k].y = p.y }
        }
    }
    /// Metà ingombro in pianta.
    func half(_ i: Item) -> (Double, Double) {
        switch i {
        case .ear: return (0.12, 0.12)
        case .extra: return (0.11, 0.11)
        case .speaker: let r = max(speaker.w, speaker.d) / 2000; return (r, r)
        case .sub(let n): let m = subLook, t = subs.indices.contains(n) ? subs[n].turns % 2 : 0; return t == 1 ? (m.d / 2000, m.w / 2000) : (m.w / 2000, m.d / 2000)
        case .furniture(let id):
            guard let f = room.furniture.first(where: { $0.id == id }) else { return (0.1, 0.1) }
            let s = f.kind.size; return f.turns % 2 == 1 ? (s.d / 2, s.w / 2) : (s.w / 2, s.d / 2)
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
        case .extra(let c): guard let e = extras.first(where: { $0.id == c }), !e.ch.top else { return nil }; return (e.z - 0.15, e.z + 0.15)
        case .speaker: return (0, speakerZ + speaker.h / 1000)
        case .sub: return (0, subLook.h / 1000)
        case .furniture(let id): guard let f = room.furniture.first(where: { $0.id == id }), f.kind != .tappeto else { return nil }; return (0, f.kind.size.h)
        }
    }
    /// La cassa sta sopra un mobile: niente piedistallo.
    func onFurniture(_ k: Int) -> Bool { let c = speakers[k]; return room.furniture.contains { f in let (a, b) = half(.furniture(f.id)); return f.kind != .tappeto && abs(c.x - f.x) < a && abs(c.y - f.y) < b && speakerZ >= f.kind.size.h - 0.03 } }
    var items: [Item] { speakers.indices.map { .speaker($0) } + subs.indices.map { .sub($0) } + room.furniture.map { .furniture($0.id) } + extras.map { .extra($0.id) } }
    /// Vero se in quel punto entrerebbe dentro un altro oggetto.
    func collides(_ i: Item, _ x: Double, _ y: Double, against: [Item]? = nil) -> Bool {
        guard let s = span(i) else { return false }; let (a, b) = half(i)
        return (against ?? items).contains { o in
            guard o != i, let t = span(o), let q = position(o) else { return false }; let (c, d) = half(o)
            // Cassa appoggiata sopra un mobile: va bene.
            if case .speaker = i, case .furniture = o, speakerZ >= t.1 - 0.03 { return false }
            if case .speaker = o, case .furniture = i, speakerZ >= s.1 - 0.03 { return false }
            if t.0 >= s.1 - 0.005 || s.0 >= t.1 - 0.005 { return false }
            return abs(x - q.x) < a + c - 0.005 && abs(y - q.y) < b + d - 0.005
        }
    }
    /// Il punto valido più vicino a quello chiesto.
    func placed(_ i: Item, _ p: Pt, against: [Item]? = nil) -> Pt {
        let (a, b) = half(i), B = room.bounds
        func lim(_ v: Double, _ lo: Double, _ hi: Double) -> Double { lo > hi ? (lo + hi) / 2 : min(hi, max(lo, v)) }
        var o = Pt(x: lim(p.x, B.x0 + a, B.x1 - a), y: lim(p.y, B.y0 + b, B.y1 - b))
        // Vicino al muro si appoggia.
        if case .furniture = i { if o.x - B.x0 - a < 0.1 { o.x = B.x0 + a } else if B.x1 - a - o.x < 0.1 { o.x = B.x1 - a }; if o.y - B.y0 - b < 0.1 { o.y = B.y0 + b } else if B.y1 - b - o.y < 0.1 { o.y = B.y1 - b } }
        func ok(_ x: Double, _ y: Double) -> Bool { fits(x, y, a, b) && !collides(i, x, y, against: against) }
        if ok(o.x, o.y) { return o }
        var r = 0.04
        while r < 8 { for k in 0..<36 { let t = Double(k) * .pi / 18, x = o.x + r * cos(t), y = o.y + r * sin(t); if ok(x, y) { return Pt(x: x, y: y) } }; r += 0.04 }
        r = 0; while r < 8 { for k in 0..<36 { let t = Double(k) * .pi / 18, x = o.x + r * cos(t), y = o.y + r * sin(t); if fits(x, y, a, b) { return Pt(x: x, y: y) } }; r += 0.04 }
        return o
    }
    mutating func tidy() {
        room.panels = room.panels.filter { room.poly.indices.contains($0.wall) }.map { q in var p = q; if p.kind != .trappola { let w = p.kind.size.w / 2, l = room.length(p.wall); p.s = min(max(w, l - w), max(w, p.s)); p.z = min(max(0.62, room.ceiling.high - 0.62), max(0.62, p.z)) }; return p }
        for k in room.furniture.indices {
            let done = room.furniture[..<k].map { Item.furniture($0.id) }, i = Item.furniture(room.furniture[k].id), p = Pt(x: room.furniture[k].x, y: room.furniture[k].y); var q = placed(i, p, against: done); let h = half(i)
            if !fits(q.x, q.y, h.0, h.1) { room.furniture[k].turns += 1; q = placed(i, p, against: done); let n = half(i); if !fits(q.x, q.y, n.0, n.1) { room.furniture[k].turns -= 1 } }
            move(i, to: q)
        }
        var done = room.furniture.map { Item.furniture($0.id) }
        for n in speakers.indices { speakers[n] = placed(.speaker(n), speakers[n], against: done); done.append(.speaker(n)) }
        for n in subs.indices { let q = placed(.sub(n), Pt(x: subs[n].x, y: subs[n].y), against: done); subs[n].x = q.x; subs[n].y = q.y; done.append(.sub(n)) }
        for e in extras { let q = placed(.extra(e.id), Pt(x: e.x, y: e.y)); move(.extra(e.id), to: q) }
        ear = placed(.ear, ear); earZ = min(earZ, max(0.4, room.height(ear.x, ear.y) - 0.1))
    }
}

extension Project {
    /// Mette un mobile nuovo contro il primo tratto di muro libero, con la schiena al muro.
    mutating func add(_ kind: FurnitureKind, id: UUID = UUID()) {
        let b = room.bounds, cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2; room.furniture.append(Furniture(id: id, kind: kind, x: cx, y: cy)); let k = room.furniture.count - 1, i = Item.furniture(id)
        if kind != .tappeto { for t in [0, 3, 1, 2] {
            room.furniture[k].turns = t; let (w, d) = half(i), along = t % 2 == 0, lo = along ? b.x0 + w : b.y0 + d, hi = along ? b.x1 - w : b.y1 - d; if lo > hi { continue }
            for s in stride(from: 0.0, through: 1, by: 0.05) { let v = lo + (hi - lo) * s, p = along ? Pt(x: v, y: t == 0 ? b.y0 + d : b.y1 - d) : Pt(x: t == 3 ? b.x0 + w : b.x1 - w, y: v); if fits(p.x, p.y, w, d), !collides(i, p.x, p.y) { move(i, to: p); return } }
        }; room.furniture[k].turns = 0 }
        move(i, to: placed(i, Pt(x: cx, y: cy)))
    }
}

enum Catalog {
    private static func s(_ b: String, _ n: String, _ h: Double, _ w: Double, _ d: Double, _ f: Double, _ c: [(Double, Double)]) -> SpeakerModel { SpeakerModel(brand: b, name: n, h: h, w: w, d: d, f3: f, cones: c.map { Cone(mm: $0.0, y: $0.1) }) }
    private static func u(_ b: String, _ n: String, _ h: Double, _ w: Double, _ d: Double, _ f: Double, _ inch: Double, _ o: Int = 2) -> SpeakerModel { SpeakerModel(brand: b, name: n, h: h, w: w, d: d, f3: f, order: o, cones: [Cone(mm: inch * 25.4, y: 0.5)]) }
    /// Misure in mm e limite basso dichiarato dal produttore.
    static let speakers: [SpeakerModel] = [
        s("B&W", "685 S2", 345, 190, 324, 52, [(25, 0.82), (165, 0.42)]), s("B&W", "686 S2", 315, 160, 229, 62, [(25, 0.82), (130, 0.5)]), s("B&W", "683 S2", 985, 190, 364, 52, [(25, 0.93), (150, 0.8), (165, 0.6), (165, 0.4)]),
        s("B&W", "685", 340, 198, 331, 49, [(25, 0.82), (165, 0.42)]), s("B&W", "686", 265, 170, 284, 55, [(25, 0.82), (130, 0.42)]), s("B&W", "684", 985, 198, 340, 44, [(25, 0.93), (165, 0.79), (165, 0.59)]), s("B&W", "703 S2", 990, 200, 300, 46, [(25, 0.93), (150, 0.8), (165, 0.6), (165, 0.4)]),
        s("KEF", "Q150", 303, 180, 278, 51, [(130, 0.5)]), s("KEF", "Q350", 358, 210, 306, 63, [(165, 0.5)]), s("KEF", "Q550", 873, 180, 278, 58, [(130, 0.75), (130, 0.92), (130, 0.58), (130, 0.41)]), s("KEF", "Q750", 923, 210, 306, 48, [(165, 0.7), (165, 0.89), (165, 0.51), (165, 0.32)]), s("KEF", "LS50 Meta", 302, 200, 280, 58, [(130, 0.5)]),
        s("Yamaha", "HS5", 285, 170, 222, 74, [(25, 0.8), (127, 0.38)]), s("Yamaha", "HS7", 332, 210, 284, 55, [(25, 0.8), (165, 0.38)]), s("Yamaha", "HS8", 390, 250, 334, 47, [(25, 0.82), (203, 0.37)]),
        s("Generica", "Da scaffale piccola", 260, 160, 200, 70, [(25, 0.82), (130, 0.38)]), s("Generica", "Da scaffale grande", 380, 220, 300, 48, [(25, 0.83), (165, 0.4)]), s("Generica", "Da pavimento", 1000, 200, 320, 40, [(25, 0.93), (165, 0.79), (165, 0.6)]),
    ]
    static let subs: [SpeakerModel] = [
        u("SVS", "SB-1000 Pro", 343, 330, 353, 20, 11), u("SVS", "PB-1000 Pro", 480, 381, 488, 17, 12, 4), u("SVS", "SB-2000 Pro", 371, 361, 396, 19, 12), u("SVS", "SB-3000", 396, 386, 452, 18, 13),
        u("B&W", "ASW610XP", 310, 310, 373, 25, 10), u("Yamaha", "HS8S", 350, 300, 389, 30, 8, 4), u("Generica", "Sub da 10 pollici", 380, 340, 380, 30, 10),
    ]
}
