import Foundation

extension Project {
    /// Stanza nuova: arredata come esempio, ma con le domande da fare prima di dire qualsiasi cosa.
    static var fresh: Project { var p = start; p.ask = 0; p.subs = []; return p }
    /// Cambia la forma e tiene le misure.
    mutating func reshape(_ s: RoomShape) { let b = room.bounds; room.poly = s.points(b.x1 - b.x0, b.y1 - b.y0); let m = room.walls.first ?? .muro; room.walls = room.poly.map { _ in m }; room.panels = []; tidy() }
    /// Cambia le misure di una stanza rettangolare e riporta tutto al suo posto: quello che sta contro un muro ci resta.
    mutating func resize(_ w: Double, _ d: Double, _ h: Double) {
        let b = room.bounds, W = max(1e-6, b.x1 - b.x0), D = max(1e-6, b.y1 - b.y0)
        func fit(_ v: Double, _ old: Double, _ new: Double) -> Double { v < old * 0.25 ? min(v, new / 2) : v > old * 0.75 ? max(new - (old - v), new / 2) : v * new / old }
        func at(_ p: Pt) -> Pt { Pt(x: fit(p.x - b.x0, W, w), y: fit(p.y - b.y0, D, d)) }
        // Una stanza a L resta a L: si allunga, non torna un rettangolo.
        let plain = room.poly.count == 4 && abs(room.area - W * D) < 0.01, before = room.poly.indices.map { room.length($0) }
        room.poly = plain ? [Pt(x: 0, y: 0), Pt(x: w, y: 0), Pt(x: w, y: d), Pt(x: 0, y: d)] : room.poly.map { Pt(x: ($0.x - b.x0) * w / W, y: ($0.y - b.y0) * d / D) }; room.ceiling.high = h; room.ceiling.low = min(room.ceiling.low, h); room.drops = nil
        for k in room.furniture.indices { let q = at(Pt(x: room.furniture[k].x, y: room.furniture[k].y)); room.furniture[k].x = q.x; room.furniture[k].y = q.y; let odd = room.furniture[k].turns % 2 != 0, wide = (odd ? d : w) * 0.62, deep = (odd ? w : d) * 0.3; if room.furniture[k].w > wide { room.furniture[k].w = wide }; if room.furniture[k].d > deep, room.furniture[k].kind != .tappeto { room.furniture[k].d = deep } }
        for k in room.openings.indices { if !plain { let i = room.openings[k].wall; if before.indices.contains(i) { room.openings[k].s *= room.length(i) / max(0.01, before[i]) }; continue }; let old = room.openings[k].wall % 2 == 0 ? W : D, new = room.openings[k].wall % 2 == 0 ? w : d; room.openings[k].s = room.openings[k].s / old * new }
        for k in subs.indices { let q = at(Pt(x: subs[k].x, y: subs[k].y)); subs[k].x = q.x; subs[k].y = q.y }
        // Tra le due casse deve restare spazio anche nelle stanze strette: qui conta la proporzione, non il muro.
        speakers = speakers.map { Pt(x: ($0.x - b.x0) * w / W, y: at($0).y) }; ear = Pt(x: (ear.x - b.x0) * w / W, y: at(ear).y); tidy()
    }
}
/// Quanto fidarsi di quello che dice l'app, senza promesse.
struct Trust {
    struct Item: Identifiable { var id: String; var name: String; var say: String; var ok: Bool }
    var items: [Item], measured: Bool
    var name: String { measured ? L("Misurato") : items.filter(\.ok).count >= 3 ? L("Stima buona") : L("Stima") }
    init(_ p: Project, measured m: Bool) {
        measured = m; let own = p.speaker.brand.isEmpty
        items = [
            Item(id: "stanza", name: L("Misure della stanza"), say: p.done.contains("stanza") ? L("Le hai messe tu.") : L("Sono ancora quelle di partenza."), ok: p.done.contains("stanza")),
            Item(id: "casse", name: L("Le tue casse"), say: own ? L("Misure scritte da te.") : p.speaker.seen == true ? L("Dati ricontrollati sulla scheda.") : p.done.contains("casse") ? L("Dati indicativi: confrontali con la scheda.") : L("Non hai ancora detto quali sono."), ok: p.done.contains("casse") && (own || p.speaker.seen == true)),
            Item(id: "posto", name: L("Dove stanno"), say: p.done.contains("posto") ? L("Le hai messe al loro posto.") : L("Sono dove le ho messe io."), ok: p.done.contains("posto")),
            Item(id: "misura", name: L("Misura col telefono"), say: m ? L("Fatta in questo punto.") : L("Da fare: è quella che conta di più."), ok: m),
        ]
    }
}
extension Sound {
    /// Il problema detto senza hertz.
    var plain: String { if low > enough { return low > 50 ? L("Mancano i bassi") : L("Mancano i bassi profondi") }; if let p = peak, p.db > 6 { return L("I bassi rimbombano") }; if dip != nil { return L("C'è un buco nei bassi") }; if rough > Sound.uneven { return L("Bassi un po' irregolari") }; return L("I bassi vanno bene") }
}
