import SceneKit
import UIKit

extension UIColor { var hex: UInt32 { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; getRed(&r, green: &g, blue: &b, alpha: &a); func c(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }; return c(r) << 16 | c(g) << 8 | c(b) }
    convenience init(hex: UInt32, _ a: CGFloat = 1) { self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) } }

/// Costruisce geometrie proprie: pareti, coni torniti, fili.
struct Mesh {
    var p: [SCNVector3] = [], n: [SCNVector3] = [], uv: [CGPoint] = [], light: [CGPoint] = [], idx: [Int32] = []
    mutating func quad(_ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3, _ d: SCNVector3, _ nn: SCNVector3, _ t: [CGPoint]) {
        let o = Int32(p.count); p += [a, b, c, d]; n += [nn, nn, nn, nn]; uv += t; idx += [o, o + 1, o + 2, o, o + 2, o + 3]
    }
    func geometry(_ m: SCNMaterial) -> SCNGeometry {
        // Verso dei triangoli concorde con le normali, altrimenti la luce si inverte.
        var idx = idx; func v(_ i: Int32) -> SIMD3<Double> { let q = p[Int(i)]; return SIMD3(Double(q.x), Double(q.y), Double(q.z)) }; func w(_ i: Int32) -> SIMD3<Double> { let q = n[Int(i)]; return SIMD3(Double(q.x), Double(q.y), Double(q.z)) }
        for t in stride(from: 0, to: idx.count, by: 3) { let a = idx[t], b = idx[t + 1], c = idx[t + 2]; if (Mesh.cross(v(b) - v(a), v(c) - v(a)) * (w(a) + w(b) + w(c))).sum() < 0 { idx.swapAt(t + 1, t + 2) } }
        var src = [SCNGeometrySource(vertices: p), SCNGeometrySource(normals: n), SCNGeometrySource(textureCoordinates: uv)]; if light.count == p.count { src.append(SCNGeometrySource(textureCoordinates: light)) }
        let g = SCNGeometry(sources: src, elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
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
        let xs = poly.map(\.x), ys = poly.map(\.y), x0 = xs.min() ?? 0, x1 = xs.max() ?? 1, y0 = ys.min() ?? 0, y1 = ys.max() ?? 1
        var o = Mesh(); for q in poly { o.light.append(CGPoint(x: (q.x - x0) / max(0.01, x1 - x0), y: (q.y - y0) / max(0.01, y1 - y0))); o.p.append(SCNVector3(q.x, y, q.y)); o.n.append(SCNVector3(0, 1, 0)); o.uv.append(CGPoint(x: q.x * scale, y: q.y * scale)) }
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
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let S = 1024.0; var r = RNG()
        let img = UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { c in
            let g = c.cgContext; UIColor(hex: hex).setFill(); g.fill(CGRect(x: 0, y: 0, width: S, height: S))
            func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ u: UIColor) { u.setFill(); g.fill(CGRect(x: x, y: y, width: w, height: h)) }
            switch look {
            case .wood:
                for i in 0..<8 {
                    let y = Double(i) * 128, off = r.next() * S
                    for x in [off - S, off] { let d = r.next() < 0.5; rect(x, y, S, 128, d ? UIColor(hex: 0x4A2A10, 0.03 + r.next() * 0.1) : UIColor(hex: 0xFFF0D8, 0.05 + r.next() * 0.14)) }
                    // Venature: molte e leggere, qualcuna più scura, che si aprono attorno a un nodo.
                    let kx = r.next() * S, ky = y + 30 + r.next() * 68, knot = r.next() < 0.45
                    for k in 0..<130 { let deep = k % 11 == 0; UIColor(hex: 0x502C0F, (deep ? 0.07 : 0.015) + r.next() * 0.045).setStroke(); g.setLineWidth(deep ? 1 + r.next() * 1.6 : 0.4 + r.next() * 0.8); let q = y + r.next() * 128, wave = r.next() * 10 - 5, push = knot ? 16 * exp(-abs(q - ky) / 16) * (q < ky ? -1 : 1) : 0
                        g.move(to: CGPoint(x: 0, y: q)); g.addCurve(to: CGPoint(x: kx, y: min(y + 127, max(y + 1, q + push))), control1: CGPoint(x: kx / 3, y: q + wave), control2: CGPoint(x: kx * 0.8, y: q + push)); g.addCurve(to: CGPoint(x: S, y: q), control1: CGPoint(x: kx + (S - kx) * 0.2, y: q + push), control2: CGPoint(x: kx + (S - kx) * 0.67, y: q - wave)); g.strokePath() }
                    if knot { for e in [7.0, 4.5, 2] { UIColor(hex: 0x3E210C, 0.16).setFill(); g.fillEllipse(in: CGRect(x: kx - e * 1.7, y: ky - e, width: e * 3.4, height: e * 2)) } }
                    rect(off, y, 2.2, 128, UIColor(hex: 0x3C2110, 0.4)); rect(0, y, S, 2.2, UIColor(hex: 0x3C2110, 0.35))
                }
            case .cloth: for _ in 0..<60000 { rect(r.next() * S, r.next() * S, 2, 3.4, r.next() < 0.5 ? UIColor(white: 0, alpha: 0.045) : UIColor(white: 1, alpha: 0.08)) }
            case .tile: for i in 0...2 { rect(Double(i) * 512 - 3, 0, 6, S, UIColor(white: 0, alpha: 0.12)); rect(0, Double(i) * 512 - 3, S, 6, UIColor(white: 0, alpha: 0.12)) }
            case .brick: for y in 0..<12 { for x in -1..<5 { let w = S / 4, h = S / 12, X = Double(x) * w + (y % 2 == 0 ? 0 : w / 2); rect(X, Double(y) * h, w, h, r.next() < 0.5 ? UIColor(hex: 0x5A2314, r.next() * 0.2) : UIColor(hex: 0xFFDCC8, r.next() * 0.2)); UIColor(hex: 0xF2EAE0, 0.85).setStroke(); g.setLineWidth(6); g.stroke(CGRect(x: X, y: Double(y) * h, width: w, height: h)) } }
            default: break
            }
        }
        cache[key] = img; return img
    }
    /// Rilievo della superficie: lo leggono le luci, il colore resta quello scelto.
    private static var bumps: [String: UIImage] = [:]
    static func bump(_ look: Look) -> UIImage? {
        if look == .glass || look == .open { return nil }; if let i = bumps[look.rawValue] { return i }
        let N = 512; var h = [Float](repeating: 0, count: N * N), r = RNG()
        switch look {
        case .cloth: for y in 0..<N { for x in 0..<N { let u = Float(x) * 2 * .pi / 16, v = Float(y) * 2 * .pi / 16; h[y * N + x] = 1.6 * sin(u) * sin(v) + Float(r.next()) * 0.7 } }
        case .wood: for y in 0..<N { let line = Float(r.next()) * 0.35, seam = min(y % 64, 64 - y % 64); for x in 0..<N { h[y * N + x] = line + Float(r.next()) * 0.12 - (seam < 2 ? 1.6 : 0) } }
        case .tile: for y in 0..<N { for x in 0..<N { let a = min(x % 256, 256 - x % 256), b = min(y % 256, 256 - y % 256); h[y * N + x] = min(a, b) < 2 ? -2 : 0 } }
        case .brick: for y in 0..<N { let row = y * 12 / N, top = Double(row) * Double(N) / 12, b = min(Double(y) - top, top + Double(N) / 12 - Double(y)); for x in 0..<N { let X = (Double(x) + (row % 2 == 0 ? 0 : 64)).truncatingRemainder(dividingBy: 128), a = min(X, 128 - X); h[y * N + x] = (min(a, b) < 3 ? -3 : 0) + Float(r.next()) * 0.8 } }
        default: // intonaco: grana larga e bassa
            var g = [Float](repeating: 0, count: 64 * 64); for i in g.indices { g[i] = Float(r.next()) }
            for y in 0..<N { for x in 0..<N { let a = x / 8, b = y / 8, c = (a + 1) % 64, d = (b + 1) % 64, u = Float(x % 8) / 8, v = Float(y % 8) / 8, p = g[b * 64 + a] * (1 - u) + g[b * 64 + c] * u, q = g[d * 64 + a] * (1 - u) + g[d * 64 + c] * u; h[y * N + x] = (p * (1 - v) + q * v) * 2 } }
        }
        var px = [UInt8](repeating: 255, count: N * N * 4)
        for y in 0..<N { let up = ((y + N - 1) % N) * N, dn = ((y + 1) % N) * N; for x in 0..<N { let dx: Float = h[y * N + (x + N - 1) % N] - h[y * N + (x + 1) % N], dy: Float = h[dn + x] - h[up + x], l: Float = 1 / (dx * dx + dy * dy + 4).squareRoot(), o = (y * N + x) * 4; px[o] = UInt8(127.5 + 127 * dx * l); px[o + 1] = UInt8(127.5 + 127 * dy * l); px[o + 2] = UInt8(127.5 + 127 * 2 * l) } }
        guard let c = bitmap(px, N, N) else { return nil }; let i = UIImage(cgImage: c); bumps[look.rawValue] = i; return i
    }
    static func bitmap(_ px: [UInt8], _ w: Int, _ h: Int) -> CGImage? { CGDataProvider(data: Data(px) as CFData).flatMap { CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) } }
    static func relief(_ m: SCNMaterial, _ look: Look, _ amount: Double, scale: Double = 1) { guard let i = bump(look) else { return }; m.normal.contents = i; m.normal.intensity = amount; m.normal.wrapS = .repeat; m.normal.wrapT = .repeat; m.normal.mipFilter = .linear; m.normal.maxAnisotropy = 8; m.normal.contentsTransform = SCNMatrix4MakeScale(Float(scale), Float(scale), 1) }
    /// Velo di vernice: riflette la stanza senza cambiare il colore sotto.
    static func coat(_ m: SCNMaterial, _ amount: Double, _ rough: Double) -> SCNMaterial { m.clearCoat.contents = amount as NSNumber; m.clearCoatRoughness.contents = rough as NSNumber; return m }
    /// Sfumatura d'ombra: scura da una parte, niente dall'altra.
    static let fade: UIImage? = { let N = 64; var px = [UInt8](repeating: 0, count: N * 4 * 4); for y in 0..<N { let t: Double = 1 - Double(y) / Double(N - 1), a = UInt8(255 * t * t * t); for x in 0..<4 { px[(y * 4 + x) * 4 + 3] = a } }; return bitmap(px, 4, N).map { UIImage(cgImage: $0) } }()
    static func dusk(_ a: Double) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = fade; m.transparency = CGFloat(a); m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }
    /// Sera: la stanza segue il tema scuro del telefono.
    static var night = false
    static let weave: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { c in for y in 0..<4 { for x in 0..<4 { let a = (x + y) % 2 == 0; UIColor(hex: a ? 0xE0C547 : 0xB3942A).setFill(); c.fill(CGRect(x: x * 32, y: y * 32, width: 32, height: 32)); UIColor(white: 1, alpha: 0.2).setFill(); c.fill(CGRect(x: x * 32, y: y * 32, width: a ? 32 : 9, height: a ? 9 : 32)) } } }
    }()
    static func pbr(_ hex: UInt32, _ rough: Double, metal: Double = 0, lamp: Bool = true) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .physicallyBased; m.diffuse.contents = UIColor(hex: hex); m.roughness.contents = rough as NSNumber; m.metalness.contents = metal as NSNumber; if lamp { Gloss.current.warm(m) }; return m }
    static func textured(_ look: Look, _ hex: UInt32, _ rough: Double, scale: Double = 1) -> SCNMaterial {
        let m = pbr(hex, rough); m.diffuse.contents = image(look, hex); m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(scale), Float(scale), 1)
        switch look { case .cloth: relief(m, look, 0.5, scale: scale * 5); case .wood: relief(m, look, 0.3, scale: scale); case .brick: relief(m, look, 0.9, scale: scale); case .tile: relief(m, look, 0.5, scale: scale); default: break }; return m
    }
    static func wall(_ a: Mat, _ own: UInt32? = nil) -> SCNMaterial {
        let hex = own ?? a.hex
        switch a.look {
        case .plain: let m = pbr(hex, 0.92); relief(m, .plain, 0.18, scale: 2); return m
        case .glass: let m = pbr(0xD5E9F4, 0.04); m.transparency = 0.32; m.isDoubleSided = true; return m
        case .open: let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0x9CC4EE); m.transparency = 0.1; m.isDoubleSided = true; return m
        default: let m = textured(a.look, hex, a.look == .tile ? 0.34 : a.look == .wood ? 0.55 : 0.94); return a.look == .wood ? coat(m, 0.22, 0.42) : a.look == .tile ? coat(m, 0.3, 0.25) : m
        }
    }
    static func finish(_ f: Finish) -> SCNMaterial { switch f { case .nero: coat(pbr(0x141517, 0.42), 0.35, 0.1); case .bianco: coat(pbr(0xF6F6F4, 0.36), 0.8, 0.08); case .legno: oak() } }
    /// Rumore morbido che si ripete ai bordi: `x` e `y` dicono quante onde ci stanno.
    private static func noise(_ N: Int, _ x: Int, _ y: Int, _ seed: UInt64) -> [Float] {
        var r = RNG(s: seed); var g = [Float](repeating: 0, count: x * y); for i in g.indices { g[i] = Float(r.next()) }; var o = [Float](repeating: 0, count: N * N)
        for j in 0..<N { let b = Float(j) * Float(y) / Float(N), b0 = Int(b), bt = b - Float(b0), sb = bt * bt * (3 - 2 * bt), r0 = (b0 % y) * x, r1 = ((b0 + 1) % y) * x
            for i in 0..<N { let a = Float(i) * Float(x) / Float(N), a0 = Int(a), at = a - Float(a0), sa = at * at * (3 - 2 * at), c0 = a0 % x, c1 = (a0 + 1) % x, p = g[r0 + c0] + (g[r0 + c1] - g[r0 + c0]) * sa, q = g[r1 + c0] + (g[r1 + c1] - g[r1 + c0]) * sa; o[j * N + i] = p + (q - p) * sb } }
        return o
    }
    /// Venatura lunga e sottile, uguale per mobili e pavimento.
    private static let grain: [Float] = { let N = 512, a = noise(N, 3, 26, 5), b = noise(N, 6, 90, 8), c = noise(N, 14, 220, 11), d = noise(N, 2, 7, 3); var o = [Float](repeating: 0, count: N * N); for i in o.indices { let p: Float = 0.36 * a[i], q: Float = 0.26 * b[i], r: Float = 0.16 * c[i], t: Float = 0.22 * d[i]; o[i] = p + q + r + t }; return o }()
    private static func paint(_ v: [Float], _ hex: UInt32, _ deep: Float, _ name: String) -> UIImage? {
        if let i = cache[name] { return i }; let N = 512; var px = [UInt8](repeating: 255, count: N * N * 4); let c = [Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)], tint: [Float] = [1, 1.18, 1.45]
        for i in 0..<(N * N) { let k = (v[i] - 0.5) * deep; for j in 0..<3 { px[i * 4 + j] = UInt8(max(0, min(255, c[j] * (1 + k * tint[j])))) } }
        guard let g = bitmap(px, N, N) else { return nil }; let i = UIImage(cgImage: g); cache[name] = i; return i
    }
    /// Rovere chiaro: una venatura sola, niente assi incollate sui mobili.
    static let plank: UIImage? = Bundle.main.url(forResource: "rovere", withExtension: "jpg").flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
    static func oak(_ hex: UInt32 = 0xD2A877) -> SCNMaterial { let m = pbr(hex, 0.5); if let i = hex == 0xD2A877 ? plank ?? paint(grain, hex, 0.62, "rovere\(hex)") : paint(grain, hex, 0.62, "rovere\(hex)") { m.diffuse.contents = i; m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8 }; return coat(m, 0.2, 0.35) }
    /// Assi lunghe del pavimento: due per fila, otto file, con la fuga appena visibile.
    static func planks(_ hex: UInt32) -> UIImage? {
        // Le assi vere sono un'immagine sola; per un altro colore si ritinge quella.
        if let i = cache["assi\(hex)"] { return i }; if let u = Bundle.main.url(forResource: "assi", withExtension: "jpg"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)), let c = i.cgImage {
            if hex == Mat.parquet.hex { cache["assi\(hex)"] = i; return i }; let w = c.width / 2, h = c.height / 2; var px = [UInt8](repeating: 255, count: w * h * 4)
            if let g = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
                g.interpolationQuality = .high; g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h)); let from: [Double] = [193, 162, 120]
                for j in 0..<3 { let k = Double(hex >> UInt32(16 - j * 8) & 255) / from[j]; let t: [UInt8] = (0..<256).map { UInt8(min(255, Double($0) * k)) }; var o = j; while o < px.count { px[o] = t[Int(px[o])]; o += 4 } }
                if let q = bitmap(px, w, h) { let r = UIImage(cgImage: q); cache["assi\(hex)"] = r; return r }
            }
        }
        let name = "assi\(hex)"; if let i = cache[name] { return i }; let W = 1024, H = 512, rows = 8; var px = [UInt8](repeating: 255, count: W * H * 4), r = RNG(s: 21); let c = [Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)], tint: [Float] = [1, 1.15, 1.4]
        for row in 0..<rows {
            let cut = Int(r.next() * Double(W)), tone = [Float(r.next() - 0.5) * 0.17, Float(r.next() - 0.5) * 0.17], slide = [Int(r.next() * 512), Int(r.next() * 512)], h = H / rows
            for y in 0..<h { for x in 0..<W {
                let u = (x - cut + W) % W, n = u < W / 2 ? 0 : 1, g = grain[((y * 3 + slide[n]) % 512) * 512 + (x / 2 + slide[1 - n]) % 512], edge = y == 0 || u % (W / 2) == 0; let k: Float = tone[n] + (g - 0.5) * 0.3 - (edge ? 0.13 : 0), o = ((row * h + y) * W + x) * 4
                for j in 0..<3 { px[o + j] = UInt8(max(0, min(255, c[j] * (1 + k * tint[j])))) }
            } }
        }
        guard let g = bitmap(px, W, H) else { return nil }; let i = UIImage(cgImage: g); cache[name] = i; return i
    }
    /// Pavimento e pareti: colore pieno per la luce calcolata, così le ombre sono quelle vere.
    static func lit(_ a: Mat, _ own: UInt32?, floor: Bool, from ground: UInt32? = nil) -> SCNMaterial {
        let hex = own ?? a.hex, m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); func tile(_ i: UIImage?, _ x: Double, _ y: Double) { guard let i else { return }; m.diffuse.contents = i; m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 16; m.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(x), Float(y), 1) }
        switch a.look { case .wood: tile(planks(hex), 1 / (2.4 * 0.62), 1 / (2.4 * 0.62)); case .tile, .brick, .cloth: tile(image(a.look, hex), 1, 1); case .glass: m.diffuse.contents = UIColor(hex: 0xDCEBF6); case .open: m.diffuse.contents = UIColor(hex: 0x9CC4EE); m.transparency = 0.1; default: break }
        for q in [m.multiply] { q.mappingChannel = 1; q.wrapS = .clamp; q.wrapT = .clamp }; m.multiply.contents = UIColor.white; m.diffuse.intensity = night ? 0.3 : 1
        // I pavimenti duri riflettono la stanza come quelli veri, di più se guardi radente. Moquette e tappeti no.
        if floor { switch a.look { case .wood: return Gloss.current.polish(m, 0.58, 0.045); case .tile: return Gloss.current.polish(m, 0.28, 0.06); case .cloth, .open, .glass, .brick: break; default: return Gloss.current.polish(m, 0.65, 0.04) } }
        return Gloss.current.warm(m, from: ground)
    }
    /// Da quanta luce arriva al colore dell'ombra: quasi neutra e mai nera. Troppo calda faceva sembrare sporchi i muri bianchi.
    static func shade(_ s: Shade, _ low: Double = 0.4, gain: Double = 1) -> CGImage? {
        // Un filo di grana toglie le strisce che si vedevano sui muri sfumati.
        var r = RNG(s: 77)
        var px = [UInt8](repeating: 255, count: s.w * s.h * 4); let lo: [Double] = [low, low * 0.985, low * 0.97], g: [Double] = [gain, pow(gain, 1.12), pow(gain, 1.3)]
        // La curva si prepara una volta per 2049 valori: stesso colore, molti meno conti mentre trascini.
        var tone = [Float](repeating: 0, count: 2049 * 3); for n in 0...2048 { let k: Double = pow(Double(n) / 2048, 0.85); for j in 0..<3 { let c: Double = lo[j] + (1 - lo[j]) * k; tone[n * 3 + j] = Float(255 * c * g[j]) } }
        s.v.withUnsafeBufferPointer { v in tone.withUnsafeBufferPointer { q in px.withUnsafeMutableBufferPointer { o in
            for i in 0..<(s.w * s.h) { let n = Int(min(1, max(0, v[i] * 1.03)) * 2048 + 0.5) * 3, grain = Float(r.next()); for j in 0..<3 { o[i * 4 + j] = UInt8(max(0, min(255, q[n + j] + grain))) } }
        } } }
        return bitmap(px, s.w, s.h)
    }
    /// Luce dalla finestra, da sommare al pavimento: il sole è caldo, il riflesso del cielo è quasi bianco e schiarisce il legno.
    static func sun(_ s: Shade, _ sky: Shade) -> CGImage? {
        var px = [UInt8](repeating: 255, count: s.w * s.h * 4); let a = [0.055, 0.045, 0.027], b = [0.115, 0.118, 0.125]
        let light: [UInt8] = (0...4096).map { UInt8(255 * min(1, pow(Double($0) / 16384, 1 / 2.2))) }, fa = a.map { Float($0 * 16384) }, fb = b.map { Float($0 * 16384) }, some = sky.v.count
        s.v.withUnsafeBufferPointer { v in sky.v.withUnsafeBufferPointer { y in px.withUnsafeMutableBufferPointer { o in
            for i in 0..<(s.w * s.h) { let k = min(1, max(0, v[i])), c = i < some ? min(1, max(0, y[i])) : 0; for j in 0..<3 { o[i * 4 + j] = light[min(4096, Int(fa[j] * k + fb[j] * c + 0.5))] } }
        } } }; return bitmap(px, s.w, s.h)
    }
    static func cloth(_ h: UInt32) -> SCNMaterial { let m = pbr(h, 0.95); relief(m, .cloth, 0.35, scale: 7); return m }
    /// Quello che si specchia nelle superfici lucide: di giorno finestre chiare, di sera lampade calde nel buio.
    static let studio = around(false), evening = around(true)
    private static func around(_ dark: Bool) -> UIImage {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: f).image { c in
            let g = c.cgContext, s = CGColorSpaceCreateDeviceRGB(), cs = (dark ? [UIColor(hex: 0x4A4F5C).cgColor, UIColor(hex: 0x30343D).cgColor, UIColor(hex: 0x221F1C).cgColor] : [UIColor(white: 1, alpha: 1).cgColor, UIColor(hex: 0xE4E9EF).cgColor, UIColor(hex: 0xC9C0B4).cgColor]) as CFArray
            g.drawLinearGradient(CGGradient(colorsSpace: s, colors: cs, locations: [0, 0.5, 1])!, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
            // Finestre con la crociera e bordi sfumati: si riconoscono nel lucido.
            for x in [90.0, 420, 760] { for k in 0..<6 { let e = Double(5 - k) * 5; UIColor(hex: dark ? 0xFFD9A0 : 0xFFFFFF, k == 5 ? 1 : 0.16).setFill(); UIBezierPath(roundedRect: CGRect(x: x - e, y: 84 - e, width: 170 + e * 2, height: 160 + e * 2), cornerRadius: 10 + e).fill() }; if !dark { UIColor(hex: 0xBFC8D2, 0.7).setFill(); UIBezierPath(rect: CGRect(x: x + 81, y: 84, width: 8, height: 160)).fill() } }
            UIColor(hex: dark ? 0x14161A : 0x8E97A2, 0.5).setFill(); for x in [300.0, 640, 960] { UIBezierPath(rect: CGRect(x: x, y: 120, width: 60, height: 180)).fill() }
        }
    }
}

