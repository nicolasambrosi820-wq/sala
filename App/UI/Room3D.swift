import SceneKit
import SwiftUI

/// La stanza: luce calcolata, pareti che in alto diventano vetro, il pavimento che si colora con la nota.
/// Da dove a dove si sposta una cosa. Senza partenza è un oggetto nuovo.
struct Trail: Equatable { var from: Pt?; var to: Pt; var half: Double
    /// È la persona a spostarsi: altezza delle orecchie, così si vedono due segnaposto anche dietro al divano.
    var you: Double?
    /// Le altre cose da spostare insieme: partenza e arrivo.
    var more: [[Pt]] = []
    /// Il divano che si sposta con te, dove arriva: centro, larghezza e profondità.
    var couch: [Double]? = nil }
final class RoomView: StageView {
    var onTapHit: (Hit) -> Void = { _ in }, onGrab: (Item) -> Void = { _ in }, onDrag: (Item, Pt) -> Pt = { $1 }, onDrop: () -> Void = {}, onHold: (Item) -> Void = { _ in }, current: (() -> Project)?
    private struct Side { var node: SCNNode; var n: SIMD3<Double>; var p: SIMD3<Double>; var a: Pt; var b: Pt; var skin: SCNMaterial }
    private var nodes: [Item: (sig: String, node: SCNNode)] = [:], walls: [Side] = [], room: Room?, halo = SCNNode(), heatNode: SCNNode?, held: (Item, SIMD2<Double>, Double)?, framed = false, top = false
    private var roof: SCNNode?, clouds: [SCNNode] = [], corners: [(node: SCNNode, a: Int, b: Int)] = [], soil: SCNMaterial?, ahead: (x: Double, y: Double) = (0, 1), hand = 1.0
    private var wide: [SIMD3<Double>] = []
    var onLeaveTop: () -> Void = {}
    override func orbited() { if top, el < 1.35 { top = false; onLeaveTop() } }

    func show(_ p: Project, selected: Item?, top: Bool, night n: Bool, animated: Bool) {
        let relit = night(n), was = room, other = was.map { r in !r.furniture.isEmpty && !p.room.furniture.isEmpty && Set(r.furniture.map(\.id)).isDisjoint(with: p.room.furniture.map(\.id)) } ?? false
        // Entrare in un'altra stanza è come aprire l'app: tutto si monta subito, poi pareti, lampade e lato si rifanno.
        if other { settled = false }; if was == nil || other { ahead = p.front; hand = RoomView.hand(p.room, ahead) }
        let same = !relit && was.map { $0.poly == p.room.poly && $0.ceiling == p.room.ceiling && $0.walls == p.room.walls && $0.floor == p.room.floor && $0.tints == p.room.tints && $0.panels == p.room.panels && $0.openings == p.room.openings && $0.clouds == p.room.clouds && $0.drops == p.room.drops && $0.top == p.room.top && $0.wallColor == p.room.wallColor && $0.floorColor == p.room.floorColor } ?? false
        if !same { let shape = was.map { $0.poly != p.room.poly || $0.ceiling != p.room.ceiling } ?? true; Mark.time("muri") { build(p.room) }; if shape { if framed { reframe(wide, animated: animated) { steady = true; let a = aimHome; aim(az: a.0, el: a.1, dist: 1, target: SIMD3(0, 0, 0)) } } else { hull = wide } } else if closeUp == nil { hull = wide } }
        room = p.room; if let h = held?.0, case .furniture = h, same { follow(p, h) } else { Mark.time("cose") { objects(p) } }; mark(selected, p); if top != self.top { self.top = top; frame(animated: animated) }
        if held == nil { Mark.time("luce") { relight(p, fast: false) } }; if closeUp != nil { measure(p) }
    }
    /// Solo per le foto di controllo: la stanza girata di tanti gradi.
    private static let spun: Double = { let a = CommandLine.arguments; return a.firstIndex(of: "giro").flatMap { a.indices.contains($0 + 1) ? Double(a[$0 + 1]) : nil }.map { $0 * .pi / 180 } ?? 0 }()
    /// Di tre quarti, con le casse in fondo: la vista del disegno. Da qui si gira tutto intorno, a 360 gradi.
    func frame(animated: Bool) { steady = true; limits = 0.5...120; azLimit = .infinity; if let c = cosyAz, !partyKey.isEmpty { go(az: c, el: 0.34, dist: 0.78, target: SIMD3(0, 0, 0), animated: animated); return }; let a = aimHome; go(az: a.0, el: a.1, dist: 1, target: SIMD3(0, 0, 0), animated: animated) }
    private var aimHome: (Double, Double) { (az + near((top ? 0 : atan2(-ahead.x, -ahead.y) + 0.78 * hand + RoomView.spun) - az), top ? 1.5 : 0.48) }
    private var lastSize = CGSize.zero
    override func layoutSubviews() {
        super.layoutSubviews(); guard bounds.height > 100, room != nil, bounds.size != lastSize else { return }
        lastSize = bounds.size; let first = !framed; framed = true; if first { frame(animated: false) } else { place() }
    }

