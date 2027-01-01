import SceneKit
import SwiftUI

/// Com'è vestita una cassa: materiale del frontale e del mobile, forma, griglia. Descrive un tipo di mobile, non copia un disegno.
struct Dress {
    enum Shape: String { case dritto, smusso, curvo, inclinato, rastremato, cilindro, ovale, capsula, sfera, tagliato, uovo, prua }
    var front: String?, body: String?, grille: String?, vent: String?, plate: String?, ring: String?, cone: String?, lower: String?, cap: String?, tint: String?, port: (d: Double, y: Double)?, wideRing = false, ribs = false, top = false, shape = Shape.dritto, tromba: (w: Double, h: Double)?, fori: [(x: Double, y: Double, d: Double)] = [], viti = 0, cornice = 0.0, net = false, mesh = false, base = 0.0, piastra: (hex: String, y: Double)?, cheeks = false, foot = false
    init(_ m: SpeakerModel) {
        for w in (m.look ?? "").split(separator: " ") {
            let q = w.split(separator: "=", maxSplits: 1).map(String.init)
            switch q[0] { case "f": front = q.last; case "c": body = q.last; case "g": grille = q.count > 1 ? q[1] : "tela"; case "s": shape = Shape(rawValue: q.last ?? "") ?? .dritto; case "b": vent = q.last; case "p": let v = (q.last ?? "").split(separator: ":"); plate = v.count > 1 ? String(v[1]) : nil; case "a": ring = q.last; case "k": cone = q.last; case "k2": lower = q.last; case "cap": cap = q.last; case "w": tint = q.last; case "bp": let v = (q.last ?? "").split(separator: ",").compactMap { Double($0) }; if v.count == 2 { port = (v[0], v[1]) }; case "largo": wideRing = true; case "coste": ribs = true; case "cima": top = true; case "guance": cheeks = true; case "piede": foot = true
            case "h": let v = Dress.nums(q); if v.count == 2 { tromba = (v[0], v[1]) }
            case "bf": fori = (q.last ?? "").split(separator: "/").compactMap { let v = $0.split(separator: ",").compactMap { Double($0) }; return v.count == 3 ? (v[0], v[1], v[2]) : nil }
            case "viti": viti = Int(q.last ?? "") ?? 4; case "cornice": cornice = (Double(q.last ?? "") ?? 12) / 1000; case "retina": net = true; case "rete": mesh = true; case "base": base = (Double(q.last ?? "") ?? 40) / 1000
            case "pan": let v = (q.last ?? "").split(separator: ":").map(String.init); if v.count == 2, let y = Double(v[1]) { piastra = (v[0], y) } default: break }
        }
    }
    private static func nums(_ q: [String]) -> [Double] { (q.last ?? "").split(separator: ",").compactMap { Double($0) } }
    static let woods: Set<String> = ["noce", "rovere", "ciliegio", "palissandro", "ebano", "rosso", "betulla"]
    var wood: String { body.flatMap { Dress.woods.contains($0) ? $0 : nil } ?? "rovere" }
    /// Corpo tutto tondo, senza un frontale piatto.
    var rounded: Bool { switch shape { case .cilindro, .ovale, .capsula, .sfera: true; default: false } }
    /// La finitura con cui di solito la vedi.
    static func natural(_ m: SpeakerModel) -> Finish { if let f = Cotta.natural(m) { return f }; let d = Dress(m); return d.body.map { Dress.woods.contains($0) } == true ? .legno : .nero }

