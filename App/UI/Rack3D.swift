import SceneKit
import SwiftUI

// Il rack da vicino: mobili, giradischi, retro degli apparecchi e cavi. Misure dichiarate dalle marche, forme rifatte da più foto, nessun logo.

/// Il disco sul piatto: la tua copertina diventa l'etichetta.
struct Vinyl: Equatable { var id: UUID, hue: UInt32, cover: UIImage?
    static func == (a: Vinyl, b: Vinyl) -> Bool { a.id == b.id && a.hue == b.hue && (a.cover == nil) == (b.cover == nil) } }

extension Objects3D {
    /// L'angolo del braccio con la puntina sui primi solchi.
    static let lead: Double = { let k = 0.215 + 0.024; var a = 0.06; while a > -0.95 { let x = 0.198 + sin(a) * k, z = -0.084 + cos(a) * k; if hypot(x, z) < 0.154 { break }; a -= 0.01 }; return a }()
    // MARK: Giradischi
    static func deck(_ t: Deck, _ pick: Int?, _ vinyl: Vinyl?) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, W = t.w / 1000, D = t.d / 1000, hue = t.hues[max(0, min(t.hues.count - 1, pick ?? 0))]
        let black = s.skin(0x141517, 0.45), rubber = s.skin(0x0D0E0F, 0.8), steel = s.skin(0xC9CACC, 0.22, metal: 0.92), dark = s.skin(0x2B2D30, 0.3, metal: 0.7)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        func disc(_ r: Double, _ h: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double, edge: Double = 0.0012) { at(SCNNode(Mesh.lathe([(0.0001, 0), (r - edge, 0), (r, edge), (r, h - edge), (r - edge, h), (0.0001, h)], m, sides: 64)), x, y, z) }
        func feet(_ r: Double, _ h: Double, _ m: SCNMaterial, three: Bool = false) {
            if three { disc(r, h, m, 0, 0, D / 2 - 0.05); for x in [-1.0, 1] { disc(r, h, m, x * (W / 2 - 0.05), 0, -D / 2 + 0.05) }; return }
            for x in [-1.0, 1] { for z in [-1.0, 1] { disc(r, h, m, x * (W / 2 - 0.055), 0, z * (D / 2 - 0.055)) } }
        }
        let wood = hue == 0x7A4E31 || hue == 0x8A5F3C || hue == 0x4A2519, lacquer = t.look == .vetro ? 0.06 : 0.28
        let body: SCNMaterial = wood ? (Dress.wood(String(format: "%06X", hue)).map { s.skin(0xFFFFFF, 0.36, map: $0, zoom: 1.6) } ?? s.skin(hue, 0.36)) : t.look == .ghiera ? s.skin(hue, 0.34, metal: hue > 0x808080 ? 0.75 : 0.3) : s.skin(hue, lacquer)
        // Quota del piano dove poggia il piatto.
        var top = 0.0, cx = -0.05
        switch t.look {
        case .ghiera: feet(0.031, 0.026, rubber); at(Mesh.shell(W, 0.030, D, 0.012, [], rubber, rubber), 0, 0.020, 0); at(Mesh.shell(W, 0.050, D, 0.010, [], body, body), 0, 0.048, 0); top = 0.098
        case .vetro: feet(0.022, 0.030, rubber, three: true); at(Mesh.shell(W, 0.026, D, 0.004, [], body, body), 0, 0.030, 0); top = 0.056
        case .pulito: feet(0.024, 0.026, rubber); at(Mesh.shell(W, 0.048, D, 0.003, [], body, body), 0, 0.026, 0); top = 0.074; cx = -0.042
        case .classico: feet(0.024, 0.014, rubber); at(Mesh.shell(W, 0.088, D, 0.003, [], body, body), 0, 0.014, 0); let plate = s.skin(0xC2C3C5, 0.3, metal: 0.85); at(Mesh.shell(W - 0.036, 0.004, D - 0.036, 0.002, [], plate, plate), 0, 0.101, 0); at(Mesh.shell(0.088, 0.002, D - 0.036, 0.001, [], black, black), W / 2 - 0.018 - 0.044, 0.1045, 0); top = 0.105
        }
        // Piatto: gira tutto quello che sta qui dentro.
        let turn = SCNNode(); turn.name = "piatto"; let cz = t.look == .ghiera ? 0.004 : 0.0, thick = t.look == .vetro ? 0.012 : t.look == .classico ? 0.022 : 0.019, R = 0.152
        disc(0.05, 0.008, dark, cx, top, cz)
        if t.look == .ghiera {
            let rim = s.skin(0xFFFFFF, 0.3, metal: 0.7, map: dots); let e = SCNNode(Mesh.lathe([(0.0001, 0.001), (R + 0.012, 0.001), (R + 0.014, 0.003), (R + 0.0115, thick - 0.002), (R + 0.009, thick)], rim, sides: 96, tile: (90, 1))); turn.addChildNode(e)
            let lip = SCNNode(Mesh.lathe([(0.0001, thick), (R + 0.010, thick), (R + 0.009, thick + 0.0008), (0.0001, thick + 0.0008)], steel, sides: 96)); turn.addChildNode(lip)
        } else if t.look == .vetro {
            let glass = s.skin(0xBFD9CC, 0.05), rim = SCNNode(Mesh.lathe([(0.0001, 0), (R - 0.0006, 0), (R, 0.0008), (R, thick - 0.0008), (R - 0.0006, thick), (0.0001, thick)], glass, sides: 96)); turn.addChildNode(rim)
        } else { let m = t.look == .classico ? steel : black; turn.addChildNode(SCNNode(Mesh.lathe([(0.0001, 0), (R - 0.0015, 0), (R + 0.0005, 0.002), (R + 0.0005, thick - 0.002), (R - 0.0015, thick), (0.0001, thick)], m, sides: 96))) }
        let mat = s.skin(0x121314, 0.92), my = thick + 0.0008; turn.addChildNode(SCNNode(Mesh.lathe([(0.0001, my), (R - 0.004, my), (R - 0.0035, my + 0.0015), (R - 0.004, my + 0.003), (0.0001, my + 0.003)], mat, sides: 96)))
        let ry = my + 0.0032; if let v = vinyl { let r = record(v); r.name = "disco"; r.position.y = Float(ry); turn.addChildNode(r) }
        turn.addChildNode(.rod(0.0036, 0.016, steel, 0, ry + 0.006, 0)); at(turn, cx, top + 0.006, cz)
        // Braccio: perno a 215 mm dal centro, puntina a 230 dal perno, come in quelli veri.
        let px = cx + 0.198, pz = cz - 0.084, surface = top + 0.006 + ry + 0.0012, high = surface + 0.027
        let base = SCNNode(); base.position = SCNVector3(px, 0, pz); g.addChildNode(base); func on(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); base.addChildNode(n) }
        let ring = t.look == .ghiera ? 0.037 : t.look == .classico ? 0.030 : 0.024, metal = t.look == .vetro || t.look == .pulito ? black : steel
        on(SCNNode(Mesh.lathe([(0.0001, 0), (ring, 0), (ring, 0.010), (ring - 0.002, 0.013), (0.0001, 0.013)], metal, sides: 48)), 0, top, 0); on(.rod(0.011, high - top, metal, 0, 0, 0), 0, top + (high - top) / 2, 0)
        let arm = SCNNode(); arm.position = SCNVector3(0, high, 0); arm.name = "braccio"; base.addChildNode(arm)
        let tube = t.look == .pulito ? s.skin(0x17181A, 0.35) : t.look == .vetro ? s.skin(0x1A1B1D, 0.3, metal: 0.4) : steel, len = 0.215
        let bent: [SIMD3<Double>] = t.look == .ghiera ? [SIMD3(0, 0, 0), SIMD3(0.001, 0, 0.045), SIMD3(0.012, -0.002, 0.095), SIMD3(0.013, -0.006, 0.145), SIMD3(0.002, -0.010, 0.185), SIMD3(-0.006, -0.012, len)] : t.look == .classico ? [SIMD3(0, 0, 0), SIMD3(0.002, 0, 0.10), SIMD3(0.004, -0.006, 0.16), SIMD3(-0.004, -0.012, len)] : [SIMD3(0, 0, 0), SIMD3(0, -0.006, len * 0.5), SIMD3(0, -0.012, len)]
        arm.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(bent, 8), t.look == .pulito ? 0.0042 : t.look == .vetro ? 0.0052 : 0.0045, tube, sides: 14)))
        let end = bent.last!, head = SCNNode(); head.position = SCNVector3(end.x, end.y, end.z); head.eulerAngles.y = -0.38; arm.addChildNode(head)
        let shell = SCNNode.box(0.017, 0.0035, 0.036, 0.0015, metal === steel && t.look == .ghiera ? black : metal, 0, 0, 0.013), cart = SCNNode.box(0.0155, 0.011, 0.024, 0.002, t.look == .vetro ? s.skin(0x9A1F1C, 0.3) : s.skin(0x1F3A6B, 0.3), 0, -0.0066, 0.013), needle = SCNNode.box(0.004, 0.003, 0.008, 0.001, s.skin(0xE7E3DA, 0.4), 0, -0.0125, 0.024)
        let stylus = SCNNode.rod(0.00032, 0.001, steel, 0, -0.0145, 0.024)
        stylus.name = "punta"
        head.addChildNode(stylus)
        for side in [-1.0, 1.0] { head.addChildNode(.rod(0.00145, 0.0008, steel, side * 0.0058, 0.002, 0.009)) }
        head.add(shell, cart, needle); let lift = SCNNode.rod(0.0012, 0.018, steel, 0.013, 0.001, 0.02); lift.eulerAngles.z = .pi / 2; head.addChildNode(lift)
        let back = SCNNode.rod(0.0045, 0.05, tube, 0, 0, -0.03), mass = SCNNode.rod(t.look == .pulito ? 0.013 : 0.016, 0.026, metal, 0, 0, -0.048); for n in [back, mass] { n.eulerAngles.x = .pi / 2; arm.addChildNode(n) }
        let yoke = SCNNode.rod(0.014, 0.016, metal, 0, 0, 0); yoke.eulerAngles.z = .pi / 2; arm.addChildNode(yoke)
        if t.look == .ghiera { let o = SCNNode(Mesh.lathe([(0.019, -0.004), (0.022, -0.004), (0.022, 0.004), (0.019, 0.004), (0.019, -0.004)], steel, sides: 40)); o.eulerAngles.x = .pi / 2; arm.addChildNode(o) }
        if t.look == .pulito { on(.rod(0.0012, 0.045, steel, 0, 0, 0), 0.020, high + 0.006, -0.012) }
        // Col disco sopra la puntina sta nei primi solchi, se no il braccio riposa al suo posto.
        var a = 0.06; if vinyl != nil { a = lead }
        arm.eulerAngles.y = Float(a); on(.rod(0.003, high - top, metal, 0, 0, 0), 0.014, top + (high - top) / 2 - 0.004, 0.085); on(.box(0.012, 0.006, 0.010, 0.002, metal, 0, 0, 0), 0.010, high - 0.008, 0.085)
        // Comandi, dove stanno davvero.
        let fx = -W / 2, fz = D / 2, y = top + 0.0005
        switch t.look {
        case .ghiera:
            at(Mesh.shell(0.036, 0.004, 0.036, 0.003, [], dark, dark), fx + 0.036, y, fz - 0.036); for i in 0..<2 { at(Mesh.shell(0.021, 0.003, 0.012, 0.0015, [], dark, dark), fx + 0.074 + Double(i) * 0.027, y, fz - 0.026) }
            at(Mesh.shell(0.026, 0.002, 0.118, 0.002, [], black, black), W / 2 - 0.036, y, fz - 0.105); at(Mesh.shell(0.022, 0.007, 0.013, 0.002, [], steel, steel), W / 2 - 0.036, y + 0.001, fz - 0.105)
            disc(0.020, 0.004, dark, fx + 0.034, y, -fz + 0.036); disc(0.011, 0.018, dark, fx + 0.034, y, fz - 0.082); let red = SCNMaterial(); red.lightingModel = .constant; red.diffuse.contents = UIColor(hex: 0xE0442E); disc(0.003, 0.0185, red, fx + 0.043, y, fz - 0.082, edge: 0.0004)
        case .classico: for i in 0..<3 { disc(0.0085, 0.005, steel, fx + 0.044 + Double(i) * 0.029, y, fz - 0.042) }
        case .vetro, .pulito: at(.box(0.016, 0.007, 0.008, 0.002, black, 0, 0, 0), fx + 0.045, top - 0.022, fz - 0.002)
        }
        return g
    }
    /// Puntini della ghiera stroboscopica.
    private static let dots: UIImage = { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 32, height: 64), format: f).image { x in UIColor(hex: 0x9C9EA1).setFill(); x.fill(CGRect(x: 0, y: 0, width: 32, height: 64)); UIColor(hex: 0xF1F1F0).setFill(); for (y, r) in [(22.0, 5.0), (34, 6), (46, 5)] { x.cgContext.fillEllipse(in: CGRect(x: 16 - r, y: y - r / 2, width: r * 2, height: r * 1.3)) } } }()
    // MARK: Mobili rack
    static func cabinet(_ f: Furniture) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, c = f.frame, w = f.w, d = f.d, h = f.h, hex = f.color ?? c.tint, iron = s.skin(0x1D1E21, 0.38, metal: 0.55), q = f.slots
        /// La vena segue il lato lungo del pezzo, e ogni pezzo è tagliato da un punto diverso della tavola.
        var cuts: Float = 0
        func timber(up: Bool) -> SCNMaterial {
            guard f.color == nil, c != .vetro else { return s.skin(hex, 0.4) }; guard let i = Dress.wood(String(format: "%06X", hex)) else { return s.skin(hex, 0.42) }
            let m = s.skin(0xFFFFFF, 0.42, map: i, zoom: 1.3); cuts += 1; let slide = SCNMatrix4MakeTranslation(cuts * 0.37, cuts * 0.61, 0), size = SCNMatrix4MakeScale(1.3, 1.3, 1); m.diffuse.contentsTransform = SCNMatrix4Mult(up ? SCNMatrix4Mult(SCNMatrix4MakeRotation(.pi / 2, 0, 0, 1), size) : size, slide); return m
        }
        let board = timber(up: false), upright = timber(up: true)
        /// Sotto un altro ripiano arriva meno luce.
        func dim(_ y: Double, _ a: Double) { let n = blob(a - 0.16, d - 0.12, 0.09, 0.26); n.position = SCNVector3(0, y + 0.0006, 0); n.renderingOrder = -1; g.addChildNode(n) }
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        func plank(_ x: Double, _ y: Double, _ a: Double, _ t: Double, _ m: SCNMaterial) { at(Mesh.shell(a, t, d, 0.003, [], m, m), x, y - t, 0) }
        switch c {
        case .classico, .torre, .doppio:
            let t = 0.024, p = 0.034; for y in Set(q.map(\.y)) { let low = y < h - 0.001; plank(0, y, w - (low ? p * 2 : 0), t, timber(up: false)); if low { dim(y, w - p * 2) } }
            for x in c == .doppio ? [-1.0, 0, 1] : [-1.0, 1] { for z in [-1.0, 1] { at(Mesh.shell(p, h - t, p, 0.004, [], upright, upright), x * (w / 2 - p / 2), 0, z * (d / 2 - p / 2)) } }
        case .basso, .largo:
            let t = 0.024, foot = max(0.04, q[0].y - t); plank(0, h, w, t, board); plank(0, foot + t, w, t, board); dim(foot + t, w - t * 2); for x in c == .largo ? [-1.0, 0, 1] : [-1.0, 1] { at(Mesh.shell(t, h - foot - 2 * t, d, 0.002, [], upright, upright), x * (w / 2 - t / 2), foot + t, 0) }
            for x in [-1.0, 1] { for z in [-1.0, 1] { at(.rod(0.011, foot, iron, 0, 0, 0), x * (w / 2 - 0.07), foot / 2, z * (d / 2 - 0.06)) } }
        case .vetro:
            let glass = s.skin(0x8FA9A0, 0.04), clear = SCNMaterial(); glass.transparency = 0.42; clear.lightingModel = .constant; _ = clear; let post = f.color == nil ? iron : board
            for y in q.map(\.y) { let n = Mesh.shell(w - 0.02, 0.008, d - 0.02, 0.004, [], glass, glass); n.renderingOrder = 2; at(n, 0, y - 0.008, 0) }
            for x in [-1.0, 1] { for z in [-1.0, 1] { at(.rod(0.014, h - 0.01, post, 0, 0, 0), x * (w / 2 - 0.028), (h - 0.01) / 2, z * (d / 2 - 0.028)); at(.rod(0.006, 0.02, post, 0, 0, 0, bottom: 0.018), x * (w / 2 - 0.028), 0.01, z * (d / 2 - 0.028)) } }
            for z in [-1.0, 1] { at(.box(w - 0.056, 0.012, 0.012, 0.003, post, 0, 0, 0), 0, 0.035, z * (d / 2 - 0.028)) }
        }
        return g
    }
    /// Un apparecchio, appoggiato con la base a zero.
    static func gear(_ q: Gear, _ p: Project, _ own: Bool, _ vinyl: Vinyl?, _ tone: Int? = nil) -> SCNNode? {
        switch q { case .vuoto: nil; case .giradischi: deck(p.turntable, p.deckHue, vinyl); case .ampli, .gemello: (own ? p.amp.model.map(amp) : nil) ?? hifi(.ampli, tone); case .vinili: { () -> SCNNode? in let o = small("fila_lp"); return o.childNodes.isEmpty ? Stock.piece("g_" + q.rawValue) : o }(); default: p.unit(q).map { unit($0, tone ?? $0.tones.first ?? 0) } ?? hifi(q, tone) }
    }

}

