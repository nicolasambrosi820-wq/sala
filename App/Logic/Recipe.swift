import Foundation

/// La stanza scritta a parole da un'intelligenza artificiale che ha guardato le foto. Beta: le misure sono stime.
enum Recipe {
    /// Le istruzioni da dare insieme alle foto. In inglese: funzionano con qualunque assistente.
    static let ask: String = """
    These photos show one room. Work out its real geometry and reply with ONLY one JSON object, no other text.
    Use metres. Use things of known size to get the scale: a door is about 2.1 m high, a power socket is about 0.3 m from the floor, a sofa seat is about 0.45 m high.
    FRONT is the wall with the TV or the speakers. If there are none, use the wall seen in the first photo. Always stand inside the room.
    Origin is the front left corner: x grows to the right along the front wall, y grows from the front wall towards the back wall.
    {
     "width": front wall length, "depth": front to back, "height": ceiling height,
     "floor": "wood" | "tile" | "carpet", "floorColor": "#RRGGBB", "wallColor": "#RRGGBB",
     "openings": [{"type": "door" | "window" | "passage", "wall": "front" | "right" | "back" | "left", "center": metres from the left end of that wall when you look at it from inside, "width": m, "height": m, "sill": m from the floor, "curtain": "none" | "light" | "medium" | "heavy"}],
     "furniture": [{"type": one of \(FurnitureKind.allCases.map { "\"\(names[$0]!)\"" }.joined(separator: ", ")), "x": centre, "y": centre, "width": side parallel to its front, "depth": m, "height": m, "elevation": m from the floor, "faces": "front" | "right" | "back" | "left", "color": "#RRGGBB", "leather": true | false for sofas and armchairs, "fill": 0 to 1, how full a bookcase is}],
     "speakers": [{"x": m, "y": m}, {"x": m, "y": m}] or [],
     "seat": {"x": m, "y": m}
    }
    "faces" is where the front of the piece looks: a TV on the front wall faces "back", a sofa looking at the TV faces "front".
    List everything you can see, also rugs, pictures, lamps, plants and radiators. Do not invent what you cannot see. Give your best estimate for every number.
    """
    static let names: [FurnitureKind: String] = [.letto: "single bed", .lettoDoppio: "double bed", .divano: "sofa", .poltrona: "armchair", .libreria: "bookcase", .armadio: "wardrobe", .mobileTV: "tv unit", .rack: "hifi rack", .comodino: "bedside table", .scrivania: "desk", .tavolo: "table", .tv: "tv", .pianta: "plant", .tappeto: "rug", .quadro: "picture", .lampada: "ceiling lamp", .sedia: "chair", .pouf: "pouf", .stufa: "stove", .termosifone: "radiator", .specchio: "mirror", .mensola: "shelf", .camino: "fireplace", .piantana: "floor lamp", .applique: "wall lamp", .scala: "stairs", .batteria: "drum kit", .elettronica: "electronic drums", .pianoforte: "upright piano", .coda: "grand piano", .tastiera: "keyboard", .chitarra: "guitar", .combo: "guitar amp"]

