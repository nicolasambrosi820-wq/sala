import SceneKit
import SwiftUI

/// Com'è vestita una cassa: materiale del frontale e del mobile, forma, griglia. Descrive un tipo di mobile, non copia un disegno.
struct Dress {
    enum Shape: String { case dritto, smusso, curvo, inclinato, rastremato, cilindro, ovale, capsula, sfera, tagliato, uovo }
    var front: String?, body: String?, grille: String?, vent: String?, plate: String?, ring: String?, cone: String?, lower: String?, cap: String?, tint: String?, port: (d: Double, y: Double)?, wideRing = false, ribs = false, top = false, shape = Shape.dritto, cheeks = false, foot = false
    init(_ m: SpeakerModel) {
        for w in (m.look ?? "").split(separator: " ") {
            let q = w.split(separator: "=", maxSplits: 1).map(String.init)
            switch q[0] { case "f": front = q.last; case "c": body = q.last; case "g": grille = q.count > 1 ? q[1] : "tela"; case "s": shape = Shape(rawValue: q.last ?? "") ?? .dritto; case "b": vent = q.last; case "p": let v = (q.last ?? "").split(separator: ":"); plate = v.count > 1 ? String(v[1]) : nil; case "a": ring = q.last; case "k": cone = q.last; case "k2": lower = q.last; case "cap": cap = q.last; case "w": tint = q.last; case "bp": let v = (q.last ?? "").split(separator: ",").compactMap { Double($0) }; if v.count == 2 { port = (v[0], v[1]) }; case "largo": wideRing = true; case "coste": ribs = true; case "cima": top = true; case "guance": cheeks = true; case "piede": foot = true; default: break }
        }
    }
    static let woods: Set<String> = ["noce", "rovere", "ciliegio", "palissandro", "ebano", "rosso"]
    var wood: String { body.flatMap { Dress.woods.contains($0) ? $0 : nil } ?? "rovere" }
    /// Corpo tutto tondo, senza un frontale piatto.
    var rounded: Bool { switch shape { case .cilindro, .ovale, .capsula, .sfera: true; default: false } }
    /// La finitura con cui di solito la vedi.
    static func natural(_ m: SpeakerModel) -> Finish { let d = Dress(m); return d.body.map { Dress.woods.contains($0) } == true ? .legno : .nero }

