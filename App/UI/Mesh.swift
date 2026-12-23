import SceneKit
import UIKit

extension UIColor { var hex: UInt32 { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; getRed(&r, green: &g, blue: &b, alpha: &a); func c(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }; return c(r) << 16 | c(g) << 8 | c(b) }
    convenience init(hex: UInt32, _ a: CGFloat = 1) { self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) } }

/// Costruisce geometrie proprie: pareti, coni torniti, fili.
struct Mesh {
    var p: [SCNVector3] = [], n: [SCNVector3] = [], uv: [CGPoint] = [], idx: [Int32] = []
    mutating func quad(_ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3, _ d: SCNVector3, _ nn: SCNVector3, _ t: [CGPoint]) {
        let o = Int32(p.count); p += [a, b, c, d]; n += [nn, nn, nn, nn]; uv += t; idx += [o, o + 1, o + 2, o, o + 2, o + 3]
    }
    func geometry(_ m: SCNMaterial) -> SCNGeometry {
        // Verso dei triangoli concorde con le normali, altrimenti la luce si inverte.
        var idx = idx; func v(_ i: Int32) -> SIMD3<Double> { let q = p[Int(i)]; return SIMD3(Double(q.x), Double(q.y), Double(q.z)) }; func w(_ i: Int32) -> SIMD3<Double> { let q = n[Int(i)]; return SIMD3(Double(q.x), Double(q.y), Double(q.z)) }
        for t in stride(from: 0, to: idx.count, by: 3) { let a = idx[t], b = idx[t + 1], c = idx[t + 2]; if (Mesh.cross(v(b) - v(a), v(c) - v(a)) * (w(a) + w(b) + w(c))).sum() < 0 { idx.swapAt(t + 1, t + 2) } }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: p), SCNGeometrySource(normals: n), SCNGeometrySource(textureCoordinates: uv)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        g.materials = [m]; return g
    }
    /// Solido tornito attorno all'asse Y. Profilo: coppie (raggio, altezza).
    static func lathe(_ pr: [(Double, Double)], _ m: SCNMaterial, sides: Int = 64, tile: (Double, Double) = (1, 1)) -> SCNGeometry {
        var o = Mesh(); let k = pr.count
        for (j, q) in pr.enumerated() {
            let a = pr[max(0, j - 1)], b = pr[min(k - 1, j + 1)], dr = b.0 - a.0, dy = b.1 - a.1, l = max(1e-9, hypot(dr, dy)), nr = dy / l, ny = -dr / l
            for i in 0...sides { let t = Double(i) / Double(sides) * 2 * .pi, c = cos(t), s = sin(t); o.p.append(SCNVector3(q.0 * c, q.1, q.0 * s)); o.n.append(SCNVector3(nr * c, ny, nr * s)); o.uv.append(CGPoint(x: Double(i) / Double(sides) * tile.0, y: Double(j) / Double(k - 1) * tile.1)) }
        }
        let w = Int32(sides + 1)
        for j in 0..<Int32(k - 1) { for i in 0..<Int32(sides) { let a = j * w + i, b = a + 1, c = a + w, d = c + 1; o.idx += [a, c, b, b, c, d] } }
        m.isDoubleSided = true; return o.geometry(m)
    }
    /// Filo o pista a sezione tonda lungo un percorso.
    static func tube(_ path: [SIMD3<Double>], _ r: Double, _ m: SCNMaterial, sides: Int = 8) -> SCNGeometry {
        var o = Mesh(); var up = SIMD3<Double>(0, 1, 0)
        for (j, c) in path.enumerated() {
            let a = path[max(0, j - 1)], b = path[min(path.count - 1, j + 1)]; var t = b - a; t /= max(1e-9, (t * t).sum().squareRoot())
            if abs((t * up).sum()) > 0.95 { up = abs(t.x) < 0.8 ? SIMD3(1, 0, 0) : SIMD3(0, 0, 1) }
            var s = cross(t, up); s /= max(1e-9, (s * s).sum().squareRoot()); let u = cross(s, t); up = u
            for i in 0...sides { let k = Double(i) / Double(sides) * 2 * .pi, d = s * cos(k) + u * sin(k), q = c + d * r; o.p.append(SCNVector3(q.x, q.y, q.z)); o.n.append(SCNVector3(d.x, d.y, d.z)); o.uv.append(CGPoint(x: Double(i) / Double(sides), y: Double(j))) }
        }
        let w = Int32(sides + 1)
        for j in 0..<Int32(path.count - 1) { for i in 0..<Int32(sides) { let a = j * w + i; o.idx += [a, a + 1, a + w, a + 1, a + w + 1, a + w] } }
        m.isDoubleSided = true; return o.geometry(m)
    }
    static func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> { SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
    /// Contorno rettangolare con gli angoli tondi.
    static func outline(_ w: Double, _ d: Double, _ r: Double) -> [SIMD3<Double>] {
        var o: [SIMD3<Double>] = []; let c: [(Double, Double, Double)] = [(1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)]
        for q in c { for k in 0...10 { let t: Double = (q.2 + Double(k) / 10) * .pi / 2; o.append(SIMD3(q.0 * (w / 2 - r) + r * cos(t), 0, q.1 * (d / 2 - r) + r * sin(t))) } }
        o.append(o[0]); return o
    }
    /// Curva morbida che passa per i punti dati.
    static func smooth(_ p: [SIMD3<Double>], _ steps: Int = 10) -> [SIMD3<Double>] {
        guard p.count > 2 else { return p }; var o: [SIMD3<Double>] = []
        for i in 0..<(p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            for k in 0..<steps { let t = Double(k) / Double(steps), t2 = t * t, t3 = t2 * t; let m1 = (c - a) * 0.3, m2 = (d - b) * 0.3; var q = b * (2 * t3 - 3 * t2 + 1); q += m1 * (t3 - 2 * t2 + t); q += c * (-2 * t3 + 3 * t2); q += m2 * (t3 - t2); o.append(q) }
        }
        o.append(p[p.count - 1]); return o
    }
    /// Triangola la pianta (anche concava) come pavimento, con le coordinate della trama in metri.
    static func floor(_ poly: [Pt], y: Double, _ m: SCNMaterial, scale: Double) -> SCNGeometry {
        var o = Mesh(); for q in poly { o.p.append(SCNVector3(q.x, y, q.y)); o.n.append(SCNVector3(0, 1, 0)); o.uv.append(CGPoint(x: q.x * scale, y: q.y * scale)) }
        func side(_ a: Pt, _ b: Pt, _ c: Pt) -> Double { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        var v = Array(poly.indices); if poly.indices.reduce(0.0, { let a = poly[$1], b = poly[($1 + 1) % poly.count]; return $0 + a.x * b.y - b.x * a.y }) < 0 { v.reverse() }
        var guardN = 0
        while v.count > 2, guardN < 500 {
            guardN += 1; var cut = false
            for i in v.indices {
                let a = v[(i + v.count - 1) % v.count], b = v[i], c = v[(i + 1) % v.count]; if side(poly[a], poly[b], poly[c]) <= 1e-9 { continue }
                let inside = v.contains { k in k != a && k != b && k != c && side(poly[a], poly[b], poly[k]) >= 0 && side(poly[b], poly[c], poly[k]) >= 0 && side(poly[c], poly[a], poly[k]) >= 0 }
                if inside { continue }
                o.idx += [Int32(a), Int32(c), Int32(b)]; v.remove(at: i); cut = true; break
            }
            if !cut { v.remove(at: v.indices.min { abs(side(poly[v[($0 + v.count - 1) % v.count]], poly[v[$0]], poly[v[($0 + 1) % v.count]])) < abs(side(poly[v[($1 + v.count - 1) % v.count]], poly[v[$1]], poly[v[($1 + 1) % v.count]])) }!) }
        }
        m.isDoubleSided = true; return o.geometry(m)
    }
}

/// Materiali fisici e trame disegnate dal codice.
enum Surf {
    struct RNG { var s: UInt64 = 9; mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF) } }
    private static var cache: [String: UIImage] = [:]
    static func image(_ look: Look, _ hex: UInt32) -> UIImage {
        let key = "\(look.rawValue)\(hex)"; if let i = cache[key] { return i }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true; let S = 1024.0; var r = RNG()
        let img = UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { c in
            let g = c.cgContext; UIColor(hex: hex).setFill(); g.fill(CGRect(x: 0, y: 0, width: S, height: S))
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ u: UIColor) { u.setFill(); g.fill(CGRect(x: x, y: y, width: w, height: h)) }
            switch look {
            case .wood:
                for i in 0..<8 {
                    let y = Double(i) * 128, off = r.next() * S
                    for x in [off - S, off] { let d = r.next() < 0.5; rect(x, y, S, 128, d ? UIColor(hex: 0x4A2A10, 0.03 + r.next() * 0.1) : UIColor(hex: 0xFFF0D8, 0.05 + r.next() * 0.14)) }
                    for _ in 0..<60 { UIColor(hex: 0x502C0F, 0.02 + r.next() * 0.06).setStroke(); g.setLineWidth(0.5 + r.next() * 1.4); let q = y + r.next() * 128; g.move(to: CGPoint(x: 0, y: q)); g.addCurve(to: CGPoint(x: S, y: q), control1: CGPoint(x: S / 3, y: q + r.next() * 12 - 6), control2: CGPoint(x: S * 0.67, y: q + r.next() * 12 - 6)); g.strokePath() }
                    rect(off, y, 2.2, 128, UIColor(hex: 0x3C2110, 0.4)); rect(0, y, S, 2.2, UIColor(hex: 0x3C2110, 0.35))
                }
            case .cloth: for _ in 0..<60000 { rect(r.next() * S, r.next() * S, 2, 3.4, r.next() < 0.5 ? UIColor(white: 0, alpha: 0.05) : UIColor(white: 1, alpha: 0.1)) }
            case .tile: for i in 0...2 { rect(Double(i) * 512 - 3, 0, 6, S, UIColor(white: 0, alpha: 0.12)); rect(0, Double(i) * 512 - 3, S, 6, UIColor(white: 0, alpha: 0.12)) }
            case .brick: for y in 0..<12 { for x in -1..<5 { let w = S / 4, h = S / 12, X = Double(x) * w + (y % 2 == 0 ? 0 : w / 2); rect(X, Double(y) * h, w, h, r.next() < 0.5 ? UIColor(hex: 0x5A2314, r.next() * 0.2) : UIColor(hex: 0xFFDCC8, r.next() * 0.2)); UIColor(hex: 0xF2EAE0, 0.85).setStroke(); g.setLineWidth(6); g.stroke(CGRect(x: X, y: Double(y) * h, width: w, height: h)) } }
            default: break
            }
        }
        cache[key] = img; return img
    }
    static let weave: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in for y in 0..<4 { for x in 0..<4 { let a = (x + y) % 2 == 0; UIColor(hex: a ? 0xE0C547 : 0xB3942A).setFill(); c.fill(CGRect(x: x * 32, y: y * 32, width: 32, height: 32)); UIColor(white: 1, alpha: 0.2).setFill(); c.fill(CGRect(x: x * 32, y: y * 32, width: a ? 32 : 9, height: a ? 9 : 32)) } } }
    }()
    static func pbr(_ hex: UInt32, _ rough: Double, metal: Double = 0) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor(hex: hex); m.roughness.contents = rough as NSNumber; m.metalness.contents = metal as NSNumber; return m }
    static func textured(_ look: Look, _ hex: UInt32, _ rough: Double, scale: Double = 1) -> SCNMaterial {
        let m = pbr(hex, rough); m.diffuse.contents = image(look, hex); m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(scale), Float(scale), 1); return m
    }
    static func wall(_ a: Mat, _ own: UInt32? = nil) -> SCNMaterial {
        let hex = own ?? a.hex
        switch a.look {
        case .plain: return pbr(hex, 0.92)
        case .glass: let m = pbr(0xD5E9F4, 0.04); m.transparency = 0.32; m.isDoubleSided = true; return m
        case .open: let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0x9CC4EE); m.transparency = 0.1; m.isDoubleSided = true; return m
        default: return textured(a.look, hex, a.look == .tile ? 0.22 : a.look == .wood ? 0.42 : 0.94)
        }
    }
    static func finish(_ f: Finish) -> SCNMaterial { switch f { case .nero: pbr(0x1F2023, 0.36); case .bianco: pbr(0xF6F6F4, 0.3); case .legno: textured(.wood, 0xA66E43, 0.4, scale: 0.8) } }
    static func cloth(_ h: UInt32) -> SCNMaterial { textured(.cloth, h, 0.96, scale: 1.4) }
    /// Studio luminoso per i riflessi.
    static let studio: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: f).image { c in
            let g = c.cgContext, s = CGColorSpaceCreateDeviceRGB(), cs = [UIColor(white: 1, alpha: 1).cgColor, UIColor(hex: 0xE9EDF2).cgColor, UIColor(hex: 0xCFC8BE).cgColor] as CFArray
            g.drawLinearGradient(CGGradient(colorsSpace: s, colors: cs, locations: [0, 0.5, 1])!, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
            UIColor.white.setFill(); for x in [90.0, 420, 760] { UIBezierPath(roundedRect: CGRect(x: x, y: 90, width: 170, height: 150), cornerRadius: 10).fill() }
            UIColor(hex: 0x9AA2AB, 0.5).setFill(); for x in [300.0, 640, 960] { UIBezierPath(rect: CGRect(x: x, y: 120, width: 60, height: 170)).fill() }
        }
    }()
}

extension SCNNode {
    convenience init(_ g: SCNGeometry, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0) { self.init(geometry: g); position = SCNVector3(x, y, z) }
    func add(_ n: SCNNode...) { n.forEach(addChildNode) }
    static func box(_ w: Double, _ h: Double, _ d: Double, _ r: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double) -> SCNNode { let g = SCNBox(width: w, height: h, length: d, chamferRadius: min(r, min(w, min(h, d)) / 2.01)); g.chamferSegmentCount = 6; g.materials = [m]; return SCNNode(g, x, y, z) }
    static func rod(_ r: Double, _ h: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double, bottom: Double? = nil) -> SCNNode { let g = SCNCone(topRadius: r, bottomRadius: bottom ?? r, height: h); g.radialSegmentCount = 40; g.materials = [m]; return SCNNode(g, x, y, z) }
}
