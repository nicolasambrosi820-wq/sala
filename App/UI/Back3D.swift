import SceneKit
import SwiftUI

// Il retro degli apparecchi: il pannello, e ogni presa fatta com'è davvero, col suo metallo, il suo isolante e il foro che entra.

extension Mesh {
    /// Un pomello zigrinato attorno all'asse Y: `n` denti, da `a` a `b`, coi bordi smussati.
    static func knurl(_ r: Double, _ a: Double, _ b: Double, _ n: Int, _ m: SCNMaterial, bite: Double = 0.07) -> SCNGeometry {
        var o = Mesh(); let c = (b - a) * 0.09, rows: [(Double, Double, Double)] = [(a, 0.90, -0.7), (a + c, 1, 0), (b - c, 1, 0), (b, 0.90, 0.7)], S = n * 4
        for (y, k, up) in rows { for i in 0...S { let t = Double(i) / Double(S) * 2 * .pi, w = [0.0, 1, 1, 0][i % 4], q = r * k * (1 - bite * (1 - w)), lean = [0.35, -0.12, 0.12, -0.35][i % 4], u = t + lean; o.p.append(SCNVector3(q * cos(t), y, q * sin(t))); let f = (1 - up * up).squareRoot(); o.n.append(SCNVector3(cos(u) * f, up, sin(u) * f)); o.uv.append(CGPoint(x: Double(i) / Double(S), y: y)) } }
        let w = Int32(S + 1); for j in 0..<Int32(rows.count - 1) { for i in 0..<Int32(S) { let p = j * w + i; o.idx += [p, p + w, p + 1, p + 1, p + w, p + w + 1] } }
        for (y, k, s) in [(a, 0.90, -1.0), (b, 0.90, 1.0)] { let z = Int32(o.p.count); o.p.append(SCNVector3(0, y, 0)); o.n.append(SCNVector3(0, s, 0)); o.uv.append(.zero); for i in 0...S { let t = Double(i) / Double(S) * 2 * .pi, q = r * k * (i % 4 == 0 || i % 4 == 3 ? 1 - bite : 1); o.p.append(SCNVector3(q * cos(t), y, q * sin(t))); o.n.append(SCNVector3(0, s, 0)); o.uv.append(.zero) }; for i in 1...Int32(S) { o.idx += [z, z + i, z + i + 1] } }
        m.isDoubleSided = true; return o.geometry(m)
    }
}
/// Mette le prese su un pannello. `z` è dove comincia il pannello; tutto esce verso chi guarda da dietro.
@MainActor struct Pannello {
    let g = SCNNode(), s = Gloss.current, z: Double
    let red, white, gold, black, blue, steel, hole, iron, orange: SCNMaterial
    init(_ z: Double) {
        self.z = z; let s = Gloss.current; red = s.skin(0xB3201C, 0.3); white = s.skin(0xECEBE7, 0.34); gold = s.skin(0xD9B45B, 0.2, metal: 0.95); black = s.skin(0x101113, 0.42); blue = s.skin(0x5B4AA8, 0.34); steel = s.skin(0xC2C5CA, 0.24, metal: 0.9); hole = s.skin(0x020203, 0.9); iron = s.skin(0x2A2C30, 0.35, metal: 0.6); orange = s.skin(0xD9702A, 0.34)
    }
    func put(_ q: SCNGeometry, _ x: Double, _ y: Double, turn: Double = 0) { let n = SCNNode(q); n.position = SCNVector3(x, y, z); n.eulerAngles = SCNVector3(-Double.pi / 2, 0, turn); g.addChildNode(n) }
    func spin(_ x: Double, _ y: Double, _ p: [(Double, Double)], _ m: SCNMaterial, _ sides: Int = 32) { put(Mesh.lathe(p, m, sides: sides), x, y) }
    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: Double, _ b: Double, _ m: SCNMaterial, r: Double = 0.0004) { g.addChildNode(.box(w, h, b - a, r, m, x, y, z - (a + b) / 2)) }
    /// Il dado a sei lati che tiene la presa.
    func nut(_ x: Double, _ y: Double, _ r: Double, _ h: Double, _ m: SCNMaterial) { let c = SCNCylinder(radius: r, height: h); c.radialSegmentCount = 6; c.materials = [m]; let n = SCNNode(c, x, y, z - h / 2); n.eulerAngles = SCNVector3(-Double.pi / 2, 0, 0); g.addChildNode(n); spin(x, y, [(r * 0.86, h), (r * 0.80, h + 0.0003), (0.0001, h + 0.0003)], m) }
    /// RCA: dado, colletto d'oro cavo, isolante colorato in fondo e il foro per il puntale.
    func rca(_ x: Double, _ y: Double, _ m: SCNMaterial) {
        nut(x, y, 0.0068, 0.0015, steel)
        spin(x, y, [(0.0052, 0.0016), (0.0050, 0.0026), (0.00425, 0.0030), (0.00425, 0.0094), (0.0040, 0.0098), (0.0035, 0.0098), (0.0034, 0.0092), (0.0034, 0.0030)], gold, 36)
        spin(x, y, [(0.0034, 0.0078), (0.0032, 0.0082), (0.0017, 0.0082), (0.0015, 0.0078), (0.0015, 0.0040)], m, 28); spin(x, y, [(0.0015, 0.0052), (0.0001, 0.0052)], hole, 16)
    }
    /// Morsetto: rondella, perno d'oro, pomello zigrinato e il foro per la banana in punta.
    func post(_ x: Double, _ y: Double, _ m: SCNMaterial) {
        spin(x, y, [(0.0092, 0), (0.0092, 0.0018), (0.0084, 0.0026), (0.0001, 0.0026)], m, 40); spin(x, y, [(0.0052, 0.0026), (0.0052, 0.0044), (0.0042, 0.0048), (0.0042, 0.0074)], gold)
        put(Mesh.knurl(0.0080, 0.0070, 0.0196, 18, m), x, y); spin(x, y, [(0.0060, 0.0196), (0.0058, 0.0210), (0.0050, 0.0216), (0.0026, 0.0216), (0.0022, 0.0210), (0.0022, 0.0120)], gold); spin(x, y, [(0.0022, 0.0150), (0.0001, 0.0150)], hole, 16)
    }
    func gnd(_ x: Double, _ y: Double) { nut(x, y, 0.0062, 0.0020, steel); spin(x, y, [(0.0026, 0.002), (0.0026, 0.0062)], steel); put(Mesh.knurl(0.0066, 0.0058, 0.0128, 22, gold), x, y); spin(x, y, [(0.0040, 0.0128), (0.0036, 0.0136), (0.0001, 0.0138)], gold) }
    /// La vaschetta della corrente coi tre contatti.
    func iec(_ x: Double, _ y: Double) {
        for (a, b, w, h) in [(0.0, 0.0125, 0.031, 0.0022), (0.0, -0.0125, 0.031, 0.0022)] { box(x + a, y + b, w, h, 0, 0.0036, black) }; for k in [-1.0, 1] { box(x + k * 0.0144, y, 0.0022, 0.026, 0, 0.0036, black); let n = SCNNode.box(0.0075, 0.0022, 0.0034, 0.0003, black, x + k * 0.0122, y + 0.0098, z - 0.0018); n.eulerAngles.z = Float(-k * 0.75); g.addChildNode(n); spin(x + k * 0.0195, y, [(0.0036, 0), (0.0034, 0.0012), (0.0001, 0.0014)], steel, 20) }
        box(x, y, 0.042, 0.027, 0, 0.0014, black, r: 0.0006); box(x, y, 0.0268, 0.0228, 0.0013, 0.0017, hole); for (a, b) in [(-0.007, -0.0025), (0, 0.0035), (0.007, -0.0025)] { box(x + a, y + b, 0.0019, 0.0055, 0.0016, 0.0044, steel, r: 0.0002) }
    }
    func screw(_ x: Double, _ y: Double, _ r: Double = 0.0028) { spin(x, y, [(r, 0), (r * 0.96, 0.0009), (r * 0.72, 0.0015), (0.0001, 0.0018)], steel, 24); box(x, y, r * 1.1, r * 0.24, 0.0012, 0.0019, hole, r: 0.0001); box(x, y, r * 0.24, r * 1.1, 0.0012, 0.0019, hole, r: 0.0001) }
    /// Una cornice di metallo con dentro il buio: USB, HDMI, rete.
    func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ m: SCNMaterial, _ t: Double = 0.0007, _ out: Double = 0.0016) { box(x, y, w - t, h - t, 0, 0.0005, hole); for k in [-1.0, 1] { box(x, y + k * (h - t) / 2, w, t, 0, out, m, r: 0.0002); box(x + k * (w - t) / 2, y, t, h, 0, out, m, r: 0.0002) } }
    func draw(_ q: Presa) {
        let x = q.at.x, y = q.at.y
        switch q.look {
        case .rca: for t in q.tips { rca(x + t.by.x, y + t.by.y, t.part == .rosso ? red : t.part == .bianco ? white : blue) }
        case .morsetto: for t in q.tips { post(x + t.by.x, y + t.by.y, t.part == .piu ? red : black) }
        case .massa: gnd(x, y)
        case .corrente: iec(x, y)
        case .ottica:
            box(x, y, 0.0122, 0.0118, 0, 0.0016, black, r: 0.0008); box(x, y, 0.0090, 0.0086, 0.0014, 0.0019, iron, r: 0.0005); box(x, y + 0.0030, 0.0078, 0.0005, 0.0018, 0.0021, hole)
        case .coax: rca(x, y, orange)
        case .rc: rca(x, y, black)
        case .xlr:
            for b in q.key == "xlrv" ? [SIMD2(0, 0.013), SIMD2(0, -0.013)] : [SIMD2(0.013, 0), SIMD2(-0.013, 0)] { let u = x + b.x, v = y + b.y
                spin(u, v, [(0.0122, 0), (0.0122, 0.0014), (0.0112, 0.0024), (0.0094, 0.0024), (0.0090, 0.0018), (0.0090, 0.0008)], steel, 48); spin(u, v, [(0.0090, 0.0012), (0.0001, 0.0012)], black, 40); for a in [0.52, 2.62, 4.71] { spin(u + cos(a) * 0.0047, v + sin(a) * 0.0047, [(0.0017, 0.0013), (0.0015, 0.0015), (0.0009, 0.0015)], gold, 16); spin(u + cos(a) * 0.0047, v + sin(a) * 0.0047, [(0.0010, 0.00145), (0.0001, 0.00145)], hole, 12) }; box(u, v + 0.0098, 0.0050, 0.0030, 0.0012, 0.0032, iron, r: 0.0005) }
        case .usb: frame(x, y, 0.0144, 0.0068, steel); box(x, y + 0.0012, 0.0112, 0.0017, 0.0002, 0.0012, white)
        case .usbb: frame(x, y, 0.0118, 0.0112, steel); box(x, y, 0.0056, 0.0034, 0.0002, 0.0012, white)
        case .hdmi: frame(x, y, 0.0160, 0.0062, steel); box(x, y, 0.0108, 0.0013, 0.0002, 0.0012, iron)
        case .lan: frame(x, y, 0.0160, 0.0142, steel); for i in 0..<8 { box(x - 0.0042 + Double(i) * 0.0012, y + 0.0040, 0.0005, 0.0030, 0.0004, 0.0010, gold, r: 0.0001) }; for k in [-1.0, 1] { box(x + k * 0.0056, y - 0.0052, 0.0022, 0.0014, 0.0004, 0.0012, k < 0 ? s.skin(0x2F6B3A, 0.3) : s.skin(0x8A6A22, 0.3)) }
        case .ant:
            // L'antenna avvitata, girata in su.
            nut(x, y, 0.0048, 0.0016, gold); spin(x, y, [(0.0036, 0.0016), (0.0036, 0.0070)], gold); spin(x, y, [(0.0046, 0.0064), (0.0050, 0.0072), (0.0050, 0.0150), (0.0001, 0.0158)], black, 28); let n = SCNNode(Mesh.lathe([(0.0001, 0), (0.0046, 0), (0.0048, 0.0040), (0.0040, 0.0100), (0.0036, 0.0700), (0.0030, 0.0760), (0.0001, 0.0775)], black, sides: 28)); n.position = SCNVector3(x, y, z - 0.0112); g.addChildNode(n)
        case .jack: nut(x, y, 0.0040, 0.0012, steel); spin(x, y, [(0.0028, 0.0012), (0.0026, 0.0022), (0.0019, 0.0022), (0.0018, 0.0010)], steel, 24); spin(x, y, [(0.0019, 0.0014), (0.0001, 0.0014)], hole, 16)
        case .rs: frame(x, y, 0.0180, 0.0088, steel, 0.0008, 0.0046); box(x, y, 0.0160, 0.0068, 0.0004, 0.0024, black); for r in 0..<2 { for i in 0..<(5 - r) { spin(x - 0.0055 + Double(i) * 0.00275 + Double(r) * 0.0014, y + 0.0014 - Double(r) * 0.0028, [(0.0005, 0.0024), (0.0005, 0.0026), (0.0001, 0.0026)], gold, 8) } }; for k in [-1.0, 1] { nut(x + k * 0.0125, y, 0.0026, 0.0046, steel) }
        case .sw: frame(x, y, 0.0122, 0.0152, black, 0.0012, 0.0022); let n = SCNNode.box(0.0096, 0.0124, 0.0030, 0.0006, black, x, y, z - 0.0018); n.eulerAngles.x = 0.14; g.addChildNode(n); box(x, y + 0.0036, 0.0006, 0.0026, 0.0030, 0.0038, white)
        case .volt: frame(x, y, 0.0200, 0.0086, black, 0.0010, 0.0014); box(x - 0.0038, y, 0.0078, 0.0054, 0.0004, 0.0022, red)
        case .fuse: spin(x, y, [(0.0080, 0), (0.0080, 0.0022), (0.0068, 0.0030), (0.0064, 0.0100), (0.0056, 0.0108), (0.0001, 0.0108)], black, 40); box(x, y, 0.0090, 0.0012, 0.0100, 0.0110, hole)
        case .slot: box(x, y, 0.040, 0.066, 0, 0.0012, iron, r: 0.0005); for k in [-1.0, 1] { screw(x, y + k * 0.0282, 0.0024); for i in 0..<5 { box(x + k * 0.007, y - 0.012 + Double(i) * 0.006, 0.010, 0.0016, 0.0011, 0.0014, hole) } }
        case .post: post(x, y, black)
        case .cavo:
            // Il cavo esce dal pannello col suo gommino e scende.
            spin(x, y, [(0.0084, 0), (0.0084, 0.0024), (0.0066, 0.0030), (0.0060, 0.0130), (0.0048, 0.0150), (0.0001, 0.0150)], black, 32); let p = Mesh.smooth([SIMD3(x, y, z - 0.012), SIMD3(x, y - 0.002, z - 0.024), SIMD3(x - 0.004, y * 0.55, z - 0.036), SIMD3(x - 0.008, 0.006, z - 0.040)], 16); g.addChildNode(SCNNode(Mesh.tube(p, 0.0036, black, sides: 16)))
        case .cavo8: frame(x, y, 0.0206, 0.0124, black, 0.0012, 0.0016); for k in [-1.0, 1] { spin(x + k * 0.0042, y, [(0.0013, 0.0004), (0.0013, 0.0016), (0.0001, 0.0016)], steel, 14) }
        }
    }
}
extension Presa {
    /// Quanto è larga e alta con quello che ci sta intorno, per scrivere il nome senza coprirla.
    var halo: (x: Double, up: Double, down: Double) {
        let r: Double = switch look { case .morsetto: 0.0092; case .post: 0.0092; case .rca, .coax, .rc: 0.0068; case .massa: 0.0068; case .corrente: 0.0140; case .xlr: 0.0122; case .lan: 0.0075; case .sw: 0.0080; case .slot: 0.034; case .fuse, .cavo: 0.0085; case .ottica, .usbb: 0.006; default: 0.0044 }
        let dx = tips.map { abs($0.by.x) }.max() ?? (look == .xlr && key != "xlrv" ? 0.013 : 0), up = tips.map(\.by.y).max() ?? (key == "xlrv" ? 0.013 : 0), down = tips.map(\.by.y).min() ?? (key == "xlrv" ? -0.013 : 0); return (dx + (look == .corrente ? 0.021 : r), up + r, r - down)
    }
    /// La scritta sul pannello. Le sigle sono quelle che si leggono su tutti gli apparecchi.
    var print: String {
        switch look { case .ottica: label.isEmpty ? "OPT" : "OPT " + label; case .coax: label.isEmpty ? "COAX" : "COAX " + label; case .usb: "USB"; case .usbb: "USB-B"; case .hdmi: "HDMI"; case .lan: "LAN"; case .ant: "ANT"; case .jack, .rc, .post, .slot, .cavo, .cavo8: ""; case .rs: "RS-232"; case .sw: "POWER"; case .volt: "Ω"; case .fuse: "FUSE"; default: label.uppercased() }
    }
}
extension Objects3D {
    /// Il pannello posteriore coi suoi attacchi.
    @MainActor static func rear(_ q: Gear, _ p: Project) -> SCNNode? {
        guard !q.mute else { return nil }; let m = q.power ? p.amp.model : nil; if m?.full == Project.classic || m?.mine != nil { return nil } // il suo retro è già nel modello
        let b = p.bulk(q), true_ = m.flatMap { Retro.of($0) }?.seen == true, low = q == .giradischi ? 0.032 : min(0.02, b.h * 0.16), h = q == .giradischi ? 0.036 : b.h - low - (true_ ? 0.003 : min(0.014, b.h * 0.1)), w = b.w * (q == .giradischi ? 0.5 : true_ ? 0.985 : 0.94), x0 = q == .giradischi ? -b.w * 0.2 : 0, z = -b.d / 2 - 0.003
        let k = Pannello(z - 0.002), g = k.g, plate = k.s.skin(0x1D1F22, 0.5, metal: 0.35), n = Mesh.shell(w, h, 0.004, 0.002, [], plate, plate); n.position = SCNVector3(x0, low, z); g.addChildNode(n)
        let l = p.jacks(q).map { j in var j = j; if j.label.isEmpty { j.label = jackName(j.key, q) }; return j }; l.forEach(k.draw)
        // Le viti dove non c'è niente, e in basso le feritoie dell'aria.
        func open(_ x: Double, _ y: Double, _ r: Double) -> Bool { !l.contains { abs($0.at.x - x) < $0.halo.x + r && y - $0.at.y < $0.halo.up + r && $0.at.y - y < $0.halo.down + r } }
        for x in [-1.0, -0.34, 0.34, 1] { for y in [0.006, h - 0.006] where open(x0 + x * (w / 2 - 0.007), low + y, 0.003) { k.screw(x0 + x * (w / 2 - 0.007), low + y) } }
        if h > 0.095 { let many = Int(w * 0.5 / 0.012); for i in 0..<many { let x = x0 + (Double(i) - Double(many - 1) / 2) * 0.012; if open(x, low + 0.011, 0.005) { k.box(x, low + 0.011, 0.0046, 0.010, 0, 0.0006, k.hole, r: 0.0002) } } }
        // Tanti pezzi piccoli fermi: uniti in uno solo pesano poco.
        let o = SCNNode(); o.addChildNode(g.flattenedClone())
        // Le scritte stanno sul pannello: da vicino si leggono, da lontano no.
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false; let K = min(4200.0, 2040 / w), img = UIGraphicsImageRenderer(size: CGSize(width: w * K, height: h * K), format: f).image { _ in
            func font(_ z: Double) -> UIFont { .systemFont(ofSize: z * K, weight: .semibold) }
            func wide(_ t: String, _ z: Double) -> Double { Double((t as NSString).size(withAttributes: [.font: font(z)]).width) / K }
            func text(_ t: String, _ x: Double, _ y: Double, _ z: Double, _ ink: Double = 1) { let a: [NSAttributedString.Key: Any] = [.font: font(z), .foregroundColor: UIColor(hex: Objects3D.shade(0xF1EFE8, ink))], b = (t as NSString).size(withAttributes: a); (t as NSString).draw(at: CGPoint(x: (w / 2 - (x - x0)) * K - b.width / 2, y: (h - (y - low)) * K - b.height / 2), withAttributes: a) }
            /// Ogni nome ha lo spazio della sua presa: se non ci sta va su due righe, poi si stringe. Mai uno sopra l'altro.
            func label(_ j: Presa) {
                let t = j.print; guard !t.isEmpty else { return }; let a = j.halo, near = l.filter { $0 != j && abs($0.at.y - j.at.y) < a.up + 0.006 }.map { abs($0.at.x - j.at.x) }.min() ?? 0.08, room = min(0.046, max(a.x * 2, min(near, near * 2 - a.x * 2)) * 0.94), big = 0.0042; var rows = [t]
                if wide(t, big) > room { let w = t.split(separator: " ").map(String.init); var best = Double.infinity; for c in 1..<max(1, w.count) { let u: String = w[..<c].joined(separator: " "), d: String = w[c...].joined(separator: " "), s: Double = max(wide(u, big), wide(d, big)); if s < best { best = s; rows = [u, d] } } }
                let z = min(big, big * room / max(0.001, rows.map { wide($0, big) }.max() ?? 1)), tall = Double(rows.count) * z * 1.1
                // Sopra la presa se c'è posto, se no sotto.
                let over = j.at.y + a.up + tall + 0.0006, clash = l.contains { $0 != j && abs($0.at.x - j.at.x) < $0.halo.x + a.x - 0.002 && $0.at.y > j.at.y && $0.at.y - $0.halo.down < over }, up = over < low + h && !clash, y0 = up ? j.at.y + a.up + z * 0.62 : j.at.y - a.down - z * 0.62 - Double(rows.count - 1) * z * 1.1
                for (i, r) in rows.enumerated() { text(r, j.at.x, y0 + Double(rows.count - 1 - i) * z * 1.1, z) }
            }
            // Le prese dello stesso tipo, vicine, stanno dentro una riga sottile: come sui pannelli veri.
            let pen = UIBezierPath(); func ring(_ s: [Presa]) { guard s.count > 1, let a = s.map({ $0.at.x - $0.halo.x }).min(), let b = s.map({ $0.at.x + $0.halo.x }).max(), let c = s.map({ $0.at.y - $0.halo.down }).min(), let d = s.map({ $0.at.y + $0.halo.up }).max() else { return }; let e = 0.0022, r = CGRect(x: (w / 2 - (b + e - x0)) * K, y: (h - (d + 0.0062 - low)) * K, width: (b - a + e * 2) * K, height: (d - c + e + 0.0062) * K); guard !l.contains(where: { j in !s.contains(j) && r.insetBy(dx: 2, dy: 2).contains(CGPoint(x: (w / 2 - (j.at.x - x0)) * K, y: (h - (j.at.y - low)) * K)) }) else { return }; pen.append(UIBezierPath(roundedRect: r, cornerRadius: 0.0022 * K)) }
            if h > 0.05 { ring(l.filter { Socket.line($0.key) || $0.key == "phono" }); ring(l.filter { $0.look == .morsetto }); ring(l.filter { [.ottica, .coax].contains($0.look) }) }; UIColor(hex: 0x6C6F75).setStroke(); pen.lineWidth = 0.0005 * K; pen.stroke()
            for j in l { label(j); guard let t = j.tips.first, j.tips.count == 2 else { continue }; if j.look == .morsetto { for t in j.tips { let side = abs(t.by.y) > abs(t.by.x), x = j.at.x + t.by.x + (side ? 0.0116 : 0), y = j.at.y + t.by.y - (side ? 0 : 0.0114); if y > low + 0.003 { text(t.part == .piu ? "+" : "−", x, y, 0.0050, 0.85) } } } else if j == l.first(where: { $0.look == .rca && $0.tips.count == 2 }) || j == l.last(where: { $0.look == .rca && $0.tips.count == 2 }), abs(t.by.y) > abs(t.by.x) { for t in j.tips { text(t.part == .bianco ? "L" : "R", j.at.x + (j == l.first(where: { $0.look == .rca && $0.tips.count == 2 }) ? 0.0092 : -0.0092), j.at.y + t.by.y, 0.0030, 0.7) } } }
        }
        let e = SCNMaterial(); e.lightingModel = .constant; e.diffuse.contents = img; e.diffuse.mipFilter = .linear; e.diffuse.maxAnisotropy = 8; e.blendMode = .alpha; e.writesToDepthBuffer = false; let c = SCNPlane(width: w, height: h); c.materials = [e]; let t = SCNNode(c, x0, low + h / 2, z - 0.0026); t.eulerAngles.y = .pi; t.castsShadow = false; o.addChildNode(t); return o
    }
    /// Il nome di una presa, com'è scritto sull'apparecchio.
    static func jackName(_ h: Foro, _ p: Project) -> String { p.jack(h.gear, h.key).map { $0.label.isEmpty ? jackName(h.key, h.gear) : $0.label } ?? jackName(h.key, h.gear) }
    static func jackName(_ k: String, _ q: Gear) -> String {
        let n = k.last.flatMap { $0.wholeNumberValue }.map { " \($0)" } ?? ""
        switch k { case "phono": return "Phono"; case "gnd": return "GND"; case "cd": return "CD"; case "sub": return "Sub Out"; case "cassa0": return "Speaker L"; case "cassa1": return "Speaker R"; case "ac": return "230 V"; case "main": return "Main In"; case "dig": return q == .dac ? "Optical In" : "Optical Out"; case "in": return q.power || q == .pre ? "Aux" : "In"
        default: return k.hasPrefix("linea") ? "Line" + n : k.hasPrefix("rec") ? "Rec Out" + n : k.hasPrefix("dig") ? "" : q.power || q == .pre ? "Pre Out" : "Out" }
    }
}