/// La vista del rack: davanti si trascinano gli apparecchi, dietro si seguono i cavi.
final class RackView: StageView {
    var onSwap: (Int, Int) -> Void = { _, _ in }, onSlot: (Int?) -> Void = { _ in }, onWire: (String) -> Void = { _ in }
    private var f: Furniture?, p: Project?, sig = "", nodes: [Int: SCNNode] = [:], cables = SCNNode(), wireSig = "", behind = false, framed = false, size = CGSize.zero, glow: SCNNode?, held: (n: Int, at: SCNVector3, dz: Double)?, aimed: Int?
    func show(_ f: Furniture, _ p: Project, back: Bool, wire: String?, slot: Int?, vinyl: Vinyl?, awake: Set<Gear>? = nil, patch q: Patch? = nil, help: Bool = false) {
        let s = "\(f.frame)\(f.w)\(f.d)\(f.h)\(f.color ?? 0)\(f.racks)\(f.toneKey)\(f.liveKey)\(p.turntable.id)\(p.deckHue ?? 0)\(p.unitKey)\(p.amp.model?.id ?? "")\(p.amp.model.map { Cotta.ready($0) } ?? true)\(p.twin)\(f.made ?? "")\(vinyl?.id.uuidString ?? "")\(vinyl?.cover == nil)\(Surf.night)", first = self.f == nil, resized = self.f.map { $0.w != f.w || $0.h != f.h } ?? true
        self.f = f; self.p = p; disc = vinyl
        if s != sig { sig = s; wireSig = ""; build(f, p, vinyl); if !first, framed, resized { frame(animated: true) } }
        let sat = patching == nil; patching = back ? q : nil; if patching == nil { focus = nil }
        if back != behind || sat != (patching == nil) { behind = back; if patching != nil { focus = self.first(f, p) }; if framed { frame(animated: true) } }
        let w = back ? "\(p.cords.map { $0.sorted { $0.key < $1.key }.map { $0.key + $0.value.rawValue }.joined() } ?? "") \(wire ?? "") \(sig) \(patching.map { $0.placed.map { "\($0.key)=\($0.value.gear)\($0.value.key)\($0.value.part)" }.sorted().joined() + "p\(help)" } ?? "")" : ""; if w != wireSig { wireSig = w; if let s = patching { patch(s, help) } else { cable(back, wire) } }
        let key = awake.map { sig + $0.map(\.rawValue).sorted().joined(separator: ",") } ?? ""; if key != awakeKey { awakeKey = key; self.awake = awake; lights(awake) }
        mark(back || awake != nil ? nil : slot); setNeedsDisplay()
    }
    private func build(_ f: Furniture, _ p: Project, _ vinyl: Vinyl?) {
        world.childNodes.forEach { $0.removeFromParentNode() }; nodes = [:]; lastLit = [:]; Gloss.current = .studio; world.addChildNode(f.made.flatMap(Cotta.piece) ?? (f.frame == .classico ? Objects3D.furniture(f) : Objects3D.cabinet(f))); let s = f.slots
        // Chi non ci sta si vede trasparente: è il posto che manca, non un ampli che buca il ripiano.
        let bad = Set(p.rackNotes(f).filter { $0.bad }.map { $0.id })
        for (n, q) in f.racks.enumerated() where s.indices.contains(n) {
            guard let g = Objects3D.gear(q, p, true, vinyl, p.tone(q, in: f)) else { continue }; let o = SCNNode(); o.name = "posto \(n)"; o.addChildNode(g); if let m = q.media { g.name = "raccolta " + m.rawValue }; if !p.isOn(q) { Objects3D.sleep(g, deck: q == .giradischi) }; let b = p.bulk(q), z = q.power ? max(-0.02, min(0, (f.d - b.d) / 2 - 0.01)) : 0; let ahead = p.forward(q, in: f), dim = Objects3D.blob(b.w, b.d, 0.03, 0.4); dim.position = SCNVector3(0, 0.0012, 0); dim.castsShadow = false; o.addChildNode(dim); if let r = Objects3D.rear(q, p) { o.addChildNode(r) }; o.position = SCNVector3(s[n].x, s[n].y, z + ahead); if bad.contains(n) { o.opacity = 0.45 }; world.addChildNode(o); nodes[n] = o
        }
        world.addChildNode(cables); let R = max(f.w, f.h + 0.2) * 0.85; aimSun(SIMD3(0, f.h / 2, 0), R)
    }
    private func spot(_ e: Wire.End, _ key: String) -> SIMD3<Double>? {
        guard case .gear(let q) = e, let f, let p, let n = f.racks.firstIndex(of: q),
              let o = nodes[n], let jack = p.jack(q, key), jack.live else { return nil }
        let custom = q.power && (p.amp.model?.mine != nil || p.amp.model?.full == Project.classic)
        let depth = custom ? 0.006 : 0.005 + jack.seatDepth
        let v = o.convertPosition(SCNVector3(jack.at.x, jack.at.y, -p.bulk(q).d / 2 - depth), to: world)
        return SIMD3(Double(v.x), Double(v.y), Double(v.z))
    }
    private func cable(_ on: Bool, _ pick: String?) {
        cables.childNodes.forEach { $0.removeFromParentNode() }; guard on, let f, let p else { return }; Gloss.current = .studio; let L = f.w / 2 + 0.24, z = -f.d / 2 - 0.10, homes = p.wired(f)
        for (lane, w) in p.wires.enumerated() {
            let sourceKey = w.kind == .massa ? "gnd" : w.kind == .corrente ? "ac" : w.kind == .digitale ? "dig" : w.id == "sub" ? "sub" : w.kind == .casse ? w.id : "out", h = homes[Spinotto(wire: w.id, part: w.parts[0]).id], ka = h.flatMap { w.from == .gear($0.gear) ? $0.key : nil } ?? sourceKey, kb = h.flatMap { w.to == .gear($0.gear) ? $0.key : nil } ?? (w.kind == .massa ? "gnd" : w.kind == .corrente ? "ac" : w.kind == .digitale ? "dig" : w.id)
            // Se l'altro capo sta fuori dal mobile, il cavo scende a terra e va di lato.
            let away: SIMD3<Double> = switch w.to { case .speaker(0): SIMD3(-L, 0.006, z); case .speaker: SIMD3(L, 0.006, z); case .sub: SIMD3(L, 0.006, z + 0.08); default: SIMD3(-L, 0.006, z + 0.05) }
            guard let a = spot(w.from, ka) ?? spot(w.to, kb) else { continue }; let b = spot(w.from, ka) == nil ? nil : spot(w.to, kb)
            func arms(_ e: Wire.End, _ k: String) -> [SIMD2<Double>]? { guard case .gear(let q) = e, let j = p.jack(q, k) else { return nil }; return w.parts.map { part in j.shift(part == .solo && k == "out" ? .bianco : part) } }; let swap = spot(w.from, ka) == nil
            cables.addChildNode(Objects3D.wire(w, a, b ?? away, p.cord(w), at: swap ? arms(w.to, kb) : arms(w.from, ka), to: arms(w.to, kb), on: w.id == pick, faint: pick != nil && w.id != pick, floor: b == nil, lane: lane, rearLimit: -f.d / 2 - 0.02))
        }
    }
    // Il gesto: lo fai tu col dito. Il disco si trascina sul piatto e la puntina si porta dove vuoi; il CD va nel cassettino, che poi si spinge; la cassetta entra nella piastra.
    /// 0 aspetta il disco, 1 aspetta la puntina o il cassettino, 2 suona.
    var onStep: (Int) -> Void = { _ in }
    private var riting: Media?, turnNo = 0, step = 0, piece: SCNNode?, home = SCNVector3Zero, tray: SCNNode?, ring: SCNNode?, arm: SCNNode?, armY: Float = 0, gripped = false, slip = SIMD2<Double>(0, 0), finished: () -> Void = {}
    private var busta: SCNNode?, start = SCNVector3Zero, door: SCNNode?, disc: Vinyl?
    private var kind = Rite.metti, dust: SCNNode?, wiped = 0.0, lastAt: SCNVector3?
    func rite(_ m: Media?, _ k: Rite = .metti, _ done: @escaping () -> Void) {
        guard m != riting else { return }; riting = m; kind = k; dust = nil; wiped = 0; lastAt = nil; turnNo += 1; movingMedia = false; step = 0; busta?.removeFromParentNode(); busta = nil; door = nil; if m == nil { Rumori.shared.loop("solco", 0); Rumori.shared.loop("nastro", 0) }; gripped = false; piece = nil; tray = nil; arm = nil; ring?.removeFromParentNode(); ring = nil; finished = done; rendersContinuously = m != nil; isPlaying = m != nil; if framed { frame(animated: true) }; if let m { ready(m) }
    }
    private func after(_ t: Double, _ f: @escaping () -> Void) { let mine = turnNo; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in if self?.turnNo == mine { f() } } }
    private func soft(_ a: SCNAction) -> SCNAction { a.timingMode = .easeInEaseOut; return a }
    private func aim(_ m: Media) -> Bool {
        guard let f, let n = f.racks.firstIndex(of: m.player), f.slots.indices.contains(n), let p else { return false }; let s = f.slots[n], b = p.bulk(m.player); limits = 0.4...14
        // Finché il pezzo è nella sua custodia si guarda da più lontano: si vedono tutti e due.
        if step == 0, kind == .metti { go(az: 2 * .pi * (az / (2 * .pi)).rounded() + (m == .vinile ? 0.34 : 0.26), el: m == .vinile ? 0.80 : m == .cd ? 0.66 : 0.24, dist: fit(b.w * (m == .vinile ? 1.32 : 0.98)), target: SIMD3(s.x + (m == .cassetta ? 0.02 : 0), s.y + b.h * 0.5, b.d / 2 + (m == .vinile ? 0.05 : 0.06)), animated: true); return true }
        go(az: 2 * .pi * (az / (2 * .pi)).rounded() + (m == .vinile ? 0.3 : 0.24), el: m == .vinile ? 0.75 : m == .cd ? 0.55 : 0.26, dist: fit(b.w * (m == .vinile ? 0.84 : 0.7)), target: SIMD3(s.x, s.y + b.h * 0.5, b.d / 2 - (m == .vinile ? 0.06 : 0)), animated: true); return true
    }
    /// Mette il pezzo davanti all'apparecchio, pronto da prendere.
    private func ready(_ m: Media) {
        guard let f, let p, let n = f.racks.firstIndex(of: m.player), let o = nodes[n] else { after(0.1) { [weak self] in self?.finished() }; return }
        func wait(_ d: SCNNode, _ at: SCNVector3, _ box: SCNNode? = nil, late: Double = 0.5) { movingMedia = true
            let readyAt = max(late + 0.4, m == .cassetta ? 1.25 : m == .cd ? 1.3 : 0)
            after(readyAt) { [weak self] in if self?.step == 0 { self?.movingMedia = false } }
            home = d.position; start = at; piece = d; d.removeAllActions(); d.opacity = 0; d.position = at; d.runAction(.sequence([.wait(duration: late), .fadeIn(duration: 0.4)])); guard let box, let q = d.parent else { return }; busta = box; box.opacity = 0; q.addChildNode(box); box.runAction(.sequence([.wait(duration: late), .fadeIn(duration: 0.4)])) }
        func halo(_ w: Double, _ h: Double, _ r: Double, _ at: SCNVector3, up: Bool = false) { let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); let g = SCNNode(Mesh.tube(Mesh.outline(w, h, r), 0.0018, c, sides: 8)); g.position = at; if up { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.opacity = 0; g.runAction(.sequence([.wait(duration: 0.8), .repeatForever(.sequence([.fadeOpacity(to: 1, duration: 0.8), .fadeOpacity(to: 0.25, duration: 0.8)]))])); o.addChildNode(g); ring = g }
        switch m {
        case .vinile:
            guard let d = o.childNode(withName: "disco", recursively: true), let a = o.childNode(withName: "braccio", recursively: true) else { after(0.1) { [weak self] in self?.finished() }; return }
            o.enumerateChildNodes { n, _ in if n.name == "piatto" { n.removeAllActions(); n.eulerAngles.y = 0 } }; a.removeAllActions(); a.eulerAngles.y = 0.06; arm = a; armY = a.position.y; let c = o.convertPosition(d.position, from: d.parent)
            if kind == .gira { home = d.position; piece = d; onStep(0); halo(0.31, 0.31, 0.155, SCNVector3(c.x, c.y + 0.004, c.z)); if CommandLine.arguments.contains("auto") { after(2) { [weak self] in self?.settle() }; after(4.8) { [weak self] in self?.second() } }; return }
            if kind == .pulisci {
                let m = SCNMaterial(), l = SCNPlane(width: 0.296, height: 0.296); m.lightingModel = .constant; m.diffuse.contents = Objects3D.dirt; m.blendMode = .alpha; m.writesToDepthBuffer = false; l.cornerRadius = 0.148; l.cornerSegmentCount = 32; l.materials = [m]; let u = SCNNode(l, 0, 0.0024, 0); u.eulerAngles.x = -.pi / 2; u.castsShadow = false; d.addChildNode(u); dust = u; spin("piatto", 60 / 33.333)
                Gloss.current = .studio; let b = Objects3D.small("spazzola"); b.eulerAngles.y = .pi / 2; o.addChildNode(b); b.position = SCNVector3(c.x, c.y + 0.004, c.z); wait(b, SCNVector3(c.x + 0.02, c.y + 0.012, c.z + 0.2)); onStep(0); if CommandLine.arguments.contains("auto") { after(1.4) { [weak self] in b.runAction(.move(to: SCNVector3(c.x + 0.05, c.y + 0.005, c.z + 0.03), duration: 0.5)); self?.dust?.opacity = 0.5 } }; return
            }
            Gloss.current = .studio; let at = SCNVector3(d.position.x, d.position.y + 0.055, d.position.z + 0.300), j = disc.map(Objects3D.jacket); j?.position = SCNVector3(at.x, at.y + 0.0009, at.z + 0.050); wait(d, at, j); halo(0.31, 0.31, 0.155, SCNVector3(c.x, c.y + 0.004, c.z))
        case .cassetta:
            guard let d = o.childNode(withName: "cassetta", recursively: true) else { after(0.1) { [weak self] in self?.finished() }; return }; Gloss.current = .studio; let b = p.bulk(.cassette), c = d.position, at = SCNVector3(c.x + Float(b.w * 0.46), c.y - 0.012, c.z + 0.085), box = Objects3D.tapeCase(); box.position = SCNVector3(at.x, at.y, at.z - 0.004); wait(d, at, box); halo(0.124, 0.086, 0.006, SCNVector3(c.x, c.y, c.z + 0.011), up: true)
            door = o.childNode(withName: "sportello", recursively: true); door?.removeAllActions(); door?.eulerAngles.x = 0; door?.runAction(.sequence([.wait(duration: 0.7), soft(.rotateTo(x: 0.72, y: 0, z: 0, duration: 0.55))])); after(0.7) { Rumori.shared.click() }
        case .cd:
            // Il cassettino sta dentro l'apparecchio e si vede solo quando esce.
            let b = p.bulk(.cd), s = Gloss.studio, t = Objects3D.small("cassetto"), F = b.d / 2, slot = p.unit(.cd) == nil ? 0.55 : 0.76; t.position = SCNVector3(0, b.h * slot, F - 0.082); t.addChildNode(.box(0.142, 0.016, 0.004, 0.001, s.skin(0x2A2B2F, 0.35), 0, 0.002, 0.073)); o.addChildNode(t); tray = t; t.runAction(.sequence([.wait(duration: 0.5), soft(.move(to: SCNVector3(0, b.h * slot, F + 0.055), duration: 0.8))]))
            Gloss.current = .studio; let d = Objects3D.compact(disc), at = SCNVector3(0.015, 0.040, 0.165), j = Objects3D.jewel(disc); d.position = SCNVector3(0, 0.0032, 0); t.addChildNode(d); j.position = SCNVector3(at.x, at.y - 0.0049, at.z); wait(d, at, j, late: 1.2); halo(0.124, 0.124, 0.062, SCNVector3(0, b.h * slot + 0.008, F + 0.055))
        }
        onStep(0); if CommandLine.arguments.contains("auto") { after(2) { [weak self] in self?.settle() }; after(4.2) { [weak self] in self?.second() } }
    }
    /// Il punto sotto il dito, sul piano dove si muove il pezzo.
    private func under(_ q: CGPoint, _ at: SCNVector3, upright: Bool) -> SCNVector3? {
        let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = upright ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((upright ? at.z : at.y) - (upright ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k)
    }
    private var tip: SCNVector3? { arm?.childNode(withName: "punta", recursively: true)?.worldPosition }
    private var movingMedia = false
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func touching(_ q: CGPoint) -> Bool {
        guard !movingMedia, let m = riting else { return false }
        // Sul pezzo, o poco lontano: il dito copre quello che prende.
        func on(_ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
        if step == 0, kind == .gira, let d = piece { return on(d) || far(q, d.worldPosition) < 80 }
        if step == 0, let d = piece { return on(d) || far(q, m == .cassetta ? d.convertPosition(middle(d), to: nil) : d.worldPosition) < 60 }
        if step == 1, m == .vinile, let a = arm, let t = tip { return on(a) || far(q, t) < 70 }; if step == 1, m == .cd, let t = tray { return on(t) || far(q, t.worldPosition) < 80 }; if step == 1, m == .cassetta, let t = door { return on(t) || far(q, t.convertPosition(SCNVector3(0, 0.04, 0), to: nil)) < 90 }; return false
    }
    /// Il centro della cassetta: i suoi pezzi hanno le misure dell'apparecchio.
    private func middle(_ d: SCNNode) -> SCNVector3 { let b = d.boundingBox; return SCNVector3((b.min.x + b.max.x) / 2, (b.min.y + b.max.y) / 2, (b.min.z + b.max.z) / 2) }
    private func liftPlaying(_ q: CGPoint) -> Bool {
        guard step == 2, riting == .vinile, let arm, let tip, far(q, tip) < 70,
              let platter = piece?.parent, platter.action(forKey: "giro") != nil else { return false }
        turnNo += 1
        Rumori.shared.loop("solco", 0)
        arm.runAction(.sequence([soft(.rotateBy(x: -0.04, y: 0, z: 0, duration: 0.24)),
                                 soft(.rotateTo(x: -0.04, y: 0.06, z: 0, duration: 0.78)),
                                 soft(.rotateTo(x: 0, y: 0.06, z: 0, duration: 0.26))]))
        platter.removeAction(forKey: "giro")
        let brake = SCNAction.rotateBy(x: 0, y: -2.44, z: 0, duration: 1.4)
        brake.timingMode = .easeOut
        platter.runAction(brake)
        after(1.45) { [weak self] in self?.finished() }
        return true
    }
    private func grip(_ q: CGPoint) -> Bool {
        if liftPlaying(q) { return false }
        guard !gripped, touching(q), let m = riting else { return false }; if kind == .gira, step == 0 { settle(); return false }; if m == .cassetta, step == 1 { clap(); return false }; gripped = true; lastAt = nil; UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if step == 0, let d = piece { d.removeAllActions(); d.opacity = 1; if let w = under(q, d.worldPosition, upright: m == .cassetta) { let c = d.worldPosition; slip = SIMD2(Double(c.x - w.x), m == .cassetta ? Double(c.y - w.y) : Double(c.z - w.z)) } }
        else if m == .vinile { arm?.removeAllActions(); arm?.runAction(soft(.rotateBy(x: -0.04, y: 0, z: 0, duration: 0.2))) } else { tray?.removeAllActions(); if let t = tray, let w = under(q, t.worldPosition, upright: false) { slip = SIMD2(0, Double(t.worldPosition.z - w.z)) } }
        return true
    }
    private func pull(_ q: CGPoint) {
        guard gripped, let m = riting else { return }; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit(); setNeedsDisplay() }
        if step == 0, let d = piece, let w = under(q, d.worldPosition, upright: m == .cassetta) { var c = d.worldPosition; c.x = w.x + Float(slip.x); if m == .cassetta { c.y = w.y + Float(slip.y) } else { c.z = w.z + Float(slip.y) }; c = hold(d, c, m); d.position = d.parent?.convertPosition(c, from: nil) ?? c; if kind == .pulisci { wipe(c) } }
        else if step == 1, m == .vinile, let a = arm, let k = a.parent, let w = under(q, a.worldPosition, upright: false) { let l = k.convertPosition(w, from: nil); a.eulerAngles.y = Float(max(Objects3D.lead - 0.3, min(0.06, atan2(Double(l.x), Double(l.z))))) }
        else if step == 1, m == .cd, let t = tray, let p, let w = under(q, t.worldPosition, upright: false) { let F = p.bulk(.cd).d / 2; t.position.z = Float(max(F - 0.082, min(F + 0.055, Double(w.z) + slip.y - Double(t.parent?.worldPosition.z ?? 0)))) }
    }
    /// Il disco esce dritto dalla busta: finché è dentro va solo avanti e indietro. Fuori, è libero e la custodia se ne va.
    private func hold(_ d: SCNNode, _ c: SCNVector3, _ m: Media) -> SCNVector3 {
        guard busta != nil, let q = d.parent else { return c }; let s = q.convertPosition(start, to: nil); var c = c
        if m == .vinile { let out = Double(s.z - c.z); c.z = min(c.z, s.z); if out < 0.20 { c.x = s.x } else if out < 0.27 { c.x = s.x + (c.x - s.x) * Float((out - 0.20) / 0.07) }; if out > 0.27 { away() } }
        else if hypot(Double(c.x - s.x), m == .cassetta ? Double(c.y - s.y) : Double(c.z - s.z)) > 0.07 { away() }; return c
    }
    /// La custodia vuota si sposta di lato.
    private func away() {
        guard let b = busta else { return }; busta = nil; UIImpactFeedbackGenerator(style: .light).impactOccurred(); let m = riting, go: SCNVector3 = m == .cassetta ? SCNVector3(0.16, -0.03, 0.02) : SCNVector3(0.10, -0.05, 0.26); b.runAction(.sequence([.group([soft(.moveBy(x: CGFloat(go.x), y: CGFloat(go.y), z: CGFloat(go.z), duration: 0.6)), .sequence([.wait(duration: 0.2), .fadeOut(duration: 0.4)])]), .removeFromParentNode()]))
    }
    /// Lo sportello della piastra si chiude con uno scatto, e il nastro parte.
    private func clap() {
        guard !movingMedia, step == 1, let t = door else { return }; step = 2; ring?.removeFromParentNode(); ring = nil; onStep(2); t.removeAllActions(); let a = SCNAction.rotateTo(x: 0, y: 0, z: 0, duration: 0.28); a.timingMode = .easeIn; t.runAction(a); thud(0.26); after(0.26) { Rumori.shared.click() }; after(0.9) { [weak self] in self?.spin("bobina", 3.4); Rumori.shared.loop("nastro", 0.6) }; after(3.2) { [weak self] in self?.finished() }
    }
    private func leave() {
        guard gripped, let m = riting else { return }; gripped = false; if kind == .pulisci { return }
        if step == 0, let d = piece { let x = Double(d.position.x - home.x), y = m == .cassetta ? Double(d.position.y - home.y) : Double(d.position.z - home.z); if hypot(x, y) < (m == .vinile ? 0.09 : 0.045) { settle() } }
        else if m == .vinile, let a = arm { if Double(a.eulerAngles.y) < Objects3D.lead + 0.05 { sink() } else { a.runAction(.group([soft(.rotateTo(x: 0, y: 0.06, z: 0, duration: 0.5)), .move(to: SCNVector3(0, armY, 0), duration: 0.5)])) } }
        else if let t = tray, let p { if Double(t.position.z) < p.bulk(.cd).d / 2 + 0.02 { shut() } else { t.runAction(soft(.move(to: SCNVector3(0, t.position.y, Float(p.bulk(.cd).d / 2 + 0.055)), duration: 0.3))) } }
    }
    private func spin(_ name: String, _ t: Double) { guard let f, let m = riting, let n = f.racks.firstIndex(of: m.player), let o = nodes[n] else { return }; o.enumerateChildNodes { n, _ in if n.name == name { n.removeAllActions(); n.runAction(Objects3D.transport(period: t), forKey: "giro") } } }
    private func thud(_ t: Double) { after(t) { UIImpactFeedbackGenerator(style: .soft).impactOccurred() } }
    /// La polvere se ne va passando la spazzola sul disco che gira: conta la strada fatta.
    private func wipe(_ c: SCNVector3) {
        guard step == 0, let u = dust else { return }; let w = u.worldPosition; guard hypot(Double(c.x - w.x), Double(c.z - w.z)) < 0.17 else { lastAt = nil; return }; if let l = lastAt { wiped += min(0.05, hypot(Double(c.x - l.x), Double(c.z - l.z))) }; lastAt = c; u.opacity = CGFloat(max(0, 1 - wiped / 0.9))
        if wiped >= 0.9 { step = 2; ring?.removeFromParentNode(); ring = nil; UINotificationFeedbackGenerator().notificationOccurred(.success); onStep(2); after(1.4) { [weak self] in self?.finished() } }
    }
    /// Il disco si alza, si gira e torna giù.
    private func turnOver() {
        guard let d = piece else { return }; let q = home; movingMedia = true; step = 1; ring?.removeFromParentNode(); ring = nil; d.removeAllActions(); d.runAction(.sequence([soft(.move(to: SCNVector3(q.x, q.y + 0.19, q.z), duration: 0.5)), soft(.rotateBy(x: .pi, y: 0, z: 0, duration: 0.7)), soft(.move(to: SCNVector3(q.x, q.y + 0.0018, q.z), duration: 0.5))])); thud(1.7); after(1.7) { [weak self] in self?.movingMedia = false; self?.onStep(1) }
    }
    /// Il pezzo va al suo posto.
    private func settle() {
        guard !movingMedia else { return }
        if step == 0, kind == .gira { turnOver(); return }; if kind == .pulisci { if let c = piece?.worldPosition { lastAt = nil; wiped += 0.23; wipe(dust?.worldPosition ?? c) }; return }
        guard step == 0, let m = riting, let d = piece else { return }; step = 1
        let inSleeve = m == .vinile && busta != nil
        if !inSleeve { away() }
         ring?.removeFromParentNode(); ring = nil; if framed { frame(animated: true) }; d.removeAllActions(); d.opacity = 1; let over = m == .cassetta ? SCNVector3(home.x, home.y, home.z + 0.045) : SCNVector3(home.x, home.y + 0.03, home.z)
        movingMedia = true
        var actions: [SCNAction] = []
        if inSleeve {
            let extended = SCNVector3(start.x, start.y, start.z - 0.277)
            let duration = max(0.12, Double(abs(d.position.z - extended.z)) / 0.39)
            actions.append(soft(.move(to: extended, duration: duration)))
            after(duration) { [weak self] in self?.away() }
        }
        let travel = inSleeve ? 0.35 : max(0.25, min(0.9,hypot(Double(d.position.x - over.x), Double(d.position.z - over.z)) / 0.36))
        actions.append(soft(.move(to: over, duration: travel)))
        actions.append(soft(.move(to: home, duration: 0.45)))
        let duration = actions.reduce(0.0) { $0 + $1.duration }
        d.runAction(.sequence(actions))
        after(duration) { [weak self] in
            self?.movingMedia = false
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            Rumori.shared.click()
            self?.onStep(1)
        }
    }
    private func second() {
        guard !movingMedia, step == 1, let m = riting else { return }
        if m == .cd { shut() }
        else if m == .cassetta { clap() }
        else if let a = arm {
            movingMedia = true
            a.runAction(.sequence([
                soft(.rotateTo(x: -0.04, y: 0.06, z: 0, duration: 0.3)),
                soft(.rotateTo(x: -0.04, y: Objects3D.lead, z: 0, duration: 1.1))
            ]))
            after(1.42) { [weak self] in self?.sink() }
        }
    }
    private func sink() {
        guard let arm, step == 1 else { return }
        step = 2
        movingMedia = true
        arm.removeAllActions()
        let angle = max(Objects3D.lead - 0.24, min(Objects3D.lead, Double(arm.eulerAngles.y)))
        arm.runAction(.sequence([
            soft(.rotateTo(x: -0.04, y: angle, z: 0, duration: 0.18)),
            soft(.rotateTo(x: 0, y: angle, z: 0, duration: 0.72))
        ])) { [weak self, weak arm] in
            DispatchQueue.main.async { [weak self, weak arm] in
                guard let self, let arm, self.arm === arm, self.step == 2 else { return }
                self.spin("piatto", 60 / 33.333)
                self.onStep(2)
                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                Rumori.shared.click()
                Rumori.shared.loop("solco", 0.7)
                self.after(1.8) { [weak self] in self?.finished() }
            }
        }
    }
    private func shut() { guard !movingMedia, step == 1, let t = tray, let p else { return }; step = 2; onStep(2); t.removeAllActions(); t.runAction(soft(.move(to: SCNVector3(0, t.position.y, Float(p.bulk(.cd).d / 2 - 0.082)), duration: 0.6))); thud(0.6)
        after(0.62) { [weak self] in
            guard let self, self.riting == .cd, self.step == 2 else { return }
            self.piece?.runAction(Objects3D.transport(period: 0.28),forKey: "giro")
        }
         after(1.8) { [weak self] in self?.finished() } }
    // MARK: Accendere
    var onWake: (Gear) -> Void = { _ in }
    private var awake: Set<Gear>?, awakeKey = "", lastLit: [Int: Bool] = [:]
    /// Spento: schermi neri e lucina rossa. Acceso: tutto s'illumina e il piatto gira.
    private func lights(_ on: Set<Gear>?) {
        guard let f, let p else { return }
        for (n, o) in nodes { let q = f.racks[n]; guard q.wakes != nil else { continue }; let lit = on?.contains(q) ?? p.isOn(q), same = lastLit[n] == lit && on != nil, slow = on != nil && q.power && p.amp.model?.kind == .valvole // le valvole si scaldano piano
            if same { continue }; lastLit[n] = on == nil ? nil : lit
            o.enumerateChildNodes { c, _ in
                if let u = c as? Objects3D.Lume { u.isHidden = !lit; return }
                if c.name == "piatto" {
                    // Il motore parte piano e, quando spegni, il piatto si ferma per inerzia.
                    let ran = c.action(forKey: "giro") != nil; c.removeAllActions(); if on != nil, lit, c.childNode(withName: "disco", recursively: true) != nil, self.riting == nil { let a = SCNAction.rotateBy(x: 0, y: -1.6, z: 0, duration: 1.1); a.timingMode = .easeIn; c.runAction(.sequence([a, .repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: 60 / 33.333))]), forKey: "giro") } else if ran { let a = SCNAction.rotateBy(x: 0, y: -2.6, z: 0, duration: 1.9); a.timingMode = .easeOut; c.runAction(a) }; return
                }
                guard Objects3D.bright(c, deck: q == .giradischi) else { return }; c.removeAllActions(); guard on != nil else { c.opacity = lit ? 1 : 0.03; return }
                // Scatta il relè, la spia arriva un attimo dopo; gli strumenti e i filamenti si scaldano.
                guard lit else { c.runAction(.fadeOpacity(to: 0.03, duration: slow ? 1.6 : 0.35)); return }; guard c.opacity < 0.9 else { return }
                c.runAction(slow ? .sequence([.wait(duration: 0.3), .fadeOpacity(to: 0.3, duration: 1.6), .fadeOpacity(to: 1, duration: 3.6)]) : .sequence([.wait(duration: 0.28), .fadeOpacity(to: 0.75, duration: 0.05), .fadeOpacity(to: 0.35, duration: 0.07), .fadeOpacity(to: 1, duration: 0.35)]))
            }
        }
        let run = riting != nil || on != nil; rendersContinuously = run; isPlaying = run
    }

    // MARK: Attaccare i cavi
    /// Uno spinotto è finito in una presa, o è rimasto in mano; oppure non entra, e si dice perché.
    var onPlug: (Spinotto, Foro?, String?) -> Void = { _, _, _ in }
    private var patching: Patch?, helping = false, focus: Gear?, hand: (tip: Spinotto, at: SIMD3<Double>, over: Foro?)?, spine: [String: SCNNode] = [:], free: [String: SIMD3<Double>] = [:], halo: SCNNode?
    /// I capi ancora da attaccare: un cavo per volta, tutti se è la sfida.
    private func pending(_ s: Patch) -> [Spinotto] {
        guard let f, let p else { return [] }; let l = p.tips(f).filter { s.placed[$0.id] == nil }; guard !s.game, let w = l.first?.wire else { return l }; return l.filter { $0.wire == w }
    }
    /// Da quale apparecchio si comincia: dove va il primo cavo, o quello che comanda tutti.
    private func first(_ f: Furniture, _ p: Project) -> Gear? {
        if let s = patching, !s.game, let t = pending(s).first, let h = p.wired(f)[t.id] { return h.gear }; return [Gear.ampli, .pre, .finale].first { f.racks.contains($0) } ?? f.racks.first { !$0.mute }
    }
    private func closeUp() -> Bool {
        guard behind, patching != nil, let f, let p, let q = focus, let n = f.racks.firstIndex(of: q), f.slots.indices.contains(n) else { return false }; let s = f.slots[n], b = p.bulk(q); limits = 0.4...14; maxEl = 1.2; let to = Double.pi - 0.1
        go(az: to + 2 * .pi * ((az - to) / (2 * .pi)).rounded(), el: 0.12, dist: fit(max(0.12, b.w * 0.54)), target: SIMD3(s.x, max(0.09, s.y + b.h * 0.5 - 0.02), -f.d / 2), animated: true); return true
    }
    private func spotOf(_ h: Foro) -> SIMD3<Double>? {
        guard let center = spot(.gear(h.gear), h.key), let jack = p?.jack(h.gear, h.key),
              let tip = jack.tips.first(where: { $0.part == h.part }) else { return nil }
        return center + SIMD3(tip.by.x, tip.by.y, 0)
    }
    private func ring(_ at: SIMD3<Double>, _ r: Double) -> SCNNode { let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); let g = SCNNode(Mesh.tube(Mesh.outline(r * 2, r * 2, r), 0.0009, c, sides: 8)); g.position = SCNVector3(at.x, at.y, at.z - 0.004); g.eulerAngles.x = .pi / 2; g.castsShadow = false; return g }
    private func patch(_ s: Patch, _ help: Bool) {
        cables.childNodes.forEach { $0.removeFromParentNode() }; spine = [:]; free = [:]; halo = nil; hand = nil; helping = help; guard let f, let p else { return }; Gloss.current = .studio; let l = pending(s), homes = p.wired(f)
        if !s.game, let t = l.first, let h = homes[t.id], h.gear != focus, !p.wires.contains(where: { $0.id == t.wire && s.placed[$0.id + "." + $0.parts[0].rawValue] != nil }) { focus = h.gear; if framed { frame(animated: true) } }
        for t in p.tips(f) { if let h = s.placed[t.id], let at = spotOf(h) { hang(t, at) } }
        // Quelli da attaccare aspettano sotto l'apparecchio, uno accanto all'altro.
        let n = focus.flatMap { f.racks.firstIndex(of: $0) } ?? 0, c = f.slots.indices.contains(n) ? f.slots[n] : Slot(x: 0, y: 0.3, free: 1, w: 0.5), y = max(0.03, c.y + (focus.map { p.bulk($0).h * 0.5 } ?? 0.05) - 0.085)
        for (i, t) in l.enumerated() { let at = SIMD3(c.x - (Double(i) - Double(l.count - 1) / 2) * 0.05, y, -f.d / 2 - 0.15); free[t.id] = at; hang(t, at); if help, let h = homes[t.id], let to = spotOf(h) { let g = ring(to, 0.0105); g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))); cables.addChildNode(g) } }
    }
    /// Disegna uno spinotto col suo filo, che va all'altro apparecchio o scende a terra.
    private func hang(_ t: Spinotto, _ at: SIMD3<Double>) {
        guard let f, let p, let w = p.wires.first(where: { $0.id == t.wire }), let g = p.goal(w, f) else { return }; spine[t.id]?.removeFromParentNode(); Gloss.current = .studio
        let L = f.w / 2 + 0.24, z = -f.d / 2 - 0.10, other = g.end ? w.from : w.to, key = w.kind == .massa ? "gnd" : w.kind == .corrente ? "ac" : w.kind == .digitale ? "dig" : g.end ? "out" : w.id
        let away: SIMD3<Double> = switch other { case .speaker(0): SIMD3(-L, 0.006, z); case .speaker: SIMD3(L, 0.006, z); case .sub: SIMD3(L, 0.006, z + 0.08); default: SIMD3(-L, 0.006, z + 0.05) }
        let d: SIMD2<Double> = if case .gear(let q) = other { p.jack(q, key)?.shift(t.part) ?? SIMD2(0, 0) } else { Socket.shift(t.part) }
        let end = spot(other, key).map { $0 + SIMD3(d.x, d.y, 0) }, n = Objects3D.wire(w, at, end ?? away + SIMD3(0, 0, d.x + d.y), p.cord(w), on: false, faint: false, floor: end == nil, only: t.part, lane: p.wires.firstIndex(where: { $0.id == t.wire }) ?? 0, rearLimit: -f.d / 2 - 0.02); spine[t.id] = n; cables.addChildNode(n)
    }
    private func plugGrab(_ q: CGPoint) -> Bool {
        if hand != nil { return true }; guard let s = patching, let f, let p else { return false }; var best: (Spinotto, SIMD3<Double>, Double)?
        for t in p.tips(f) { let hung = free[t.id]; guard let at = hung ?? s.placed[t.id].flatMap(spotOf) else { continue }; let r = far(q, SCNVector3(at.x, at.y, at.z - 0.015)) / (hung == nil ? 1 : 2); if r < best?.2 ?? 32 { best = (t, at, r) } }
        guard let b = best else { return false }; hand = (b.0, b.1, s.placed[b.0.id]); UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    /// La presa più vicina a un punto dello schermo. `fit`: solo quelle dove lo spinotto entra.
    private func nearHole(_ q: CGPoint, _ t: Spinotto, fit: Bool) -> Foro? {
        guard let f, let p else { return nil }; var best: (Foro, Double)?; for h in p.holes(f) where p.fits(t, h) == fit { if let a = spotOf(h) { let r = far(q, SCNVector3(a.x, a.y, a.z)); if r < best?.1 ?? 26 { best = (h, r) } } }; return best?.0
    }
    private func plugPull(_ q: CGPoint) {
        // Lo spinotto sta sopra il dito, se no il dito lo copre.
        guard let l = hand, let f else { return }; let u = CGPoint(x: q.x, y: q.y - 44); guard let w = under(u, SCNVector3(0, 0, -f.d / 2 - 0.06), upright: true) else { return }; let h = nearHole(u, l.tip, fit: true)
        if h != l.over { halo?.removeFromParentNode(); halo = nil; if let h, let a = spotOf(h) { let g = ring(a, 0.0105); cables.addChildNode(g); halo = g; UISelectionFeedbackGenerator().selectionChanged() } }
        let at = h.flatMap(spotOf).map { $0 + SIMD3(0, 0, -0.016) } ?? SIMD3(Double(w.x), max(0.02, Double(w.y)), -f.d / 2 - 0.06); hand = (l.tip, at, h); lastPull = u; hang(l.tip, at); setNeedsDisplay()
    }
    private var lastPull: CGPoint?
    private func plugDrop() {
        guard let l = hand else { return }; let u = lastPull; hand = nil; lastPull = nil; guard let u else { return }
        if let h = l.over { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); onPlug(l.tip, h, nil) }
        else if let h = nearHole(u, l.tip, fit: false) { UINotificationFeedbackGenerator().notificationOccurred(.warning); onPlug(l.tip, nil, L("Non entra: quella è la presa \(p.map { Objects3D.jackName(h, $0) } ?? "").")) } else { onPlug(l.tip, nil, nil) }
        wireSig = ""; if let s = patching { patch(s, helping) }; setNeedsDisplay()
    }
    private func mark(_ n: Int?) {
        glow?.removeFromParentNode(); glow = nil; guard let n, let f, f.slots.indices.contains(n) else { return }; let q = f.slots[n], m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(Theme.mark); let g = SCNNode(Mesh.tube(Mesh.outline(q.w - 0.01, f.d - 0.01, 0.02), 0.0045, m, sides: 8), q.x, q.y + 0.004, 0); g.castsShadow = false; world.addChildNode(g); glow = g
    }
    func frame(animated: Bool) {
        guard let f else { return }; if let m = riting, aim(m) { return }; if closeUp() { return }; limits = 1...14; maxEl = 1.2; let tall = f.h + 0.26, half = max(f.w + (behind ? 0.42 : 0.12), tall) / 2, wide = Double(bounds.width), free = max(80, Double(bounds.height) - sunk - topInset), k = min(1, max(0.72, free / max(1, wide))); _ = k
        // Si gira sempre dalla parte più corta.
        let to = behind ? Double.pi - 0.32 : 0.42, near = to + 2 * .pi * ((az - to) / (2 * .pi)).rounded(); go(az: near, el: behind ? 0.24 : 0.34, dist: fit(half * 1.12), target: SIMD3(0, tall / 2 - 0.03, 0), animated: animated)
    }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size, f != nil { size = bounds.size; let first = !framed; framed = true; frame(animated: !first) } }
    private func slot(_ q: CGPoint) -> Int? { for h in hitTest(q, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]) { var n: SCNNode? = h.node; while let k = n { if let s = k.name, s.hasPrefix("posto ") { return Int(s.dropFirst(6)) }; n = k.parent } }; return nil }
    /// Il posto più vicino al dito, anche se vuoto.
    private func nearest(_ q: CGPoint) -> Int? {
        guard let f else { return nil }; var best: (Int, Double)?; for (n, s) in f.slots.enumerated() { let c = projectPoint(SCNVector3(s.x, s.y + min(0.09, s.free * 0.45), f.d * 0.3)), d = hypot(Double(c.x) - Double(q.x), (Double(c.y) - Double(q.y)) * 1.6); if d < best?.1 ?? .infinity { best = (n, d) } }; return best?.0
    }
    override func grab(_ q: CGPoint) -> Bool { riting != nil ? grip(q) || gripped : patching != nil ? plugGrab(q) : !behind && awake == nil && start(q) }
    override func lift(_ q: CGPoint) -> Bool { riting != nil ? grip(q) || gripped : patching != nil ? plugGrab(q) : !behind && awake == nil && start(q) }
    private func start(_ q: CGPoint) -> Bool {
        guard held == nil, let n = slot(q), let o = nodes[n] else { return held != nil }; let c = projectPoint(o.position); held = (n, o.position, Double(c.z)); aimed = n; onSlot(nil)
        SCNTransaction.begin(); SCNTransaction.animationDuration = 0.18; o.position.z += 0.16; SCNTransaction.commit(); return true
    }
    override func drag(_ q: CGPoint) {
        if riting != nil { pull(q); return }; if hand != nil { plugPull(q); return }
        guard let h = held, let o = nodes[h.n] else { return }; let w = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), Float(h.dz))); SCNTransaction.begin(); SCNTransaction.disableActions = true; o.position.x = w.x; o.position.y = max(0.02, w.y - 0.05); SCNTransaction.commit()
        if let n = nearest(q), n != aimed { aimed = n; UISelectionFeedbackGenerator().selectionChanged() }; mark(aimed); setNeedsDisplay()
    }
    override func drop() {
        if riting != nil { leave(); return }; if hand != nil { plugDrop(); return }
        guard let h = held, let o = nodes[h.n], let f else { return }; held = nil; var c = f; mark(nil)
        if let n = aimed, n != h.n, c.swap(h.n, n) { onSwap(h.n, n); UIImpactFeedbackGenerator(style: .medium).impactOccurred() } else { if let n = aimed, n != h.n { UINotificationFeedbackGenerator().notificationOccurred(.warning) }; SCNTransaction.begin(); SCNTransaction.animationDuration = 0.3; o.position = h.at; SCNTransaction.commit() }; aimed = nil
    }
    override func tap(_ q: CGPoint) {
        if liftPlaying(q) { return }
        if riting != nil { if touching(q) { if step == 0 { settle() } else { second() } }; return }
        if awake != nil { if let n = slot(q) ?? nearest(q), let g = f?.racks[n], g.wakes != nil { onWake(g) }; return }
        if patching != nil { if let n = slot(q), let g = f?.racks[n], !g.mute, g != focus { focus = g; UISelectionFeedbackGenerator().selectionChanged(); wireSig = ""; if let s = patching { patch(s, helping) }; frame(animated: true) }; return }
        if behind { for h in hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]) { var n: SCNNode? = h.node; while let k = n { if let s = k.name, s.hasPrefix("cavo ") { onWire(String(s.dropFirst(5))); return }; n = k.parent } }; return }
        onSlot(slot(q) ?? { let c = hitTest(q, options: nil); return c.isEmpty ? nil : nearest(q) }())
    }
}
struct RackStage: UIViewRepresentable {
    var id: UUID, inset: Double, side: Double
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> RackView {
        let v = RackView(), s = store; v.topInset = context.environment.dynamicTypeSize.isAccessibilitySize ? 132 : 100; v.setInset(inset, side: side, animated: false)
        v.onSwap = { a, b in s.edit { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { p.room.furniture[k].swap(a, b) } } }
        v.onSlot = { n in withAnimation(.sala) { s.slot = n } }; v.onWire = { w in withAnimation(.sala) { s.wire = w } }; v.onStep = { n in DispatchQueue.main.async { withAnimation(.sala) { s.riteStep = n } } }
        v.onWake = { q in s.wake(q) }; v.onPlug = { t, h, bad in withAnimation(.sala) { s.plug(t, h, bad) } }; s.backShot = { [weak v] in v?.portrait() }; return v
    }
    func updateUIView(_ v: RackView, context: Context) {
        _ = Rete.shared.fresh; v.night(scheme == .dark); guard let f = store.project.room.furniture.first(where: { $0.id == id }) else { return }
        v.show(f, store.project, back: store.behind, wire: store.behind ? store.wire : nil, slot: store.slot, vinyl: Notebook.shared.vinyl, awake: store.awake, patch: store.patch, help: store.showing); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) }
        let s = store; v.rite(s.rite, s.riteKind) { if s.rite != nil { withAnimation(.sala) { s.endRite() } } }
    }
}
/// Una figurina fatta dal modello 3D: per scegliere giradischi e mobili guardandoli.
@MainActor enum Figurine {
    private static var kept: [String: UIImage] = [:]
    static func image(_ key: String, wide: Double, high: Double, el: Double = 0.42, _ make: () -> SCNNode) -> UIImage? {
        if let i = kept[key] { return i }; guard let dev = MTLCreateSystemDefaultDevice() else { return nil }; let was = Gloss.current; Gloss.current = .studio; defer { Gloss.current = was }
        let s = SCNScene(); s.lightingEnvironment.contents = Surf.studio; s.rootNode.addChildNode(make()); let c = SCNCamera(); c.fieldOfView = 16; c.zNear = 0.05; c.zFar = 30; let e = SCNNode(); e.camera = c
        let R = max(wide * 0.75, high) * 0.62, far = R / tan(8 * .pi / 180), a = 0.45; e.position = SCNVector3(cos(el) * sin(a) * far, high / 2 + sin(el) * far, cos(el) * cos(a) * far); e.look(at: SCNVector3(0, high / 2, 0)); s.rootNode.addChildNode(e)
        let l = SCNLight(); l.type = .directional; l.intensity = 700; let ln = SCNNode(); ln.light = l; ln.eulerAngles = SCNVector3(-0.9, 0.5, 0); s.rootNode.addChildNode(ln)
        let r = SCNRenderer(device: dev, options: nil); r.scene = s; r.pointOfView = e; s.background.contents = UIColor.clear; let i = r.snapshot(atTime: 0, with: CGSize(width: 480, height: 340), antialiasingMode: .multisampling4X); kept[key] = i; return i
    }
    static func deck(_ t: Deck, _ hue: Int?) -> UIImage? { image("\(t.id)\(hue ?? 0)", wide: t.w / 1000, high: 0.12) { Objects3D.deck(t, hue, nil) } }
    static func gear(_ q: Gear, _ p: Project) -> UIImage? { let z = p.bulk(q); return image("pezzo " + q.rawValue + (p.unit(q)?.id ?? ""), wide: max(z.w, z.h * 0.8), high: max(z.h, z.w * 0.28), el: 0.3) { Objects3D.gear(q, p, false, nil) ?? SCNNode() } }
    static func unit(_ u: Unit) -> UIImage? { image("vero " + u.id, wide: u.w / 1000, high: max(u.h, u.w * 0.3) / 1000, el: 0.3) { Objects3D.unit(u, u.tones.first ?? 0) } }
    static func cabinet(_ c: Cabinet) -> UIImage? { image("mobile " + c.rawValue, wide: c.size.w, high: c.size.h, el: 0.25) { var f = Furniture(kind: .rack, x: 0, y: 0); f.change(c); return c == .classico ? Objects3D.furniture(f) : Objects3D.cabinet(f) } }
}

extension Objects3D {
    // Avvio a velocità crescente, con la stessa velocità al raccordo col giro continuo.
    static func transport(period: Double) -> SCNAction {
        let start = SCNAction.rotateBy(x: 0, y: -CGFloat.pi * 0.4, z: 0, duration: period * 0.4)
        start.timingFunction = { $0 * $0 }
        return .sequence([start, .repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: period))])
    }
}