    /// Da che lato guardare: quello che lascia in vista la finestra.
    private static func hand(_ r: Room, _ f: (x: Double, y: Double)) -> Double {
        let area = r.poly.indices.reduce(0.0) { let a = r.poly[$1], c = r.poly[r.next($1)]; return $0 + a.x * c.y - c.x * a.y }, s = area > 0 ? 1.0 : -1.0
        let v = r.openings.reduce(0.0) { t, o in guard r.poly.indices.contains(o.wall) else { return t }; let a = r.poly[o.wall], b = r.poly[r.next(o.wall)], l = max(0.01, r.length(o.wall)), nx = (b.y - a.y) / l * s, ny = -(b.x - a.x) / l * s; return t + (nx * -f.y + ny * f.x) * (o.kind == .finestra ? 2 : 1) }; return v > 0.1 ? -1 : 1
    }
    private func build(_ r: Room) {
        Gloss.current = gloss; defer { Gloss.current = .studio }
        walls.forEach { $0.node.removeFromParentNode() }; walls = []; corners.forEach { $0.node.removeFromParentNode() }; corners = []; clouds = []; roof = nil; world.childNodes.filter { $0.name == "floor" || $0.name == "lastra" }.forEach { $0.removeFromParentNode() }; lightKey = nil
        let b = r.bounds; func high(_ q: Pt) -> Double { r.height(min(b.x1 - 0.001, max(b.x0 + 0.001, q.x)), min(b.y1 - 0.001, max(b.y0 + 0.001, q.y))) }
        wide = r.poly.flatMap { q in [SIMD3(q.x, -0.2, q.y), SIMD3(q.x, high(q), q.y)] }; aimSun(SIMD3((b.x0 + b.x1) / 2, 0, (b.y0 + b.y1) / 2), 6, Surf.night ? nil : Glow.pane(r)?.out); scene?.rootNode.childNode(withName: "terra", recursively: false)?.isHidden = true
        let skin = Surf.lit(r.floor, r.floorColor, floor: true), glow = r.floorColor ?? r.floor.hex, f = SCNNode(Mesh.floor(r.poly, y: 0, skin, scale: r.floor.look == .wood ? 0.4167 : 0.62)); soil = skin; f.name = "floor"; world.addChildNode(f)
        // L'ombra cade dalla parte opposta alla luce: così il bordo chiaro della soletta si stacca dallo sfondo.
        let sh = Objects3D.shade(r.poly, 0.6, Surf.night ? 0.5 : 0.17); sh.position = SCNVector3((b.x0 + b.x1) / 2 - ahead.y * hand * 0.32, -0.24, (b.y0 + b.y1) / 2 + ahead.x * hand * 0.32); sh.name = "lastra"; world.addChildNode(sh)
        let area = r.poly.indices.reduce(0.0) { let a = r.poly[$1], c = r.poly[r.next($1)]; return $0 + a.x * c.y - c.x * a.y }, sg = area > 0 ? 1.0 : -1.0, th = 0.13, up = SCNVector3(0, 1, 0), z = [CGPoint.zero, .zero, .zero, .zero]
        func flat(_ hex: UInt32, _ dark: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: Surf.night ? dark : hex); m.isDoubleSided = true; return m }
        let trim = flat(0xECEDEF, 0x4C4943), slab = flat(0xECEBE8, 0x37342F), lip = flat(0xA98A66, 0x4B4032)
        for i in r.poly.indices {
            let p = r.poly[i], q = r.poly[r.next(i)], L = r.length(i); if L < 0.02 { continue }
            let ex = (q.x - p.x) / L, ey = (q.y - p.y) / L, nx = ey * sg, ny = -ex * sg, mat = r.walls.indices.contains(i) ? r.walls[i] : .muro, N = r.ceiling.kind == .flat ? 1 : 24, tall = r.ceiling.high
            let inN = SCNVector3(-nx, 0, -ny), outN = SCNVector3(nx, 0, ny), skin = Surf.lit(mat, r.paint(i), floor: false, from: glow), back = Surf.lit(mat, r.paint(i), floor: false), edge = flat(0xEEF0F2, 0x5E5A53); skin.isDoubleSided = true; back.isDoubleSided = true
            // Agli angoli i muri si tagliano a quarantacinque gradi, anche nelle rientranze: così due pezzi non si sovrappongono mai.
            func miter(_ a: Pt, _ b: Pt) -> Double { let l = max(1e-6, hypot(b.x - a.x, b.y - a.y)), mx = (b.y - a.y) / l * sg, my = -(b.x - a.x) / l * sg, d = 1 + mx * nx + my * ny; return d < 0.3 ? 0 : (mx * ex + my * ey) / d }
            let m0 = miter(r.poly[(i + r.poly.count - 1) % r.poly.count], p), m1 = miter(q, r.poly[r.next(r.next(i))])
            func P(_ s: Double, _ y: Double, _ o: Double) -> SCNVector3 { let s = s < 1e-6 ? s + m0 * o : s > L - 1e-6 ? s + m1 * o : s; return SCNVector3(p.x + ex * s + nx * o, y, p.y + ey * s + ny * o) }
            func H(_ s: Double) -> Double { let t = min(L - 0.001, max(0.001, s)); return r.height(p.x + ex * t, p.y + ey * t) }
            // Anche il battiscopa sta nell'ombra della sua parete: bianco pieno sembrava appiccicato.
            let away = (nx * ahead.y - ny * ahead.x) * hand > 0.3, skirt = gloss.warm(flat(away ? 0xC6C7CA : 0xDFE0E2, away ? 0x3E3B36 : 0x4C4943))
            var face = Mesh(), rear = Mesh(), rim = Mesh(), ends = Mesh()
            // I buchi delle aperture sono veri: il muro si taglia a strisce intorno a porte e finestre.
            let gaps = mat.look == .open ? [] : r.openings.filter { $0.wall == i }.map { o in (max(0.01, o.s - o.w / 2), min(L - 0.01, o.s + o.w / 2), o.z < 0.02 ? 0 : o.z, o.z + o.h) }
            let cuts = Array(Set((0...N).map { L * Double($0) / Double(N) } + gaps.flatMap { [$0.0, $0.1] })).sorted()
            for (a, c) in zip(cuts, cuts.dropFirst()) where c - a > 1e-6 {
                let ha = H(a), hc = H(c), u = 0.62, mid = (a + c) / 2, hole = gaps.filter { $0.0 < mid && $0.1 > mid }.sorted { $0.2 < $1.2 }; var spans: [(Double, Double, Double)] = [], from = 0.0
                for g in hole { if g.2 > from { spans.append((from, g.2, g.2)) }; from = max(from, min(g.3, min(ha, hc) - 0.01)) }; spans.append((from, ha, hc))
                for (k, q) in spans.enumerated() {
                    func t(_ s: Double, _ y: Double) -> CGPoint { CGPoint(x: s * u, y: -y * u) }; func l(_ s: Double, _ y: Double) -> CGPoint { CGPoint(x: s / L, y: y / tall) }; let low = k == 0 && q.0 == 0 ? -0.2 : q.0, uv = [t(a, q.0), t(c, q.0), t(c, q.2), t(a, q.1)], v2 = [l(a, q.0), l(c, q.0), l(c, q.2), l(a, q.1)]
                    face.quad(P(a, q.0, 0), P(c, q.0, 0), P(c, q.2, 0), P(a, q.1, 0), inN, uv); face.light += v2; rear.quad(P(a, low, th), P(c, low, th), P(c, q.2, th), P(a, q.1, th), outN, uv); rear.light += v2
                }
                if let g = hole.first, g.2 == 0 { rear.quad(P(a, -0.2, th), P(c, -0.2, th), P(c, 0, th), P(a, 0, th), outN, z); rear.light += z }
                let v3 = [CGPoint(x: a / L, y: ha / tall), CGPoint(x: c / L, y: hc / tall), CGPoint(x: c / L, y: hc / tall), CGPoint(x: a / L, y: ha / tall)]; rim.quad(P(a, ha, 0), P(c, hc, 0), P(c, hc, th), P(a, ha, th), up, z); rim.light += v3
            }
            for (s, d) in [(0.0, -1.0), (L, 1)] { ends.quad(P(s, -0.2, 0), P(s, H(s), 0), P(s, H(s), th), P(s, -0.2, th), SCNVector3(ex * d, 0, ey * d), z) }
            let n = SCNNode(), w = SCNNode(face.geometry(skin)); w.name = "wall\(i)"; n.addChildNode(w)
            if mat.look != .open { n.add(SCNNode(rear.geometry(back)), SCNNode(rim.geometry(edge)), SCNNode(ends.geometry(abs(ex) > abs(ey) ? flat(0xD8D6D3, 0x403C36) : flat(0xEFEEEB, 0x4F4B44)))); // Lo zoccolino si ferma dove c'è una porta.
                var from = 0.0; let doors = gaps.filter { $0.2 < 0.07 }.sorted { $0.0 < $1.0 }.map { ($0.0 - 0.07, $0.1 + 0.07) } + [(L, L)]
                for d in doors { if d.0 - from > 0.03 { let m = (from + d.0) / 2, s = SCNNode.box(d.0 - from, 0.07, 0.016, 0.003, skirt, p.x + ex * m - nx * 0.008, 0.035, p.y + ey * m - ny * 0.008); s.eulerAngles.y = Float(-atan2(ey, ex)); n.addChildNode(s) }; from = max(from, d.1) } }
            if !r.openings.isEmpty { stripKey = "" }
            for o in r.openings where o.wall == i { let d = Objects3D.opening(o, max(th, o.deep.map { $0 + 0.12 } ?? 0)); d.position = SCNVector3(p.x + ex * o.s, 0, p.y + ey * o.s); d.eulerAngles.y = Float(atan2(-nx, -ny)); n.addChildNode(d) }
            for a in r.panels where a.wall == i {
                let k = a.size
                if a.kind == .tubo { // colonna di tela nell'angolo, con base e tappo di legno
                    let o = r.poly[(i + r.poly.count - 1) % r.poly.count], l2 = max(0.01, hypot(p.x - o.x, p.y - o.y)), fx = (o.x - p.x) / l2, fy = (o.y - p.y) / l2, off = k.w / 2 + 0.03, c = Pt(x: p.x + (ex + fx) * off, y: p.y + (ey + fy) * off), h = min(k.h, r.height(c.x, c.y) - 0.02)
                    let t = Objects3D.column(k.w, h); t.position = SCNVector3(c.x, 0, c.y); t.enumerateChildNodes { c, _ in c.castsShadow = false }; world.addChildNode(t); let twin = t.clone(); twin.enumerateHierarchy { c, _ in c.categoryBitMask = 2 }; twin.name = "lastra"; world.addChildNode(twin); corners.append((t, i, (i + r.poly.count - 1) % r.poly.count))
                } else if a.kind == .trappola { // prisma di stoffa che riempie l'angolo
                    let o = r.poly[(i + r.poly.count - 1) % r.poly.count], l2 = max(0.01, hypot(p.x - o.x, p.y - o.y)), fx = (o.x - p.x) / l2, fy = (o.y - p.y) / l2, g = 0.008, h = min(k.h, r.height(p.x - nx * 0.1 + fx * 0.02, p.y - ny * 0.1 + fy * 0.02) - 0.02), c = Pt(x: p.x + (ex + fx) * g, y: p.y + (ey + fy) * g), u = Pt(x: c.x + ex * k.w, y: c.y + ey * k.w), v = Pt(x: c.x + fx * k.w, y: c.y + fy * k.w)
                    let t = Objects3D.wedge(c, u, v, h); t.enumerateChildNodes { c, _ in c.castsShadow = false }; world.addChildNode(t); let twin = t.clone(); twin.enumerateHierarchy { c, _ in c.categoryBitMask = 2 }; twin.name = "lastra"; world.addChildNode(twin); corners.append((t, i, (i + r.poly.count - 1) % r.poly.count))
                } else {
                    let s = min(max(k.w / 2, a.s), max(k.w / 2, L - k.w / 2)), b = Objects3D.pad(a); b.position = SCNVector3(p.x + ex * s - nx * (k.d / 2 + 0.004 + (a.gap ?? 0)), a.z - k.h / 2, p.y + ey * s - ny * (k.d / 2 + 0.004 + (a.gap ?? 0))); b.eulerAngles.y = Float(atan2(-nx, -ny)); n.addChildNode(b)
                }
            }
            n.enumerateChildNodes { c, _ in c.castsShadow = false }; world.addChildNode(n); let twin = n.clone(); twin.enumerateHierarchy { c, _ in c.categoryBitMask = 2; c.name = nil }; twin.name = "lastra"; world.addChildNode(twin); walls.append(Side(node: n, n: SIMD3(nx, 0, ny), p: SIMD3(p.x, 0, p.y), a: p, b: q, skin: skin))
            // Bordo del pavimento: legno sopra, soletta bianca sotto.
            var side = Mesh(), foot = Mesh(); side.quad(P(0, -0.03, 0), P(L, -0.03, 0), P(L, 0, 0), P(0, 0, 0), outN, z); foot.quad(P(0, -0.2, 0), P(L, -0.2, 0), P(L, -0.03, 0), P(0, -0.03, 0), outN, z); let turned = abs(nx) > abs(ny); for (m, g) in [(side, turned ? flat(0x7F6343, 0x3A3127) : lip), (foot, turned ? flat(0xCFCDCA, 0x2A2723) : slab)] { let s = SCNNode(m.geometry(g)); s.name = "lastra"; s.castsShadow = false; world.addChildNode(s) }
        }
        for c in r.clouds { let n = Objects3D.cloud(c, r.height(c.x, c.y)); n.name = "lastra"; n.childNodes.forEach { $0.castsShadow = false }; world.addChildNode(n); clouds.append(n) }
        // Il soffitto si vede solo da seduti: da fuori coprirebbe la stanza.
        let lid = SCNMaterial(); lid.lightingModel = .constant; lid.diffuse.contents = UIColor(hex: Surf.night ? 0x3A3D44 : r.top == .muro ? 0xFBFBFC : r.top.hex); lid.isDoubleSided = true; let g: SCNGeometry
        // Soffitto di legno: assi vere, non una tinta piatta.
        let boards = r.top.look == .wood ? Dress.wood(r.top == .legno ? "B27C4A" : "A8794C", from: "assi") : nil, flatTop = r.ceiling.kind == .flat
        if let i = boards { lid.diffuse.contents = i; lid.diffuse.wrapS = .repeat; lid.diffuse.wrapT = .repeat; lid.diffuse.mipFilter = .linear; lid.diffuse.maxAnisotropy = 8; if !flatTop { lid.diffuse.contentsTransform = SCNMatrix4MakeScale(0.42, 0.42, 1) }; lid.multiply.contents = UIColor(hex: Surf.night ? 0x5A5650 : 0xF2EEE8) }
        // Vicino ai muri il soffitto prende meno luce: senza, dal divano sembrava un foglio bianco.
        if flatTop, boards == nil { let n = 96, w = b.x1 - b.x0, l = b.y1 - b.y0, sides = r.poly.indices.map { (r.poly[$0], r.poly[r.next($0)]) }
            let s = Glow.corner(Shade(w: n, h: n, v: [Float](repeating: 0.92, count: n * n))) { u, v in let x = b.x0 + u * w, y = b.y0 + v * l; return (sides.map { Sim.segment(x, y, $0.0, $0.1) }.min() ?? 1) * 0.55 }
            if let i = Surf.shade(s, 0.62) { lid.multiply.contents = i; lid.multiply.mappingChannel = 1; lid.multiply.wrapS = .clamp; lid.multiply.wrapT = .clamp; lid.multiply.mipFilter = .linear } }
        gloss.warm(lid)
        if r.ceiling.kind == .flat { g = Mesh.floor(r.poly, y: r.ceiling.high, lid, scale: boards == nil ? 0.62 : 0.42) } else {
            var m = Mesh(); let N = 48, dx = (b.x1 - b.x0) / Double(N), dy = (b.y1 - b.y0) / Double(N); func at(_ x: Double, _ y: Double) -> SCNVector3 { SCNVector3(x, r.height(x, y), y) }
            for i in 0..<N { for j in 0..<N { let x = b.x0 + Double(i) * dx, y = b.y0 + Double(j) * dy; if r.contains(x + dx / 2, y + dy / 2) { m.quad(at(x, y), at(x + dx, y), at(x + dx, y + dy), at(x, y + dy), SCNVector3(0, -1, 0), [CGPoint(x: x, y: y), CGPoint(x: x + dx, y: y), CGPoint(x: x + dx, y: y + dy), CGPoint(x: x, y: y + dy)]) } } }; g = m.geometry(lid)
        }
        let n = SCNNode(g); n.name = "lastra"; n.castsShadow = false; world.addChildNode(n); roof = n
        // I ribassamenti: il piano sotto col suo colore e il bordo che scende dal soffitto.
        for (k, d) in (r.drops ?? []).enumerated() where d.poly.count > 2 {
            func tone(_ hex: UInt32, _ v: Double) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = UIColor(hex: Objects3D.shade(hex, Surf.night ? v * 0.3 : v)); return gloss.warm(m) }
            let low = SCNNode(Mesh.floor(d.poly, y: d.z - Double(k) * 0.0005, tone(d.color ?? 0xFBFBFC, 0.94), scale: 0.62)); low.castsShadow = false; n.addChildNode(low); var rim = Mesh()
            for i in d.poly.indices { let a = d.poly[i], c = d.poly[(i + 1) % d.poly.count], l = max(1e-6, hypot(c.x - a.x, c.y - a.y)); if r.poly.indices.contains(where: { Sim.segment((a.x + c.x) / 2, (a.y + c.y) / 2, r.poly[$0], r.poly[r.next($0)]) < 0.02 }) { continue }
                rim.quad(SCNVector3(a.x, d.z, a.y), SCNVector3(c.x, d.z, c.y), SCNVector3(c.x, r.ceiling.high, c.y), SCNVector3(a.x, r.ceiling.high, a.y), SCNVector3((c.y - a.y) / l, 0, -(c.x - a.x) / l), [CGPoint.zero, .zero, .zero, .zero]) }
            if !rim.p.isEmpty { let q = SCNNode(rim.geometry(tone(0xF4F2EF, 0.9))); q.castsShadow = false; n.addChildNode(q) }
        }
        if let k = r.ceiling.beams, k > 0 { // le travi stanno col soffitto: si vedono da seduti
            let along = r.ceiling.kind == .flat ? b.x1 - b.x0 <= b.y1 - b.y0 : r.ceiling.alongX, len = along ? b.x1 - b.x0 : b.y1 - b.y0, across = along ? b.y1 - b.y0 : b.x1 - b.x0, tone = SCNMaterial(), under = SCNMaterial(), hex = r.ceiling.beamColor ?? 0x8A6242; for (m, v) in [(tone, 0.82), (under, 0.62)] { m.lightingModel = .constant; let k = UInt32(255 * (Surf.night ? v * 0.4 : v)), grey = k << 16 | k << 8 | k; m.isDoubleSided = true; if let i = Dress.wood(String(hex, radix: 16)) { m.diffuse.contents = i; m.diffuse.wrapS = .mirror; m.diffuse.wrapT = .mirror; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.multiply.contents = UIColor(hex: grey) } else { m.diffuse.contents = UIColor(hex: Objects3D.shade(hex, Surf.night ? v * 0.4 : v)) } }
            gloss.warm(tone); gloss.warm(under); var side = Mesh(), low = Mesh(); let parts = r.ceiling.kind == .gable ? 24 : r.ceiling.kind == .slope ? 1 : 1, wide = 0.055, deep = 0.17
            for i in 0..<k { let c = (Double(i) + 0.5) / Double(k) * across; for j in 0..<parts {
                func at(_ t: Double, _ o: Double, _ down: Double) -> SCNVector3 { let q = t * len, x = along ? b.x0 + q : b.x0 + c + o, y = along ? b.y0 + c + o : b.y0 + q, e = min(max(t, 0.0005), 0.9995) * len; return SCNVector3(x, r.height(along ? b.x0 + e : x, along ? y : b.y0 + e) - down, y) }
                let t0 = Double(j) / Double(parts), t1 = Double(j + 1) / Double(parts), mid = at((t0 + t1) / 2, 0, 0); guard r.contains(Double(mid.x), Double(mid.z)) else { continue }; let u = 0.13 * Double(i), z = [CGPoint(x: u, y: t0 * len * 0.8), CGPoint(x: u, y: t1 * len * 0.8), CGPoint(x: u + 0.14, y: t1 * len * 0.8), CGPoint(x: u + 0.14, y: t0 * len * 0.8)]
                low.quad(at(t0, -wide, deep), at(t1, -wide, deep), at(t1, wide, deep), at(t0, wide, deep), SCNVector3(0, -1, 0), z); for s in [-1.0, 1] { side.quad(at(t0, s * wide, 0), at(t1, s * wide, 0), at(t1, s * wide, deep), at(t0, s * wide, deep), along ? SCNVector3(0, 0, s) : SCNVector3(s, 0, 0), z) }
            } }
            for (m, t) in [(side, tone), (low, under)] { let q = SCNNode(m.geometry(t)); q.castsShadow = false; n.addChildNode(q) }
        }; moved()
    }

    // Luce
    private var lightKey: Lit?, lightBusy = false, waiting: (Project, Bool)?, still: (key: Lit, floor: Shade, walls: [Shade], sky: Shade?)?, sunNode: SCNNode?
    /// Da cosa dipendono le ombre. Si confrontano i numeri: scriverli in una riga di testo a ogni tocco costava piu' della luce stessa.
    private struct Lit: Equatable { var box: [Float]; var poly: [Pt]; var ceiling: Ceiling; var holes: [Opening]; var mode: Int }
    /// Quello che il dito si porta dietro: l'oggetto e le cose che ci stanno sopra.
    private func carried(_ p: Project) -> Set<Item> {
        guard let h = held?.0 else { return [] }; var o: Set<Item> = [h]; guard case .furniture(let id) = h else { return o }
        for (k, r) in p.rests where r.on == id { o.insert(p.item(k)) }; return o
    }
    /// Ricalcola le ombre. Mentre trascini si muove solo quella dell'oggetto sotto il dito: tutte le altre restano ferme, già calcolate bene.
    /// Le lampade accese della stanza, dove stanno adesso.
    private func lamps(_ p: Project) {
        let tubes = p.amp.model?.kind == .valvole, near = p.racked?.id, host = p.ampHost
        var l: [SCNVector4] = []; if Surf.night, tubes, let n = ampNode { n.enumerateChildNodes { c, _ in if let u = c as? Objects3D.Lume, !u.isHidden { let q = u.worldPosition; l.append(SCNVector4(q.x, q.y, q.z, Float(u.power))) } } }
        if Surf.night { for f in p.room.furniture where [.lampada, .piantana, .applique, .camino].contains(f.kind) || Objects3D.bulbs[f.made ?? ""] != nil || f.racks.contains(.lume) || tubes && (f.id == near || f.id == host) { guard let n = nodes[.furniture(f.id)]?.node else { continue }; n.enumerateChildNodes { c, _ in if let u = c as? Objects3D.Lume, !u.isHidden { let q = u.worldPosition; l.append(SCNVector4(q.x, q.y, q.z, Float(u.power))) } } } }
        gloss.light(l); glowing(p)
    }
    private func relight(_ p: Project, fast: Bool) {
        lamps(p)
        let box = Glow.blocks(p) { !self.unseen($0) }, r = p.room, key = Lit(box: box, poly: r.poly, ceiling: r.ceiling, holes: r.openings, mode: fast ? 1 : 0); guard key != lightKey else { return }; if lightBusy { waiting = (p, fast); return }
        let go = fast ? carried(p) : [], rest = fast ? Glow.blocks(p) { !go.contains($0) && !self.unseen($0) } : box, move = fast ? Glow.blocks(p) { go.contains($0) } : [], stay = Lit(box: rest, poly: r.poly, ceiling: r.ceiling, holes: r.openings, mode: Surf.night ? 3 : 2), ready = still?.key == stay ? still : nil
        lightKey = key; lightBusy = true; let b = r.bounds, w = b.x1 - b.x0, l = b.y1 - b.y0, tall = r.ceiling.high, f = ahead, turn = hand, toward = (x: -f.x * 0.55 + f.y * hand, y: -f.y * 0.55 - f.x * hand), pane = Surf.night ? nil : Glow.pane(r), lamp = pane?.lamp ?? Glow.lamp(r, toward), shell = Glow.walls(r, toward, but: pane?.wall), stamp = walls.count, sides = walls.map { ($0.a, $0.b, $0.n) }, sun = Surf.night ? nil : Glow.sun(r, (f.x, f.y)), holes = walls.indices.map { i in r.openings.filter { $0.wall == i } }
        // Le pareti tolgono aria agli angoli, ma non fermano la lampada: davanti sono aperte.
        DispatchQueue.global(qos: .userInitiated).async {
            func ground(_ box: [Float], _ cell: Double, _ most: Int, _ rays: Int) -> Shade { func n(_ m: Double) -> Int { max(16, min(most, Int(m / cell))) }; return Glow.plane(SIMD3(b.x0, b.y0, 0), SIMD3(w, 0, 0), SIMD3(0, l, 0), SIMD3(0, 0, 1), n(w), n(l), box, lamp, rays) }
            func side(_ s: (Pt, Pt, SIMD3<Double>), _ box: [Float], _ cell: Double, _ most: Int, _ rays: Int, _ lamp: [Float]) -> Shade { func n(_ m: Double) -> Int { max(16, min(most, Int(m / cell))) }; let L = hypot(s.1.x - s.0.x, s.1.y - s.0.y); return Glow.plane(SIMD3(s.0.x, s.0.y, 0), SIMD3(s.1.x - s.0.x, s.1.y - s.0.y, 0), SIMD3(0, 0, tall), SIMD3(-s.2.x, -s.2.z, 0), n(L), n(tall) / 2, box, lamp, rays) }
            var floor: Shade, skins: [Shade]
            if let ready { floor = ready.floor; skins = ready.walls } else {
                floor = Glow.corner(ground(rest + shell, 0.024, 260, 30), { u, v in let x = b.x0 + u * w, y = b.y0 + v * l; return sides.map { Sim.segment(x, y, $0.0, $0.1) }.min() ?? 1 })
                skins = sides.enumerated().map { i, s in
                    let L = hypot(s.1.x - s.0.x, s.1.y - s.0.y); var k = side(s, rest + shell, 0.024, 260, 30, lamp)
                    // Il muro della finestra è controluce: la sua luce gli passa di fianco.
                    if let q = pane, q.wall == i { let dark: Float = 0.8; for n in k.v.indices { k.v[n] *= dark } }
                    return Glow.wall(k, L, tall, i < holes.count ? holes[i] : [], dim: (s.2.x * f.y - s.2.z * f.x) * turn > 0.3)
                }
            }
            // Il chiarore del cielo non dipende dai mobili: si calcola una volta sola. Il sole ha sempre la stessa finezza, cosi' non scatta quando appoggi o lasci.
            let nu = max(16, min(260, Int(w / 0.02))), nv = max(16, min(260, Int(l / 0.02))), sky = sun == nil ? nil : ready?.sky ?? Glow.sky(r, b, nu, nv)
            let kept = (key: stay, floor: floor, walls: skins, sky: sky)
            if fast, !move.isEmpty { floor = Glow.over(floor, ground(move, 0.045, 120, 14)); skins = zip(sides, skins).map { Glow.over($1, side($0, move, 0.06, 90, 12, lamp)) } }
            let ground = Surf.shade(floor, 0.45), faces = skins.map { Surf.shade($0, 0.68) }, beam = sun.flatMap { s -> CGImage? in sky.flatMap { Surf.sun(Glow.rays(b, nu, nv, box, s), Glow.over($0, floor)) } }
            DispatchQueue.main.async {
                self.lightBusy = false; if self.walls.count == stamp { self.still = kept; SCNTransaction.begin(); SCNTransaction.disableActions = true; if let ground { self.soil?.multiply.contents = ground }; for (i, k) in faces.enumerated() where i < self.walls.count { if let k { self.walls[i].skin.multiply.contents = k } }; self.shine(beam, r); self.aimed = beam == nil ? nil : sun.map { ($0.dir, $0.win) }; self.aim(); SCNTransaction.commit(); self.setNeedsDisplay(); if self.onReady != nil, let p = self.current?() { self.gloss.mirror(RoomView.tiles(p)) { self.warm() } } else if !fast { self.mirrorSoon() } }
                if let w = self.waiting { self.waiting = nil; self.relight(w.0, fast: w.1) }
            }
        }
    }
    private static let blank: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4), format: .plain()).image { x in UIColor(white: 1, alpha: 0.5).setFill(); x.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
    /// La prima volta la scheda video prepara materiali e immagini da parte: solo dopo la stanza si mostra.
    /// Finché non è tutto pronto la vista resta spenta: disegnarla sotto il velo, un pezzo per volta, teneva fermo il telefono per secondi.
    var onReady: (() -> Void)? { didSet { guard onReady != nil, oldValue == nil else { return }; isHidden = true; DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.reveal() } } }
    private var whenReady: (() -> Void)?, watch: Watch?
    /// Conta i fotogrammi regolari di fila.
    private final class Watch: NSObject, SCNSceneRendererDelegate, @unchecked Sendable {
        private let lock = NSLock(), done: () -> Void; private var last = 0.0, good = 0, over = false
        init(_ d: @escaping () -> Void) { done = d }
        func renderer(_ r: SCNSceneRenderer, didRenderScene s: SCNScene, atTime t: TimeInterval) {
            let now = CACurrentMediaTime(); lock.lock(); good = last > 0 && now - last < 0.03 ? good + 1 : 0; last = now; let ok = good >= 8; lock.unlock(); if ok { DispatchQueue.main.async { self.finish() } }
        }
        func finish() { lock.lock(); let go = !over; over = true; lock.unlock(); if go { done() } }
    }
    /// Riaccende la vista, lascia passare il primo disegno e poi toglie il velo.
    private func reveal() {
        guard isHidden else { return }; isHidden = false; let go = whenReady ?? onReady; whenReady = nil; onReady = nil; setNeedsDisplay()
        if later, let p = current?() { objects(p) }
        // Sotto il disegno la stanza comincia già a girare davvero: il velo si toglie quando i fotogrammi escono regolari, non dopo un tempo a caso.
        Calm.hold(1.2); let w = Watch { [weak self] in guard let self else { return }; self.delegate = nil; self.watch = nil; self.run(); Calm.free(); go?() }
        watch = w; delegate = w; rendersContinuously = true; isPlaying = true; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { w.finish() }
    }
    private func warm() {
        if later { owed = true; return }; guard let go = onReady, let scene else { return }; whenReady = go; onReady = nil
        // Anche quello che arriva dopo (la nota sul pavimento, le frecce, i segni) si prepara adesso: se no lo scatto arriva quando la stanza è già in vista.
        let spare = SCNNode(); func add(_ blend: SCNBlendMode, _ depth: Bool, _ channel: Int, _ clear: CGFloat) {
            let k = SCNMaterial(); k.lightingModel = .constant; k.blendMode = blend; k.writesToDepthBuffer = false; k.readsFromDepthBuffer = depth; k.transparency = clear; k.diffuse.contents = RoomView.blank; k.diffuse.mappingChannel = channel; spare.addChildNode(SCNNode(Mesh.floor([Pt(x: 0, y: 0), Pt(x: 1, y: 0), Pt(x: 0, y: 1)], y: 0, k, scale: 1)))
        }
        add(.multiply, true, 1, 1); add(.add, true, 1, 1); add(.alpha, false, 0, 1); add(.alpha, true, 0, 0.9)
        let veil = RoomView.film(); veil.diffuse.contents = RoomView.blank; spare.addChildNode(SCNNode(Mesh.floor([Pt(x: 0, y: 0), Pt(x: 1, y: 0), Pt(x: 0, y: 1)], y: 0, veil, scale: 1)))
        prepare([scene, spare]) { _ in DispatchQueue.main.async { self.reveal() } }
    }
    /// Il sole steso sul pavimento, sommato a quello che c'è: passa anche sopra il tappeto.
    private func shine(_ i: CGImage?, _ r: Room) {
        guard let i else { sunNode?.removeFromParentNode(); sunNode = nil; return }
        if sunNode?.name != "\(r.poly)" { sunNode?.removeFromParentNode(); let k = SCNMaterial(); k.lightingModel = .constant; k.blendMode = .add; k.writesToDepthBuffer = false; k.diffuse.mappingChannel = 1; k.diffuse.wrapS = .clamp; k.diffuse.wrapT = .clamp; let n = SCNNode(Mesh.floor(r.poly, y: 0.032, k, scale: 1)); n.name = "\(r.poly)"; n.castsShadow = false; n.renderingOrder = 4; world.addChildNode(n); sunNode = n }
        sunNode?.geometry?.materials.first?.diffuse.contents = i; sunNode?.geometry?.materials.first?.multiply.contents = UIColor(hex: dusk ? 0xFF9A55 : 0xFFFFFF); sunNode?.isHidden = outside == .pioggia || outside == .neve
    }

    /// Il sole di adesso anche sulle cose, dalla finestra che ne fa entrare di più. Con pioggia, neve e di sera si spegne.
    private var aimed: (dir: [Float], win: [Float])?
    private func aim() {
        guard let s = aimed, outside != .pioggia, outside != .neve else { gloss.sunny([]); shaft(nil); return }
        var i = 0, most: Float = 0
        for k in stride(from: 0, to: s.win.count - 8, by: 9) { let size: Float = s.win[k + 5] * s.win[k + 6], light: Float = size * s.win[k + 7]; if light > most { most = light; i = k } }
        guard most > 0 else { gloss.sunny([]); shaft(nil); return }
        let w: [Float] = s.win, ex: Float = w[i + 2], ey: Float = w[i + 3], cross: Float = s.dir[0] * ey - s.dir[1] * ex, out: Float = cross > 0 ? 1 : -1, power: Float = 1.5 * w[i + 7]
        gloss.sunny([SCNVector4(s.dir[0], s.dir[2], s.dir[1], power), SCNVector4(w[i], w[i + 1], ex, ey), SCNVector4(w[i + 4], w[i + 5], w[i + 6], out)]); shaft((s.dir, Array(w[i..<(i + 9)])))
    }
    /// I raggi nell'aria: fogli leggerissimi dal vetro fino alla macchia per terra. Più spessi tutti insieme che uno per uno.
    private var haze: SCNNode?, hazeKey = ""
    private func shaft(_ s: (dir: [Float], win: [Float])?) {
        guard let s, s.dir[2] > 0.1 else { haze?.removeFromParentNode(); haze = nil; hazeKey = ""; return }
        let key = "\(s.dir)\(s.win)\(dusk)"; guard key != hazeKey || haze?.parent == nil else { return }; hazeKey = key; haze?.removeFromParentNode()
        let w = s.win.map(Double.init), dx = Double(s.dir[0]), dy = Double(s.dir[1]), dz = Double(s.dir[2]), n = 16; var m = Mesh()
        func down(_ x: Double, _ y: Double, _ z: Double) -> SCNVector3 { let k: Double = max(0, z - 0.05) / dz; return SCNVector3(x - dx * k, 0.05, y - dy * k) }
        let uv = [CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)]
        for k in 0..<n {
            let t: Double = ((Double(k) + 0.5) / Double(n) - 0.5) * w[5] * 0.94, x: Double = w[0] + w[2] * t, y: Double = w[1] + w[3] * t, z0: Double = w[4] + 0.04, z1: Double = w[4] + w[6] - 0.04
            m.quad(SCNVector3(x, z0, y), down(x, y, z0), down(x, y, z1), SCNVector3(x, z1, y), SCNVector3(0, 1, 0), uv)
        }
        let k = SCNMaterial(); k.lightingModel = .constant; k.blendMode = .add; k.isDoubleSided = true; k.writesToDepthBuffer = false; k.diffuse.contents = RoomView.dust; k.diffuse.intensity = CGFloat(w[7]); k.multiply.contents = UIColor(hex: dusk ? 0xFF9A55 : 0xFFF0D8)
        let g = SCNNode(m.geometry(k)); g.castsShadow = false; g.renderingOrder = 6; g.name = "raggi"; world.addChildNode(g); haze = g
    }
    /// Un raggio visto di lato: forte al vetro, spento per terra, sfumato sopra e sotto.
    private static let dust: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 64, height: 32), format: f).image { c in
            for j in 0..<32 { for i in 0..<64 {
                let u: Double = (Double(i) + 0.5) / 64, v: Double = (Double(j) + 0.5) / 32, edge: Double = min(1, min(v, 1 - v) / 0.3), start: Double = min(1, u / 0.06), a: Double = 0.17 * pow(1 - u, 1.3) * edge * edge * (3 - 2 * edge) * start
                UIColor(white: a, alpha: 1).setFill(); c.fill(CGRect(x: i, y: j, width: 1, height: 1))
            } }
        }
    }()

    // Riflessi
    private var glossKey = "", mirrorJob: DispatchWorkItem?
    private func studio(_ p: Project) {
        let r = p.room, k = "\(r.poly)\(r.ceiling)\(Surf.night)"; guard k != glossKey else { return }; glossKey = k; let b = r.bounds, f = ahead, m = max(b.x1 - b.x0, b.y1 - b.y0), t = (x: -f.x * 0.6 + f.y * hand, y: -f.y * 0.6 - f.x * hand), l = [(b.x0 + b.x1) / 2 + t.x * m * 0.42, (b.y0 + b.y1) / 2 + t.y * m * 0.42, max(3.9, m * 0.95)]
        gloss.set(SCNVector3(b.x0, 0, b.y0), SCNVector3(b.x1, r.ceiling.high, b.y1), SCNVector3((b.x0 + b.x1) / 2, 1.05, (b.y0 + b.y1) / 2), SCNVector3(l[0], l[2], l[1]), day: Surf.night ? 0.32 : 1)
    }
    /// Il riflesso si rifà quando la stanza cambia e sta ferma, non a ogni fotogramma.
    private func mirrorSoon() {
        mirrorJob?.cancel(); let w = DispatchWorkItem { [weak self] in guard let self, self.held == nil, let p = self.current?() else { return }; self.gloss.mirror(RoomView.tiles(p)) }; mirrorJob = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: w)
    }
    /// La stanza ridotta a riquadri pieni di colore, dal più lontano al più vicino.
    private static func tiles(_ p: Project) -> [Gloss.Tile] {
        let r = p.room, night = Surf.night, high = r.ceiling.high, k = night ? 0.32 : 1.0, c = SIMD3((r.bounds.x0 + r.bounds.x1) / 2, 1.05, (r.bounds.y0 + r.bounds.y1) / 2); func dim(_ h: UInt32, _ v: Double) -> UInt32 { Objects3D.shade(h, min(1, v * k)) }
        var o: [Gloss.Tile] = [Gloss.Tile(p: r.poly.map { SIMD3($0.x, 0, $0.y) }, c: dim(r.floorColor ?? r.floor.hex, 0.85)), Gloss.Tile(p: r.poly.map { SIMD3($0.x, high, $0.y) }, c: dim(0xF6F6F5, 0.97))]
        for i in r.poly.indices { let a = r.poly[i], b = r.poly[r.next(i)], m = r.walls.indices.contains(i) ? r.walls[i] : .muro; o.append(Gloss.Tile(p: [SIMD3(a.x, 0, a.y), SIMD3(b.x, 0, b.y), SIMD3(b.x, high, b.y), SIMD3(a.x, high, a.y)], c: dim(r.paint(i) ?? m.hex, i % 2 == 0 ? 0.92 : 0.8))) }
        for q in r.openings where r.poly.indices.contains(q.wall) { let a = r.poly[q.wall], b = r.poly[r.next(q.wall)], l = max(0.01, r.length(q.wall)), ux = (b.x - a.x) / l, uy = (b.y - a.y) / l; func at(_ s: Double, _ y: Double) -> SIMD3<Double> { let x: Double = a.x + ux * s, z: Double = a.y + uy * s; return SIMD3(x + (c.x - x) * 0.01, y, z + (c.z - z) * 0.01) }; let z0 = q.kind != .finestra ? 0 : q.z; o.append(Gloss.Tile(p: [at(q.s - q.w / 2, z0), at(q.s + q.w / 2, z0), at(q.s + q.w / 2, z0 + q.h), at(q.s - q.w / 2, z0 + q.h)], c: q.kind != .finestra ? dim(0xD9D3CA, 0.9) : night ? 0x1B2738 : 0xDCE1E6)) }
        var solid: [(Double, [Gloss.Tile])] = []
        func block(_ x: Double, _ z: Double, _ w: Double, _ d: Double, _ y0: Double, _ y1: Double, _ hex: UInt32) {
            let a = x - w / 2, b = x + w / 2, e = z - d / 2, f = z + d / 2; func q(_ v: [SIMD3<Double>], _ s: Double) -> Gloss.Tile { Gloss.Tile(p: v, c: dim(hex, s)) }
            var t: [Gloss.Tile] = []; if c.y > y1 { t.append(q([SIMD3(a, y1, e), SIMD3(b, y1, e), SIMD3(b, y1, f), SIMD3(a, y1, f)], 1)) }
            if c.x < a { t.append(q([SIMD3(a, y0, e), SIMD3(a, y0, f), SIMD3(a, y1, f), SIMD3(a, y1, e)], 0.75)) }; if c.x > b { t.append(q([SIMD3(b, y0, e), SIMD3(b, y0, f), SIMD3(b, y1, f), SIMD3(b, y1, e)], 0.75)) }
            if c.z < e { t.append(q([SIMD3(a, y0, e), SIMD3(b, y0, e), SIMD3(b, y1, e), SIMD3(a, y1, e)], 0.65)) }; if c.z > f { t.append(q([SIMD3(a, y0, f), SIMD3(b, y0, f), SIMD3(b, y1, f), SIMD3(a, y1, f)], 0.85)) }
            solid.append((hypot(x - c.x, z - c.z), t))
        }
        for f in r.furniture where !f.kind.airy { let s = f.turns % 2 == 0, hex: UInt32 = f.color ?? { switch f.kind { case .divano, .poltrona, .pouf: 0x8F8D88; case .stufa: 0xB9B7B2; case .tv: 0x0C0C0D; case .tappeto: 0xD2C7B7; case .pianta: 0x5C7A56; case .letto, .lettoDoppio: 0xC9C1B4; case .armadio: 0xE6E2DB; default: 0xC09A6C } }(); block(f.x, f.y, s ? f.w : f.d, s ? f.d : f.w, f.z, f.z + max(0.01, f.h * (f.kind == .divano ? 0.8 : 1)), hex) }
        for i in p.speakers.indices { let q = p.speakers[i], b = p.body(.speaker(i)), z = p.base(.speaker(i)); block(q.x, q.y, b.w, b.d, z, z + b.h, 0x2B2521) }; for i in p.subs.indices { let q = p.subs[i], b = p.body(.sub(i)); block(q.x, q.y, b.w, b.d, 0, b.h, 0x1C1C1D) }
        for q in solid.sorted(by: { $0.0 > $1.0 }) { o += q.1 }; return o
    }

    // La nota sul pavimento
    private var tintNode: SCNNode?, tintSkin: SCNMaterial?, tintKey = ""
    /// Il velo che colora il pavimento. Si moltiplica con quello che c'è sotto, quindi non può sparire diventando trasparente: a metà strada annerirebbe tutto. Sfuma verso il bianco, che moltiplicato non cambia niente.
    private static func film() -> SCNMaterial {
        let k = SCNMaterial(); k.lightingModel = .constant; k.blendMode = .multiply; k.writesToDepthBuffer = false; k.diffuse.mappingChannel = 1; k.diffuse.wrapS = .clamp; k.diffuse.wrapT = .clamp
        k.shaderModifiers = [.fragment: "#pragma arguments\nfloat forza;\n#pragma body\n_output.color = float4(mix(float3(1.0), _output.color.rgb, forza), 1.0);\n"]; k.setValue(NSNumber(value: Float(0)), forKey: "forza"); return k
    }
    /// Porta il velo da quanto si vede adesso a quanto si deve vedere.
    private static func wash(_ n: SCNNode, _ k: SCNMaterial, to end: Double, then: SCNAction? = nil) {
        let from = (k.value(forKey: "forza") as? NSNumber)?.doubleValue ?? 0, time = 0.3
        let a = SCNAction.customAction(duration: time) { _, t in let q = min(1, Double(t) / time), s = q * q * (3 - 2 * q); k.setValue(NSNumber(value: Float(from + (end - from) * s)), forKey: "forza") }
        n.removeAllActions(); n.runAction(then.map { .sequence([a, $0]) } ?? a)
    }
    func tint(_ m: NoteMap?, _ stamp: String) {
        guard stamp != tintKey else { return }; tintKey = stamp
        guard let m, let r = room, let c = m.image(r) else { if let n = tintNode, let k = tintSkin { tintNode = nil; tintSkin = nil; RoomView.wash(n, k, to: 0, then: .removeFromParentNode()) }; setNeedsDisplay(); return }
        if tintNode == nil || tintNode?.name != "\(r.poly)" {
            tintNode?.removeFromParentNode(); let k = RoomView.film(); k.diffuse.contents = c
            let n = SCNNode(Mesh.floor(r.poly, y: 0.03, k, scale: 1)); n.name = "\(r.poly)"; n.castsShadow = false; n.renderingOrder = 5; world.addChildNode(n); tintNode = n; tintSkin = k; RoomView.wash(n, k, to: 0.45)
        }
        SCNTransaction.begin(); SCNTransaction.disableActions = true; tintSkin?.diffuse.contents = c; SCNTransaction.commit(); setNeedsDisplay()
    }

    // Primo piano di una cassa
    private(set) var closeUp: Item?
    private var rule = SCNNode(), tags: [(UIView, UILabel, SIMD3<Double>)] = []
    private var spotKey = "", clearAt = (9.0, 9.0), ghosts = Set<Item>()
    /// Mentre giri intorno a una cassa, quello che si mette in mezzo sparisce e quello che non serve più nascondere torna.
    private func clear() {
        guard !flying, let i = closeUp, let p = current?(), let q = p.position(i), abs(clearAt.0 - az) + abs(clearAt.1 - el) > 0.03 else { return }; clearAt = (az, el); let (b, z) = shape(i, p), c = SIMD3(q.x, z + b.h / 2, q.y), e = SIMD3(Double(rig.position.x), Double(rig.position.y), Double(rig.position.z)), h = blocking(i, p, c, b, az, el, reach: ((e - c) * (e - c)).sum().squareRoot() + 0.4)
        if h != ghosts { aside(i, p, h) }
    }
    func focus(_ i: Item?, _ p: Project, animated: Bool) {
        // Se la cassa si sposta, o la appoggi da un'altra parte, l'inquadratura la segue.
        let key = i.flatMap { k in p.position(k).map { "\(Int($0.x * 50)) \(Int($0.y * 50)) \(Int(shape(k, p).z * 50)) \(shape(k, p).b)" } } ?? ""; guard i != closeUp || key != spotKey && held == nil else { return }; closeUp = i; spotKey = key; clearAt = (9, 9); if !animated { aside(nil, p) }; rule.removeFromParentNode(); rule = SCNNode(); tags.forEach { $0.0.removeFromSuperview() }; tags = []
        guard let i, let q = p.position(i) else { steady = true; reframe(wide, animated: animated) { limits = 0.5...120; azLimit = .infinity; let a = aimHome; aim(az: a.0, el: a.1, dist: 1, target: SIMD3(0, 0, 0)) }; return }
        let (b, z) = shape(i, p), low = p.support(i) == nil && z < 1.3 ? -0.02 : z - max(0.26, b.h * 0.55), high = z + b.h + 0.04, w = max(0.3, max(b.w, b.d) * 0.5 + 0.16), c = wide.reduce(SIMD3<Double>(0, 0, 0), +) / Double(max(1, wide.count))
        let box = wide.map { v in SIMD3(q.x + (v.x > c.x ? w : -w), v.y > c.y ? high : low, q.y + (v.z > c.z ? w : -w)) }
        // Di tre quarti dal lato del frontale, da dove nessun mobile si mette in mezzo.
        let turn = i == .amp ? -Double(p.ampBox?.turns ?? 0) * .pi / 2 : Double(nodes[i]?.node.eulerAngles.y ?? 0), base = atan2(-ahead.x, -ahead.y); var best = (turn + 0.6, 0.3), score = 1e9, hidden = Set<Item>()
        for s in [-1.0, 1] { for a in [0.6, 0.4, 0.8, 1.0, 0.2] { for e in [0.3, 0.45, 0.62] { let h = blocking(i, p, SIMD3(q.x, z + b.h / 2, q.y), b, turn + s * a, e), v = Double(h.count) * 2 + abs(a - 0.6) + (e - 0.3) * 1.5 + abs(near(turn + s * a - base)) * 0.25; if v < score { score = v; best = (turn + s * a, e); hidden = h } } } }
        // Lungo tutto il volo, niente si mette tra te e quello che hai toccato.
        if animated { let a = eyeNow, turnBy = near(best.0 - a.az); for k in 0...5 { let t = Double(k) / 5; hidden.formUnion(blocking(i, p, SIMD3(q.x, z + b.h / 2, q.y), b, a.az + turnBy * t, a.el + (best.1 - a.el) * t, reach: 14)) } }
        aside(i, p, hidden); azLimit = .infinity; steady = false; signs = animated ? 0 : 1
        reframe(box, animated: animated) { aim(az: az + near(best.0 - az), el: best.1, dist: 1, target: SIMD3(0, 0, 0)) }; if !animated { _ = settle(9) }; measure(p)
    }
    /// Misure e altezza da terra di quello che stai guardando, surround e centrale compresi.
    private func shape(_ i: Item, _ p: Project) -> (b: (w: Double, h: Double, d: Double), z: Double) {
        if i != .amp, case .extra(let id) = i, let e = p.extras.first(where: { $0.id == id }) {
            if e.ch.top { return ((0.24, 0.05, 0.24), e.z - 0.05) }; let c = e.ch == .c, m = c ? p.surround.centre : p.surround.model, h = (m?.h ?? (c ? 170 : 280)) / 1000; return (((m?.w ?? (c ? 460 : 170)) / 1000, h, (m?.d ?? (c ? 240 : 160)) / 1000), max(0, e.z - h / 2))
        }
        let b = p.body(i); return ((b.w, b.h, b.d), p.base(i))
    }
    /// Chi sta tra l'occhio e la cassa, guardando da quell'angolo.
    private func blocking(_ i: Item, _ p: Project, _ c: SIMD3<Double>, _ b: (w: Double, h: Double, d: Double), _ az: Double, _ el: Double, reach: Double = 6) -> Set<Item> {
        let d = SIMD3(sin(az) * cos(el), sin(el), cos(az) * cos(el)), under = p.support(i)?.id; var o = Set<Item>(); let own = Set([i])
        for k in p.items where k != i && k != .ear {
            if case .furniture(let id) = k, id == under { continue }; let q = Glow.blocks(p) { $0 == k && !own.contains($0) }
            search: for m in stride(from: 0, to: q.count, by: 7) { for y in [-0.42, 0, 0.42] { for x in [-0.4, 0.4] {
                let e = SIMD3(c.x + cos(az) * b.w * x, c.y + b.h * y, c.z - sin(az) * b.w * x); var t0 = 0.0, t1 = reach
                for (s, u, lo, hi) in [(e.x, d.x, q[m], q[m + 3]), (e.z, d.z, q[m + 1], q[m + 4]), (e.y, d.y, q[m + 2], q[m + 5])] { let v = abs(u) < 1e-6 ? 1e-6 : u, a = (Double(lo) - s) / v, z = (Double(hi) - s) / v; t0 = max(t0, min(a, z)); t1 = min(t1, max(a, z)) }
                if t1 > t0 { o.insert(k); break search }
            } } }
        }
        return o
    }
    private func aside(_ i: Item?, _ p: Project, _ hidden: Set<Item> = []) {
        ghosts = hidden; ampNode?.opacity = 1; wake()
    }
    /// Quanto si vede ogni cosa: scende e risale piano, mai di colpo. `home` vale 1 quando guardi tutta la stanza e 0 da vicino.
    private var veil: [Item: Double] = [:], home = 1.0, gone: [UUID: Double] = [:], signs = 0.0
    override func settle(_ dt: Double) -> Bool {
        var busy = false; func step(_ v: Double, _ to: Double, _ time: Double) -> Double { let d = dt / time; if abs(to - v) <= d { return to }; busy = true; return v + (to > v ? d : -d) }
        for k in nodes.keys where k != .ear { let v = step(veil[k] ?? 1, ghosts.contains(k) ? 0 : 1, 0.26); veil[k] = v == 1 ? nil : v }
        home = step(home, closeUp == nil && inside < 0.4 ? 1 : 0, 0.4); signs = step(signs, flying ? 0 : 1, 0.18); return busy
    }
    private func dress() {
        for (k, n) in nodes where k != .ear {
            var o = veil[k].map { $0 * $0 * (3 - 2 * $0) } ?? 1; if home > 0, case .furniture(let id) = k, let g = gone[id] { o *= 1 - home * (1 - g) }
            if abs(Double(n.node.opacity) - o) > 0.004 || o == 1 && n.node.opacity != 1 { n.node.opacity = CGFloat(o) }; let off = o < 0.004; if n.node.isHidden != off { n.node.isHidden = off }
        }
        for t in tags { t.0.alpha = CGFloat(signs) }; if rule.parent != nil, abs(Double(rule.opacity) - signs) > 0.004 { rule.opacity = CGFloat(signs) }
    }
    private func near(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
    /// Linee a terra fino ai due muri più vicini, con i centimetri.
    private func measure(_ p: Project) {
        rule.removeFromParentNode(); guard let i = closeUp, let q = nodes[i]?.node.position else { return }; let (own, z) = shape(i, p), low = p.support(i) == nil && z < 1.3, y0 = low ? 0.034 : z + 0.02; let x = Double(q.x), y = Double(q.z), r = p.room; rule = SCNNode()
        let near = r.poly.indices.compactMap { k -> (Double, Pt)? in let a = r.poly[k], b = r.poly[r.next(k)], l = r.length(k), t = ((x - a.x) * (b.x - a.x) + (y - a.y) * (b.y - a.y)) / max(1e-6, l * l); guard t > 0, t < 1 else { return nil }; let o = Pt(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t); return (hypot(o.x - x, o.y - y), o) }.sorted { $0.0 < $1.0 }.prefix(2).enumerated().filter { $0.offset == 0 || $0.element.0 < 1.5 }.map(\.element)
        func line(_ o: Pt, _ hex: UInt32, _ w: Double, _ h: Double) { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); let n = SCNNode(Mesh.tube([SIMD3(x, h, y), SIMD3(o.x, h, o.y)], w, m, sides: 10)); n.castsShadow = false; rule.addChildNode(n) }
        for (k, o) in near.enumerated() {
            line(o.1, 0xD9531E, low ? 0.006 : 0.0035, y0)
            if tags.count <= k { let (v, t) = RoomView.sign(); addSubview(v); tags.append((v, t, SIMD3(0, 0, 0))) }
            // Dal fianco della cassa se il muro è di lato, dal retro se è dietro: conta la direzione, non chi è più vicino.
            let far = max(0.0001, o.0), v = p.look, along = abs((o.1.x - x) * v.x + (o.1.y - y) * v.y) / far, half = along > 0.7 ? own.d / 2 : own.w / 2, t = (half + far) / 2 / far
            tags[k].1.text = Units.long(max(0, o.0 - half)); tags[k].2 = SIMD3(x + (o.1.x - x) * t, y0, y + (o.1.y - y) * t)
        }
        while tags.count > near.count { tags.removeLast().0.removeFromSuperview() }; rule.opacity = CGFloat(signs); tags.forEach { $0.0.alpha = CGFloat(signs) }; world.addChildNode(rule); label()
    }
    /// Centimetri scritti sulla scena: su una targhetta piena, così si leggono sopra qualsiasi cosa.
    private static func sign() -> (UIView, UILabel) { let v = UIView(frame: .zero), t = UILabel(); t.font = .systemFont(ofSize: 16, weight: .semibold); t.textAlignment = .center; t.textColor = UIColor(hex: Surf.night ? 0xF07A45 : 0xB84212); v.backgroundColor = UIColor(hex: Surf.night ? 0x232220 : 0xFFFFFF).withAlphaComponent(0.94); v.layer.cornerRadius = 9; v.layer.cornerCurve = .continuous; v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = 0.12; v.layer.shadowRadius = 5; v.layer.shadowOffset = CGSize(width: 0, height: 2); v.addSubview(t); v.isUserInteractionEnabled = false; return (v, t) }

    // Lo spostamento da fare
    private var probeNode: SCNNode?, probeKey = ""
    /// Il muro, la finestra o il mobile di cui parla la domanda: un contorno che si vede anche da dietro.
    func probe(_ q: Query?, _ r: Room) {
        let k = q.map { "\($0.id)\($0.walls)\(r.poly.count)\(r.ceiling.high)" } ?? ""; guard k != probeKey else { return }; probeKey = k; probeNode?.removeFromParentNode(); probeNode = nil
        guard let q, !q.walls.isEmpty || !q.things.isEmpty else { setNeedsDisplay(); return }
        let g = SCNNode(), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xD9531E); m.readsFromDepthBuffer = false; m.writesToDepthBuffer = false; g.name = "domanda"
        func ring(_ c: [SIMD3<Double>]) { for i in c.indices { let n = SCNNode(Mesh.tube([c[i], c[(i + 1) % c.count]], 0.016, m, sides: 8)); n.renderingOrder = 20; n.castsShadow = false; g.addChildNode(n) } }
        func pane(_ i: Int, _ s0: Double, _ s1: Double, _ z0: Double, _ z1: Double) {
            guard r.poly.indices.contains(i) else { return }; let a = r.poly[i], b = r.poly[r.next(i)], l = max(0.01, r.length(i)), ux = (b.x - a.x) / l, uy = (b.y - a.y) / l
            func at(_ s: Double, _ z: Double) -> SIMD3<Double> { SIMD3(a.x + ux * s, z, a.y + uy * s) }; ring([at(s0, z0), at(s1, z0), at(s1, z1), at(s0, z1)])
        }
        let top = r.ceiling.kind == .flat ? r.ceiling.high : r.ceiling.low; for i in q.walls { pane(i, 0.03, max(0.05, r.length(i) - 0.03), 0.03, top - 0.03) }
        for o in r.openings where q.things.contains(o.id) { pane(o.wall, o.s - o.w / 2, o.s + o.w / 2, max(0.03, o.z), o.z + o.h) }
        for f in r.furniture where q.things.contains(f.id) {
            let t = -Double(f.turns) * Double.pi / 2, c = cos(t), s = sin(t), u = f.w / 2 + 0.05, v = f.d / 2 + 0.05
            let e = [(-u, -v), (u, -v), (u, v), (-u, v)].map { k -> SIMD3<Double> in SIMD3(f.x + k.0 * c + k.1 * s, 0.03, f.y - k.0 * s + k.1 * c) }; ring(e)
        }
        world.addChildNode(g); probeNode = g; setNeedsDisplay()
    }
    private var hintNode: SCNNode?, hintKey = "", hintSigns: [(UIView, UILabel, SIMD3<Double>)] = []
    /// Alone tenue dove nasce il problema e linea tratteggiata fino al posto nuovo.
    func hint(_ h: Trail?) {
        let k = h.map { "\($0)" } ?? ""; guard k != hintKey else { return }; hintKey = k; hintNode?.removeFromParentNode(); hintNode = nil; hintSigns.forEach { $0.0.removeFromSuperview() }; hintSigns = []
        guard let h, let r = room else { setNeedsDisplay(); return }; let g = SCNNode(); g.name = "guida"; let ember = SCNMaterial(), ink = SCNMaterial(); for (m, c) in [(ember, UInt32(0xD9531E)), (ink, Surf.night ? 0xE9E6E0 : 0x3A3836)] { m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: c); m.readsFromDepthBuffer = false; m.writesToDepthBuffer = false }
        func say(_ t: String, _ at: SIMD3<Double>, _ dark: Bool = false) { let q = RoomView.sign(); q.1.text = t; if dark { q.1.textColor = UIColor(hex: Surf.night ? 0xE9E6E0 : 0x3A3836) }; addSubview(q.0); hintSigns.append((q.0, q.1, at)) }
        /// Un segnaposto: piede a terra, asta e testa all'altezza delle orecchie.
        func pin(_ p: Pt, _ m: SCNMaterial, _ z: Double, _ full: Bool) { let ball = SCNSphere(radius: full ? 0.085 : 0.06); ball.segmentCount = 32; ball.materials = [m]; g.addChildNode(SCNNode(ball, p.x, z, p.y)); g.addChildNode(SCNNode(Mesh.tube([SIMD3(p.x, 0.034, p.y), SIMD3(p.x, z, p.y)], full ? 0.011 : 0.007, m, sides: 8))); let ring = SCNTorus(ringRadius: full ? 0.17 : 0.12, pipeRadius: full ? 0.012 : 0.008); ring.materials = [m]; g.addChildNode(SCNNode(ring, p.x, 0.034, p.y)) }
        if let a = h.from, h.you == nil, let c = RoomView.halo(r, a) { let m = SCNMaterial(); m.lightingModel = .constant; m.blendMode = .multiply; m.writesToDepthBuffer = false; m.diffuse.contents = c; m.diffuse.mappingChannel = 1; m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp; let n = SCNNode(Mesh.floor(r.poly, y: 0.028, m, scale: 1)); n.renderingOrder = 5; g.addChildNode(n) }
        for m in h.more where m.count == 2 { let a = m[0], b = m[1], d = hypot(b.x - a.x, b.y - a.y), ux = (b.x - a.x) / max(0.01, d), uy = (b.y - a.y) / max(0.01, d), y = 0.034; var s = min(d * 0.3, h.half); while s < d - 0.03 { let e = min(d, s + 0.075); g.addChildNode(SCNNode(Mesh.tube([SIMD3(a.x + ux * s, y, a.y + uy * s), SIMD3(a.x + ux * e, y, a.y + uy * e)], 0.011, ember, sides: 8))); s = e + 0.05 }; let ring = SCNTorus(ringRadius: h.half + 0.05, pipeRadius: 0.0075); ring.materials = [ember]; g.addChildNode(SCNNode(ring, b.x, y, b.y)) }
        if let a = h.from {
            let d = hypot(h.to.x - a.x, h.to.y - a.y), ux = (h.to.x - a.x) / max(0.01, d), uy = (h.to.y - a.y) / max(0.01, d), y = 0.034; var s = min(d * 0.3, h.you == nil ? h.half : 0.14)
            while s < d - 0.03 { let e = min(d, s + 0.075); g.addChildNode(SCNNode(Mesh.tube([SIMD3(a.x + ux * s, y, a.y + uy * s), SIMD3(a.x + ux * e, y, a.y + uy * e)], 0.011, ember, sides: 8))); s = e + 0.05 }
            let far = Units.long(d < 0.2 ? d : (d * 20).rounded() / 20)
            if let z = h.you {
                pin(h.to, ember, z, true); say(L("Siediti qui"), SIMD3(h.to.x, z + 0.2, h.to.y))
                if let c = h.couch, c.count == 4 { // si sposta il divano, non solo la testa: sagoma d'arrivo e distanza a terra, di fianco
                    g.addChildNode(SCNNode(Mesh.tube(Mesh.outline(c[2] + 0.06, c[3] + 0.06, 0.08).map { SIMD3($0.x + c[0], y, $0.z + c[1]) }, 0.011, ember, sides: 8)))
                    let out = (abs(uy) > abs(ux) ? c[2] : c[3]) / 2 + 0.14, mid = r.bounds, q = Pt(x: c[0] - uy * out, y: c[1] + ux * out), sg = hypot(q.x - (mid.x0 + mid.x1) / 2, q.y - (mid.y0 + mid.y1) / 2) < hypot(2 * c[0] - q.x - (mid.x0 + mid.x1) / 2, 2 * c[1] - q.y - (mid.y0 + mid.y1) / 2) ? 1.0 : -1.0
                    let e = SIMD3(c[0] - uy * out * sg, y, c[1] + ux * out * sg), b = SIMD3(e.x - ux * d, y, e.z - uy * d); g.addChildNode(SCNNode(Mesh.tube([b, e], 0.009, ember, sides: 8)))
                    for m in [b, e] { g.addChildNode(SCNNode(Mesh.tube([SIMD3(m.x - uy * 0.08, y, m.z + ux * 0.08), SIMD3(m.x + uy * 0.08, y, m.z - ux * 0.08)], 0.009, ember, sides: 8))) }; say(far, (b + e) / 2)
                } else { pin(a, ink, z, false); say(L("Tu"), SIMD3(a.x, z + 0.1, a.y), true); say(far, SIMD3((a.x + h.to.x) / 2, y, (a.y + h.to.y) / 2)) }
            }
            else { g.addChildNode(SCNNode(Mesh.tube([SIMD3(h.to.x - uy * 0.1, y, h.to.y + ux * 0.1), SIMD3(h.to.x + uy * 0.1, y, h.to.y - ux * 0.1)], 0.011, ember, sides: 8))); say(far, SIMD3(h.to.x + ux * (h.half + 0.34), y, h.to.y + uy * (h.half + 0.34))); if !h.more.isEmpty { let ring = SCNTorus(ringRadius: h.half + 0.05, pipeRadius: 0.0075); ring.materials = [ember]; g.addChildNode(SCNNode(ring, h.to.x, y, h.to.y)) } }
        } else { let ring = SCNTorus(ringRadius: h.half, pipeRadius: 0.0075); ring.materials = [ember]; let n = SCNNode(geometry: ring); n.position = SCNVector3(h.to.x, 0.034, h.to.y); g.addChildNode(n) }
        g.enumerateChildNodes { n, _ in n.castsShadow = false; if n.renderingOrder == 0 { n.renderingOrder = 60 } }; world.addChildNode(g); hintNode = g; label(); setNeedsDisplay()
    }
    private static func halo(_ r: Room, _ a: Pt) -> CGImage? {
        let N = 160, b = r.bounds; var px = [UInt8](repeating: 255, count: N * N * 4)
        for j in 0..<N { for i in 0..<N { let x: Double = b.x0 + (b.x1 - b.x0) * (Double(i) + 0.5) / Double(N), y: Double = b.y0 + (b.y1 - b.y0) * (Double(j) + 0.5) / Double(N), d: Double = hypot(x - a.x, y - a.y), t: Double = max(0, 1 - d / 0.62), k: Double = min(0.62, t * t * 1.1)
            px[(j * N + i) * 4] = UInt8(255 * (1 - 0.06 * k)); px[(j * N + i) * 4 + 1] = UInt8(255 * (1 - 0.52 * k)); px[(j * N + i) * 4 + 2] = UInt8(255 * (1 - 0.78 * k)) } }
        return Surf.bitmap(px, N, N)
    }
    /// Dove stanno casse e sub sullo schermo: un numero scritto lì sopra non si legge e le sporca.
    private func busy() -> [(CGRect, CGFloat)] {
        guard let p = current?() else { return [] }; var all: [(CGRect, CGFloat)] = []
        for (i, n) in nodes {
            // Una cassa non si copre mai, stativo compreso; un mobile si copre solo se intorno non c'è posto.
            var weight = CGFloat(20); switch i { case .speaker, .sub: break; case .extra where i == closeUp: break; case .furniture(let id): guard !veiled.contains(id), let f = p.room.furniture.first(where: { $0.id == id }), f.kind != .tappeto else { continue }; weight = 5; default: continue }
            var (b, z) = shape(i, p); if case .speaker = i, p.support(i) == nil { b.h += z; z = 0 }; let r = max(b.w, b.d) / 2, at = n.node.position; var o = CGRect.null
            for x in [-r, r] { for k in [-r, r] { for y in [z, z + b.h] { let q = projectPoint(SCNVector3(Double(at.x) + x, y, Double(at.z) + k)); guard q.x.isFinite, q.y.isFinite else { continue }; o = o.union(CGRect(x: CGFloat(q.x), y: CGFloat(q.y), width: 1, height: 1)) } } }; if !o.isNull { all.append((o.insetBy(dx: 4, dy: 2), weight)) } }
        return all
    }
    private static let spots: [(Double, Double)] = [(0.0, 0.0), (0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, 1), (1, -1), (-1, -1), (0, 2), (0, -2), (1, 2), (-1, 2), (1, -2), (-1, -2), (0, 3), (0, -3), (2, 0), (-2, 0), (2, 2), (-2, 2), (2, -2), (-2, -2), (0, 5), (0, -5), (2, 4), (-2, 4)]
    /// Il filo tra un cartellino spostato e il punto di cui parla.
    private let thread = CAShapeLayer()
    /// Prima che la vista abbia una misura i conti danno numeri impossibili: lì non si scrive niente, se no l'app si chiude.
    private func label() {
        guard !tags.isEmpty || !hintSigns.isEmpty else { thread.path = nil; return }; var taken = busy(); let W = bounds.width, H = bounds.height - CGFloat(sunk), wire = CGMutablePath()
        func put(_ v: UIView, _ t: UILabel, _ at: SIMD3<Double>, _ off: Bool) {
            let q = projectPoint(SCNVector3(at.x, at.y, at.z)); guard !off, q.x.isFinite, q.y.isFinite, W > 80, H > 160 else { v.isHidden = true; return }
            let s = t.intrinsicContentSize, w = s.width + 16, h = s.height + 8; var best = CGRect.zero, cost = CGFloat.infinity
            // Il posto più vicino al suo punto dove non copre niente e non esce dallo schermo.
            for (n, k) in RoomView.spots.enumerated() {
                let x = min(max(6, CGFloat(q.x) - w / 2 + CGFloat(k.0) * (w * 0.6 + 6)), max(6, W - w - 6)), y = min(max(96, CGFloat(q.y) - h / 2 + CGFloat(k.1) * (h * 0.9)), max(96, H - h - 6)), f = CGRect(x: x, y: y, width: w, height: h)
                var over = CGFloat(0); for (box, weight) in taken { let c = box.intersection(f); if !c.isNull { over += weight * c.width * c.height / (w * h) } }; let v: CGFloat = over + CGFloat(n) * 0.18; if v < cost { cost = v; best = f }
            }
            v.frame = best; t.frame = v.bounds; v.isHidden = false; taken.append((best, 40))
            let spot = CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)), edge = CGPoint(x: min(max(spot.x, best.minX), best.maxX), y: min(max(spot.y, best.minY), best.maxY)); if hypot(spot.x - edge.x, spot.y - edge.y) > 12 { wire.move(to: edge); wire.addLine(to: spot) }
        }
        for h in hintSigns { put(h.0, h.1, h.2, seated || closeUp != nil || bounds.height < 210) }; let hide = bulk(); for t in tags { let q = projectPoint(SCNVector3(t.2.x, t.2.y, t.2.z)); put(t.0, t.1, t.2, seated || hide.contains(CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)))) }
        if thread.superlayer == nil { thread.lineWidth = 1.5; thread.lineCap = .round; layer.addSublayer(thread) }
        CATransaction.begin(); CATransaction.setDisableActions(true); thread.strokeColor = UIColor(hex: Surf.night ? 0xF07A45 : 0xB84212).cgColor; thread.path = wire; CATransaction.commit()
    }
    /// Dove l'oggetto guardato da vicino copre lo schermo: una misura che gli cade addosso sembrerebbe la sua, e i centimetri stanno già nella scheda.
    private func bulk() -> CGRect {
        guard let i = closeUp, let n = nodes[i]?.node else { return .null }; let b = n.boundingBox; var r = CGRect.null
        for x in [b.min.x, b.max.x] { for y in [b.min.y, b.max.y] { for z in [b.min.z, b.max.z] { let q = projectPoint(n.convertPosition(SCNVector3(x, y, z), to: nil)); guard q.x.isFinite, q.y.isFinite else { return .null }; r = r.union(CGRect(x: CGFloat(q.x), y: CGFloat(q.y), width: 0.1, height: 0.1)) } } }
        return r.insetBy(dx: r.width * 0.08, dy: r.height * 0.08)
    }

    /// Le pareti tra te e la stanza spariscono con dolcezza.
    override func moved() {
        let deep = inside > 0.55; roof?.isHidden = !deep; clouds.forEach { $0.opacity = deep ? 1 : 0.55 }; nodes[.ear]?.node.isHidden = inside > 0.45 || closeUp != nil || !arranging
        // Niente animazioni a tempo: conta solo l'angolo da cui guardi, così un muro non resta mai appeso a metà.
        let e = SIMD3(Double(rig.position.x), Double(rig.position.y), Double(rig.position.z)); var seen: [Double] = []
        for w in walls {
            let v = e - w.p, c = (v * w.n).sum() / max(0.01, (v * v).sum().squareRoot()), t = min(1, max(0, (c + 0.01) / 0.11)), o = inside > 0.4 ? 1 : 1 - t * t * (3 - 2 * t); seen.append(o); if abs(Double(w.node.opacity) - o) > 0.001 { w.node.opacity = CGFloat(o) }; w.node.isHidden = o < 0.002
        }
        for q in corners where seen.indices.contains(q.a) && seen.indices.contains(q.b) { let o = min(seen[q.a], seen[q.b]); q.node.opacity = CGFloat(o); q.node.isHidden = o < 0.002 }
        if closeUp != nil { clear() } else if !ghosts.isEmpty, toGo < 0.6, let p = current?() { aside(nil, p) }; doll(seen); dress(); if let g = hintNode, g.isHidden != (closeUp != nil) { g.isHidden = closeUp != nil }
        if !tags.isEmpty || !hintSigns.isEmpty || thread.path != nil { label() }
    }
    /// Come in una casa delle bambole: quando un muro sparisce, spariscono anche i mobili alti e i quadri che ci stavano appoggiati, se no coprono tutto.
    private var veiled: Set<UUID> = [], veilJob: DispatchWorkItem?
    private func unseen(_ i: Item) -> Bool { if case .furniture(let id) = i { return veiled.contains(id) }; return false }
    private func doll(_ seen: [Double]) {
        guard let r = room, seen.count == walls.count else { return }; gone = [:]
        // Da dentro i muri ci sono tutti, quindi anche quello che ci sta appeso.
        if inside >= 0.4 { if !veiled.isEmpty { reveal([]) }; return }
        for f in r.furniture where f.h > 1.05 || f.kind.hung || f.made != nil && f.quiet != true && (current?().top(f) ?? 0) > 1.05 {
            guard f.kind != .lampada, f.kind != .piantana else { continue }; let deep = (f.turns % 2 == 0 ? f.d : f.w) / 2, wide = (f.turns % 2 == 0 ? f.w : f.d) / 2; var o = 1.0
            // Una cosa appesa segue solo il suo muro: un rivestimento largo quanto la parete tocca anche i due di fianco.
            let own: Int? = f.kind.hung ? walls.indices.min { Sim.segment(f.x, f.y, walls[$0].a, walls[$0].b) < Sim.segment(f.x, f.y, walls[$1].a, walls[$1].b) } : nil
            for (k, w) in walls.enumerated() where seen[k] < 0.999 && (own == nil || own == k) { let d = Sim.segment(f.x, f.y, w.a, w.b), half = abs(w.n.z) > abs(w.n.x) ? deep : wide; if d < half + 0.22 { o = min(o, seen[k]) } }
            if held?.0 == .furniture(f.id) || movable == .furniture(f.id) { o = 1 }; if o < 1 { gone[f.id] = o }
        }
        // Quello che non si vede non lascia ombra: la luce si rifà quando la vista si ferma.
        let out = Set(gone.filter { $0.value < 0.05 }.keys); if out != veiled { reveal(out) }
    }
    private func reveal(_ out: Set<UUID>) {
        veiled = out; veilJob?.cancel(); let j = DispatchWorkItem { [weak self] in guard let self, self.held == nil, let p = self.current?() else { return }; self.relight(p, fast: false) }; veilJob = j; DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: j)
    }
    /// Mentre trascini un mobile cambia solo dove stanno lui e le cose appoggiate sopra: il resto non si ricontrolla.
    private func follow(_ p: Project, _ h: Item) { SCNTransaction.begin(); SCNTransaction.disableActions = true; for i in carried(p) where i != h { if let q = p.position(i), let n = nodes[i]?.node { n.position = SCNVector3(q.x, Double(n.position.y), q.y) } }; SCNTransaction.commit() }
    private let gloss = Gloss()
    /// Il disco sul piatto, quando c'è.
    var disc: Vinyl?
    // Atmosfera
    private var dusk = false, stripNode: SCNNode?, stripKey = ""
    /// Tramonto e striscia di luce. Di giorno la striscia si vede poco, come nella realtà.
    private func glowing(_ p: Project) {
        let m = p.air, late = m.sky == .tramonto && !Surf.night, l = p.stripLine, cosy = !partyKey.isEmpty, away = p.visit == true && Surf.night, key = "\(m)\(away)\(Surf.night)\(l.p)\(l.w)\(l.z)\(cosy)"; guard key != stripKey else { return }; stripKey = key
        weather(m.outside, late); let bad = m.outside == .pioggia || m.outside == .neve; sunNode?.isHidden = bad; aim()
        if late != dusk { dusk = late; sunNode?.geometry?.materials.first?.multiply.contents = UIColor(hex: late ? 0xFF9A55 : 0xFFFFFF) }
        sun.light?.color = UIColor(hex: Surf.night ? 0xC3D0F0 : bad ? 0xE2E9F2 : late ? 0xFFB070 : 0xFFF8F0); gloss.tint(cosy ? SCNVector3(1.0, 0.86, 0.70) : away ? SCNVector3(1.8, 1.62, 1.42) : bad && !Surf.night ? SCNVector3(0.90, 0.94, 1.0) : late ? SCNVector3(1.0, 0.85, 0.70) : SCNVector3(1, 1, 1)); stripNode?.removeFromParentNode(); stripNode = nil
        // Di sera, senza una striscia tua, dietro l'impianto resta un chiarore caldo: casse e sub si staccano dal buio. È la luce della serata, non un oggetto.
        guard let c = m.strip ?? (cosy ? 0xFFA24A : Surf.night ? 0xFFC48A : nil) else { gloss.strip(nil); return }; let a = SCNVector3(l.p.x - l.along.x * l.w / 2, l.z, l.p.y - l.along.y * l.w / 2), b = SCNVector3(l.p.x + l.along.x * l.w / 2, l.z, l.p.y + l.along.y * l.w / 2), k = Double(!Surf.night ? 0.22 : m.strip != nil || cosy ? 1.0 : 0.6), rgb = SCNVector3(Double(c >> 16 & 255) / 255, Double(c >> 8 & 255) / 255, Double(c & 255) / 255)
        gloss.strip((a, b, SCNVector4(rgb.x, rgb.y, rgb.z, Float(k)))); guard m.strip != nil else { return }; let q = SCNMaterial(); q.lightingModel = .constant; q.diffuse.contents = UIColor(hex: c); q.emission.contents = UIColor(white: 0.25, alpha: 1); let n = SCNNode(Mesh.tube([SIMD3(Double(a.x), Double(a.y), Double(a.z)), SIMD3(Double(b.x), Double(b.y), Double(b.z))], 0.006, q, sides: 8)); n.castsShadow = false; world.addChildNode(n); stripNode = n
    }
    // Fuori dalla finestra
    private var outside = Outside.sereno, wet = 0.0
    /// Pioggia, neve, foglie e cielo al tramonto, disegnati sul vetro. Si muovono in Serata, mentre giri la vista e per venti secondi quando li scegli: poi si fermano e il telefono riposa.
    private func weather(_ o: Outside, _ late: Bool) {
        let new = o != outside; outside = o; let kind: Float = o == .pioggia ? 1 : o == .neve ? 2 : o == .foglie ? 3 : 0, on = kind > 0 || late
        world.enumerateChildNodes { n, _ in
            guard n.name == "fuori", let g = n.geometry, let m = g.materials.first else { return }; let b = g.boundingBox, w = b.max.x - b.min.x, h = b.max.y - b.min.y
            m.shaderModifiers = on ? [.fragment: RoomView.pane] : nil; if on { m.setValue(NSValue(scnVector4: SCNVector4(kind, max(w, h), h, late ? 1 : 0)), forKey: "meteo") }
        }
        if new, kind > 0, !UIAccessibility.isReduceMotionEnabled { wet = CACurrentMediaTime() + 20; run(); DispatchQueue.main.asyncAfter(deadline: .now() + 20.3) { [weak self] in self?.run() } } else if new { wet = 0; run() }
    }
    private static let pane = """
    #pragma arguments
    float4 meteo;
    #pragma body
    float gT = scn_frame.time; float2 gP = _surface.diffuseTexcoord * float2(meteo.y, meteo.z); float3 gC = _output.color.rgb; float gN = dot(gC, float3(0.3, 0.6, 0.1));
    if (meteo.w > 0.5) { float gH = clamp(_surface.diffuseTexcoord.y, 0.0, 1.0); gC *= mix(float3(0.62, 0.62, 0.86), float3(1.0, 0.62, 0.36), smoothstep(0.05, 0.85, gH)); }
    if (meteo.x > 0.5 && meteo.x < 1.5) {
        gC = mix(gC, float3(gN), 0.6) * float3(0.66, 0.73, 0.82); float gR = 0.0;
        for (int i = 0; i < 3; i++) {
            float gS = 1.0 + float(i) * 0.6; float2 gQ = gP * float2(34.0 * gS, 2.4 * gS); float gX = floor(gQ.x); float gA = fract(sin(gX * 12.9898 + float(i) * 78.233) * 43758.5453);
            gQ.y = gQ.y - gT * (5.0 + 3.0 * gA) + gA * 17.0; float gB = fract(sin(gX * 39.346 + floor(gQ.y) * 11.135 + float(i) * 3.1) * 24634.6345); float gF = fract(gQ.y);
            gR += step(0.42, gB) * (1.0 - smoothstep(0.02, 0.10, abs(fract(gQ.x) - 0.5))) * smoothstep(0.0, 0.3, gF) * (1.0 - smoothstep(0.42, 0.6, gF)) * (0.62 / gS);
        }
        gC += gR * (0.10 + 0.30 * gN);
    } else if (meteo.x > 1.5) {
        bool gW = meteo.x < 2.5; gC = gW ? mix(gC, float3(gN), 0.5) * float3(0.74, 0.79, 0.86) : gC * float3(1.0, 0.93, 0.80);
        for (int i = 0; i < (gW ? 3 : 2); i++) {
            float gS = gW ? 5.0 + float(i) * 3.0 : 2.6 + float(i) * 1.7; float2 gQ = gP * gS; gQ.y -= gT * (gW ? 1.7 : 1.1); gQ.x += 0.35 * sin(gT * 0.7 + float(i) * 2.0 + gQ.y * 0.5); float2 gK = floor(gQ); float2 gF = fract(gQ) - 0.5;
            float gA = fract(sin(dot(gK, float2(12.9898, 78.233)) + float(i) * 5.7) * 43758.5453); float gB = fract(gA * 57.31); gF -= float2(gA - 0.5, gB - 0.5) * 0.5;
            if (gW) { gC = mix(gC, float3(1.0) * (0.35 + 0.65 * max(gN, 0.25)), step(0.62, gB) * (1.0 - smoothstep(0.05, 0.16, length(gF))) * 0.85); }
            else { float gZ = gT * (0.8 + gA) + gA * 6.28; float2 gD = float2(gF.x * cos(gZ) - gF.y * sin(gZ), gF.x * sin(gZ) + gF.y * cos(gZ)); float gL = 1.0 - smoothstep(0.75, 1.0, length(gD / float2(0.13, 0.06))); gC = mix(gC, mix(float3(0.78, 0.36, 0.12), float3(0.86, 0.62, 0.18), gB) * (0.3 + 0.7 * max(gN, 0.2)), step(0.62, gA) * gL); }
        }
    }
    _output.color.rgb = gC;
    """
    // Serata
    private var partyLink: CADisplayLink?, partyLast = 0.0, partyTime = 0.0, partyKey = ""
    /// Il lato della serata col camino: se lo schermo si ridispone si torna lì, non alla vista di casa.
    private var cosyAz: Double?
    /// Il piatto gira a 33 giri, i coni si muovono, la vista gira piano. Trenta fotogrammi bastano e il telefono resta freddo. La vista va e viene piano, senza finire dietro un muro.
    func evening(_ on: Bool, _ p: Project) {
        let k = on ? "\(p.speaker)\(p.subModel?.id ?? "")\(p.subs.count)\(p.turntable.id)\(disc?.id.uuidString ?? "")\(nodes.count)" : ""; guard k != partyKey else { return }; let was = partyKey.isEmpty; partyKey = k; glowing(p); gloss.fire(on && !UIAccessibility.isReduceMotionEnabled && p.room.furniture.contains { $0.kind == .camino })
        world.enumerateChildNodes { n, _ in if n.name == "piatto" || n.name == "bobina" { n.removeAllActions(); if on { n.runAction(.repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: n.name == "bobina" ? 3.4 : 60 / 33.333))) } } }
        for (i, o) in nodes { switch i { case .speaker: beat(o.node, p.speaker, on); case .sub: beat(o.node, p.subLook, on); default: break } }
        if on, was { let l = CADisplayLink(target: self, selector: #selector(stroll)); l.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30); l.add(to: .main, forMode: .common); partyLink = l; partyLast = 0; partyTime = 0; preferredFramesPerSecond = 30; cosyAz = p.room.furniture.contains { $0.kind == .camino } ? cosySide(p) : nil; go(az: cosyAz ?? az, el: 0.34, dist: 0.78, target: target, animated: true) }
        if !on { partyLink?.invalidate(); partyLink = nil; preferredFramesPerSecond = 60; frame(animated: true) }; run()
    }
    /// Da dove guardare la serata: col camino, il lato che lo mostra insieme all'impianto. Il muro davanti a chi guarda è tagliato, e quello che ci sta contro non si vede.
    private func cosySide(_ p: Project) -> Double {
        guard let f = p.room.furniture.first(where: { $0.kind == .camino }) else { return az }
        let n: Pt = [Pt(x: 0, y: 1), Pt(x: -1, y: 0), Pt(x: 0, y: -1), Pt(x: 1, y: 0)][((f.turns % 4) + 4) % 4], w = p.front; var x = n.x - w.x * 0.9, y = n.y - w.y * 0.9
        if hypot(x, y) < 0.3 { x = n.x + 0.6 * abs(n.y); y = n.y + 0.6 * abs(n.x) }; let to = atan2(x, y); return to + 2 * .pi * ((az - to) / (2 * .pi)).rounded()
    }
    @objc private func stroll(_ l: CADisplayLink) { let d = partyLast > 0 ? min(0.1, l.targetTimestamp - partyLast) : 0; partyLast = l.targetTimestamp; guard !flying, !UIAccessibility.isReduceMotionEnabled else { return }; let was = 0.42 * sin(partyTime * 0.09); partyTime += d; az += 0.42 * sin(partyTime * 0.09) - was; place() }
    /// I coni dei modelli veri avanzano e tornano di pochi millimetri: si muovono i vertici, senza rifare la cassa.
    private func beat(_ n: SCNNode, _ m: SpeakerModel, _ on: Bool) {
        let c = m.cones.filter { $0.mm > 90 && ($0.kind == nil || $0.kind == .coax) }.prefix(3).map { q in SCNVector4(((q.x ?? 0.5) - 0.5) * m.w / 1000, q.y * m.h / 1000, q.mm / 2000, m.d / 2000 - 0.09) }; guard !c.isEmpty else { return }
        n.enumerateHierarchy { k, _ in
            guard let g = k.geometry, g.materials.count == 3 else { return }
            for s in g.materials { var a = s.shaderModifiers ?? [:]; a[.geometry] = on ? RoomView.pump : nil; s.shaderModifiers = a; for i in 0..<3 { s.setValue(NSValue(scnVector4: on && i < c.count ? c[i] : SCNVector4(0, 0, 0, 0)), forKey: "cono\(i)") } }
        }
    }
    private static let pump = """
    #pragma arguments
    float4 cono0;
    float4 cono1;
    float4 cono2;
    #pragma body
    float4 gCo[3] = { cono0, cono1, cono2 };
    float gT0 = scn_frame.time;
    float gGo = 0.0035 * (0.6 * sin(gT0 * 11.5) + 0.4 * sin(gT0 * 27.0)) * (0.55 + 0.45 * sin(gT0 * 1.7));
    for (int k = 0; k < 3; k++) {
        if (gCo[k].z > 0.0 && _geometry.position.z > gCo[k].w) {
            float gR0 = length(_geometry.position.xy - gCo[k].xy) / gCo[k].z;
            _geometry.position.z += gGo * (1.0 - smoothstep(0.62, 0.84, gR0));
        }
    }
    """
    private var ampNode: SCNNode?, ampSig = "", settled = false
    /// All'apertura gli oggetti si montano pochi per volta, un fotogramma dopo l'altro: tutti insieme fermavano lo schermo per quasi un secondo.
    private var later = false, owed = false, opened = false, burst = false
    /// Solo nelle prove: dice a chi scatta che la stanza è montata tutta.
    private static let proof = CommandLine.arguments.contains("-demo")
    private func objects(_ p: Project) {
        let start = CACurrentMediaTime(); var made = opened ? 0 : 1; later = false; defer { opened = true }
        /// Vero se questo pezzo va lasciato al prossimo fotogramma.
        func full() -> Bool { guard onReady != nil else { return false }; if made > 0, !opened || CACurrentMediaTime() - start > 0.008 { later = true; return true }; made += 1; return false }
        studio(p); Gloss.current = gloss; defer { Gloss.current = .studio }
        var alive = Set<Item>(), fresh = false
        // Tanti pezzi nuovi insieme sono una stanza che arriva: si montano e basta. Sfuma solo quello che aggiungi tu.
        let many = p.items.filter { nodes[$0] == nil }.count > 2; if many { burst = true }
        func put(_ i: Item, _ sig: String, _ at: Pt, _ rot: Double, _ make: () -> SCNNode) {
            alive.insert(i); let pos = SCNVector3(at.x, 0, at.y)
            // Si gira sempre dalla parte più corta: dal quarto scatto al primo faceva quasi un giro intero all'indietro.
            func near(_ a: Double, _ now: Double) -> Double { a + 2 * .pi * ((now - a) / (2 * .pi)).rounded() }
            if let o = nodes[i], o.sig == sig { let rot = near(rot, Double(o.node.eulerAngles.y)), still = abs(o.node.position.x - pos.x) + abs(o.node.position.z - pos.z) + abs(o.node.eulerAngles.y - Float(rot)) < 0.0005; if held?.0 != i, !still { SCNTransaction.begin(); SCNTransaction.animationDuration = 0.45; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut); o.node.position = pos; o.node.eulerAngles.y = Float(rot); SCNTransaction.commit() }; return }
            // Una cosa nuova appare con dolcezza; una che cambia aspetto parte da dov'era e va al suo posto.
            if full() { return }
            fresh = true; let was = nodes[i]?.node, first = nodes.isEmpty || !settled || many, n = Mark.time("\(i)".prefix(9).description, make); was?.removeFromParentNode(); let end = near(rot, Double(was?.eulerAngles.y ?? Float(rot)))
            n.position = was?.position ?? pos; n.eulerAngles.y = was?.eulerAngles.y ?? Float(rot); world.addChildNode(n); nodes[i] = (sig, n)
            if was != nil, held?.0 != i, !first { SCNTransaction.begin(); SCNTransaction.animationDuration = 0.45; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut); n.position = pos; n.eulerAngles.y = Float(end); SCNTransaction.commit() } else { n.position = pos; n.eulerAngles.y = Float(end); if was == nil, !first, i != .ear { n.opacity = 0; SCNTransaction.begin(); SCNTransaction.animationDuration = 0.3; n.opacity = 1; SCNTransaction.commit(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.setNeedsDisplay() } } }
        }
        for (k, s) in (p.unsold == true ? [] : p.speakers).enumerated() {
            let i = Item.speaker(k), b = p.base(i), on = p.support(i)
            put(i, "\(Cotta.ready(p.speaker))\(p.speaker)\(p.speakerFinish)\(b)\(on == nil)\(p.flush == true)", s, p.yaw(k)) { let g = SCNNode(), n = Objects3D.speaker(p.speaker, p.speakerFinish, sub: false); n.position.y = Float(b); g.addChildNode(n); if p.flush == true { n.position.z = -Float(p.speaker.d / 1000 - 0.07) } else if b > 0.12, on == nil, p.speaker.form != "b" { g.addChildNode(Objects3D.stand(b, p.speaker)) }; return g }
        }
        let look = p.subLook, port = p.subModel == nil && p.box.reflex ? p.box.port / 100 : 0
        for (k, s) in p.subs.enumerated() {
            let i = Item.sub(k), b = p.base(i), on = p.support(i)
            put(i, "\(Cotta.ready(look))\(look)\(p.subFinish)\(port)\(b)", Pt(x: s.x, y: s.y), on.map { -Double($0.turns) * .pi / 2 } ?? Double(s.turns) * .pi / 2) { let g = SCNNode(), n = Objects3D.speaker(look, p.subFinish, sub: true, port: port); n.position.y = Float(b + 0.02); g.addChildNode(n); for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.018, 0.022, Surf.pbr(0x111111, 0.8), x * (look.w / 2000 - 0.04), b + 0.011, z * (look.d / 2000 - 0.04))) } }; return g }
        }
        for e in p.extras { put(.extra(e.id), "\(Cotta.ready(p.surround.model ?? p.speaker))\(p.surround.centre.map { Cotta.ready($0) } ?? true)\(e.ch)\(e.z)\(p.speakerFinish)\(p.surround)\(p.support(.extra(e.id)) != nil)", Pt(x: e.x, y: e.y), atan2(p.ear.x - e.x, p.ear.y - e.y)) { Objects3D.extra(e, p.speakerFinish, p.surround, rests: p.support(.extra(e.id)) != nil) } }
        let spot = p.ampSpot, host = spot?.on, slot = spot?.u ?? 0
        for f in p.room.furniture {
            var busy = Set(p.rests.values.filter { $0.on == f.id && $0.level >= 0 }.map(\.level)); if let q = spot, q.on == f.id, q.level >= 0 { busy.insert(q.level) }
            put(.furniture(f.id), "\(f.kind)\(f.w)\(f.d)\(f.h)\(f.z)\(f.shelves)\(f.low)\(f.color ?? 0)\(f.round == true)\(f.made ?? "")\(f.quiet == true)\([.camino, .piantana, .applique].contains(f.kind) && Surf.night)\(f.racks)\(f.toneKey)\(f.kind == .rack ? p.unitKey : "")\(f.liveKey)\(f.racks.contains(.lume) && Surf.night)\(f.kind == .rack ? "\(f.frame)\(f.racks.contains(.giradischi) ? "\(p.turntable.id)\(p.deckHue ?? 0)\(disc?.id.uuidString ?? "")\(disc?.cover == nil)" : "")" : "")\(f.id == p.racked?.id || f.id == host ? p.amp.model.map { Cotta.ready($0) } ?? true : true)\(f.id == p.racked?.id ? p.amp.model?.id ?? "" : f.kind == .rack && p.amp.model != nil && p.racked == nil ? "altrove" : "")\(busy.sorted())\((f.kind == .lampada || Objects3D.bulbs[f.made ?? ""] != nil) && Surf.night)\(f.id == host ? "\(p.amp.model?.id ?? "")\(slot)\(spot?.level ?? -1)" : "")\(f.id == host || !f.racks.isEmpty ? "\(p.twin)\(p.off ?? [])" : "")", Pt(x: f.x, y: f.y), -Double(f.turns) * .pi / 2) { let g = SCNNode(), own = f.made.flatMap(Cotta.piece), n = own.map { f.quiet == true ? SCNNode() : $0 } ?? Objects3D.furniture(f, busy: busy); n.position.y = Float(f.z); g.addChildNode(n); if Surf.night, own != nil { for b in Objects3D.bulbs[f.made ?? ""] ?? [] { let l = Objects3D.glow(b.x, f.z + b.y, b.w); l.position.z = Float(b.z); g.addChildNode(l) } }; if f.kind == .rack { Objects3D.fill(f, p, g, disc) }; if f.id == host, let m = p.amp.model { for u in [slot] + (p.twin ? p.ampSlot(on: f, level: spot?.level ?? -1, beside: slot).map { [$0] } ?? [] : []) { let a = Objects3D.amp(m); if !p.isOn(.ampli) { Objects3D.sleep(a) }; a.position = SCNVector3(u, spot?.y ?? f.z + f.h, max(0, min(0, (f.d - m.d / 1000) / 2))); g.addChildNode(a) } }; return g }
        }
        let down = p.ampFloor, sig = down.map { "\(p.amp.model.map { Cotta.ready($0) } ?? true)\(p.amp.model?.id ?? "")\($0.p)\($0.turns)\(p.twin)\(p.isOn(.ampli))" } ?? ""
        if sig != ampSig, !full() { ampSig = sig; ampNode?.removeFromParentNode(); ampNode = nil; fresh = true; if let f = down, let m = p.amp.model { let all = SCNNode(); for s in [(f.p, f.turns)] + (p.twin ? p.twinBox.map { [($0.p, $0.turns)] } ?? [] : []) { let g = Objects3D.amp(m); if !p.isOn(.ampli) { Objects3D.sleep(g) }; g.position = SCNVector3(s.0.x, 0, s.0.y); g.eulerAngles.y = Float(-Double(s.1) * .pi / 2); all.addChildNode(g) }; world.addChildNode(all); ampNode = all } }
        let look2 = Pt(x: p.speakers.map(\.x).reduce(0, +) / Double(max(1, p.speakers.count)), y: p.speakers.map(\.y).reduce(0, +) / Double(max(1, p.speakers.count)))
        put(.ear, "\(p.earZ)", p.ear, atan2(look2.x - p.ear.x, look2.y - p.ear.y)) { Objects3D.ear(p.earZ) }
        for (i, o) in nodes where !alive.contains(i) { fresh = true; nodes[i] = nil; let gone = o.node; SCNTransaction.begin(); SCNTransaction.animationDuration = 0.22; SCNTransaction.completionBlock = { gone.removeFromParentNode() }; gone.opacity = 0; SCNTransaction.commit() }
        if later { DispatchQueue.main.async { if self.later, let q = self.current?() { self.objects(q) } }; return }
        // Chi si è montato dopo prende adesso quello che dipende dalla vista: il pallino nascosto, le lampade accese, le distanze.
        if !settled || fresh { moved(); lamps(p); if closeUp != nil { measure(p) } }
        settled = true; setNeedsDisplay(); if RoomView.proof { try? Data((p.visit == true ? "visita" : "stanza").utf8).write(to: .documentsDirectory.appending(path: "pronta.txt")) }; if owed { owed = false; warm() }; if fresh { mirrorSoon(); if burst { burst = false; linger() } }
    }
    /// Appena montata, la stanza si ridisegna ancora per un attimo: un solo fotogramma poteva fermarsi a metà, coi mobili ultimi arrivati non ancora in vista.
    private func linger() { wet = max(wet, CACurrentMediaTime() + 1); run(); for t in [1.1, 3.0, 8.0] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.run() } } }
    private func mark(_ i: Item?, _ p: Project) {
        halo.removeFromParentNode(); guard let i, i != .ear, movable != nil, let o = nodes[i]?.node else { return }
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xD9531E); var w = p.speaker.w / 1000, d = p.speaker.d / 1000
        if case .sub = i { w = p.subLook.w / 1000; d = p.subLook.d / 1000 }; if case .extra = i { w = 0.2; d = 0.2 }; if case .furniture(let id) = i, let f = p.room.furniture.first(where: { $0.id == id }) { w = f.w; d = f.d }
        halo = SCNNode(Mesh.tube(Mesh.outline(w + 0.12, d + 0.12, 0.07), 0.011, m, sides: 10), 0, 0.028, 0); halo.castsShadow = false; o.addChildNode(halo)
    }
    func heat(_ h: Project.Heat?, _ s: Solution?) {
        let old = heatNode; heatNode = nil; old?.runAction(.sequence([.fadeOut(duration: 0.25), .removeFromParentNode()])); guard let h, let s, h.nx > 1, h.ny > 1 else { return }
        var px = [UInt8](repeating: 0, count: h.nx * h.ny * 4)
        for (i, v) in h.v.enumerated() { guard let v else { continue }; let lo = SIMD3<Double>(238, 129, 92), md = SIMD3<Double>(247, 206, 112), hi = SIMD3<Double>(94, 196, 130), c = v < 0.5 ? lo + (md - lo) * (v * 2) : md + (hi - md) * (v * 2 - 1); px[i * 4] = UInt8(c.x); px[i * 4 + 1] = UInt8(c.y); px[i * 4 + 2] = UInt8(c.z); px[i * 4 + 3] = 255 }
        guard let d = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: h.nx, height: h.ny, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: h.nx * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: d, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; let img = UIGraphicsImageRenderer(size: CGSize(width: h.nx * 16, height: h.ny * 16), format: f).image { x in x.cgContext.interpolationQuality = .high; UIImage(cgImage: c).draw(in: CGRect(x: 0, y: 0, width: h.nx * 16, height: h.ny * 16)) }
        let w = Double(h.nx) * s.sx, l = Double(h.ny) * s.sy, g = SCNPlane(width: w, height: l), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.transparency = 0.9; m.writesToDepthBuffer = false; g.materials = [m]
        let n = SCNNode(g, s.x0 + w / 2, 0.008, s.y0 + l / 2); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; let all = SCNNode(); all.addChildNode(n)
        if let b = h.best { let k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(hex: 0xFFFFFF); k.isDoubleSided = true; for (r0, r1) in [(0.0001, 0.05), (0.13, 0.165)] { let q = SCNNode(Mesh.lathe([(r1, 0), (r0, 0)], k), b.x, 0.03, b.y); q.castsShadow = false; all.addChildNode(q) } }
        all.opacity = 0; world.addChildNode(all); all.runAction(.fadeIn(duration: 0.35)); heatNode = all
    }

    // Il suono
    private var sightNode: SCNNode?, sightStamp = -1
    func sound(_ s: Sight?, _ p: Project) {
        guard let s else { if sightNode != nil { sightNode?.removeAllActions(); sightNode?.removeFromParentNode(); sightNode = nil; sightStamp = -1; run() }; return }
        guard s.stamp != sightStamp else { return }; sightStamp = s.stamp; sightNode?.removeAllActions(); sightNode?.removeFromParentNode(); sightNode = nil; var n: SCNNode?
        switch s.mode {
        case .colpo: n = s.bubble.map { Sight3D.wave($0, p) }
        case .nota: n = s.tones == nil ? nil : Sight3D.bass(s, p)
        case .alti: n = Sight3D.beams(p, s.tone)
        case .rimbalzi: n = Sight3D.rays(s.echoes, p)
        }
        if let n { world.addChildNode(n); sightNode = n }; run()
    }
    private func run() { let on = sightNode != nil || filmNode != nil || !partyKey.isEmpty || CACurrentMediaTime() < wet; rendersContinuously = on; isPlaying = on; setNeedsDisplay() }
    func seat(_ p: Project, _ on: Bool, animated: Bool) { if !on, vista, !watching { return }; let f = p.front; if on { span = p.speakers.map { q in let x = q.x - p.ear.x, y = q.y - p.ear.y, d = max(0.3, hypot(x, y)); return abs(near(atan2(x, y) - atan2(f.x, f.y))) + atan(p.speaker.w / 2000 / d) + 0.06 }.max() ?? 0 }; sit(on ? SIMD3(p.ear.x, p.earZ, p.ear.y) : nil, facing: atan2(f.x, f.y), again: vista, animated: animated); guard on != watching else { return }; watching = on; if on { gyro.start { [weak self] a, b in self?.look(a, b) } } else { gyro.stop() } }
    private let gyro = Gyro(); private var watching = false
    /// La sala vista da dentro, in piedi in fondo alla stanza. Il punto si cerca solo quando cambia qualcosa.
    private var vista = false, spotted: (room: Room, at: [Pt], ear: Pt, eye: Lookout?)?
    func stand(_ p: Project, _ on: Bool, animated: Bool) {
        if on {
            if spotted?.room != p.room || spotted?.at != p.speakers || spotted?.ear != p.ear { spotted = (p.room, p.speakers, p.ear, p.lookout) }
            guard let l = spotted?.eye else { if vista { vista = false; sit(nil, facing: 0, animated: animated) }; return }
            let first = !vista; vista = true; span = l.span; sit(SIMD3(l.x, l.z, l.y), facing: l.yaw, tilt: l.pitch, open: 70, again: first, animated: animated)
        } else if vista { vista = false; if !watching { sit(nil, facing: 0, animated: animated) } }
    }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { gyro.stop(); watching = false; partyLink?.invalidate(); partyLink = nil } }
    // La scena del film
    private var filmNode: SCNNode?, film: Show?
    func film(_ w: Show?, _ p: Project) { guard w != film else { return }; film = w; filmNode?.removeAllActions(); filmNode?.removeFromParentNode(); filmNode = nil; if let w { let n = Film3D.scene(w, p); world.addChildNode(n); filmNode = n }; run() }

    // Tocchi
    private func hit(_ p: CGPoint) -> (Hit, SCNVector3) {
        let all = hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue, .ignoreHiddenNodes: true, .boundingBoxOnly: false])
        for h in all {
            var n: SCNNode? = h.node; while let q = n { if q.name == "ampli" { return (.item(.amp), h.worldCoordinates) }; if let i = nodes.first(where: { $0.value.node === q })?.key { return (.item(i), h.worldCoordinates) }; n = q.parent }
            if let name = h.node.name { if name == "floor" { break }; if name == "lastra", inside > 0.5 { continue }; if name.hasPrefix("wall"), let k = Int(name.dropFirst(4)), (h.node.parent?.opacity ?? 0) > 0.5 { return (.wall(k), h.worldCoordinates) } }
        }
        // Casse e sub sono piccoli sullo schermo: vale anche un tocco lì accanto.
        if closeUp == nil, !watching { var best: Item?, far = 30.0; for (i, o) in nodes { switch i { case .speaker, .sub, .extra: let b = o.node.boundingBox, q = projectPoint(o.node.convertPosition(SCNVector3((b.min.x + b.max.x) / 2, b.max.y * 0.75, (b.min.z + b.max.z) / 2), to: nil)), d = hypot(Double(q.x) - Double(p.x), Double(q.y) - Double(p.y)); if q.z < 1, d < far { far = d; best = i }; default: break } }; if let i = best, let n = nodes[i]?.node.position { return (.item(i), n) } }
        // La sfera è piccola: basta toccarla vicino.
        if !seated, let e = nodes[.ear]?.node { for y in [0.0, 0.5, 1.0] { let q = projectPoint(SCNVector3(e.position.x, Float(y) * (e.childNodes.first?.position.y ?? 1), e.position.z)); if hypot(Double(q.x) - p.x, Double(q.y) - p.y) < 26 { return (.item(.ear), SCNVector3(e.position.x, 0, e.position.z)) } } }
        return (all.contains { $0.node.name == "floor" } ? .floor : .nothing, SCNVector3Zero)
    }
    private func ground(_ p: CGPoint, _ y: Double) -> SIMD2<Double>? {
        let a = unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 0)), b = unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 1)), dy = Double(b.y - a.y); guard abs(dy) > 1e-6 else { return nil }; let t = (y - Double(a.y)) / dy; guard t > 0 else { return nil }
        return SIMD2(Double(a.x) + Double(b.x - a.x) * t, Double(a.z) + Double(b.z - a.z) * t)
    }
    /// L'unico oggetto che il dito può spostare: quello scelto mentre modifichi la stanza.
    var arranging = false { didSet { if arranging != oldValue { moved(); setNeedsDisplay() } } }
    var movable: Item?
    /// Il tappeto si sposta solo se l'hai scelto: se no lo prendi sempre per sbaglio.
    private func rug(_ i: Item) -> Bool { if case .furniture(let id) = i { return current?().room.furniture.first { $0.id == id }?.kind == .tappeto }; return false }
    override func grab(_ p: CGPoint) -> Bool {
        guard arranging || movable != nil, case (.item(let i), let w) = hit(p), i == movable || arranging && !rug(i), let n = nodes[i]?.node, let g = ground(p, Double(w.y)) else { return false }
        movable = i; held = (i, SIMD2(g.x - Double(n.position.x), g.y - Double(n.position.z)), Double(w.y)); onGrab(i); return true
    }
    override func lift(_ p: CGPoint) -> Bool {
        guard closeUp == nil, sightNode == nil, filmNode == nil, current?().ask == nil || arranging, case (.item(let i), _) = hit(p) else { return false }; movable = i; guard grab(p) else { return false }; onHold(i); return true
    }
    override func drag(_ p: CGPoint) {
        guard let h = held, let n = nodes[h.0]?.node, let g = ground(p, h.2) else { return }
        let q = onDrag(h.0, Pt(x: g.x - h.1.x, y: g.y - h.1.y)); SCNTransaction.begin(); SCNTransaction.disableActions = true; n.position = SCNVector3(q.x, 0, q.y); SCNTransaction.commit(); setNeedsDisplay(); if let p = current?() { relight(p, fast: true); if closeUp != nil { measure(p) } }
    }
    override func drop() { held = nil; onDrop(); if let p = current?() { relight(p, fast: false) } }
    /// Toccare i dischi, i CD o le cassette apre la collezione, se la vedi davvero sotto il dito.
    var onMedia: (Media) -> Void = { _ in }
    private func media(_ p: CGPoint) -> Media? { guard !arranging, let h = hitTest(p, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue, .ignoreHiddenNodes: true]).first else { return nil }; var n: SCNNode? = h.node; while let q = n { if let s = q.name, s.hasPrefix("raccolta ") { return Media(rawValue: String(s.dropFirst(9))) }; n = q.parent }; return nil }
    override func tap(_ p: CGPoint) { if let m = media(p) { onMedia(m) } else { onTapHit(hit(p).0) } }
}