extension SCNNode {
    convenience init(_ g: SCNGeometry, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0) { self.init(geometry: g); position = SCNVector3(x, y, z) }
    func add(_ n: SCNNode...) { n.forEach(addChildNode) }
    static func box(_ w: Double, _ h: Double, _ d: Double, _ r: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double) -> SCNNode { let g = SCNBox(width: w, height: h, length: d, chamferRadius: min(r, min(w, min(h, d)) / 2.01)); g.chamferSegmentCount = 6; g.materials = [m]; return SCNNode(g, x, y, z) }
    static func rod(_ r: Double, _ h: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double, bottom: Double? = nil) -> SCNNode { let g = SCNCone(topRadius: r, bottomRadius: bottom ?? r, height: h); g.radialSegmentCount = 40; g.materials = [m]; return SCNNode(g, x, y, z) }
}

extension NoteMap {
    /// Corallo dove rimbomba, azzurro dove sparisce, bianco dove va bene. Si moltiplica col pavimento.
    func image(_ r: Room) -> CGImage? {
        let N = 72, all = smooth(r.bounds, N), mid: Double = all.sorted()[all.count / 2] * 0.65, v = all.map { $0 - mid }; // Il colore dice dove è più forte o più piano: se la nota è alta ovunque il pavimento non diventa una macchia sola.
        var px = [UInt8](repeating: 255, count: N * N * 4); let hot = SIMD3<Double>(1, 0.52, 0.36), cold = SIMD3<Double>(0.36, 0.63, 1)
        for i in v.indices { let raw: Double = v[i] > 0 ? v[i] / 12 : v[i] / 15, t: Double = max(-1, min(1, raw)), a: Double = pow(abs(t), 1.5) * 0.62, m: Double = max(0, min(1, t * 3 + 0.5)), c: SIMD3<Double> = cold + (hot - cold) * m, one = SIMD3<Double>(1, 1, 1), q: SIMD3<Double> = one + (c - one) * a; px[i * 4] = UInt8(255 * q.x); px[i * 4 + 1] = UInt8(255 * q.y); px[i * 4 + 2] = UInt8(255 * q.z) }
        return Surf.bitmap(px, N, N)
    }
}