    struct Plan { var room: Room; var speakers: [Pt]; var ear: Pt?
        var size: (w: Double, d: Double, h: Double) { let b = room.bounds; return (b.x1 - b.x0, b.y1 - b.y0, room.ceiling.high) }
        /// Una misura vera aggiusta tutte le altre.
        func scaled(_ k: Double) -> Plan {
            guard k.isFinite, k > 0.3, k < 3 else { return self }; var p = self; p.room.poly = p.room.poly.map { Pt(x: $0.x * k, y: $0.y * k) }; p.room.ceiling.high = min(6, max(1.9, p.room.ceiling.high * k)); p.room.ceiling.low = min(p.room.ceiling.low, p.room.ceiling.high)
            for i in p.room.furniture.indices { p.room.furniture[i].x *= k; p.room.furniture[i].y *= k; p.room.furniture[i].w *= k; p.room.furniture[i].d *= k; p.room.furniture[i].h *= k; p.room.furniture[i].z *= k }
            for i in p.room.openings.indices { p.room.openings[i].s *= k; p.room.openings[i].w *= k; p.room.openings[i].h *= k; p.room.openings[i].z *= k }
            p.speakers = p.speakers.map { Pt(x: $0.x * k, y: $0.y * k) }; p.ear = p.ear.map { Pt(x: $0.x * k, y: $0.y * k) }; return p
        }
    }
    /// Legge la risposta, anche se intorno c'è altro testo. Quello che non torna si salta, il resto resta.
    static func read(_ t: String) -> Plan? {
        guard let a = t.firstIndex(of: "{"), let b = t.lastIndex(of: "}"), a < b else { return nil }
        let clean = String(t[a...b]).replacingOccurrences(of: "\u{201C}", with: "\"").replacingOccurrences(of: "\u{201D}", with: "\"").replacingOccurrences(of: "\u{00A0}", with: " ")
        guard clean.utf8.count < 200_000, let o = (try? JSONSerialization.jsonObject(with: Data(clean.utf8))) as? [String: Any] else { return nil }
        func n(_ v: Any?) -> Double? {
            let d: Double?; if let s = v as? String { d = Double(s.lowercased().replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "m", with: "").trimmingCharacters(in: .whitespaces)) } else { d = (v as? NSNumber)?.doubleValue }
            return d.flatMap { $0.isFinite && abs($0) < 100 ? $0 : nil }
        }
        func hex(_ v: Any?) -> UInt32? { guard let s = v as? String else { return nil }; let h = s.replacingOccurrences(of: "#", with: "").trimmingCharacters(in: .whitespaces); return h.count == 6 ? UInt32(h, radix: 16) : nil }
        func side(_ v: Any?) -> Int? { ["front": 0, "right": 1, "back": 2, "left": 3][(v as? String ?? "").lowercased()] }
        guard let w = n(o["width"]), let d = n(o["depth"]), w >= 1.5, d >= 1.5, w <= 20, d <= 20 else { return nil }; let h = min(6, max(1.9, n(o["height"]) ?? 2.7))
        var r = Room(); r.poly = RoomShape.rettangolo.points(w, d); r.walls = [.muro, .muro, .muro, .muro]; r.ceiling = Ceiling(kind: .flat, high: h, low: min(1.6, h)); r.panels = []; r.clouds = []
        r.floor = ["tile": Mat.piastrelle, "carpet": .moquette][(o["floor"] as? String ?? "").lowercased()] ?? .parquet; r.wallColor = hex(o["wallColor"]); r.floorColor = r.floor == .parquet ? nil : hex(o["floorColor"])
        r.openings = (o["openings"] as? [[String: Any]] ?? []).prefix(12).compactMap { q in
            guard let k = side(q["wall"]), let s = n(q["center"]) else { return nil }; let kind: Opening.Kind = ["window": .finestra, "passage": .varco][(q["type"] as? String ?? "").lowercased()] ?? .porta, long = k % 2 == 0 ? w : d; guard s > 0, s < long else { return nil }
            var p = Opening(kind: kind, wall: k, s: s, w: min(long - 0.1, max(0.4, n(q["width"]) ?? (kind == .finestra ? 1.2 : 0.8))), h: min(h - 0.05, max(0.4, n(q["height"]) ?? (kind == .finestra ? 1.3 : 2.1))), z: kind == .finestra ? max(0, n(q["sill"]) ?? 0.9) : 0); p.z = min(p.z, max(0, h - p.h - 0.02))
            if kind == .finestra { switch (q["curtain"] as? String ?? "").lowercased() { case "light": p.curtain = .leggera; p.drawn = false; case "medium": p.curtain = .media; p.drawn = false; case "heavy": p.curtain = .pesante; p.drawn = false; default: break } }; return p
        }
        let back = Dictionary(uniqueKeysWithValues: names.map { ($1, $0) })
        r.furniture = (o["furniture"] as? [[String: Any]] ?? []).prefix(40).compactMap { q in
            guard let k = back[(q["type"] as? String ?? "").lowercased().trimmingCharacters(in: .whitespaces)], let x = n(q["x"]), let y = n(q["y"]), x > -0.3, y > -0.3, x < w + 0.3, y < d + 0.3 else { return nil }
            // Nell'app un mobile a zero giri guarda verso il fondo, e ogni giro va in senso antiorario visto dall'alto: fondo, sinistra, davanti, destra.
            var f = Furniture(kind: k, x: min(w, max(0, x)), y: min(d, max(0, y)), turns: [2, 3, 0, 1][side(q["faces"]) ?? 2]); let z = k.size
            func near(_ v: Double?, _ base: Double) -> Double { min(max(v ?? base, base * 0.4), base * 3) }
            f.w = min(k == .tappeto ? 5 : 4.5, near(n(q["width"]), z.w)); f.d = k.hung ? f.d : near(n(q["depth"]), z.d); f.h = k == .tappeto ? f.h : min(h - 0.02, near(n(q["height"]), z.h)); if k.hung || k == .lampada, let e = n(q["elevation"]) { f.z = max(0, min(h - f.h, e)) }
            f.color = k.painted ? hex(q["color"]) : nil; if f.padded, q["leather"] as? Bool == true { f.hide = true }; if k == .libreria { f.fill = n(q["fill"]).map { min(1, max(0.05, $0)) } }
            if f.padded || k == .tappeto { f.thick = n(q["thickness"]).map { min(300, max(2, $0)) } }; return f
        }
        let s = (o["speakers"] as? [[String: Any]] ?? []).compactMap { q -> Pt? in guard let x = n(q["x"]), let y = n(q["y"]), x > 0, y > 0, x < w, y < d else { return nil }; return Pt(x: x, y: y) }
        let e = (o["seat"] as? [String: Any]).flatMap { q -> Pt? in guard let x = n(q["x"]), let y = n(q["y"]), x > 0.2, y > 0.2, x < w - 0.2, y < d - 0.2 else { return nil }; return Pt(x: x, y: y) }
        return Plan(room: r, speakers: s.count == 2 ? s.sorted { $0.x < $1.x } : [], ear: e)
    }
}
extension Project {
    /// Mette la stanza letta dalle foto, tenendo casse, sub e ampli che hai già scelto.
    mutating func adopt(_ q: Recipe.Plan) {
        let z = q.size; forget(); room = q.room; rests = [:]; ear = q.ear ?? Pt(x: z.w / 2, y: z.d * 0.68); speakers = q.speakers.isEmpty ? [Pt(x: z.w * 0.2, y: 0.35), Pt(x: z.w * 0.8, y: 0.35)] : q.speakers
        for i in subs.indices { subs[i] = Sub(x: i % 2 == 0 ? z.w : 0, y: i < 2 ? 0 : z.d) }; tidy(); if !extras.isEmpty { arrange(); tidy() }
    }
}
