import SceneKit
import SwiftUI

// Il rack da vicino: mobili, giradischi, retro degli apparecchi e cavi. Misure dichiarate dalle marche, forme rifatte da più foto, nessun logo.

/// Il disco sul piatto: la tua copertina diventa l'etichetta.
struct Vinyl: Equatable { var id: UUID, hue: UInt32, cover: UIImage?
    static func == (a: Vinyl, b: Vinyl) -> Bool { a.id == b.id && a.hue == b.hue && (a.cover == nil) == (b.cover == nil) } }

extension Objects3D {
    /// L'angolo del braccio con la puntina sui primi solchi.
    static let lead: Double = { let k = 0.215 + 0.024; var a = 0.06; while a > -0.95 { let x = 0.198 + sin(a) * k, z = -0.084 + cos(a) * k; if hypot(x, z) < 0.138 { break }; a -= 0.01 }; return a }()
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
        let px = cx + 0.198, pz = cz - 0.084, surface = top + 0.006 + ry + 0.002, high = surface + 0.020
        let base = SCNNode(); base.position = SCNVector3(px, 0, pz); g.addChildNode(base); func on(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); base.addChildNode(n) }
        let ring = t.look == .ghiera ? 0.037 : t.look == .classico ? 0.030 : 0.024, metal = t.look == .vetro || t.look == .pulito ? black : steel
        on(SCNNode(Mesh.lathe([(0.0001, 0), (ring, 0), (ring, 0.010), (ring - 0.002, 0.013), (0.0001, 0.013)], metal, sides: 48)), 0, top, 0); on(.rod(0.011, high - top, metal, 0, 0, 0), 0, top + (high - top) / 2, 0)
        let arm = SCNNode(); arm.position = SCNVector3(0, high, 0); arm.name = "braccio"; base.addChildNode(arm)
        let tube = t.look == .pulito ? s.skin(0x17181A, 0.35) : t.look == .vetro ? s.skin(0x1A1B1D, 0.3, metal: 0.4) : steel, len = 0.215
        let bent: [SIMD3<Double>] = t.look == .ghiera ? [SIMD3(0, 0, 0), SIMD3(0.001, 0, 0.045), SIMD3(0.012, -0.002, 0.095), SIMD3(0.013, -0.006, 0.145), SIMD3(0.002, -0.010, 0.185), SIMD3(-0.006, -0.012, len)] : t.look == .classico ? [SIMD3(0, 0, 0), SIMD3(0.002, 0, 0.10), SIMD3(0.004, -0.006, 0.16), SIMD3(-0.004, -0.012, len)] : [SIMD3(0, 0, 0), SIMD3(0, -0.006, len * 0.5), SIMD3(0, -0.012, len)]
        arm.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(bent, 8), t.look == .pulito ? 0.0042 : t.look == .vetro ? 0.0052 : 0.0045, tube, sides: 14)))
        let end = bent.last!, head = SCNNode(); head.position = SCNVector3(end.x, end.y, end.z); head.eulerAngles.y = -0.38; arm.addChildNode(head)
        let shell = SCNNode.box(0.017, 0.0035, 0.036, 0.0015, metal === steel && t.look == .ghiera ? black : metal, 0, 0, 0.013), cart = SCNNode.box(0.0155, 0.011, 0.024, 0.002, t.look == .vetro ? s.skin(0x9A1F1C, 0.3) : s.skin(0x1F3A6B, 0.3), 0, -0.0066, 0.013), needle = SCNNode.box(0.004, 0.003, 0.008, 0.001, s.skin(0xE7E3DA, 0.4), 0, -0.0125, 0.024)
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
    private static let dots: UIImage = { let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 32, height: 64), format: f).image { x in UIColor(hex: 0x9C9EA1).setFill(); x.fill(CGRect(x: 0, y: 0, width: 32, height: 64)); UIColor(hex: 0xF1F1F0).setFill(); for (y, r) in [(22.0, 5.0), (34, 6), (46, 5)] { x.cgContext.fillEllipse(in: CGRect(x: 16 - r, y: y - r / 2, width: r * 2, height: r * 1.3)) } } }()
    /// Il vinile, con i solchi e l'etichetta.
    static func record(_ v: Vinyl) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, k = s.skin(0x0E0E10, 0.22, shine: 0.06), r = 0.1505; var pr: [(Double, Double)] = [(0.0001, 0), (r - 0.0008, 0), (r, 0.0008), (r - 0.0008, 0.0017)]
        // Il lucido dei solchi si legge da pochi anelli appena più bassi, uno per canzone.
        for q in [0.146, 0.1325, 0.131, 0.114, 0.1125, 0.094, 0.0925, 0.074, 0.0725, 0.060] { pr.append((q, q == 0.146 || Int((q * 10000).rounded()) % 50 != 0 ? 0.0017 : 0.00145)) }
        pr.append((0.0001, 0.0016)); g.addChildNode(SCNNode(Mesh.lathe(pr, k, sides: 96)))
        let label = s.skin(0xFFFFFF, 0.6, map: sticker(v)), d = SCNPlane(width: 0.1, height: 0.1); d.cornerRadius = 0.05; d.cornerSegmentCount = 24; d.materials = [label]; let n = SCNNode(d, 0, 0.0020, 0); n.eulerAngles.x = -.pi / 2; g.addChildNode(n)
        // L'etichetta del lato B: si vede quando giri il disco.
        let e = SCNPlane(width: 0.1, height: 0.1); e.cornerRadius = 0.05; e.cornerSegmentCount = 24; e.materials = [label]; let u = SCNNode(e, 0, -0.0004, 0); u.eulerAngles.x = .pi / 2; g.addChildNode(u); return g
    }
    private static func sticker(_ v: Vinyl) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; let S = 256.0
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { x in
            UIColor(hex: v.hue).setFill(); x.fill(CGRect(x: 0, y: 0, width: S, height: S)); let pale = UIColor(white: 1, alpha: 0.85)
            if let c = v.cover { let k = S / min(c.size.width, c.size.height), w = c.size.width * k, h = c.size.height * k; c.draw(in: CGRect(x: (S - w) / 2, y: (S - h) / 2, width: w, height: h)) } else { pale.setFill(); x.fill(CGRect(x: S * 0.3, y: S * 0.22, width: S * 0.4, height: 7)); x.fill(CGRect(x: S * 0.36, y: S * 0.28, width: S * 0.28, height: 4)); for i in 0..<4 { x.fill(CGRect(x: S * 0.3, y: S * (0.66 + Double(i) * 0.05), width: S * (0.4 - Double(i % 2) * 0.1), height: 3)) } }
            pale.setStroke(); x.cgContext.setLineWidth(3); x.cgContext.strokeEllipse(in: CGRect(x: 6, y: 6, width: S - 12, height: S - 12))
        }
    }

    // MARK: Mobili rack
    static func cabinet(_ f: Furniture) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, c = f.frame, w = f.w, d = f.d, h = f.h, hex = f.color ?? c.tint, iron = s.skin(0x1D1E21, 0.38, metal: 0.55), q = f.slots
        let board: SCNMaterial = f.color == nil && c != .vetro ? (Dress.wood(String(format: "%06X", hex)).map { s.skin(0xFFFFFF, 0.42, map: $0, zoom: 1.3) } ?? s.skin(hex, 0.42)) : s.skin(hex, 0.4)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        func plank(_ x: Double, _ y: Double, _ a: Double, _ t: Double, _ m: SCNMaterial) { at(Mesh.shell(a, t, d, 0.003, [], m, m), x, y - t, 0) }
        switch c {
        case .classico, .torre, .doppio:
            let t = 0.024, p = 0.034; for y in Set(q.map(\.y)) { plank(0, y, w - (y < h - 0.001 ? p * 2 : 0), t, board) }
            for x in c == .doppio ? [-1.0, 0, 1] : [-1.0, 1] { for z in [-1.0, 1] { at(Mesh.shell(p, h - t, p, 0.004, [], board, board), x * (w / 2 - p / 2), 0, z * (d / 2 - p / 2)) } }
        case .basso, .largo:
            let t = 0.024, foot = max(0.04, q[0].y - t); plank(0, h, w, t, board); plank(0, foot + t, w, t, board); for x in c == .largo ? [-1.0, 0, 1] : [-1.0, 1] { at(Mesh.shell(t, h - foot - 2 * t, d, 0.002, [], board, board), x * (w / 2 - t / 2), foot + t, 0) }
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
        switch q { case .vuoto: nil; case .giradischi: deck(p.turntable, p.deckHue, vinyl); case .ampli: own ? p.amp.model.map(amp) ?? Stock.piece("g_ampli") : Stock.piece("g_ampli"); case .cd, .vinili: Stock.piece("g_" + q.rawValue); default: hifi(q, tone) }
    }

    // MARK: Dietro
    /// Il pannello posteriore coi suoi attacchi. Forma tipica: sul tuo la posizione può essere un po' diversa.
    static func rear(_ q: Gear, _ p: Project) -> SCNNode? {
        guard !q.mute else { return nil }; let b = p.bulk(q), g = SCNNode(), s = Gloss.current, low = q == .giradischi ? 0.032 : 0.02, h = q == .giradischi ? 0.036 : min(b.h - 0.022, max(0.05, b.h - 0.034)), w = b.w * (q == .giradischi ? 0.5 : 0.94), x0 = q == .giradischi ? -b.w * 0.2 : 0, z = -b.d / 2 - 0.003
        let plate = s.skin(0x1C1D20, 0.5), n = Mesh.shell(w, h, 0.004, 0.002, [], plate, plate); n.position = SCNVector3(x0, low, z); g.addChildNode(n)
        let red = s.skin(0xC22A22, 0.4), white = s.skin(0xECEBE7, 0.4), gold = s.skin(0xD9B45B, 0.25, metal: 0.9), black = s.skin(0x0C0C0D, 0.5), blue = s.skin(0x5B4AA8, 0.4)
        func jack(_ at: SIMD2<Double>, _ m: SCNMaterial, _ r: Double = 0.0052, _ deep: Double = 0.010) { let k = SCNNode.rod(r, deep, m, at.x, at.y, z - deep / 2 - 0.002), i = SCNNode.rod(r * 0.66, deep + 0.002, gold, at.x, at.y, z - deep / 2 - 0.002); for o in [k, i] { o.eulerAngles.x = .pi / 2; g.addChildNode(o) } }
        func pair(_ c: SIMD2<Double>) { jack(SIMD2(c.x, c.y + 0.009), white); jack(SIMD2(c.x, c.y - 0.009), red) }
        for (k, c) in plugs(q, p) { switch k { case "gnd": jack(c, gold, 0.006, 0.014); case "sub": jack(c, blue); case "cassa0", "cassa1": jack(SIMD2(c.x + 0.011, c.y), red, 0.0085, 0.022); jack(SIMD2(c.x - 0.011, c.y), black, 0.0085, 0.022); default: pair(c) } }
        // Le scritte stanno sul pannello: da vicino si leggono, da lontano no.
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; let K = 2400.0, img = UIGraphicsImageRenderer(size: CGSize(width: w * K, height: h * K), format: f).image { _ in
            for (k, c) in plugs(q, p) { let t = ["phono": "PHONO", "gnd": "GND", "cd": "CD", "sub": "SUB OUT", "cassa0": "SPEAKER L", "cassa1": "SPEAKER R", "in": q == .ampli ? "AUX" : "IN", "ac": "230 V", "out": q == .ampli || q == .pre ? "PRE OUT" : "OUT"][k] ?? "", a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: UIColor(white: 0.86, alpha: 1)], z = (t as NSString).size(withAttributes: a), u = (w / 2 - (c.x - x0)) * K, v = (h - (c.y - low)) * K; (t as NSString).draw(at: CGPoint(x: u - z.width / 2, y: v - 0.021 * K - z.height / 2), withAttributes: a) }
        }
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.blendMode = .alpha; m.writesToDepthBuffer = false; let l = SCNPlane(width: w, height: h); l.materials = [m]; let t = SCNNode(l, x0, low + h / 2, z - 0.0026); t.eulerAngles.y = .pi; t.castsShadow = false; g.addChildNode(t); return g
    }
    /// La scritta sopra una presa.
    static func jackName(_ k: String, _ q: Gear) -> String { switch k { case "phono": "Phono"; case "gnd": "GND"; case "cd": "CD"; case "sub": "Sub Out"; case "cassa0": "Speaker L"; case "cassa1": "Speaker R"; case "ac": "230 V"; case "in": q == .ampli ? "Aux" : "In"; default: q == .ampli || q == .pre ? "Pre Out" : "Out" } }
    /// Dove si attacca ogni cavo sul retro, rispetto alla base dell'apparecchio. Da dietro la destra è la sinistra.
    static func plugs(_ q: Gear, _ p: Project) -> [(String, SIMD2<Double>)] {
        let b = p.bulk(q), w = b.w, y = b.h < 0.07 ? b.h * 0.56 : max(0.042, 0.02 + (b.h - 0.034) * 0.5)
        switch q { case .giradischi: return [("out", SIMD2(-w * 0.24, 0.05)), ("gnd", SIMD2(-w * 0.35, 0.05))]; case .cd: return [("out", SIMD2(w * 0.3, y))]
        case .ampli: return [("gnd", SIMD2(w * 0.42, y)), ("phono", SIMD2(w * 0.33, y)), ("cd", SIMD2(w * 0.22, y)), ("in", SIMD2(w * 0.155, y)), ("sub", SIMD2(w * 0.09, y)), ("out", SIMD2(w * 0.01, y)), ("cassa0", SIMD2(-w * 0.12, y)), ("cassa1", SIMD2(-w * 0.31, y))]
        case .pre: return [("gnd", SIMD2(w * 0.42, y)), ("phono", SIMD2(w * 0.33, y)), ("cd", SIMD2(w * 0.22, y)), ("in", SIMD2(w * 0.11, y)), ("out", SIMD2(-w * 0.1, y)), ("sub", SIMD2(-w * 0.24, y))]
        case .finale: return [("in", SIMD2(w * 0.36, y)), ("cassa0", SIMD2(w * 0.05, y)), ("cassa1", SIMD2(-w * 0.24, y))]
        case .phono: return [("phono", SIMD2(w * 0.3, y)), ("gnd", SIMD2(0, y)), ("out", SIMD2(-w * 0.3, y))]
        case .dac, .eq, .cassette, .bobine, .minidisc: return [("in", SIMD2(w * 0.28, y)), ("out", SIMD2(w * 0.08, y))]
        case .streamer, .tuner, .video: return [("out", SIMD2(w * 0.3, y))]; case .spettro, .vu, .cuffie: return [("in", SIMD2(w * 0.3, y))]; case .corrente: return [("ac", SIMD2(w * 0.3, y))]
        default: return [] }
    }
    /// Un cavo vero, con la sua curva e gli spinotti. `on` è quello di cui stai leggendo.
    static func wire(_ k: Wire, _ a: SIMD3<Double>, _ b: SIMD3<Double>, on: Bool, faint: Bool, floor: Bool) -> SCNNode {
        let g = SCNNode(), s = Gloss.current; func line(_ dx: Double, _ hex: UInt32, _ r: Double, _ plug: UInt32) {
            let o = SIMD3(dx, k.kind == .segnale ? -dx * 1.4 : 0, 0), p = a + o, q = b + (floor ? SIMD3(0, 0, dx) : o), out = 0.05, sag = min(p.y, q.y) - (floor ? 0 : 0.03 + abs(p.y - q.y) * 0.08)
            let path: [SIMD3<Double>] = floor ? [p, p + SIMD3(0, 0, -out), SIMD3(p.x * 0.8 + q.x * 0.2, max(0.03, p.y * 0.35), p.z - 0.11), SIMD3(p.x * 0.45 + q.x * 0.55, 0.008, p.z - 0.13), q] : [p, p + SIMD3(0, 0, -out), SIMD3((p.x + q.x) / 2 + 0.02, max(0.01, sag), min(p.z, q.z) - 0.085), q + SIMD3(0, 0, -out), q]
            let m = s.skin(hex, 0.45); g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(path, 14), on ? r * 1.35 : r, m, sides: 10))); let c = s.skin(plug, 0.4)
            for e in floor ? [p] : [p, q] { let n = SCNNode.rod(r * 2, 0.026, c, e.x, e.y, e.z - 0.014); n.eulerAngles.x = .pi / 2; g.addChildNode(n) }
        }
        switch k.kind { case .segnale: line(0.0064, 0x232428, 0.0026, 0xECEBE7); line(-0.0064, 0x232428, 0.0026, 0xC22A22); case .massa: line(0, 0x3E8E5A, 0.0014, 0xD9B45B); case .casse: line(0.011, 0xB23A2E, 0.0028, 0xC22A22); line(-0.011, 0x18191B, 0.0028, 0x0C0C0D); case .sub: line(0, 0x5B4AA8, 0.0036, 0x2B2D30); case .corrente: line(0, 0x18191B, 0.0040, 0x0C0C0D) }
        g.name = "cavo " + k.id; if faint { g.opacity = 0.22 }; return g
    }
}