/// Mobili modellati e illuminati prima: qui si aggiungono solo i riflessi, che seguono la vista.
enum Stock {
    private struct Part { var p: [SCNVector3]; var n: [SCNVector3]; var uv: [CGPoint]; var fixed: [Int32]; var dyed: [Int32] }
    private static var parts: [String: Part] = [:], looks: [String: UIImage] = [:]
    private static func load(_ name: String) -> Part? {
        if let q = parts[name] { return q }; guard let u = Bundle.main.url(forResource: name, withExtension: "mobile"), let d = try? Data(contentsOf: u), d.count > 12 else { return nil }
        let q: Part? = d.withUnsafeBytes { (b: UnsafeRawBufferPointer) -> Part? in
            let nv = Int(b.loadUnaligned(fromByteOffset: 0, as: UInt32.self)), a = Int(b.loadUnaligned(fromByteOffset: 4, as: UInt32.self)), c = Int(b.loadUnaligned(fromByteOffset: 8, as: UInt32.self)); let o1 = 12, o2 = o1 + nv * 6, o3 = o2 + nv * 4, o4 = o3 + nv * 4; guard d.count == o4 + (a + c) * 4 else { return nil }
            var r = Part(p: [], n: [], uv: [], fixed: [], dyed: []); r.p.reserveCapacity(nv); r.n.reserveCapacity(nv); r.uv.reserveCapacity(nv)
            func s(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int16.self)) / 8000 }; func t(_ o: Int) -> CGFloat { CGFloat(b.loadUnaligned(fromByteOffset: o, as: UInt16.self)) / 65535 }; func m(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int8.self)) / 127 }
            for i in 0..<nv { let x = o1 + i * 6, y = o2 + i * 4, z = o3 + i * 4; r.p.append(SCNVector3(s(x), s(x + 2), s(x + 4))); r.uv.append(CGPoint(x: t(y), y: t(y + 2))); r.n.append(SCNVector3(m(z), m(z + 1), m(z + 2))) }
            r.fixed = (0..<a).map { Int32(bitPattern: b.loadUnaligned(fromByteOffset: o4 + $0 * 4, as: UInt32.self)) }; r.dyed = (0..<c).map { Int32(bitPattern: b.loadUnaligned(fromByteOffset: o4 + (a + $0) * 4, as: UInt32.self)) }; return r
        }
        parts[name] = q; return q
    }
    /// Colore di partenza delle parti che si possono ricolorare.
    private static func base(_ k: FurnitureKind) -> UInt32 { switch k { case .divano, .poltrona, .pouf: 0x9C968D; case .sedia: 0x9A948B; case .stufa: 0xE9E8E4; case .letto, .lettoDoppio: 0xB4AC9F; case .armadio: 0xE2E1DE; case .pianta: 0xDCD9D4; case .scrivania: 0xB89369; default: 0xAC8052 } }
    private static func image(_ name: String, _ hex: UInt32?, _ from: UInt32) -> UIImage? {
        let key = name + (hex.map { "\($0)" } ?? ""); if let i = looks[key] { return i }; guard let u = Bundle.main.url(forResource: name, withExtension: "jpg"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) else { return nil }
        guard let hex, let c = i.cgImage else { looks[key] = i; return i }
        let w = c.width, h = c.height; var px = [UInt8](repeating: 255, count: w * h * 4); guard let g = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return i }; g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Si tengono vena e ombre, ma la tinta è tutta quella scelta: niente aloni verdi o gialli del legno di prima.
        let want = (0..<3).map { Double(hex >> UInt32(16 - $0 * 8) & 255) }, base = Double(from >> 16 & 255) * 0.3 + Double(from >> 8 & 255) * 0.59 + Double(from & 255) * 0.11
        let t: [[UInt8]] = want.map { v in (0..<256).map { l in UInt8(max(0, min(255, v * min(1.35, pow(Double(l) / base, 0.86))))) } }
        for o in stride(from: 0, to: px.count, by: 4) { let l = (Int(px[o]) * 77 + Int(px[o + 1]) * 151 + Int(px[o + 2]) * 28) >> 8; for j in 0..<3 { px[o + j] = t[j][l] } }
        guard let q = Surf.bitmap(px, w, h) else { return i }; let r = UIImage(cgImage: q); looks[key] = r; return r
    }
    /// Luce già dentro il colore, riflessi dal vivo sopra. La stoffa non riflette quasi niente.
    private static func skin(_ k: FurnitureKind, _ i: UIImage?) -> SCNMaterial { let r: Double = switch k { case .divano, .poltrona, .letto, .lettoDoppio, .pouf: 0.97; case .pianta: 0.6; default: 0.4 }; return Gloss.current.skin(0xFFFFFF, r, map: i, baked: true, cloth: r > 0.9 ? 1 : 0) }
    /// Un apparecchio o una fila di dischi: stanno nel rack.
    static func piece(_ name: String, _ hex: UInt32? = nil) -> SCNNode? {
        guard let q = load(name) else { return nil }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: [SCNGeometryElement(indices: q.fixed + q.dyed, primitiveType: .triangles)])
        g.materials = [Gloss.current.skin(0xFFFFFF, 0.36, map: image(name, hex, 0xBCB2A5), baked: true, shine: 0.03)]; return SCNNode(g)
    }
    /// `nil` se quel mobile non ha un modello: allora si disegna a pezzi.
    static func node(_ f: Furniture) -> SCNNode? {
        let name = f.kind.rawValue; guard let q = load(name) else { return nil }; let s = f.kind.size
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: [SCNGeometryElement(indices: q.fixed, primitiveType: .triangles), SCNGeometryElement(indices: q.dyed, primitiveType: .triangles)])
        g.materials = [skin(f.kind, image(name, nil, 0)), skin(f.kind, image(name, f.color, base(f.kind)))]; let n = SCNNode(g); n.scale = SCNVector3(f.w / s.w, f.h / s.h, f.d / s.d); let o = SCNNode(); o.addChildNode(n); return o
    }
}
extension UIGraphicsImageRendererFormat {
    /// Sempre otto bit a colori. Lasciando scegliere al sistema, un disegno tutto grigio può uscire in un formato che la scheda grafica non accetta, e l'app si chiude.
    static func plain() -> UIGraphicsImageRendererFormat { let f = UIGraphicsImageRendererFormat(); f.preferredRange = .standard; return f }
}
