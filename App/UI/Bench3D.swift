import SceneKit
import SwiftUI

/// Il banco dove si montano gli apparecchi: scocca, viti, griglie, manopole, tasti, vetri, prese e scritte.
/// Il centro del frontale è lo zero: x a destra, y in alto, in metri.
final class Bench {
    let g = SCNNode(), s = Gloss.current, w: Double, h: Double, d: Double, foot: Double, H: Double, F: Double, cy: Double
    var face: UInt32, pale: Bool
    let steel: SCNMaterial, rubber: SCNMaterial, glass: SCNMaterial, gap: SCNMaterial, gold: SCNMaterial
    init(_ w: Double, _ h: Double, _ d: Double, foot: Double, face: UInt32) {
        self.w = w; self.h = h; self.d = d; self.foot = foot; H = h - foot; F = d / 2; cy = foot + (h - foot) / 2; self.face = face; let m = (face >> 16 & 255) + (face >> 8 & 255) + (face & 255); pale = m > 330
        steel = s.skin(0xD2D3D5, 0.2, metal: 0.95); rubber = s.skin(0x0D0E0F, 0.8); glass = s.skin(0x050608, 0.05, shine: 0.05); gap = s.skin(0x060607, 0.9); gold = s.skin(0xD9B45B, 0.22, metal: 0.95)
    }
    /// Alluminio spazzolato: righe sottili tutte nello stesso verso, come lascia la macchina.
    private static var brushed: [UInt32: UIImage] = [:]
    func brush(_ hex: UInt32, _ rough: Double = 0.36, metal: Double = 0.62) -> SCNMaterial {
        let i = Bench.brushed[hex] ?? {
            let N = 256; var px = [UInt8](repeating: 255, count: N * N * 4), r = Surf.RNG(s: 91), line = [Double](repeating: 0, count: N); for k in 0..<N { line[k] = r.next() - 0.5 }
            for y in 0..<N { for x in 0..<N { let k: Double = 1 + line[x] * 0.10 + (r.next() - 0.5) * 0.025; for j in 0..<3 { let c = Double(hex >> UInt32(16 - 8 * j) & 255); px[(y * N + x) * 4 + j] = UInt8(max(0, min(255, c * k))) } } }
            let i = Surf.bitmap(px, N, N).map { UIImage(cgImage: $0) } ?? UIImage(); Bench.brushed[hex] = i; return i
        }()
        return s.skin(0xFFFFFF, rough, metal: metal, map: i, zoom: 9)
    }
    func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
    /// Sul frontale, con `out` millesimi di sporgenza.
    func on(_ n: SCNNode, _ x: Double, _ y: Double, _ out: Double = 0) { at(n, x, cy + y, F + out) }
    func plane(_ a: Double, _ b: Double, _ m: SCNMaterial, _ r: Double = 0.001) -> SCNNode { let p = SCNPlane(width: a, height: b); p.cornerRadius = r; p.cornerSegmentCount = 8; p.materials = [m]; let n = SCNNode(p); n.castsShadow = false; return n }
    func glow(_ hex: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); return m }

    // Scocca
    /// Mobile dietro, fessura scura, frontale spesso con lo spigolo che prende luce.
    func chassis(_ lid: UInt32 = 0x1B1C1F, front: SCNMaterial, thick: Double = 0.009, r: Double = 0.003, wide: Double = 1, vents: Int = 2, screws: Bool = true) {
        let body = s.skin(lid, 0.5, metal: 0.25), b = w * wide
        at(Mesh.shell(b, H - 0.002, d - thick - 0.0015, 0.0025, [], body, body), 0, foot, -(thick + 0.0015) / 2)
        at(Mesh.shell(b - 0.004, H - 0.005, 0.003, 0.001, [], gap, gap), 0, foot + 0.0015, F - thick - 0.0005)
        at(Mesh.shell(w, H, thick, r, [], front, front), 0, foot, F - thick / 2)
        let hi = s.skin(pale ? 0xFFFFFF : 0x6D7076, 0.2, metal: 0.8); for y in [foot + H - 0.0007, foot + 0.0007] { at(.box(w - 2 * r - 0.001, 0.0006, 0.0006, 0.0002, hi, 0, 0, 0), 0, y, F - 0.0002) }
        if vents > 0 { lidVents(b, vents) }
        if screws, H > 0.03 {
            let all = SCNNode(); for x in [-1.0, 1] { for z in [-0.34, 0.24] { let k = SCNNode.rod(0.0034, 0.0014, steel, x * (b / 2 + 0.0004), foot + H * 0.3, z * d); k.eulerAngles.z = .pi / 2; all.addChildNode(k); let c = SCNNode.rod(0.0014, 0.0004, gap, x * (b / 2 + 0.0012), foot + H * 0.3, z * d); c.eulerAngles.z = .pi / 2; all.addChildNode(c) } }; g.addChildNode(all.flattenedClone())
        }
    }
    /// Le feritoie sul coperchio, per far uscire il calore.
    private func lidVents(_ b: Double, _ groups: Int) {
        let W = b * 0.9, D = d * 0.72, m = Bench.sheet("griglia\(groups)\(Int(w * 1000))\(Int(d * 1000))", W, D) { k in
            let n = groups == 1 ? 18 : 12, step = 0.0062, tall = D * 0.42
            for q in 0..<groups { let c = groups == 1 ? 0 : (Double(q) - Double(groups - 1) / 2) * W * 0.5; for r in [-1.0, 1] { for i in 0..<n { let x = c + (Double(i) - Double(n - 1) / 2) * step; k.slot(x, r * tall * 0.58, 0.0026, tall, 0x030304, 1); k.slot(x + 0.0017, r * tall * 0.58, 0.0005, tall * 0.96, 0xFFFFFF, 0.16) } } }
        }
        let n = plane(W, D, m); n.eulerAngles.x = -.pi / 2; at(n, 0, foot + H - 0.0016, -0.008)
    }
    /// Piedini torniti: gomma sotto, anello di metallo intorno.
    func feet(_ r: Double, _ m: SCNMaterial? = nil, x k: Double = 0.38, z q: Double = 0.36) {
        for x in [-1.0, 1] { for z in [-1.0, 1] { let c = SCNNode(Mesh.lathe([(0.0001, 0), (r * 0.8, 0), (r * 0.82, foot * 0.18), (r * 0.98, foot * 0.2), (r, foot * 0.34), (r * 0.96, foot), (0.0001, foot)], m ?? rubber, sides: 32)); at(c, x * w * k, 0, z * d * q) } }
    }

    // Comandi
    /// Manopola: base scura che la stacca dal pannello, fianco zigrinato, faccia piatta e tacca.
    func knob(_ x: Double, _ y: Double, _ r: Double, _ deep: Double, _ hex: UInt32, ring: UInt32? = nil, mark: UInt32? = nil, fine: Bool = true) {
        on(plane(r * 2.3, r * 2.3, gap, r * 1.15), x, y, 0.0004)
        if let c = ring { on(Mesh.turn([(r * 1.22, 0), (r * 1.22, 0.0012), (r * 1.08, 0.002), (r * 1.06, 0)], s.skin(c, 0.16, metal: 0.95)), x, y, 0.0002) }
        let side = fine ? Bench.fluted(hex, s) : s.skin(hex, 0.24, metal: 0.75), cap = s.skin(hex, 0.2, metal: 0.8)
        on(Mesh.turn([(r * 0.97, 0), (r, 0.0008), (r, deep - 0.0022), (r * 0.985, deep - 0.0012)], side), x, y, 0.0005); on(Mesh.turn([(r * 0.985, deep - 0.0012), (r * 0.94, deep - 0.0003), (r * 0.9, deep), (r * 0.84, deep - 0.0002), (0.0001, deep - 0.0005)], cap), x, y, 0.0005)
        let m = mark ?? (((hex >> 8) & 255) > 120 ? 0x1A1B1D : 0xF2F2F0); on(.box(max(0.0009, r * 0.06), r * 0.36, 0.0006, 0.0002, s.skin(m, 0.5), 0, 0, 0), x, y + r * 0.66, deep + 0.0005)
    }
    private static var flutes: [UInt32: UIImage] = [:]
    private static func fluted(_ hex: UInt32, _ s: Gloss) -> SCNMaterial {
        let i = flutes[hex] ?? { let N = 512; var px = [UInt8](repeating: 255, count: N * 4 * 4); for x in 0..<N { let k: Double = 0.72 + 0.34 * pow(0.5 + 0.5 * sin(Double(x) / Double(N) * 64 * 2 * .pi), 0.7); for y in 0..<4 { for j in 0..<3 { px[(y * N + x) * 4 + j] = UInt8(min(255, Double(hex >> UInt32(16 - 8 * j) & 255) * k)) } } }; let i = Surf.bitmap(px, N, 4).map { UIImage(cgImage: $0) } ?? UIImage(); flutes[hex] = i; return i }()
        return s.skin(0xFFFFFF, 0.3, metal: 0.7, map: i)
    }
    /// Tasto rettangolare nel suo incasso.
    func key(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ m: SCNMaterial, out: Double = 0.0035) { on(plane(a + 0.0014, b + 0.0014, gap, 0.0014), x, y, 0.0003); on(.box(a, b, out * 2, 0.0012, m, 0, 0, 0), x, y, 0.0002) }
    /// Tasto tondo, appena bombato.
    func button(_ x: Double, _ y: Double, _ r: Double, _ m: SCNMaterial, out: Double = 0.003) { on(plane(r * 2.35, r * 2.35, gap, r * 1.17), x, y, 0.0003); on(Mesh.turn([(r, 0), (r, out - 0.0008), (r * 0.9, out), (r * 0.5, out + 0.0003), (0.0001, out + 0.0004)], m), x, y, 0.0004) }
    /// Presa per le cuffie: bordo di metallo e buco vero.
    func jack(_ x: Double, _ y: Double, _ r: Double, _ m: SCNMaterial) { on(Mesh.turn([(r, 0), (r * 0.98, 0.0016), (r * 0.72, 0.0022), (r * 0.6, 0.0014), (r * 0.58, 0.0002)], m), x, y, 0.0003); on(plane(r * 1.22, r * 1.22, gap, r * 0.61), x, y, 0.0006) }
    func lamp(_ x: Double, _ y: Double, _ hex: UInt32, _ r: Double = 0.0014) { on(plane(r * 3.4, r * 3.4, Bench.halo(hex), r * 1.7), x, y, 0.0005); on(plane(r * 2, r * 2, glow(hex), r), x, y, 0.0007) }
    private static var halos: [UInt32: UIImage] = [:]
    private static func halo(_ hex: UInt32) -> SCNMaterial {
        let i = halos[hex] ?? { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false; let i = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: f).image { x in let c = UIColor(hex: hex); if let q = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c.withAlphaComponent(0.6).cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) { x.cgContext.drawRadialGradient(q, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: []) } }; halos[hex] = i; return i }()
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = i; m.blendMode = .alpha; m.writesToDepthBuffer = false; return m
    }
    /// Schermo: cornice nera incassata, bordo sottile che luccica, immagine sotto il vetro.
    func screen(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ m: SCNMaterial?, rim: Double = 0.003, r: Double = 0.002, edge: Bool = true) {
        if edge { on(plane(a + rim * 2 + 0.0012, b + rim * 2 + 0.0012, s.skin(pale ? 0x8D8F93 : 0x4A4D52, 0.25, metal: 0.8), r + 0.0006), x, y, 0.0002) }
        on(plane(a + rim * 2, b + rim * 2, glass, r), x, y, 0.0004); if let m { on(plane(a, b, m, 0.0008), x, y, 0.0007) }
    }

    // Scritte stampate
    /// Un foglio trasparente grande quanto il frontale su cui si stampano scritte e tacche.
    func print(_ k: String, _ f: @escaping (Ink) -> Void) { on(plane(w, H, Bench.sheet(k + "\(pale)", w, H, f)), 0, 0, 0.0002) }
    var legend: UInt32 { pale ? 0x2A2B2E : 0xD9DADC }
    private static var sheets: [String: UIImage] = [:]
    static func sheet(_ k: String, _ w: Double, _ h: Double, _ f: (Ink) -> Void) -> SCNMaterial {
        let i = sheets[k] ?? { let K = min(3600.0, 2048 / max(w, h)), q = UIGraphicsImageRendererFormat.plain(); q.scale = 1; q.opaque = false; let i = UIGraphicsImageRenderer(size: CGSize(width: w * K, height: h * K), format: q).image { x in f(Ink(c: x.cgContext, k: K, w: w, h: h)) }; sheets[k] = i; return i }()
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = i; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.diffuse.intensity = Surf.night ? 0.4 : 1; m.blendMode = .alpha; m.writesToDepthBuffer = false; return m
    }
    /// La penna: misure in metri dal centro del foglio.
    struct Ink { let c: CGContext, k: Double, w: Double, h: Double
        private func X(_ x: Double) -> Double { (x + w / 2) * k }
        private func Y(_ y: Double) -> Double { (h / 2 - y) * k }
        func slot(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ hex: UInt32, _ alpha: Double) { UIColor(hex: hex).withAlphaComponent(alpha).setFill(); let r = CGRect(x: X(x - a / 2), y: Y(y + b / 2), width: a * k, height: b * k), q = min(a, b) * k / 2; c.addPath(CGPath(roundedRect: r, cornerWidth: q, cornerHeight: q, transform: nil)); c.fillPath() }
        func dot(_ x: Double, _ y: Double, _ r: Double, _ hex: UInt32) { UIColor(hex: hex).setFill(); c.fillEllipse(in: CGRect(x: X(x - r), y: Y(y + r), width: r * 2 * k, height: r * 2 * k)) }
        func ring(_ x: Double, _ y: Double, _ r: Double, _ t: Double, _ hex: UInt32) { UIColor(hex: hex).setStroke(); c.setLineWidth(t * k); c.strokeEllipse(in: CGRect(x: X(x - r), y: Y(y + r), width: r * 2 * k, height: r * 2 * k)) }
        /// Tacche intorno a una manopola, da sette a cinque come le ore.
        func ticks(_ x: Double, _ y: Double, _ r: Double, _ n: Int, _ hex: UInt32) { for i in 0..<n { let a = (225 - 270 * Double(i) / Double(n - 1)) * .pi / 180; dot(x + cos(a) * r, y + sin(a) * r, i % 5 == 0 ? 0.0006 : 0.0004, hex) } }
        /// `size` è l'altezza vera delle lettere stampate.
        func text(_ t: String, _ x: Double, _ y: Double, _ size: Double, _ hex: UInt32, left: Bool = false, _ weight: UIFont.Weight = .medium) { let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size * k * 1.4, weight: weight), .foregroundColor: UIColor(hex: hex), .kern: size * k * 0.12], z = (t as NSString).size(withAttributes: a); (t as NSString).draw(at: CGPoint(x: left ? X(x) : X(x) - z.width / 2, y: Y(y) - z.height / 2), withAttributes: a) }
    }
}