    private static var kept: [String: UIImage] = [:]
    static func image(_ n: String) -> UIImage? { if let i = kept[n] { return i }; let i = Bundle.main.url(forResource: n, withExtension: "jpg").flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }; kept[n] = i; return i }
    /// La stessa venatura portata al colore di quel modello.
    private static func dyed(_ n: String, _ hex: String) -> UIImage? {
        if let i = kept[n + hex] { return i }; guard let v = UInt32(hex, radix: 16), let src = image(n)?.cgImage else { return image(n) }; let N = 1024; var px = [UInt8](repeating: 255, count: N * N * 4)
        guard let c = CGContext(data: &px, width: N, height: N, bitsPerComponent: 8, bytesPerRow: N * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image(n) }; c.draw(src, in: CGRect(x: 0, y: 0, width: N, height: N))
        var sum = [0.0, 0, 0], k = 0.0; for i in stride(from: 0, to: px.count, by: 4 * 37) { for j in 0..<3 { sum[j] += Double(px[i + j]) }; k += 1 }
        var gain: [Float] = [1, 1, 1]; for j in 0..<3 { let want = Double((v >> UInt32(16 - 8 * j)) & 255), have = max(1.0, sum[j] / k); gain[j] = Float(want / have) }
        for i in stride(from: 0, to: px.count, by: 4) { for j in 0..<3 { px[i + j] = UInt8(min(255, Float(px[i + j]) * gain[j])) } }
        guard let g = Surf.bitmap(px, N, N) else { return image(n) }; let i = UIImage(cgImage: g); kept[n + hex] = i; return i
    }
    static func stuff(_ n: String, _ f: Finish, tint: String? = nil) -> SCNMaterial {
        if let t = tint, woods.contains(n) { return Gloss.current.skin(0x6B442B, 0.46, map: dyed(n, t), shine: 0.012) }
        let s = Gloss.current, light = f == .bianco
        switch n {
        case "pelle": return s.skin(0x1D1D1E, 0.5, map: image("pelle"), zoom: 11, shine: 0.05)
        case "noce", "ciliegio", "palissandro", "ebano", "rosso": return s.skin(0x6B442B, 0.46, map: image(n), shine: 0.012)
        case "rovere": return s.skin(0xC8A070, 0.46, map: Surf.plank, shine: 0.014)
        case "lucido": return light ? s.skin(0xEFEFEC, 0.07) : s.skin(0x0A0B0C, 0.06)
        case "satin": return light ? s.skin(0xE9E9E6, 0.4) : s.skin(0x17181A, 0.4)
        case "plastica": return light ? s.skin(0xE4E4E1, 0.55) : s.skin(0x222326, 0.55)
        case "vinile": return light ? s.skin(0xE6E6E3, 0.5) : s.skin(0x131415, 0.5)
        case "grigio": return light ? s.skin(0xDDDEDD, 0.5) : s.skin(0x3A3D41, 0.5)
        case "allu": return s.skin(light ? 0xC9CCD0 : 0x8D9197, 0.32, metal: 0.9)
        case "blu": return s.skin(0x2F4A66, 0.45)
        case "bianco": return s.skin(0xE9E9E6, 0.4)
        case "crema": return s.skin(0xDEDCA2, 0.45)
        case "chiaro": return s.skin(0xC4C6CA, 0.38, metal: 0.15)
        case "telanera": return s.skin(0x3A3B3D, 0.95, map: image("tela_s"), zoom: 10, shine: 0.02)
        case "tela": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.95, map: image(light ? "tela_c" : "tela_s"), zoom: 10, shine: 0.02)
        case "forata": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.5, map: image(light ? "forata_c" : "forata_s"), zoom: 9)
        default: return Objects3D.paint(f)
        }
    }
    // Multistrato di betulla per le casse da costruire: facce chiare, bordi a strati.
    static var ply: SCNMaterial { Gloss.current.skin(0xE2CDB2, 0.55, map: image("betulla"), zoom: 0.8, shine: 0.03) }
    static var plyEdge: SCNMaterial { Gloss.current.skin(0xC9AA86, 0.6, map: image("strati"), zoom: 1, shine: 0.03) }
    /// Tavola con gli strati che corrono lungo i quattro bordi sottili.
    static func board(_ a: Double, _ h: Double, _ d: Double) -> SCNNode {
        var face = Mesh(), edge = Mesh(); let x = a / 2, y = h / 2, z = d / 2, thin = min(a, min(h, d)); func v(_ i: Double, _ j: Double, _ k: Double) -> SCNVector3 { SCNVector3(i, j, k) }
        for (n, p, ext) in [(SCNVector3(1, 0, 0), [v(x, -y, z), v(x, -y, -z), v(x, y, -z), v(x, y, z)], a), (SCNVector3(-1, 0, 0), [v(-x, -y, -z), v(-x, -y, z), v(-x, y, z), v(-x, y, -z)], a), (SCNVector3(0, 1, 0), [v(-x, y, z), v(x, y, z), v(x, y, -z), v(-x, y, -z)], h), (SCNVector3(0, -1, 0), [v(-x, -y, -z), v(x, -y, -z), v(x, -y, z), v(-x, -y, z)], h), (SCNVector3(0, 0, 1), [v(-x, -y, z), v(x, -y, z), v(x, y, z), v(-x, y, z)], d), (SCNVector3(0, 0, -1), [v(x, -y, -z), v(-x, -y, -z), v(-x, y, -z), v(x, y, -z)], d)] as [(SCNVector3, [SCNVector3], Double)] {
            let l1 = Double(hypot(hypot(p[1].x - p[0].x, p[1].y - p[0].y), p[1].z - p[0].z)), l2 = Double(hypot(hypot(p[3].x - p[0].x, p[3].y - p[0].y), p[3].z - p[0].z))
            if ext <= thin * 1.001 { face.quad(p[0], p[1], p[2], p[3], n, l2 > l1 ? [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: l1), CGPoint(x: l2, y: l1), CGPoint(x: l2, y: 0)] : [CGPoint(x: 0, y: 0), CGPoint(x: l1, y: 0), CGPoint(x: l1, y: l2), CGPoint(x: 0, y: l2)]) }
            else { edge.quad(p[0], p[1], p[2], p[3], n, l1 < l2 ? [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: l2, y: 1), CGPoint(x: l2, y: 0)] : [CGPoint(x: 0, y: 0), CGPoint(x: l1, y: 0), CGPoint(x: l1, y: 1), CGPoint(x: 0, y: 1)]) }
        }
        let g = SCNNode(); g.add(SCNNode(face.geometry(ply)), SCNNode(edge.geometry(plyEdge))); return g
    }
    /// Il mobile segue la finitura scelta: legno vuol dire il suo legno, non sempre rovere.
    func skin(_ f: Finish) -> SCNMaterial {
        if f == .legno { return Dress.stuff(wood, f, tint: tint) }
        if let b = body, !Dress.woods.contains(b) { return Dress.stuff(b, f) }
        return Objects3D.paint(f)
    }
    func face(_ f: Finish) -> SCNMaterial? { front.map { Dress.stuff(Dress.woods.contains($0) && f != .legno ? "satin" : $0, f, tint: tint) } }
    /// Tinta del frontale nelle miniature del catalogo.
    var flat: UInt32 {
        switch front ?? grille ?? body ?? "" { case "pelle": 0x262627; case "noce": 0x6B442B; case "ciliegio": 0x99572F; case "palissandro": 0x4E2A1E; case "rovere": 0xC8A070; case "rosso": 0x6A2A20; case "ebano": 0x1F1D1C; case "allu": 0x9DA1A7; case "blu": 0x2F4A66; case "bianco": 0xDCDCD9; case "grigio": 0x4A4D52; case "chiaro": 0xBFC1C5; case "tela", "telanera", "forata": 0x3A3B3E; default: 0x2A2C30 }
    }
    var side: UInt32 { switch body ?? "" { case "noce": 0x7A4E31; case "ciliegio": 0xA5623A; case "palissandro": 0x5A3123; case "rosso": 0x6A2A20; case "ebano": 0x1F1D1C; case "rovere": 0xC8A070; default: flat } }
}

