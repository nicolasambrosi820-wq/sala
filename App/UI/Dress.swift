import SceneKit
import SwiftUI

/// Com'è vestita una cassa: materiale del frontale e del mobile, forma, griglia. Descrive un tipo di mobile, non copia un disegno.
struct Dress {
    enum Shape: String { case dritto, smusso, curvo, inclinato, cilindro, ovale, capsula, sfera }
    var front: String?, body: String?, grille: String?, shape = Shape.dritto, cheeks = false, foot = false
    init(_ m: SpeakerModel) {
        for w in (m.look ?? "").split(separator: " ") {
            let q = w.split(separator: "=", maxSplits: 1).map(String.init)
            switch q[0] { case "f": front = q.last; case "c": body = q.last; case "g": grille = q.count > 1 ? q[1] : "tela"; case "s": shape = Shape(rawValue: q.last ?? "") ?? .dritto; case "guance": cheeks = true; case "piede": foot = true; default: break }
        }
    }
    static let woods: Set<String> = ["noce", "rovere", "ciliegio", "palissandro"]
    var wood: String { body.flatMap { Dress.woods.contains($0) ? $0 : nil } ?? "rovere" }
    /// Corpo tutto tondo, senza un frontale piatto.
    var rounded: Bool { switch shape { case .cilindro, .ovale, .capsula, .sfera: true; default: false } }
    /// La finitura con cui di solito la vedi.
    static func natural(_ m: SpeakerModel) -> Finish { let d = Dress(m); return d.body.map { Dress.woods.contains($0) } == true ? .legno : .nero }

    private static var kept: [String: UIImage] = [:]
    private static func image(_ n: String) -> UIImage? { if let i = kept[n] { return i }; let i = Bundle.main.url(forResource: n, withExtension: "jpg").flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }; kept[n] = i; return i }
    static func stuff(_ n: String, _ f: Finish) -> SCNMaterial {
        let s = Gloss.current, light = f == .bianco
        switch n {
        case "pelle": return s.skin(0x1D1D1E, 0.5, map: image("pelle"), zoom: 11, shine: 0.05)
        case "noce", "ciliegio", "palissandro": return s.skin(0x6B442B, 0.34, map: image(n))
        case "rovere": return s.skin(0xC8A070, 0.36, map: Surf.plank)
        case "lucido": return light ? s.skin(0xEFEFEC, 0.07) : s.skin(0x0A0B0C, 0.06)
        case "satin": return light ? s.skin(0xE9E9E6, 0.4) : s.skin(0x17181A, 0.4)
        case "plastica": return light ? s.skin(0xE4E4E1, 0.55) : s.skin(0x222326, 0.55)
        case "vinile": return light ? s.skin(0xE6E6E3, 0.5) : s.skin(0x131415, 0.5)
        case "grigio": return light ? s.skin(0xDDDEDD, 0.5) : s.skin(0x3A3D41, 0.5)
        case "allu": return s.skin(light ? 0xC9CCD0 : 0x8D9197, 0.32, metal: 0.9)
        case "blu": return s.skin(0x2F4A66, 0.45)
        case "bianco": return s.skin(0xE9E9E6, 0.4)
        case "tela": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.95, map: image(light ? "tela_c" : "tela_s"), zoom: 18, shine: 0.02)
        case "forata": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.5, map: image(light ? "forata_c" : "forata_s"), zoom: 12)
        default: return Objects3D.paint(f)
        }
    }
    /// Il mobile segue la finitura scelta: legno vuol dire il suo legno, non sempre rovere.
    func skin(_ f: Finish) -> SCNMaterial {
        if f == .legno { return Dress.stuff(wood, f) }
        if let b = body, !Dress.woods.contains(b) { return Dress.stuff(b, f) }
        return Objects3D.paint(f)
    }
    func face(_ f: Finish) -> SCNMaterial? { front.map { Dress.stuff(Dress.woods.contains($0) && f != .legno ? "satin" : $0, f) } }
    /// Tinta del frontale nelle miniature del catalogo.
    var flat: UInt32 {
        switch front ?? grille ?? body ?? "" { case "pelle": 0x262627; case "noce": 0x6B442B; case "ciliegio": 0x99572F; case "palissandro": 0x4E2A1E; case "rovere": 0xC8A070; case "allu": 0x9DA1A7; case "blu": 0x2F4A66; case "bianco": 0xDCDCD9; case "grigio": 0x4A4D52; case "tela", "forata": 0x3A3B3E; default: 0x2A2C30 }
    }
    var side: UInt32 { switch body ?? "" { case "noce": 0x7A4E31; case "ciliegio": 0xA5623A; case "palissandro": 0x5A3123; case "rovere": 0xC8A070; default: flat } }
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
            let e = Mesh.round(w * 0.985, h * 0.955, d * 0.62, k: k, r: r * 0.92, cloth); e.position = SCNVector3(0, h * 0.0225, d * 0.195); g.addChildNode(e)
        }
        if q.foot { for n in g.childNodes { n.position.y += Float(base) }; let k = Mesh.round(w * 0.86, 0.008, d * 0.7, r: 0.003, hard), p = Mesh.round(w * 0.24, base + 0.02, d * 0.2, r: 0.002, hard); g.add(k, p) }
        return g
    }
}