/// La vista del rack: davanti si trascinano gli apparecchi, dietro si seguono i cavi.
final class RackView: StageView {
    var onSwap: (Int, Int) -> Void = { _, _ in }, onSlot: (Int?) -> Void = { _ in }, onWire: (String) -> Void = { _ in }
    private var f: Furniture?, p: Project?, sig = "", nodes: [Int: SCNNode] = [:], cables = SCNNode(), wireSig = "", behind = false, framed = false, size = CGSize.zero, glow: SCNNode?, held: (n: Int, at: SCNVector3, dz: Double)?, aimed: Int?
    func show(_ f: Furniture, _ p: Project, back: Bool, wire: String?, slot: Int?, vinyl: Vinyl?, awake: Set<Gear>? = nil, plugged: Set<String>? = nil) {
        let s = "\(f.frame)\(f.w)\(f.d)\(f.h)\(f.color ?? 0)\(f.racks)\(f.toneKey)\(f.liveKey)\(p.turntable.id)\(p.deckHue ?? 0)\(p.amp.model?.id ?? "")\(p.amp.model.map { Cotta.ready($0) } ?? true)\(vinyl?.id.uuidString ?? "")\(vinyl?.cover == nil)\(Surf.night)", first = self.f == nil, resized = self.f.map { $0.w != f.w || $0.h != f.h } ?? true
        self.f = f; self.p = p
        if s != sig { sig = s; wireSig = ""; build(f, p, vinyl); if !first, framed, resized { frame(animated: true) } }
        if back != behind { behind = back; if framed { frame(animated: true) } }
        let w = back ? "\(wire ?? "") \(sig) \(plugged.map { $0.sorted().joined() + "p" } ?? "")" : ""; if w != wireSig { wireSig = w; loose = nil; if back, let plugged { patch(plugged) } else { cable(back, wire) } }
        let key = awake.map { sig + $0.map(\.rawValue).sorted().joined(separator: ",") } ?? ""; if key != awakeKey { awakeKey = key; self.awake = awake; lights(awake) }
        mark(back || awake != nil ? nil : slot); setNeedsDisplay()
    }
    private func build(_ f: Furniture, _ p: Project, _ vinyl: Vinyl?) {
        world.childNodes.forEach { $0.removeFromParentNode() }; nodes = [:]; Gloss.current = .studio; world.addChildNode(f.frame == .classico ? Objects3D.furniture(f) : Objects3D.cabinet(f)); let s = f.slots
        // Chi non ci sta si vede trasparente: è il posto che manca, non un ampli che buca il ripiano.
        let bad = Set(p.rackNotes(f).filter { $0.bad }.map { $0.id })
        for (n, q) in f.racks.enumerated() where s.indices.contains(n) {
            guard let g = Objects3D.gear(q, p, true, vinyl, f.tone(q)) else { continue }; let o = SCNNode(); o.name = "posto \(n)"; o.addChildNode(g); if let m = q.media { g.name = "raccolta " + m.rawValue }; let b = p.bulk(q), z = q == .ampli ? max(-0.02, min(0, (f.d - b.d) / 2 - 0.01)) : 0; if let r = Objects3D.rear(q, p) { o.addChildNode(r) }; o.position = SCNVector3(s[n].x, s[n].y, z); if bad.contains(n) { o.opacity = 0.45 }; world.addChildNode(o); nodes[n] = o
        }
        world.addChildNode(cables); let R = max(f.w, f.h + 0.2) * 0.85; aimSun(SIMD3(0, f.h / 2, 0), R)
    }
    private func spot(_ e: Wire.End, _ key: String) -> SIMD3<Double>? {
        guard case .gear(let q) = e, let f, let p, let n = f.racks.firstIndex(of: q), let o = nodes[n] else { return nil }; let l = Objects3D.plugs(q, p); guard let c = (l.first { $0.0 == key } ?? l.first { $0.0 == "in" } ?? l.first { $0.0 != "gnd" })?.1 else { return nil }
        return SIMD3(Double(o.position.x) + c.x, Double(o.position.y) + c.y, Double(o.position.z) - p.bulk(q).d / 2 - 0.006)
    }
    private func cable(_ on: Bool, _ pick: String?) {
        cables.childNodes.forEach { $0.removeFromParentNode() }; guard on, let f, let p else { return }; Gloss.current = .studio; let L = f.w / 2 + 0.24, z = -f.d / 2 - 0.10
        for w in p.wires {
            let ka = w.kind == .massa ? "gnd" : w.id == "sub" ? "sub" : w.kind == .casse ? w.id : "out", kb = w.kind == .massa ? "gnd" : w.id
            // Se l'altro capo sta fuori dal mobile, il cavo scende a terra e va di lato.
            let away: SIMD3<Double> = switch w.to { case .speaker(0): SIMD3(-L, 0.006, z); case .speaker: SIMD3(L, 0.006, z); case .sub: SIMD3(L, 0.006, z + 0.08); default: SIMD3(-L, 0.006, z + 0.05) }
            guard let a = spot(w.from, ka) ?? spot(w.to, kb) else { continue }; let b = spot(w.from, ka) == nil ? nil : spot(w.to, kb)
            cables.addChildNode(Objects3D.wire(w, a, b ?? away, on: w.id == pick, faint: pick != nil && w.id != pick, floor: b == nil))
        }
    }
    // Il gesto: lo fai tu col dito. Il disco si trascina sul piatto e la puntina si porta dove vuoi; il CD va nel cassettino, che poi si spinge; la cassetta entra nella piastra.
    /// 0 aspetta il disco, 1 aspetta la puntina o il cassettino, 2 suona.
    var onStep: (Int) -> Void = { _ in }
    private var riting: Media?, turnNo = 0, step = 0, piece: SCNNode?, home = SCNVector3Zero, tray: SCNNode?, ring: SCNNode?, arm: SCNNode?, armY: Float = 0, gripped = false, slip = SIMD2<Double>(0, 0), finished: () -> Void = {}
    private var kind = Rite.metti, dust: SCNNode?, wiped = 0.0, lastAt: SCNVector3?
    func rite(_ m: Media?, _ k: Rite = .metti, _ done: @escaping () -> Void) {
        guard m != riting else { return }; riting = m; kind = k; dust = nil; wiped = 0; lastAt = nil; turnNo += 1; step = 0; gripped = false; piece = nil; tray = nil; arm = nil; ring?.removeFromParentNode(); ring = nil; finished = done; rendersContinuously = m != nil; isPlaying = m != nil; if framed { frame(animated: true) }; if let m { ready(m) }
    }
    private func after(_ t: Double, _ f: @escaping () -> Void) { let mine = turnNo; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in if self?.turnNo == mine { f() } } }
    private func soft(_ a: SCNAction) -> SCNAction { a.timingMode = .easeInEaseOut; return a }
    private func aim(_ m: Media) -> Bool {
        guard let f, let n = f.racks.firstIndex(of: m.player), f.slots.indices.contains(n), let p else { return false }; let s = f.slots[n], b = p.bulk(m.player); limits = 0.4...14
        go(az: 2 * .pi * (az / (2 * .pi)).rounded() + (m == .vinile ? 0.3 : 0.24), el: m == .vinile ? 0.75 : m == .cd ? 0.55 : 0.26, dist: fit(b.w * (m == .vinile ? 0.84 : 0.7)), target: SIMD3(s.x, s.y + b.h * 0.5, b.d / 2 - (m == .vinile ? 0.06 : 0)), animated: true); return true
    }
    /// Mette il pezzo davanti all'apparecchio, pronto da prendere.
    private func ready(_ m: Media) {
        guard let f, let p, let n = f.racks.firstIndex(of: m.player), let o = nodes[n] else { after(0.1) { [weak self] in self?.finished() }; return }
        func wait(_ d: SCNNode, _ at: SCNVector3) { home = d.position; piece = d; d.removeAllActions(); d.opacity = 0; d.position = at; d.runAction(.sequence([.wait(duration: 0.5), .fadeIn(duration: 0.4)])) }
        func halo(_ w: Double, _ h: Double, _ r: Double, _ at: SCNVector3, up: Bool = false) { let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.blue); let g = SCNNode(Mesh.tube(Mesh.outline(w, h, r), 0.0018, c, sides: 8)); g.position = at; if up { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.opacity = 0; g.runAction(.sequence([.wait(duration: 0.8), .repeatForever(.sequence([.fadeOpacity(to: 1, duration: 0.8), .fadeOpacity(to: 0.25, duration: 0.8)]))])); o.addChildNode(g); ring = g }
        switch m {
        case .vinile:
            guard let d = o.childNode(withName: "disco", recursively: true), let a = o.childNode(withName: "braccio", recursively: true) else { after(0.1) { [weak self] in self?.finished() }; return }
            o.enumerateChildNodes { n, _ in if n.name == "piatto" { n.removeAllActions(); n.eulerAngles.y = 0 } }; a.removeAllActions(); a.eulerAngles.y = 0.06; arm = a; armY = a.position.y; let c = o.convertPosition(d.position, from: d.parent)
            if kind == .gira { home = d.position; piece = d; onStep(0); halo(0.31, 0.31, 0.155, SCNVector3(c.x, c.y + 0.004, c.z)); if CommandLine.arguments.contains("auto") { after(2) { [weak self] in self?.settle() }; after(4.8) { [weak self] in self?.second() } }; return }
            if kind == .pulisci {
                let m = SCNMaterial(), l = SCNPlane(width: 0.296, height: 0.296); m.lightingModel = .constant; m.diffuse.contents = Objects3D.dirt; m.blendMode = .alpha; m.writesToDepthBuffer = false; l.cornerRadius = 0.148; l.cornerSegmentCount = 32; l.materials = [m]; let u = SCNNode(l, 0, 0.0024, 0); u.eulerAngles.x = -.pi / 2; u.castsShadow = false; d.addChildNode(u); dust = u; spin("piatto", 60 / 33.333)
                let b = SCNNode(), s = Gloss.studio, wood = Dress.wood("7A4E31").map { s.skin(0xFFFFFF, 0.4, map: $0, zoom: 1.6) } ?? s.skin(0x7A4E31, 0.4); b.addChildNode(.box(0.032, 0.016, 0.095, 0.004, wood, 0, 0.016, 0)); b.addChildNode(.box(0.022, 0.010, 0.088, 0.002, s.skin(0x17181A, 0.95), 0, 0.004, 0)); o.addChildNode(b); b.position = SCNVector3(c.x, c.y + 0.004, c.z); wait(b, SCNVector3(c.x + 0.02, c.y + 0.012, c.z + 0.2)); onStep(0); if CommandLine.arguments.contains("auto") { after(1.4) { [weak self] in b.runAction(.move(to: SCNVector3(c.x + 0.05, c.y + 0.005, c.z + 0.03), duration: 0.5)); self?.dust?.opacity = 0.5 } }; return
            }
            wait(d, SCNVector3(d.position.x, d.position.y + 0.06, d.position.z + 0.25)); halo(0.31, 0.31, 0.155, SCNVector3(c.x, c.y + 0.004, c.z))
        case .cassetta:
            guard let d = o.childNode(withName: "cassetta", recursively: true) else { after(0.1) { [weak self] in self?.finished() }; return }; let b = p.bulk(.cassette); wait(d, SCNVector3(d.position.x + Float(b.w * 0.42), d.position.y - 0.01, d.position.z + 0.07)); halo(0.118, 0.080, 0.006, SCNVector3(-b.w * 0.2, b.h * 0.6, b.d / 2 + 0.012), up: true)
        case .cd:
            // Il cassettino sta dentro l'apparecchio e si vede solo quando esce.
            let b = p.bulk(.cd), s = Gloss.studio, t = SCNNode(), F = b.d / 2; t.position = SCNVector3(0, b.h * 0.55, F - 0.082); t.addChildNode(.box(0.136, 0.006, 0.142, 0.002, s.skin(0x1B1C1F, 0.45), 0, 0, 0)); t.addChildNode(.box(0.142, 0.016, 0.004, 0.001, s.skin(0x2A2B2F, 0.35), 0, 0, 0.073)); o.addChildNode(t); tray = t; t.runAction(.sequence([.wait(duration: 0.5), soft(.move(to: SCNVector3(0, b.h * 0.55, F + 0.055), duration: 0.8))]))
            let d = SCNNode(Mesh.lathe([(0.0075, 0), (0.0595, 0), (0.060, 0.0006), (0.0595, 0.0012), (0.0075, 0.0012), (0.0075, 0)], s.skin(0xD9DCE2, 0.12, metal: 0.95), sides: 96)); d.position = SCNVector3(0, 0.0036, -0.004); t.addChildNode(d); wait(d, SCNVector3(0.03, 0.05, 0.16)); halo(0.124, 0.124, 0.062, SCNVector3(0, b.h * 0.55 + 0.005, F + 0.051))
        }
        onStep(0); if CommandLine.arguments.contains("auto") { after(2) { [weak self] in self?.settle() }; after(4.2) { [weak self] in self?.second() } }
    }
    /// Il punto sotto il dito, sul piano dove si muove il pezzo.
    private func under(_ q: CGPoint, _ at: SCNVector3, upright: Bool) -> SCNVector3? {
        let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = upright ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((upright ? at.z : at.y) - (upright ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k)
    }
    private var tip: SCNVector3? { arm.map { $0.convertPosition(SCNVector3(0, -0.012, 0.235), to: nil) } }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func touching(_ q: CGPoint) -> Bool {
        guard let m = riting else { return false }
        // Sul pezzo, o poco lontano: il dito copre quello che prende.
        func on(_ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
        if step == 0, kind == .gira, let d = piece { return on(d) || far(q, d.worldPosition) < 80 }
        if step == 0, let d = piece { return on(d) || far(q, m == .cassetta ? d.convertPosition(middle(d), to: nil) : d.worldPosition) < 60 }
        if step == 1, m == .vinile, let a = arm, let t = tip { return on(a) || far(q, t) < 70 }; if step == 1, m == .cd, let t = tray { return on(t) || far(q, t.worldPosition) < 80 }; return false
    }
    /// Il centro della cassetta: i suoi pezzi hanno le misure dell'apparecchio.
    private func middle(_ d: SCNNode) -> SCNVector3 { let b = d.boundingBox; return SCNVector3((b.min.x + b.max.x) / 2, (b.min.y + b.max.y) / 2, (b.min.z + b.max.z) / 2) }
    private func grip(_ q: CGPoint) -> Bool {
        guard !gripped, touching(q), let m = riting else { return false }; if kind == .gira, step == 0 { settle(); return false }; gripped = true; lastAt = nil; UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if step == 0, let d = piece { d.removeAllActions(); d.opacity = 1; if let w = under(q, d.worldPosition, upright: m == .cassetta) { let c = d.worldPosition; slip = SIMD2(Double(c.x - w.x), m == .cassetta ? Double(c.y - w.y) : Double(c.z - w.z)) } }
        else if m == .vinile { arm?.removeAllActions(); arm?.runAction(.move(to: SCNVector3(0, armY + 0.009, 0), duration: 0.2)) } else { tray?.removeAllActions(); if let t = tray, let w = under(q, t.worldPosition, upright: false) { slip = SIMD2(0, Double(t.worldPosition.z - w.z)) } }
        return true
    }
    private func pull(_ q: CGPoint) {
        guard gripped, let m = riting else { return }; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit(); setNeedsDisplay() }
        if step == 0, let d = piece, let w = under(q, d.worldPosition, upright: m == .cassetta) { var c = d.worldPosition; c.x = w.x + Float(slip.x); if m == .cassetta { c.y = w.y + Float(slip.y) } else { c.z = w.z + Float(slip.y) }; d.position = d.parent?.convertPosition(c, from: nil) ?? c; if kind == .pulisci { wipe(c) } }
        else if step == 1, m == .vinile, let a = arm, let k = a.parent, let w = under(q, a.worldPosition, upright: false) { let l = k.convertPosition(w, from: nil); a.eulerAngles.y = Float(max(Objects3D.lead - 0.3, min(0.06, atan2(Double(l.x), Double(l.z))))) }
        else if step == 1, m == .cd, let t = tray, let p, let w = under(q, t.worldPosition, upright: false) { let F = p.bulk(.cd).d / 2; t.position.z = Float(max(F - 0.082, min(F + 0.055, Double(w.z) + slip.y - Double(t.parent?.worldPosition.z ?? 0)))) }
    }
    private func leave() {
        guard gripped, let m = riting else { return }; gripped = false; if kind == .pulisci { return }
        if step == 0, let d = piece { let x = Double(d.position.x - home.x), y = m == .cassetta ? Double(d.position.y - home.y) : Double(d.position.z - home.z); if hypot(x, y) < (m == .vinile ? 0.09 : 0.045) { settle() } }
        else if m == .vinile, let a = arm { if Double(a.eulerAngles.y) < Objects3D.lead + 0.05 { sink() } else { a.runAction(.group([soft(.rotateTo(x: 0, y: 0.06, z: 0, duration: 0.5)), .move(to: SCNVector3(0, armY, 0), duration: 0.5)])) } }
        else if let t = tray, let p { if Double(t.position.z) < p.bulk(.cd).d / 2 + 0.02 { shut() } else { t.runAction(soft(.move(to: SCNVector3(0, t.position.y, Float(p.bulk(.cd).d / 2 + 0.055)), duration: 0.3))) } }
    }
    private func spin(_ name: String, _ t: Double) { guard let f, let m = riting, let n = f.racks.firstIndex(of: m.player), let o = nodes[n] else { return }; o.enumerateChildNodes { n, _ in if n.name == name { n.removeAllActions(); let a = SCNAction.rotateBy(x: 0, y: -1.2, z: 0, duration: t * 0.38); a.timingMode = .easeIn; n.runAction(.sequence([a, .repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: t))])) } } }
    private func thud(_ t: Double) { after(t) { UIImpactFeedbackGenerator(style: .soft).impactOccurred() } }
    /// La polvere se ne va passando la spazzola sul disco che gira: conta la strada fatta.
    private func wipe(_ c: SCNVector3) {
        guard step == 0, let u = dust else { return }; let w = u.worldPosition; guard hypot(Double(c.x - w.x), Double(c.z - w.z)) < 0.17 else { lastAt = nil; return }; if let l = lastAt { wiped += min(0.05, hypot(Double(c.x - l.x), Double(c.z - l.z))) }; lastAt = c; u.opacity = CGFloat(max(0, 1 - wiped / 0.9))
        if wiped >= 0.9 { step = 2; ring?.removeFromParentNode(); ring = nil; UINotificationFeedbackGenerator().notificationOccurred(.success); onStep(2); after(1.4) { [weak self] in self?.finished() } }
    }
    /// Il disco si alza, si gira e torna giù.
    private func turnOver() {
        guard let d = piece else { return }; let q = home; step = 1; ring?.removeFromParentNode(); ring = nil; d.removeAllActions(); d.runAction(.sequence([soft(.move(to: SCNVector3(q.x, q.y + 0.19, q.z), duration: 0.5)), soft(.rotateBy(x: .pi, y: 0, z: 0, duration: 0.7)), soft(.move(to: SCNVector3(q.x, q.y + 0.002, q.z), duration: 0.5))])); thud(1.7); after(1.75) { [weak self] in self?.spin("piatto", 60 / 33.333) }; onStep(1)
    }
    /// Il pezzo va al suo posto.
    private func settle() {
        if step == 0, kind == .gira { turnOver(); return }; if kind == .pulisci { if let c = piece?.worldPosition { lastAt = nil; wiped += 0.23; wipe(dust?.worldPosition ?? c) }; return }
        guard step == 0, let m = riting, let d = piece else { return }; step = 1; ring?.removeFromParentNode(); ring = nil; d.removeAllActions(); d.opacity = 1; let over = m == .cassetta ? SCNVector3(home.x, home.y, home.z + 0.045) : SCNVector3(home.x, home.y + 0.03, home.z)
        d.runAction(.sequence([soft(.move(to: over, duration: 0.25)), soft(.move(to: home, duration: 0.45))])); thud(0.68)
        switch m { case .vinile: after(0.75) { [weak self] in self?.spin("piatto", 60 / 33.333) }; onStep(1); case .cd: onStep(1); case .cassetta: step = 2; onStep(2); after(1) { [weak self] in self?.spin("bobina", 3.4) }; after(3) { [weak self] in self?.finished() } }
    }
    private func second() { guard step == 1, let m = riting else { return }; if m == .cd { shut() } else if m == .vinile, let a = arm { a.runAction(.sequence([.move(to: SCNVector3(0, armY + 0.009, 0), duration: 0.3), soft(.rotateTo(x: 0, y: Objects3D.lead, z: 0, duration: 1.1))])); let mine = turnNo; step = 2; after(1.45) { [weak self] in if self?.turnNo == mine { self?.sink() } } } }
    /// La puntina scende dove l'hai portata.
    private func sink() { step = 2; onStep(2); arm?.removeAllActions(); arm?.runAction(soft(.move(to: SCNVector3(0, armY, 0), duration: 0.8))); thud(0.8); after(2.6) { [weak self] in self?.finished() } }
    private func shut() { guard let t = tray, let p else { return }; step = 2; onStep(2); t.removeAllActions(); t.runAction(soft(.move(to: SCNVector3(0, t.position.y, Float(p.bulk(.cd).d / 2 - 0.082)), duration: 0.6))); thud(0.6); after(1.8) { [weak self] in self?.finished() } }
    // MARK: Accendere
    var onWake: (Gear) -> Void = { _ in }
    private var awake: Set<Gear>?, awakeKey = ""
    /// Spento: schermi neri e lucina rossa. Acceso: tutto s'illumina e il piatto gira.
    private func lights(_ on: Set<Gear>?) {
        guard let f, let p else { return }
        for (n, o) in nodes { let q = f.racks[n]; guard q.wakes != nil else { continue }; let lit = on?.contains(q) ?? true
            o.enumerateChildNodes { c, _ in
                if c.name == "lucina" { c.removeFromParentNode(); return }; if c.name == "piatto" { c.removeAllActions(); if on != nil, lit { let a = SCNAction.rotateBy(x: 0, y: -1.2, z: 0, duration: 0.7); a.timingMode = .easeIn; c.runAction(.sequence([a, .repeatForever(.rotateBy(x: 0, y: -2 * .pi, z: 0, duration: 60 / 33.333))])) }; return }
                guard let m = c.geometry?.firstMaterial, m.lightingModel == .constant, c.position.z > 0 || q == .giradischi else { return }; c.removeAllActions(); c.runAction(.sequence([.wait(duration: lit && on != nil ? 0.25 : 0), .fadeOpacity(to: lit ? 1 : 0.04, duration: 0.5)]))
            }
            guard on != nil else { continue }; let b = p.bulk(q), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: lit ? 0x6BE08A : 0xC0392B); let g = SCNNode(SCNSphere(radius: 0.0045), Double(-b.w * 0.44), max(0.016, b.h * 0.16), b.d / 2 + (q == .giradischi ? -0.02 : 0.004)); g.name = "lucina"; g.castsShadow = false; o.addChildNode(g)
        }
        let run = riting != nil || on != nil; rendersContinuously = run; isPlaying = run
    }

    // MARK: Attaccare i cavi
    var onPlug: (String, String?) -> Void = { _, _ in }
    private var loose: (wire: Wire, at: SIMD3<Double>, node: SCNNode)?, pulling = false
    private func patch(_ done: Set<String>) {
        cables.childNodes.forEach { $0.removeFromParentNode() }; guard let f, let p else { return }; Gloss.current = .studio; let l = p.pluggable(f)
        for w in l where done.contains(w.id) { if let g = p.goal(w, f), let t = jack(g.gear, g.key) { cables.addChildNode(strand(w, t.at, g.end)) } }
        guard let w = l.first(where: { !done.contains($0.id) }) else { return }; hang(w, SIMD3(0, f.h * 0.5, -f.d / 2 - 0.2))
    }
    /// Il cavo `w` col capo libero in `at`.
    private func strand(_ w: Wire, _ at: SIMD3<Double>, _ end: Bool) -> SCNNode {
        guard let f else { return SCNNode() }; let L = f.w / 2 + 0.24, z = -f.d / 2 - 0.10; func away(_ e: Wire.End) -> SIMD3<Double> { switch e { case .speaker(0): SIMD3(-L, 0.006, z); case .speaker: SIMD3(L, 0.006, z); case .sub: SIMD3(L, 0.006, z + 0.08); default: SIMD3(-L, 0.006, z + 0.05) } }
        let other = end ? w.from : w.to, key = w.kind == .massa ? "gnd" : w.kind == .corrente ? "ac" : end ? "out" : w.id; if let a = spot(other, key) { return Objects3D.wire(w, a, at, on: true, faint: false, floor: false) }; return Objects3D.wire(w, at, away(other), on: true, faint: false, floor: true)
    }
    private func hang(_ w: Wire, _ at: SIMD3<Double>) { guard let f, let p, let g = p.goal(w, f) else { return }; loose?.node.removeFromParentNode(); Gloss.current = .studio; let n = strand(w, at, g.end); cables.addChildNode(n); loose = (w, at, n) }
    private func jack(_ q: Gear, _ key: String) -> (key: String, at: SIMD3<Double>)? {
        guard let f, let p, let n = f.racks.firstIndex(of: q), let o = nodes[n] else { return nil }; let l = Objects3D.plugs(q, p); guard let c = l.first(where: { $0.0 == key }) ?? l.first(where: { $0.0 == "in" }) ?? l.first(where: { $0.0 != "gnd" }) else { return nil }
        return (c.0, SIMD3(Double(o.position.x) + c.1.x, Double(o.position.y) + c.1.y, Double(o.position.z) - p.bulk(q).d / 2 - 0.006))
    }
    private func plugGrab(_ q: CGPoint) -> Bool { guard let l = loose, far(q, SCNVector3(l.at.x, l.at.y, l.at.z)) < 80 else { return false }; pulling = true; return true }
    private func plugPull(_ q: CGPoint) { guard pulling, let l = loose, let f, let w = under(q, SCNVector3(l.at.x, l.at.y, -f.d / 2 - 0.05), upright: true) else { return }; hang(l.wire, SIMD3(Double(w.x), max(0.02, Double(w.y)), -f.d / 2 - 0.05)); setNeedsDisplay() }
    private func plugDrop() {
        guard pulling, let l = loose, let f, let p, let g = p.goal(l.wire, f), let to = jack(g.gear, g.key) else { pulling = false; return }; pulling = false; let c = projectPoint(SCNVector3(l.at.x, l.at.y, l.at.z)), q = CGPoint(x: CGFloat(c.x), y: CGFloat(c.y))
        // La presa più vicina al dito, fra tutte quelle che si vedono.
        var best: (Gear, String, Double)?; for d in Set(f.racks) { for k in Objects3D.plugs(d, p) { if let j = jack(d, k.0) { let r = far(q, SCNVector3(j.at.x, j.at.y, j.at.z)); if r < best?.2 ?? 46 { best = (d, k.0, r) } } } }
        guard let b = best else { return }; let line: Set<String> = ["in", "cd"], ok = b.0 == g.gear && (b.1 == to.key || line.contains(b.1) && line.contains(to.key))
        if ok { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); onPlug(l.wire.id, nil) } else { UINotificationFeedbackGenerator().notificationOccurred(.warning); onPlug(l.wire.id, L("Quella è \(b.0.name), \(Objects3D.jackName(b.1, b.0)). Questo va su \(g.gear.name), \(Objects3D.jackName(to.key, g.gear)).")); hang(l.wire, SIMD3(0, f.h * 0.5, -f.d / 2 - 0.2)) }
    }
    private func mark(_ n: Int?) {
        glow?.removeFromParentNode(); glow = nil; guard let n, let f, f.slots.indices.contains(n) else { return }; let q = f.slots[n], m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(Theme.blue); let g = SCNNode(Mesh.tube(Mesh.outline(q.w - 0.01, f.d - 0.01, 0.02), 0.0045, m, sides: 8), q.x, q.y + 0.004, 0); g.castsShadow = false; world.addChildNode(g); glow = g
    }
    func frame(animated: Bool) {
        guard let f else { return }; if let m = riting, aim(m) { return }; limits = 1...14; maxEl = 1.2; let tall = f.h + 0.26, half = max(f.w + (behind ? 0.42 : 0.12), tall) / 2, wide = Double(bounds.width), free = max(80, Double(bounds.height) - sunk - topInset), k = min(1, max(0.72, free / max(1, wide))); _ = k
        // Si gira sempre dalla parte più corta.
        let to = behind ? Double.pi - 0.32 : 0.42, near = to + 2 * .pi * ((az - to) / (2 * .pi)).rounded(); go(az: near, el: behind ? 0.24 : 0.34, dist: fit(half * 1.12), target: SIMD3(0, tall / 2 - 0.03, 0), animated: animated)
    }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size, f != nil { size = bounds.size; let first = !framed; framed = true; frame(animated: !first) } }
    private func slot(_ q: CGPoint) -> Int? { for h in hitTest(q, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]) { var n: SCNNode? = h.node; while let k = n { if let s = k.name, s.hasPrefix("posto ") { return Int(s.dropFirst(6)) }; n = k.parent } }; return nil }
    /// Il posto più vicino al dito, anche se vuoto.
    private func nearest(_ q: CGPoint) -> Int? {
        guard let f else { return nil }; var best: (Int, Double)?; for (n, s) in f.slots.enumerated() { let c = projectPoint(SCNVector3(s.x, s.y + min(0.09, s.free * 0.45), f.d * 0.3)), d = hypot(Double(c.x) - Double(q.x), (Double(c.y) - Double(q.y)) * 1.6); if d < best?.1 ?? .infinity { best = (n, d) } }; return best?.0
    }
    override func grab(_ q: CGPoint) -> Bool { riting != nil ? grip(q) || gripped : loose != nil ? plugGrab(q) : !behind && awake == nil && start(q) }
    override func lift(_ q: CGPoint) -> Bool { riting != nil ? grip(q) || gripped : loose != nil ? plugGrab(q) : !behind && awake == nil && start(q) }
    private func start(_ q: CGPoint) -> Bool {
        guard held == nil, let n = slot(q), let o = nodes[n] else { return held != nil }; let c = projectPoint(o.position); held = (n, o.position, Double(c.z)); aimed = n; onSlot(nil)
        SCNTransaction.begin(); SCNTransaction.animationDuration = 0.18; o.position.z += 0.16; SCNTransaction.commit(); return true
    }
    override func drag(_ q: CGPoint) {
        if riting != nil { pull(q); return }; if pulling { plugPull(q); return }
        guard let h = held, let o = nodes[h.n] else { return }; let w = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), Float(h.dz))); SCNTransaction.begin(); SCNTransaction.disableActions = true; o.position.x = w.x; o.position.y = max(0.02, w.y - 0.05); SCNTransaction.commit()
        if let n = nearest(q), n != aimed { aimed = n; UISelectionFeedbackGenerator().selectionChanged() }; mark(aimed); setNeedsDisplay()
    }
    override func drop() {
        if riting != nil { leave(); return }; if pulling { plugDrop(); return }
        guard let h = held, let o = nodes[h.n], let f else { return }; held = nil; var c = f; mark(nil)
        if let n = aimed, n != h.n, c.swap(h.n, n) { onSwap(h.n, n); UIImpactFeedbackGenerator(style: .medium).impactOccurred() } else { if let n = aimed, n != h.n { UINotificationFeedbackGenerator().notificationOccurred(.warning) }; SCNTransaction.begin(); SCNTransaction.animationDuration = 0.3; o.position = h.at; SCNTransaction.commit() }; aimed = nil
    }
    override func tap(_ q: CGPoint) {
        if riting != nil { if touching(q) { if step == 0 { settle() } else { second() } }; return }
        if awake != nil { if let n = slot(q) ?? nearest(q), let g = f?.racks[n], g.wakes != nil { onWake(g) }; return }; if loose != nil { return }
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
        v.onWake = { q in s.wake(q) }; v.onPlug = { w, bad in withAnimation(.sala) { s.hint = bad; if bad == nil { s.plugged?.insert(w) } } }; return v
    }
    func updateUIView(_ v: RackView, context: Context) {
        _ = Rete.shared.fresh; v.night(scheme == .dark); guard let f = store.project.room.furniture.first(where: { $0.id == id }) else { return }
        v.show(f, store.project, back: store.behind, wire: store.behind ? store.wire : nil, slot: store.slot, vinyl: Notebook.shared.vinyl, awake: store.awake, plugged: store.plugged); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) }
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
    static func gear(_ q: Gear, _ p: Project) -> UIImage? { let z = p.bulk(q); return image("pezzo " + q.rawValue, wide: max(z.w, z.h * 0.8), high: max(z.h, z.w * 0.28), el: 0.3) { Objects3D.gear(q, p, false, nil) ?? SCNNode() } }
    static func cabinet(_ c: Cabinet) -> UIImage? { image("mobile " + c.rawValue, wide: c.size.w, high: c.size.h, el: 0.25) { var f = Furniture(kind: .rack, x: 0, y: 0); f.change(c); return c == .classico ? Objects3D.furniture(f) : Objects3D.cabinet(f) } }
}
