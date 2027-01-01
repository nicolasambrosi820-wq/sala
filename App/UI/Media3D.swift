import SceneKit
import SwiftUI

// Dischi, CD, cassette e le loro custodie. Le copertine sono quelle della tua collezione; il resto è disegnato qui.

extension Mesh {
    /// Una corona piatta vista dall'alto, con la figura stesa sopra.
    static func ring(_ a: Double, _ b: Double, _ m: SCNMaterial, up: Bool = true, sides: Int = 96) -> SCNGeometry {
        var o = Mesh(); for r in [a, b] { for i in 0...sides { let t = Double(i) / Double(sides) * 2 * .pi, x = cos(t) * r, z = sin(t) * r; o.p.append(SCNVector3(x, 0, z)); o.n.append(SCNVector3(0, up ? 1 : -1, 0)); o.uv.append(CGPoint(x: 0.5 + (up ? x : -x) / (2 * b), y: 0.5 + z / (2 * b))) } }
        let w = Int32(sides + 1); for i in 0..<Int32(sides) { o.idx += [i, i + w, i + 1, i + 1, i + w, i + w + 1] }; return o.geometry(m)
    }
    /// Un foglio di cartone che fa la pancia: chiuso su tre lati, aperto davanti (verso -z). `s` è +1 sopra e -1 sotto.
    static func flap(_ w: Double, _ d: Double, _ belly: Double, _ s: Double, _ m: SCNMaterial) -> SCNGeometry {
        var o = Mesh(); let N = 14, K = 10; func y(_ u: Double, _ v: Double) -> Double { s * (0.0009 + belly * sin(.pi * u) * pow(1 - v, 1.6)) }
        for j in 0...K { for i in 0...N { let u = Double(i) / Double(N), v = Double(j) / Double(K), e = 0.002, gx = (y(min(1, u + e), v) - y(max(0, u - e), v)) / (2 * e * w), gz = (y(u, min(1, v + e)) - y(u, max(0, v - e))) / (2 * e * d), l = (gx * gx + gz * gz + 1).squareRoot(); o.p.append(SCNVector3((u - 0.5) * w, y(u, v), (v - 0.5) * d)); o.n.append(SCNVector3(-gx / l * s, s / l, -gz / l * s)); o.uv.append(CGPoint(x: s > 0 ? u : 1 - u, y: v)) } }
        let q = Int32(N + 1); for j in 0..<Int32(K) { for i in 0..<Int32(N) { let p = j * q + i; o.idx += [p, p + q, p + 1, p + 1, p + q, p + q + 1] } }; return o.geometry(m)
    }
}
extension Objects3D {
    /// Un pezzo modellato a parte: nel file è in decimetri.
    static func small(_ n: String) -> SCNNode { let g = SCNNode(); if let q = Cotta.piece("sc_m_" + n) { q.scale = SCNVector3(0.1, 0.1, 0.1); g.addChildNode(q) }; return g }
    private static func drawn(_ w: Double, _ h: Double, _ f: (CGContext) -> Void) -> UIImage { let k = UIGraphicsImageRendererFormat.plain(); k.scale = 1; k.opaque = true; return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: k).image { f($0.cgContext) } }
    private static func word(_ t: String, _ x: Double, _ y: Double, _ z: Double, _ c: UIColor, _ w: UIFont.Weight = .semibold) { let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: z, weight: w), .foregroundColor: c], b = (t as NSString).size(withAttributes: a); (t as NSString).draw(at: CGPoint(x: x - b.width / 2, y: y - b.height / 2), withAttributes: a) }

    // MARK: Vinile
    /// Il vinile: bordo arrotondato, solchi che prendono luce, pause tra le canzoni, zona liscia ed etichetta.
    static func record(_ v: Vinyl) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, k = s.skin(0x0B0B0D, 0.20, shine: 0.05); s.grooves(k, cd: false)
        let top: [(Double, Double)] = [(0.0036, 0.0017), (0.0500, 0.0017), (0.0508, 0.0013), (0.0580, 0.0013), (0.0600, 0.0012), (0.1455, 0.0012), (0.1462, 0.0014), (0.1490, 0.0017), (0.1502, 0.0014), (0.1506, 0.0009)]
        g.addChildNode(SCNNode(Mesh.lathe([(0.0036, 0.0001)] + top.dropLast().map { ($0.0, 0.0018 - $0.1) } + [(0.1506, 0.0009)] + top.reversed().dropFirst(), k, sides: 128)))
        for (up, side) in [(true, "A"), (false, "B")] { let n = SCNNode(Mesh.ring(0.0036, 0.0498, s.skin(0xFFFFFF, 0.62, map: sticker(v, side)), up: up)); n.position.y = up ? 0.00178 : 0.00002; g.addChildNode(n) }
        return g
    }
    private static func sticker(_ v: Vinyl, _ side: String) -> UIImage {
        let S = 512.0; return drawn(S, S) { c in
            let base = UIColor(hex: v.hue), pale = UIColor(white: 1, alpha: 0.9); base.setFill(); c.fill(CGRect(x: 0, y: 0, width: S, height: S))
            if let i = v.cover { c.saveGState(); c.clip(to: CGRect(x: 0, y: 0, width: S, height: S * 0.44)); let k = S / min(i.size.width, i.size.height); i.draw(in: CGRect(x: (S - i.size.width * k) / 2, y: S * 0.22 - i.size.height * k / 2, width: i.size.width * k, height: i.size.height * k)); c.restoreGState() } else { for q in 0..<5 { UIColor(white: 1, alpha: 0.07 + 0.05 * Double(q)).setFill(); c.fill(CGRect(x: 0, y: S * (0.10 + 0.07 * Double(q)), width: S, height: S * 0.035)) } }
            pale.setFill(); c.fill(CGRect(x: 0, y: S * 0.44, width: S, height: 3)); word(side, S * 0.20, S * 0.56, 54, pale, .bold); word("33⅓", S * 0.80, S * 0.56, 34, pale)
            // Le canzoni, come righe.
            for i in 0..<5 { let w = S * (0.40 - Double((i * 7) % 4) * 0.045); UIColor(white: 1, alpha: 0.75).setFill(); c.fill(CGRect(x: S / 2 - w / 2, y: S * (0.66 + Double(i) * 0.042), width: w, height: 5)) }
            pale.setStroke(); c.setLineWidth(3); c.strokeEllipse(in: CGRect(x: 8, y: 8, width: S - 16, height: S - 16)); UIColor(white: 0, alpha: 0.22).setStroke(); c.setLineWidth(2); c.strokeEllipse(in: CGRect(x: S / 2 - 76, y: S / 2 - 76, width: 152, height: 152))
        }
    }
    /// La copertina con la sua busta di carta, aperta verso il giradischi. Il centro è quello del disco quando è dentro.
    static func jacket(_ v: Vinyl) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, art = v.cover ?? drawn(512, 512) { c in
            UIColor(hex: v.hue).setFill(); c.fill(CGRect(x: 0, y: 0, width: 512, height: 512)); for k in 0..<7 { UIColor(white: 1, alpha: 0.05 + 0.025 * Double(k)).setFill(); let d = 430.0 - Double(k) * 58; c.fillEllipse(in: CGRect(x: 256 - d / 2 + Double(k) * 9, y: 270 - d / 2, width: d, height: d)) }; UIColor(white: 1, alpha: 0.85).setFill(); c.fill(CGRect(x: 40, y: 40, width: 170, height: 12)); c.fill(CGRect(x: 40, y: 62, width: 110, height: 8))
        }
        let w = 0.3150, front = s.skin(0xFFFFFF, 0.42, map: art), back = s.skin(0xE9E4DA, 0.55), card = s.skin(0xD8D1C3, 0.9); for (q, m) in [(1.0, front), (-1, back)] { g.addChildNode(SCNNode(Mesh.flap(w, w, 0.0062, q, m))); let n = SCNNode(Mesh.flap(w - 0.001, w - 0.001, 0.0058, q, card)); n.position.y = Float(-0.00035 * q); g.addChildNode(n) }
        for x in [-1.0, 1] { g.addChildNode(.box(0.0008, 0.0021, w, 0.0003, card, x * w / 2, 0, 0)) }; g.addChildNode(.box(w, 0.0021, 0.0009, 0.0003, s.skin(Objects3D.shade(v.hue, 0.7), 0.5), 0, 0, w / 2))
        // La busta bianca sporge appena e ha il foro per leggere l'etichetta.
        let paper = s.skin(0xF3F0E8, 0.95); paper.isDoubleSided = true; for q in [1.0, -1] { let n = SCNNode(Mesh.flap(0.306, 0.306, 0.0040, q, paper)); n.position.z = -0.014; g.addChildNode(n) }
        return g
    }

    // MARK: CD
    static func compact(_ v: Vinyl?) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, k = s.skin(0xC9CDD3, 0.10, metal: 0.95); s.grooves(k, cd: true); let clear = s.skin(0xDDE3E8, 0.05); clear.transparency = 0.45
        g.addChildNode(SCNNode(Mesh.lathe([(0.0220, 0.0001), (0.0594, 0.0001), (0.0600, 0.0006), (0.0594, 0.0012), (0.0220, 0.0012), (0.0220, 0.0001)], k, sides: 128))); g.addChildNode(SCNNode(Mesh.lathe([(0.0075, 0), (0.0221, 0), (0.0221, 0.0012), (0.0175, 0.0012), (0.0170, 0.0014), (0.0165, 0.0012), (0.0075, 0.0012), (0.0075, 0)], clear, sides: 96)))
        return g
    }
    /// La custodia aperta: a destra il vassoio nero, a sinistra il coperchio trasparente col libretto.
    static func jewel(_ v: Vinyl?) -> SCNNode {
        let g = small("vassoio"), s = Gloss.current, lid = SCNNode(), clear = s.skin(0xE6EDF2, 0.05); clear.transparency = 0.24; let base = SCNNode.box(0.1420, 0.0012, 0.1250, 0.0005, clear, 0, 0.0001, 0); base.renderingOrder = 3; g.addChildNode(base)
        lid.position = SCNVector3(-0.0712, 0.0072, 0); lid.eulerAngles.z = 2.15; let m = s.skin(0xFFFFFF, 0.4, map: v.map { v in v.cover ?? drawn(256, 256) { c in UIColor(hex: v.hue).setFill(); c.fill(CGRect(x: 0, y: 0, width: 256, height: 256)); UIColor(white: 1, alpha: 0.8).setFill(); c.fill(CGRect(x: 24, y: 28, width: 120, height: 9)); c.fill(CGRect(x: 24, y: 46, width: 76, height: 6)) } } ?? drawn(8, 8) { c in UIColor(hex: 0x2F4A5E).setFill(); c.fill(CGRect(x: 0, y: 0, width: 8, height: 8)) })
        let book = SCNPlane(width: 0.120, height: 0.120); book.materials = [m]; let b = SCNNode(book, 0.074, 0.0005, 0); b.eulerAngles.x = -.pi / 2; lid.addChildNode(b); let rear = SCNNode(SCNPlane(width: 0.120, height: 0.120), 0.074, -0.0005, 0); rear.geometry?.materials = [s.skin(0xECE8DE, 0.7)]; rear.eulerAngles.x = .pi / 2; lid.addChildNode(rear)
        let pane = SCNNode.box(0.1410, 0.0011, 0.1245, 0.0005, clear, 0.071, 0.0018, 0); pane.renderingOrder = 3; lid.addChildNode(pane); for z in [-1.0, 1] { let e = SCNNode.box(0.1410, 0.0060, 0.0011, 0.0004, clear, 0.071, -0.0012, z * 0.0620); e.renderingOrder = 3; lid.addChildNode(e) }; g.addChildNode(lid); return g
    }

    // MARK: Cassetta
    /// In piedi, col lato A verso chi guarda e la bocca in basso. Le bobine girano dentro e il nastro si vede dalla finestra.
    static func tape() -> SCNNode {
        let g = SCNNode(), t = SCNNode(), s = Gloss.current; t.eulerAngles.x = .pi / 2; t.position.z = -0.0044; t.addChildNode(small("cassetta")); let brown = s.skin(0x3A2116, 0.2), smoke = s.skin(0x2A2420, 0.04); smoke.transparency = 0.30
        for (x, r) in [(-0.02125, 0.0212), (0.02125, 0.0128)] { let k = SCNNode(); k.name = "bobina"; k.position = SCNVector3(x, 0, -0.0052); k.addChildNode(small("mozzo")); k.addChildNode(SCNNode(Mesh.lathe([(0.0109, 0.0024), (r, 0.0024), (r, 0.0063), (0.0109, 0.0063)], brown, sides: 72))); t.addChildNode(k) }
        for y in [0.0078, 0.0009] { let n = SCNNode.box(0.0236, 0.0005, 0.0125, 0.0002, smoke, 0, y, -0.00525); n.renderingOrder = 3; t.addChildNode(n) }
        g.addChildNode(t); return g
    }
    /// La custodia aperta, dietro la cassetta.
    static func tapeCase() -> SCNNode {
        let g = SCNNode(), t = small("custodia"), s = Gloss.current; t.eulerAngles.x = .pi / 2; t.position.z = -0.0062; g.addChildNode(t); let lid = SCNNode(), clear = s.skin(0xE6EDF2, 0.05); clear.transparency = 0.24; lid.position = SCNVector3(0, -0.0352, 0.002); lid.eulerAngles.x = 1.25
        let card = s.skin(0xFFFFFF, 0.6, map: drawn(512, 320) { c in UIColor(hex: 0xF1EBDC).setFill(); c.fill(CGRect(x: 0, y: 0, width: 512, height: 320)); for (i, h) in [UInt32(0xCC4529), 0xED9933, 0x407878].enumerated() { UIColor(hex: h).setFill(); c.fill(CGRect(x: 0, y: 24 + Double(i) * 26, width: 512, height: 22)) }; UIColor(white: 0.5, alpha: 0.6).setFill(); for i in 0..<6 { c.fill(CGRect(x: 30, y: 136 + Double(i) * 28, width: 452, height: 2)) } })
        let p = SCNNode(SCNPlane(width: 0.1010, height: 0.0620), 0, 0.0330, 0.0006); p.geometry?.materials = [card]; lid.addChildNode(p); let q = SCNNode.box(0.1085, 0.0690, 0.0011, 0.0005, clear, 0, 0.0345, 0.0020); q.renderingOrder = 3; lid.addChildNode(q); g.addChildNode(lid); return g
    }
    /// La bobina grande col nastro avvolto fino a `k`. Gira attorno al suo asse.
    static func reel(_ k: Double) -> SCNNode {
        let o = SCNNode(), t = SCNNode(); t.name = "bobina"; o.eulerAngles.x = .pi / 2; if let q = Cotta.piece("sc_g_bobina") { q.scale = SCNVector3(0.1, 0.1, 0.1); t.addChildNode(q) }
        t.addChildNode(SCNNode(Mesh.lathe([(0.022, 0.0078), (k, 0.0078), (k, 0.0222), (0.022, 0.0222)], Gloss.current.skin(0x3B2317, 0.22), sides: 96))); o.addChildNode(t); return o
    }
}