    private static var kept: [String: UIImage] = [:]
    static func image(_ n: String) -> UIImage? { if let i = kept[n] { return i }; let i = Bundle.main.url(forResource: n, withExtension: "jpg").flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }; kept[n] = i; return i }
    /// La stessa venatura portata al colore di quel modello.
    /// Rovere nella tinta che serve.
    static func wood(_ hex: String, from n: String = "rovere") -> UIImage? { dyed(n, hex) }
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
        case "betulla": return s.skin(0xE2CDB2, 0.55, map: image("betulla"), zoom: 2.2, shine: 0.03)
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
        case "telanera": return s.skin(0x454648, 0.95, map: image("tela_s"), zoom: 10, shine: 0.02)
        case "tela": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.95, map: image(light ? "tela_c" : "tela_s"), zoom: 10, shine: 0.02)
        case "forata": return s.skin(light ? 0xD8D8D6 : 0x2E2F31, 0.5, map: image(light ? "forata_c" : "forata_s"), zoom: 9)
        default: return Objects3D.paint(f)
        }
    }
    // Multistrato di betulla per le casse da costruire: facce chiare, bordi a strati.
    static var ply: SCNMaterial { Gloss.current.skin(0xE2CDB2, 0.55, map: image("betulla"), zoom: 2, shine: 0.03) }
    static var plyEdge: SCNMaterial { Gloss.current.skin(0xC9AA86, 0.6, map: image("strati"), zoom: 1, shine: 0.03) }
    /// Tavola con gli strati che corrono lungo i quattro bordi sottili.
    /// Ogni tavola è tagliata da un punto diverso del foglio. `across`: la vena va da un fianco all'altro, come sul coperchio di una cassa vera.
    private static var cuts = 0
    static func board(_ a: Double, _ h: Double, _ d: Double, across: Bool = false) -> SCNNode {
        cuts += 1; let du = CGFloat((Double(cuts) * 0.37).truncatingRemainder(dividingBy: 1)), dv = CGFloat((Double(cuts) * 0.61).truncatingRemainder(dividingBy: 1))
        var face = Mesh(), edge = Mesh(); let x = a / 2, y = h / 2, z = d / 2, thin = min(a, min(h, d)); func v(_ i: Double, _ j: Double, _ k: Double) -> SCNVector3 { SCNVector3(i, j, k) }
        for (n, p, ext) in [(SCNVector3(1, 0, 0), [v(x, -y, z), v(x, -y, -z), v(x, y, -z), v(x, y, z)], a), (SCNVector3(-1, 0, 0), [v(-x, -y, -z), v(-x, -y, z), v(-x, y, z), v(-x, y, -z)], a), (SCNVector3(0, 1, 0), [v(-x, y, z), v(x, y, z), v(x, y, -z), v(-x, y, -z)], h), (SCNVector3(0, -1, 0), [v(-x, -y, -z), v(x, -y, -z), v(x, -y, z), v(-x, -y, z)], h), (SCNVector3(0, 0, 1), [v(-x, -y, z), v(x, -y, z), v(x, y, z), v(-x, y, z)], d), (SCNVector3(0, 0, -1), [v(x, -y, -z), v(-x, -y, -z), v(-x, y, -z), v(x, y, -z)], d)] as [(SCNVector3, [SCNVector3], Double)] {
            let l1 = Double(hypot(hypot(p[1].x - p[0].x, p[1].y - p[0].y), p[1].z - p[0].z)), l2 = Double(hypot(hypot(p[3].x - p[0].x, p[3].y - p[0].y), p[3].z - p[0].z))
            if ext <= thin * 1.001 { let uv: [CGPoint] = l2 > l1 && !across ? [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: l1), CGPoint(x: l2, y: l1), CGPoint(x: l2, y: 0)] : [CGPoint(x: 0, y: 0), CGPoint(x: l1, y: 0), CGPoint(x: l1, y: l2), CGPoint(x: 0, y: l2)]; face.quad(p[0], p[1], p[2], p[3], n, uv.map { CGPoint(x: $0.x + du, y: $0.y + dv) }) }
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
    private static func solid(_ q: Prow, _ m: SCNMaterial) -> SCNNode { var o = Mesh(); o.p = q.p.map { SCNVector3($0.x, $0.y, $0.z) }; o.n = q.n.map { SCNVector3($0.x, $0.y, $0.z) }; o.uv = q.uv.map { CGPoint(x: $0.0, y: $0.1) }; o.idx = q.idx; return SCNNode(o.geometry(m)) }
    /// Frontale curvo, coperchio di metallo, tweeter in un guscio lungo appoggiato sopra e coni dentro anelli torniti.
    static func prow(_ m: SpeakerModel, _ f: Finish, _ q: Dress, _ b: Brand) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, w = m.w / 1000, d = m.d / 1000 - 0.02, whole = m.h / 1000, top = whole - 0.066, plan = Prow.Plan(w: w, d: d, nose: w * 0.36, tail: 0.5), light = f == .bianco
        let chrome = s.skin(0xC6C7C9, 0.26, metal: 0.92), graphite = s.skin(light ? 0xA9ABAE : f == .legno ? 0x85868A : 0x3A3B3E, 0.36, metal: 0.8), slate = s.skin(light ? 0xB9BABC : f == .legno ? 0x4C4D50 : 0x1E1F21, 0.34, metal: 0.7), dark = s.skin(0x131415, 0.5), black = SCNMaterial(); black.lightingModel = .constant; black.isDoubleSided = true; black.diffuse.contents = UIColor(white: 0.02, alpha: 1)
        let paint = f == .legno ? s.skin(0x7E2C20, 0.2, map: Dress.wood(q.tint ?? "7E2C20", from: q.wood), shine: 0.05) : s.skin(light ? 0xF1F1EE : 0x0A0B0C, light ? 0.22 : 0.07)
        let woofer = m.cones.last { $0.mm > 40 } ?? Cone(mm: 165, y: 0.555), Y = woofer.y * whole, R = min(woofer.mm / 1000 * 0.579, w * 0.4), py = (q.port?.y ?? 0.215) * whole, P = (q.port?.d ?? 0.43) * w / 2
        var side = Prow(); side.wall(plan, [(0.006, 0.0035), (0.0075, 0.0012), (0.0105, 0)] + stride(from: 0.0145, to: top - 0.013, by: 0.004).map { ($0, 0) } + [(top - 0.0105, 0)], holes: [(Y, R * 0.86), (py, P * 0.86)]); g.addChildNode(solid(side, paint))
        var foot = Prow(); foot.wall(plan, [(0, 0.008), (0.007, 0.008)]); g.addChildNode(solid(foot, dark))
        var band = Prow(); band.wall(plan, [(top - 0.0105, 0.0008), (top - 0.0098, 0), (top - 0.005, 0), (top - 0.0025, 0.001), (top - 0.001, 0.0035)]); g.addChildNode(solid(band, chrome))
        var lid = Prow(); lid.lid(plan, y: top - 0.001, rise: 0.011, inset: 0.0035); g.addChildNode(solid(lid, slate))
        // Ogni foro ha il suo anello tornito, che esce dalla curva del mobile.
        func ring(_ y: Double, _ r: Double, _ lip: Double) -> Double { let z = plan.front(0) + 0.003, deep = z - plan.front(r) + 0.012; let n = Mesh.turn([(lip, -0.006), (lip + 0.001, 0.0002), (r - 0.0022, 0.0022), (r - 0.0021, 0.0022)], graphite), e = Mesh.turn([(r - 0.0024, 0.0021), (r - 0.0014, 0.003), (r - 0.0003, 0.0022), (r, 0.0008), (r, -deep)], chrome); for k in [n, e] { k.position = SCNVector3(0, y, z); g.addChildNode(k) }; return z }
        let zw = ring(Y, R, R * 0.835); var look = b; look.cone = 0xDADBDD; look.woven = true; look.bullet = true; look.bolts = false; look.ring = nil
        let cone = driver(R * 1.52, nil, look); cone.position = SCNVector3(0, Y, zw - 0.0035); g.addChildNode(cone)
        let zp = ring(py, P, P * 0.86), tube = Mesh.turn([(P * 0.6, -0.1), (P * 0.6, -0.045), (P * 0.64, -0.026), (P * 0.72, -0.011), (P * 0.82, -0.002), (P * 0.88, 0.0006)], s.skin(0x2A2B2D, 0.55)), end = Mesh.turn([(0.0001, -0.09), (P * 0.61, -0.09)], black); for n in [tube, end] { n.position = SCNVector3(0, py, zp); g.addChildNode(n) }
        // Tweeter: tubo lungo e pieno che si assottiglia verso il dorso, filo di metallo davanti e cupola dietro la retina.
        let r = 0.0345, pod = SCNNode(), skin = light ? s.skin(0xC9CACC, 0.3, metal: 0.85) : s.skin(0x18191B, 0.24, metal: 0.55), y = top + 0.0035 + r, z = d / 2 - 0.022
        pod.addChildNode(Mesh.turn([(0.0001, -0.268), (r * 0.1, -0.265), (r * 0.2, -0.254), (r * 0.36, -0.224), (r * 0.54, -0.182), (r * 0.72, -0.134), (r * 0.87, -0.086), (r * 0.965, -0.044), (r, -0.012), (r * 0.995, 0.002), (r * 0.965, 0.009), (r * 0.93, 0.0118)], skin))
        pod.addChildNode(Mesh.turn([(r * 0.85, 0.0105), (r * 0.87, 0.0126), (r * 0.91, 0.0132), (r * 0.935, 0.0116)], chrome)); pod.addChildNode(Mesh.turn([(r * 0.5, 0.004), (r * 0.66, 0.0055), (r * 0.8, 0.0095), (r * 0.86, 0.0108)], dark))
        let dome = Mesh.turn((0...12).map { let t = Double($0) / 12 * .pi / 2; return (r * 0.4 * sin(t) + 0.0001, 0.003 + r * 0.16 * cos(t)) }, s.skin(0x8E9094, 0.22, metal: 0.9)); pod.addChildNode(dome)
        let net = Mesh.turn((0...12).map { let t = Double($0) / 12 * .pi / 2; return (r * 0.55 * sin(t) + 0.0001, 0.0045 + r * 0.24 * cos(t)) }, Dress.stuff("forata", .nero), flat: 1.6, shift: 0.5); net.geometry?.materials.first?.transparency = 0.72; pod.addChildNode(net)
        pod.position = SCNVector3(0, y, z); g.addChildNode(pod)
        let neck = Mesh.shell(0.016, 0.016, 0.09, 0.005, [], dark, dark); neck.position = SCNVector3(0, top + 0.004, z - 0.075); g.addChildNode(neck)
        return g
    }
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
    /// Valvolare: telaio basso, trasformatori dietro, le valvole in vista davanti con il filamento acceso.
    private static func tubes(_ m: AmpModel, _ g: SCNNode, _ dark: SCNMaterial, _ knob: SCNMaterial) -> SCNNode {
        let s = Gloss.current, w = m.w / 1000, h = m.h / 1000, d = m.d / 1000, low = min(0.085, h * 0.4), z = d / 2, steel = s.skin(0xB9B7B2, 0.3, metal: 0.75), iron = s.skin(0x17181A, 0.38), glass = s.skin(0xD9DEE0, 0.05); glass.transparency = 0.34
        let hot = SCNMaterial(), silver = s.skin(0x8B8D90, 0.25, metal: 0.9); hot.lightingModel = .constant; hot.diffuse.contents = UIColor(hex: 0xF08A3C)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ q: Double) { n.position = SCNVector3(x, y, q); g.addChildNode(n) }
        at(Mesh.shell(w, low - 0.012, d, 0.006, [], steel, steel), 0, 0.012, 0); for x in [-1.0, 1] { for q in [-1.0, 1] { g.addChildNode(.rod(0.018, 0.013, dark, x * (w / 2 - 0.04), 0.0065, q * (z - 0.04))) } }
        for x in [-1.0, 1] { at(Mesh.turn([(0.0168, 0), (0.016, 0.002), (0.0152, 0.018), (0.014, 0.02), (0.0001, 0.02)], knob), x * w * 0.32, low * 0.55, z) }
        // Tre trasformatori in fila, quello dell'alimentazione in mezzo.
        let tw = w * 0.27, td = d * 0.34, th = h - low; for i in -1...1 { at(Mesh.shell(tw, i == 0 ? th * 0.94 : th * 0.84, td, 0.006, [], iron, iron), Double(i) * w * 0.315, low, -z + td / 2 + 0.02) }
        func bulb(_ x: Double, _ q: Double, _ r: Double, _ H: Double) {
            at(SCNNode(Mesh.lathe([(r * 0.92, 0), (r * 0.92, H * 0.16), (0.0001, H * 0.16)], dark, sides: 20)), x, low, q); at(SCNNode(Mesh.lathe([(r * 0.5, 0), (r * 0.5, H * 0.5), (0.0001, H * 0.5)], silver, sides: 14)), x, low + H * 0.2, q); at(.rod(r * 0.17, H * 0.05, hot, 0, 0, 0), x, low + H * 0.73, q)
            at(SCNNode(Mesh.lathe([(r * 0.8, H * 0.14), (r, H * 0.3), (r, H * 0.74), (r * 0.72, H * 0.92), (r * 0.3, H * 0.99), (0.0001, H)], glass, sides: 20)), x, low, q)
        }
        let H = min(0.105, (h - low) * 0.86), r = min(0.022, H * 0.24); for i in 0..<4 { bulb((Double(i) - 1.5) * w * 0.21, d * 0.06, r, H) }; for i in 0..<4 { bulb((Double(i) - 1.5) * w * 0.15, z - 0.05, r * 0.5, H * 0.52) }
        return g
    }
    /// Riempie il rack con quello che hai scelto. Se hai un ampli vero, sul suo ripiano c'è il tuo.
    static func fill(_ f: Furniture, _ p: Project, _ g: SCNNode, _ vinyl: Vinyl?) {
        let level = p.ampLevel(f), own = f.id == p.racked?.id ? p.amp.model : nil, s = f.slots
        for (n, q) in f.racks.enumerated() where q != .vuoto {
            // Finché non scegli niente il mobile resta vuoto: gli apparecchi compaiono quando ci sono davvero.
            if q == .ampli, own == nil, f.gear == nil { continue }; if q == .gemello, !p.twin { continue }
            // Il tuo ampli è uno: se sta da un'altra parte, qui non se ne disegna un secondo.
            if q.power, p.amp.model != nil, p.racked == nil { continue }
            let y = s[n].y, x = s[n].x; var o: SCNNode?, deep = 0.0
            if n == level || q == .gemello, let own { o = amp(own); deep = min(0, (f.d - own.d / 1000) / 2 - 0.01) } else { o = gear(q, p, false, vinyl, p.tone(q, in: f)); deep = p.forward(q, in: f) }
            guard let o else { continue }; if !p.isOn(q) { sleep(o, deck: q == .giradischi) }; if let m = q.media { o.name = "raccolta " + m.rawValue }; o.position = SCNVector3(x, y, deep); g.addChildNode(o)
            let z = p.bulk(q), s = blob(min(0.44, max(0.1, z.w)), min(0.34, max(0.07, z.d)), 0.03, 0.4); s.position = SCNVector3(x, y + 0.0015, deep); s.castsShadow = false; g.addChildNode(s)
        }
    }
    /// Amplificatore nelle sue misure, con i comandi tipici del suo genere. Niente loghi.
    /// Col nome, così il tocco sa che è l'ampli anche quando sta dentro un mobile.
    /// Di sera le valvole fanno un po' di luce intorno.
    static func amp(_ m: AmpModel) -> SCNNode { let n = SCNNode(); n.name = "ampli"; n.addChildNode(shaped(m)); if m.kind == .valvole { n.addChildNode(glow(0, m.h / 1000 + 0.06, 0.16)) }; return n }
    /// Le parti che fanno luce di un apparecchio: schermi, spie, strumenti, filamenti.
    static func bright(_ c: SCNNode, deck: Bool) -> Bool { guard let m = c.geometry?.firstMaterial, m.name != Gloss.solid, m.lightingModel == .constant else { return false }; return c.name == "luce" || c.position.z > 0 || deck }
    /// Spento davvero: niente luci, niente valvole calde.
    static func sleep(_ n: SCNNode, deck: Bool = false) { n.enumerateHierarchy { c, _ in if c is Lume { c.isHidden = true } else if bright(c, deck: deck) { c.opacity = 0.03 } } }
    private static let readout: UIImage = { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 768, height: 128), format: f).image { x in UIColor(hex: 0x050709).setFill(); x.fill(CGRect(x: 0, y: 0, width: 768, height: 128))
            func say(_ t: String, _ at: CGFloat, _ y: CGFloat, _ z: CGFloat) { (t as NSString).draw(at: CGPoint(x: at, y: y), withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: z, weight: .medium), .foregroundColor: UIColor(hex: 0xBFE3FF)]) }
            say("HDMI 1", 18, 10, 58); say("-32.5 dB", 470, 10, 58); say("PCM 48 kHz   L C R  SL SR  SW", 20, 84, 30) } }()
    /// La spia di chi sul davanti non ha altro che s'illumina.
    private static let led: [String: SIMD2<Double>] = ["Yamaha A-S501": SIMD2(-0.184, 0.066), "Yamaha A-S801": SIMD2(-0.184, 0.066), "WiiM Amp": SIMD2(-0.070, 0.025)]
    static func lamp(_ x: Double, _ y: Double, _ z: Double, _ hex: UInt32 = 0xFFD9A0, r: Double = 0.0019) -> SCNNode { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); let n = SCNNode(SCNSphere(radius: r), x, y, z); n.name = "luce"; n.castsShadow = false; return n }
    private static func shaped(_ m: AmpModel) -> SCNNode {
        if let q = m.mine { return TubeView.whole(q.plan, q.dress, lit: true) }; if let n = Cotta.amp(m) { if let q = led[m.full] { n.addChildNode(lamp(q.x, q.y, m.d / 2000 + 0.0015)) }; return n }
        let g = SCNNode(), s = Gloss.current, w = m.w / 1000, h = m.h / 1000 - 0.012, d = m.d / 1000, dark = s.skin(0x151618, 0.42), knob = s.skin(["Marantz", "Yamaha", "Technics", "Luxman", "Audiolab", "Arcam", "Rotel", "Hegel", "NAD"].contains(m.brand) ? 0xA9A6A0 : 0x2A2C30, 0.24, metal: 0.7), glass = s.skin(0x050607, 0.05), z = d / 2
        let pale = Set(["Marantz", "Yamaha", "Technics", "Luxman", "Audiolab", "Arcam", "Rotel", "Hegel", "WiiM", "NAD"]).contains(m.brand) && (m.kind != .av || m.brand != "Marantz")
        let face = pale ? s.skin(0xBDBAB4, 0.36, metal: 0.55) : m.kind == .av || m.kind == .piccolo ? s.skin(0x1B1C1F, 0.35) : s.skin(0x2B2D31, 0.34, metal: 0.55)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ q: Double) { n.position = SCNVector3(x, y, q); g.addChildNode(n) }
        func dial(_ x: Double, _ y: Double, _ r: Double, _ deep: Double) { at(Mesh.turn([(r * 1.04, 0), (r, 0.002), (r * 0.97, deep - 0.002), (r * 0.9, deep), (0.0001, deep)], knob), x, y, z + 0.004) }
        if m.kind == .piccolo { at(Mesh.round(w, h, d, k: 5, r: 0.008, dark), 0, 0.008, 0); dial(w * 0.32, 0.008 + h / 2, min(0.02, h * 0.3), 0.012); at(Mesh.shell(w * 0.3, 0.004, 0.003, 0.001, [], glass, glass), -w * 0.16, 0.006 + h / 2, z); g.addChildNode(lamp(-w * 0.28, 0.008 + h / 2, z + 0.002, 0xF4F6FA)); return g }
        if m.kind == .valvole { return tubes(m, g, dark, knob) }
        at(Mesh.shell(w - 0.006, h, d - 0.01, 0.004, [], dark, dark), 0, 0.012, -0.005); at(Mesh.shell(w, h, 0.01, 0.003, [], face, face), 0, 0.012, z)
        for x in [-1.0, 1] { for q in [-1.0, 1] { g.addChildNode(.rod(0.02, 0.013, dark, x * (w / 2 - 0.05), 0.0065, q * (z - 0.05))) } }
        let mid = 0.012 + h / 2, r = min(0.032, h * 0.3)
        /// Due righe di puntini accesi, come sui display dei sintoampli.
        func text(_ W: Double, _ H: Double, _ y: Double, _ q: Double) { let p = SCNPlane(width: W, height: H), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = readout; m.diffuse.mipFilter = .linear; p.materials = [m]; let n = SCNNode(p, 0, y, q); n.name = "luce"; n.castsShadow = false; g.addChildNode(n) }
        // Quelli di fascia alta hanno due strumenti illuminati davanti.
        if Set(["McIntosh", "Accuphase", "Luxman", "Pass Labs"]).contains(m.brand) {
            let lit = SCNMaterial(); lit.lightingModel = .constant; lit.diffuse.contents = UIColor(hex: Surf.night ? 0xF6DDA8 : 0xEFE6CF); let ink = s.skin(0x1A1A1A, 0.6), W = w * 0.2, H = min(0.062, h * 0.42)
            if m.brand == "McIntosh" { at(Mesh.shell(w - 0.02, h - 0.02, 0.002, 0.002, [], glass, glass), 0, 0.022, z + 0.0055) }
            for x in [-1.0, 1] { at(Mesh.shell(W + 0.003, H + 0.003, 0.002, 0.003, [], glass, glass), x * W * 0.62, mid + h * 0.08, z + 0.0065); at(Mesh.shell(W, H, 0.002, 0.003, [], lit, lit), x * W * 0.62, mid + h * 0.08, z + 0.0085); let n = Mesh.shell(0.0014, H * 0.7, 0.001, 0.0002, [], ink, ink); n.eulerAngles.z = 0.55; at(n, x * W * 0.62 + W * 0.05, mid + h * 0.1, z + 0.0102) }
            let k = min(0.024, h * 0.17); for x in [-1.0, 1] { dial(x * w * 0.4, mid, k, 0.022) }; for i in 0..<5 { dial((Double(i) - 2) * w * 0.075, 0.012 + h * 0.13, 0.005, 0.006) }; g.addChildNode(lamp(-w * 0.4, 0.012 + h * 0.13, z + 0.0065, 0xE2503C)); return g
        }
        switch m.kind {
        case .av: text(w * 0.36, h * 0.16, mid + h * 0.02, z + 0.0092); dial(-w * 0.38, mid, r, 0.022); dial(w * 0.38, mid, r, 0.022); at(Mesh.shell(w * 0.42, h * 0.34, 0.003, 0.002, [], glass, glass), 0, mid + h * 0.02, z + 0.0055); for i in 0..<6 { dial((Double(i) - 2.5) * w * 0.055, 0.012 + h * 0.2, 0.004, 0.003) }
        case .integrato: g.addChildNode(lamp(-w * 0.4, mid - r * 0.8, z + 0.0055)); dial(w * 0.32, mid, r, 0.024); dial(-w * 0.4, mid, r * 0.42, 0.012); for i in 0..<4 { dial(-w * 0.24 + Double(i) * w * 0.09, mid, r * 0.36, 0.011) }
        case .finale: g.addChildNode(lamp(w * 0.42, mid - 0.018, z + 0.0055, 0x7FC4FF)); for i in 0..<14 { at(Mesh.shell(0.004, h * 0.62, 0.004, 0.001, [], dark, dark), (Double(i) - 6.5) * w * 0.03, 0.012 + h * 0.19, z + 0.006) }; dial(w * 0.42, mid, 0.008, 0.004)
        case .piccolo, .valvole: break
        }
        return g
    }
}