extension Objects3D {
    /// Casse tonde: un corpo solo, vestito di tela o di lamiera forata, con il piatto dei comandi sopra.
    static func pod(_ m: SpeakerModel, _ f: Finish, _ q: Dress) -> SCNNode {
        let g = SCNNode(), w = m.w / 1000, d = m.d / 1000, base = q.foot ? 0.028 : 0, h = m.h / 1000 - base, cloth = q.grille.map { Dress.stuff($0, f) } ?? q.skin(f), hard = q.skin(f)
        switch q.shape {
        case .cilindro: g.addChildNode(Mesh.round(w, h, d, r: h * 0.13, cloth)); let t = Mesh.round(w * 0.62, 0.004, d * 0.62, r: 0.0018, Gloss.current.skin(f == .bianco ? 0xEDEDEB : 0x0D0E10, 0.08)); t.position.y = Float(h - 0.0015); g.addChildNode(t)
        case .sfera: g.addChildNode(Mesh.round(w, h, d, r: h * 0.46, cloth)); let t = Mesh.round(w * 0.4, 0.003, d * 0.4, r: 0.0014, Gloss.current.skin(f == .bianco ? 0xEDEDEB : 0x0D0E10, 0.08)); t.position.y = Float(h - 0.001); g.addChildNode(t)
        case .ovale where q.grille == nil: // corpo lucido con un cono per fianco
            g.addChildNode(Mesh.round(w, h, d, k: 2.2, r: min(w, h) * 0.44, hard)); let D = min(0.17, h * 0.62)
            for s in [-1.0, 1] { let n = driver(D, nil, Brand(cone: 0xB9BDC4, metal: true, sameCap: true)); n.eulerAngles.y = Float(s * .pi / 2); n.position = SCNVector3(s * (w / 2 - 0.006), h / 2, 0); g.addChildNode(n) }
        default: // guscio liscio dietro, griglia davanti
            let k = q.shape == .capsula ? 3.2 : 2.4, r = min(w, min(h, d)) * (q.foot ? 0.42 : 0.16); g.addChildNode(Mesh.round(w, h, d, k: k, r: r, hard))
            let e = Mesh.round(w * 0.992, h * 0.955, d * 0.6, k: k, r: r * 0.92, cloth); e.position = SCNVector3(0, h * 0.0225, d * 0.222); g.addChildNode(e)
        }
        if q.foot { for n in g.childNodes { n.position.y += Float(base) }; let k = Mesh.round(w * 0.86, 0.008, d * 0.7, r: 0.003, hard), p = Mesh.round(w * 0.24, base + 0.02, d * 0.2, r: 0.002, hard); g.add(k, p) }
        return g
    }
    /// Amplificatore nelle sue misure, con i comandi tipici del suo genere. Niente loghi.
    static func amp(_ m: AmpModel) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, w = m.w / 1000, h = m.h / 1000 - 0.012, d = m.d / 1000, dark = s.skin(0x151618, 0.42), knob = s.skin(["Marantz", "Yamaha", "Technics", "Luxman", "Audiolab", "Arcam", "Rotel", "Hegel", "NAD"].contains(m.brand) ? 0xA9A6A0 : 0x2A2C30, 0.24, metal: 0.7), glass = s.skin(0x050607, 0.05), z = d / 2
        let pale = Set(["Marantz", "Yamaha", "Technics", "Luxman", "Audiolab", "Arcam", "Rotel", "Hegel", "WiiM", "NAD"]).contains(m.brand) && (m.kind != .av || m.brand != "Marantz")
        let face = pale ? s.skin(0xBDBAB4, 0.36, metal: 0.55) : m.kind == .av || m.kind == .piccolo ? s.skin(0x1B1C1F, 0.35) : s.skin(0x2B2D31, 0.34, metal: 0.55)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ q: Double) { n.position = SCNVector3(x, y, q); g.addChildNode(n) }
        func dial(_ x: Double, _ y: Double, _ r: Double, _ deep: Double) { at(Mesh.turn([(r * 1.04, 0), (r, 0.002), (r * 0.97, deep - 0.002), (r * 0.9, deep), (0.0001, deep)], knob), x, y, z + 0.004) }
        if m.kind == .piccolo { at(Mesh.round(w, h, d, k: 5, r: 0.008, dark), 0, 0.008, 0); dial(w * 0.32, 0.008 + h / 2, min(0.02, h * 0.3), 0.012); at(Mesh.shell(w * 0.3, 0.004, 0.003, 0.001, [], glass, glass), -w * 0.16, 0.006 + h / 2, z); return g }
        at(Mesh.shell(w - 0.006, h, d - 0.01, 0.004, [], dark, dark), 0, 0.012, -0.005); at(Mesh.shell(w, h, 0.01, 0.003, [], face, face), 0, 0.012, z)
        for x in [-1.0, 1] { for q in [-1.0, 1] { g.addChildNode(.rod(0.02, 0.013, dark, x * (w / 2 - 0.05), 0.0065, q * (z - 0.05))) } }
        let mid = 0.012 + h / 2, r = min(0.032, h * 0.3)
        switch m.kind {
        case .av: dial(-w * 0.38, mid, r, 0.022); dial(w * 0.38, mid, r, 0.022); at(Mesh.shell(w * 0.42, h * 0.34, 0.003, 0.002, [], glass, glass), 0, mid + h * 0.02, z + 0.0055); for i in 0..<6 { dial((Double(i) - 2.5) * w * 0.055, 0.012 + h * 0.2, 0.004, 0.003) }
        case .integrato: dial(w * 0.32, mid, r, 0.024); dial(-w * 0.4, mid, r * 0.42, 0.012); for i in 0..<4 { dial(-w * 0.24 + Double(i) * w * 0.09, mid, r * 0.36, 0.011) }
        case .finale: for i in 0..<14 { at(Mesh.shell(0.004, h * 0.62, 0.004, 0.001, [], dark, dark), (Double(i) - 6.5) * w * 0.03, 0.012 + h * 0.19, z + 0.006) }; dial(w * 0.42, mid, 0.008, 0.004)
        case .piccolo: break
        }
        return g
    }
}
