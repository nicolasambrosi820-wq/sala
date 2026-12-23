import SceneKit
import UIKit

/// Casse, mobili e crossover in 3D.
enum Objects3D {
    enum Membrane { case kevlar, white, dark }
    static func driver(_ dia: Double, tweeter: Bool, _ mem: Membrane) -> SCNNode {
        let R = dia / 2, g = SCNNode()
        func add(_ p: [(Double, Double)], _ m: SCNMaterial, _ tile: (Double, Double) = (1, 1)) { let n = SCNNode(Mesh.lathe(p, m, tile: tile)); n.eulerAngles.x = .pi / 2; g.addChildNode(n) }
        let arc: (Int, (Double) -> (Double, Double)) -> [(Double, Double)] = { n, f in (0...n).map { f(Double($0) / Double(n)) } }
        if tweeter {
            add([(R * 2.1, -0.002), (R * 2.05, 0.0025), (R * 1.3, 0.003), (R * 1.05, -0.0015), (R, -0.0015)], Surf.pbr(0x2A2B2F, 0.32, metal: 0.6))
            add(arc(14) { (R * cos($0 * .pi / 2), R * 0.55 * sin($0 * .pi / 2) - 0.0015) }, Surf.pbr(0xB9BDC3, 0.22, metal: 0.95)); return g
        }
        let q = R * 0.22
        add([(R * 1.13, -q), (R * 1.12, 0), (R * 1.09, 0.003), (R * 1.01, 0.003), (R * 0.985, -0.001)], Surf.pbr(0x3B3C41, 0.3, metal: 0.75))
        add(arc(14) { (R * (0.9 + 0.088 * cos($0 * .pi)), -0.001 + R * 0.08 * sin($0 * .pi)) }, Surf.pbr(0x141416, 0.6))
        let cone: SCNMaterial
        switch mem { case .white: cone = Surf.pbr(0xF4F4F1, 0.5); case .dark: cone = Surf.pbr(0x4C4F55, 0.45); case .kevlar: cone = Surf.pbr(0xFFFFFF, 0.45); cone.diffuse.contents = Surf.weave; cone.diffuse.wrapS = .repeat; cone.diffuse.wrapT = .repeat; cone.diffuse.mipFilter = .linear }
        add([(R * 0.815, -0.001), (R * 0.62, -q * 0.3), (R * 0.42, -q * 0.65), (R * 0.27, -q * 0.94)], cone, mem == .kevlar ? (26, 5) : (1, 1))
        add(arc(12) { (R * 0.31 * cos($0 * .pi / 2), -q * 0.86 + R * 0.17 * sin($0 * .pi / 2)) }, Surf.pbr(0x1B1C1E, 0.32, metal: 0.4))
        g.childNodes.forEach { $0.position.z = Float(q) }; return g
    }
    static func speaker(_ m: SpeakerModel, _ f: Finish, sub: Bool, port: Double = 0) -> SCNNode {
        let g = SCNNode(), w = m.w / 1000, h = m.h / 1000, d = m.d / 1000; g.addChildNode(.box(w, h, d, sub ? 0.014 : 0.008, Surf.finish(f), 0, h / 2, 0))
        let z = d / 2 + 0.0006
        if f != .nero, !sub { g.addChildNode(.box(w - 0.012, h - 0.012, 0.004, 0.002, Surf.pbr(0x1C1D20, 0.42), 0, h / 2, z)) }
        for c in m.cones {
            let D = min(c.mm / 1000, w * 0.93 / 1.13), n = driver(D, tweeter: c.mm < 40, m.brand == "B&W" && !sub ? .kevlar : m.brand == "Yamaha" ? .white : .dark); n.position = SCNVector3(0, c.y * h, z + 0.002); g.addChildNode(n)
        }
        if port > 0 {
            let r = port / 2, t = SCNTorus(ringRadius: r, pipeRadius: 0.006); t.materials = [Surf.pbr(0x161618, 0.45)]; let a = SCNNode(t, w / 2 - r - 0.035, r + 0.04, z); a.eulerAngles.x = .pi / 2
            let k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(white: 0.02, alpha: 1); let hole = SCNNode(Mesh.lathe([(0.0001, 0), (r, 0)], k), w / 2 - r - 0.035, r + 0.04, z + 0.001); hole.eulerAngles.x = .pi / 2; g.add(a, hole)
        }
        return g
    }
    /// Cassa da parete, da soffitto o centrale.
    static func extra(_ e: Extra, _ f: Finish, _ u: Surround) -> SCNNode {
        let g = SCNNode(), m = Surf.finish(f)
        if e.ch.top {
            g.add(.rod(0.115, 0.018, Surf.pbr(0xFBFBFA, 0.5), 0, e.z - 0.009, 0)); let d = driver(0.15, tweeter: false, .dark); d.eulerAngles.x = .pi / 2; d.position = SCNVector3(0, e.z - 0.02, 0); g.addChildNode(d)
            let line = SCNMaterial(); line.lightingModel = .constant; line.diffuse.contents = UIColor(hex: 0x0A84FF); line.transparency = 0.35; let r = SCNNode.rod(0.004, e.z, line, 0, e.z / 2, 0), q = SCNNode(Mesh.lathe([(0.1, 0), (0.115, 0)], line), 0, 0.022, 0); r.castsShadow = false; q.castsShadow = false; g.add(r, q); g.enumerateChildNodes { n, _ in n.castsShadow = false }; return g
        }
        if e.ch != .c, let q = u.model { // modello scelto, col suo piedistallo se serve
            let n = speaker(q, f, sub: false), low = e.z - q.h / 2000; n.position.y = Float(max(0, low)); g.addChildNode(n); if low > 0.12, u.mount == .piedistallo { g.addChildNode(stand(low, q)) }; if u.mount == .piedistallo { g.addChildNode(blob(q.w / 1000, q.d / 1000, 0.09, 0.3)) }; return g
        }
        let c = e.ch == .c, w = c ? 0.46 : 0.17, h = c ? 0.17 : 0.28, d = c ? 0.24 : 0.16; g.addChildNode(.box(w, h, d, 0.008, m, 0, e.z, 0)); let z = d / 2 + 0.001
        for (x, y, s) in c ? [(-0.14, 0.0, 0.12), (0.14, 0, 0.12)] : [(0.0, -0.05, 0.13)] { let n = driver(s, tweeter: false, .dark); n.position = SCNVector3(x, e.z + y, z); g.addChildNode(n) }
        let t = driver(0.025, tweeter: true, .dark); t.position = SCNVector3(0, e.z + (c ? 0 : 0.085), z); g.addChildNode(t)
        if !c, u.mount == .piedistallo { let k = Surf.pbr(0x26272A, 0.4, metal: 0.5), low = e.z - h / 2; g.add(.rod(0.013, low, k, 0, low / 2, 0), .rod(0.12, 0.014, k, 0, 0.008, 0), blob(0.2, 0.2, 0.07, 0.3)) }
        if c { g.addChildNode(blob(w, d, 0.08, 0.3)); if abs(e.z - 0.6) < 0.001 { g.add(.rod(0.02, e.z - 0.1, Surf.pbr(0x26272A, 0.4, metal: 0.5), 0, (e.z - 0.1) / 2, 0), .box(0.32, 0.018, 0.24, 0.008, Surf.pbr(0x26272A, 0.4, metal: 0.5), 0, 0.009, 0)) } }
        return g
    }
    static func stand(_ z: Double, _ m: SpeakerModel) -> SCNNode {
        let g = SCNNode(), k = Surf.pbr(0x26272A, 0.38, metal: 0.5), w = m.w / 1000, d = m.d / 1000
        g.add(.box(max(0.18, w), 0.016, d * 0.85, 0.006, k, 0, z - 0.008, 0), .rod(0.026, z - 0.03, k, 0, z / 2, 0), .box(w + 0.08, 0.018, d, 0.008, k, 0, 0.009, 0)); return g
    }
    static func furniture(_ f: Furniture, busy: Set<Int> = []) -> SCNNode {
        let g = SCNNode(), k = f.kind, w = f.w, d = f.d, h = f.h, own = f.color.map { Surf.pbr($0, 0.45) }, wood = own ?? Surf.finish(.legno), white = k == .armadio ? own ?? Surf.pbr(0xFAFAF8, 0.4) : Surf.pbr(0xFAFAF8, 0.4)
        func legs(_ a: Double, _ b: Double, _ H: Double, _ r: Double) { for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(r, H, wood, x * (w / 2 - a), H / 2, z * (d / 2 - b), bottom: r * 0.7)) } } }
        switch k {
        case .letto, .lettoDoppio:
            let wood = Surf.finish(.legno)
            g.add(.box(w, 0.16, d, 0.03, wood, 0, 0.2, 0), .box(w - 0.04, 0.22, d - 0.06, 0.08, Surf.cloth(0xF7F6F3), 0, 0.38, 0.01), .box(w + 0.03, 0.13, d * 0.66, 0.05, Surf.cloth(f.color ?? 0xB5C4D4), 0, 0.465, d * 0.155), .box(w + 0.07, 0.15, 0.26, 0.05, Surf.cloth(0xF1F3F6), 0, 0.472, -d * 0.15), .box(w, 0.85, 0.07, 0.034, wood, 0, 0.5, -d / 2 + 0.035))
            let n = k == .letto ? 1 : 2
            for i in 0..<n { let p = SCNNode.box(w / Double(n) - 0.16, 0.14, 0.42, 0.069, Surf.cloth(0xFFFFFF), n == 1 ? 0 : (Double(i) - 0.5) * w / 2, 0.55, -d / 2 + 0.34); p.eulerAngles.x = 0.22; g.addChildNode(p) }
            legs(0.1, 0.12, 0.14, 0.025)
        case .scrivania: g.addChildNode(.box(w, 0.035, d, 0.012, wood, 0, h - 0.018, 0)); legs(0.06, 0.06, h - 0.035, 0.02); g.addChildNode(.box(0.42, 0.1, d - 0.16, 0.01, white, w / 2 - 0.3, h - 0.09, 0))
        case .armadio:
            g.addChildNode(.box(w, h, d, 0.012, white, 0, h / 2, 0))
            for i in [-0.5, 0.5] { g.add(.box(w / 2 - 0.008, h - 0.08, 0.018, 0.006, white, i * w / 2, h / 2 + 0.02, d / 2 + 0.009), .box(0.012, 0.3, 0.018, 0.006, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), i * 0.07, h / 2, d / 2 + 0.027)) }
        case .divano:
            let c = Surf.cloth(f.color ?? 0xC6CACF), wood = Surf.finish(.legno); _ = wood; g.add(.box(w, 0.22, d, 0.06, c, 0, 0.24, 0), .box(w, 0.55, 0.2, 0.09, c, 0, 0.5, -d / 2 + 0.1)); for x in [-1.0, 1] { g.addChildNode(.box(0.18, 0.42, d, 0.08, c, x * (w / 2 - 0.09), 0.34, 0)) }
            let W = (w - 0.38) / 2; for i in [-0.5, 0.5] { g.addChildNode(.box(W - 0.01, 0.17, d - 0.22, 0.06, Surf.cloth(f.color ?? 0xD1D5DA), i * W, 0.42, 0.09)); let b = SCNNode.box(W - 0.03, 0.38, 0.16, 0.075, Surf.cloth(f.color ?? 0xDADDE1), i * W, 0.64, -d / 2 + 0.25); b.eulerAngles.x = -0.16; g.addChildNode(b) }
            legs(0.1, 0.1, 0.13, 0.02)
        case .libreria:
            for x in [-1.0, 1] { g.addChildNode(.box(0.025, h, d, 0.006, wood, x * (w / 2 - 0.0125), h / 2, 0)) }; g.addChildNode(.box(w - 0.03, h, 0.012, 0.003, wood, 0, h / 2, -d / 2 + 0.006))
            var r = Surf.RNG(); let cs = [0xD9DDE2, 0x8FA3B8, 0xE8D9C0, 0x5B6B7C, 0xC98F74, 0xF4F4F2, 0xA8B5A0].map { Surf.pbr(UInt32($0), 0.8) }
            g.addChildNode(.box(w - 0.03, 0.022, d, 0.005, wood, 0, h - 0.011, 0))
            for (i, bay) in f.bays.enumerated() {
                let y = bay.y - f.z; g.addChildNode(.box(w - 0.03, 0.022, d, 0.005, wood, 0, y - 0.011, 0)); if busy.contains(i) { continue }
                var x = -w / 2 + 0.04; let end = w / 2 - 0.05 - r.next() * 0.3; while x < end { let t = 0.018 + r.next() * 0.028, H = min(bay.free - 0.03, 0.2 + r.next() * 0.09); if H < 0.08 { break }; g.addChildNode(.box(t, H, min(0.19, d - 0.05), 0.003, cs[min(6, Int(r.next() * 7))], x + t / 2, y + H / 2, 0.02)); x += t + 0.002 }
            }
        case .mobileTV: g.addChildNode(.box(w, h - 0.12, d, 0.012, wood, 0, 0.12 + (h - 0.12) / 2, 0)); for i in [-1.0, 0, 1] { g.addChildNode(.box(w / 3 - 0.012, h - 0.15, 0.014, 0.006, white, i * w / 3, 0.12 + (h - 0.12) / 2, d / 2 + 0.005)) }; legs(0.1, 0.08, 0.12, 0.018)
        case .comodino:
            g.add(.box(w, h - 0.1, d, 0.012, wood, 0, 0.1 + (h - 0.1) / 2, 0)); for i in [0.0, 1] { let H = (h - 0.13) / 2; g.add(.box(w - 0.03, H - 0.008, 0.014, 0.005, white, 0, 0.115 + H * (i + 0.5), d / 2 + 0.005), .box(0.1, 0.012, 0.016, 0.005, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), 0, 0.115 + H * (i + 0.5), d / 2 + 0.018)) }; legs(0.06, 0.06, 0.1, 0.014)
        case .tavolo: g.addChildNode(.box(w, 0.04, d, 0.014, wood, 0, h - 0.02, 0)); legs(0.09, 0.09, h - 0.04, 0.028)
        case .poltrona:
            let c = Surf.cloth(f.color ?? 0xB9A58E); g.add(.box(w, 0.24, d, 0.07, c, 0, 0.26, 0), .box(w - 0.3, 0.16, d - 0.2, 0.06, c, 0, 0.42, 0.06), .box(0.16, 0.4, d, 0.075, c, w / 2 - 0.08, 0.38, 0), .box(0.16, 0.4, d, 0.075, c, -w / 2 + 0.08, 0.38, 0)); let b = SCNNode.box(w - 0.06, h - 0.25, 0.2, 0.09, c, 0, h / 2 + 0.12, -d / 2 + 0.12); b.eulerAngles.x = -0.12; g.addChildNode(b); legs(0.12, 0.12, 0.15, 0.018)
        case .tv: g.add(.box(w, h, d * 0.6, 0.012, Surf.pbr(0x17181A, 0.35), 0, h / 2, 0), .box(w - 0.02, h - 0.02, 0.004, 0.002, Surf.pbr(0x05070A, 0.08), 0, h / 2, d * 0.3 + 0.001))
        case .pianta:
            let r = min(w, d) / 2; g.addChildNode(SCNNode(Mesh.lathe([(0.001, 0), (r * 0.62, 0), (r * 0.8, 0.28), (r * 0.74, 0.28), (r * 0.7, 0.24), (0.001, 0.24)], Surf.pbr(f.color ?? 0xF1EEE8, 0.6)))); let leaf = Surf.pbr(0x4E8054, 0.55); leaf.isDoubleSided = true; var q = Surf.RNG()
            for i in 0..<16 { let a = Double(i) * 2.4, L = (h - 0.3) * (0.55 + q.next() * 0.45), out = r * (0.5 + q.next() * 0.9), p: [SIMD3<Double>] = [SIMD3(0, 0.24, 0), SIMD3(cos(a) * out * 0.35, 0.24 + L * 0.6, sin(a) * out * 0.35), SIMD3(cos(a) * out, 0.24 + L, sin(a) * out)]; g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(p), 0.006, leaf, sides: 6))); let s = SCNSphere(radius: 1); s.segmentCount = 20; s.materials = [leaf]; let n = SCNNode(s, cos(a) * out, 0.24 + L, sin(a) * out); n.scale = SCNVector3(0.045, 0.012, 0.13); n.eulerAngles = SCNVector3(Float(0.5), Float(.pi / 2 - a), 0); g.addChildNode(n) }
        case .tappeto: g.addChildNode(.box(w, 0.016, d, 0.008, Surf.cloth(f.color ?? 0xDCD6CC), 0, 0.012, 0))
        }
        return g
    }
    /// Porta o finestra appoggiata alla parete, dalle due parti.
    static func opening(_ o: Opening) -> SCNNode {
        let g = SCNNode(), white = Surf.pbr(0xFFFFFF, 0.45), t = 0.06, deep = 0.11
        g.add(.box(o.w + 2 * t, t, deep, 0.006, white, 0, o.z + o.h + t / 2, 0), .box(t, o.h, deep, 0.006, white, -o.w / 2 - t / 2, o.z + o.h / 2, 0), .box(t, o.h, deep, 0.006, white, o.w / 2 + t / 2, o.z + o.h / 2, 0))
        let void = SCNMaterial(); void.lightingModel = .constant; void.diffuse.contents = UIColor(hex: o.kind == .porta ? 0xC9CDD3 : 0xDCEBF6); if o.open || o.kind == .finestra { g.addChildNode(.box(o.w, o.h, 0.085, 0.001, void, 0, o.z + o.h / 2, 0)) }
        if o.kind == .finestra { g.addChildNode(.box(o.w + 2 * t + 0.06, 0.04, deep + 0.05, 0.008, white, 0, o.z - 0.02, 0)) }
        let leaf = SCNNode(), glass = Surf.pbr(0xBFD9EA, 0.05)
        func wing(_ w: Double, _ hinge: Double) { // hinge -1 a sinistra, 1 a destra
            let n = SCNNode(), c = -hinge * w / 2
            if o.kind == .porta { n.add(.box(w - 0.006, o.h - 0.006, 0.04, 0.006, white, c, o.z + o.h / 2, 0), .box(w * 0.66, o.h * 0.34, 0.05, 0.01, white, c, o.z + o.h * 0.73, 0), .box(w * 0.66, o.h * 0.34, 0.05, 0.01, white, c, o.z + o.h * 0.27, 0), .box(0.11, 0.02, 0.1, 0.008, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), -hinge * (w - 0.1), o.z + 1.0, 0)) }
            else { n.add(.box(w - 0.004, o.h, 0.012, 0.002, glass, c, o.z + o.h / 2, 0)); for y in [0.02, o.h - 0.02] { n.addChildNode(.box(w, 0.045, 0.05, 0.005, white, c, o.z + y, 0)) }; for x in [0.02, w - 0.02] { n.addChildNode(.box(0.045, o.h, 0.05, 0.005, white, -hinge * x, o.z + o.h / 2, 0)) } }
            n.position = SCNVector3(hinge * w * (o.kind == .porta ? 0.5 : 1), 0, 0.045); if o.open { n.eulerAngles.y = Float(hinge * 1.25) }; leaf.addChildNode(n)
        }
        if o.kind == .porta { wing(o.w, -1) } else { wing(o.w / 2, -1); wing(o.w / 2, 1) }; g.addChildNode(leaf); return g
    }
    /// Ombra della stanza, con la sua forma vera.
    static func shade(_ poly: [Pt], _ soft: Double, _ dark: Double) -> SCNNode {
        let xs = poly.map(\.x), ys = poly.map(\.y), x0 = xs.min()! - soft, x1 = xs.max()! + soft, y0 = ys.min()! - soft, y1 = ys.max()! + soft, N = 128; var r = Room(); r.poly = poly; var px = [UInt8](repeating: 0, count: N * N * 4)
        for j in 0..<N { for i in 0..<N {
            let x: Double = x0 + (x1 - x0) * (Double(i) + 0.5) / Double(N), y: Double = y0 + (y1 - y0) * (Double(j) + 0.5) / Double(N); var d = 0.0
            if !r.contains(x, y) { d = 9; for k in poly.indices { d = min(d, Sim.segment(x, y, poly[k], poly[r.next(k)])) } }
            let t: Double = max(0, 1 - d / soft); px[(j * N + i) * 4 + 3] = UInt8(255 * dark * t * t * (3 - 2 * t))
        } }
        let g = SCNPlane(width: x1 - x0, height: y1 - y0), m = SCNMaterial(); m.lightingModel = .constant; m.writesToDepthBuffer = false; g.materials = [m]
        if let p = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: N, height: N, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: N * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) { m.diffuse.contents = c }
        let n = SCNNode(g); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; return n
    }
    /// Ombra morbida di contatto: un'immagine sola, stirata sotto ogni oggetto.
    static func blob(_ w: Double, _ d: Double, _ soft: Double, _ dark: Double) -> SCNNode {
        let N = 96, W = w + soft * 2, D = d + soft * 2; var px = [UInt8](repeating: 0, count: N * N * 4)
        for j in 0..<N { for i in 0..<N {
            let x: Double = abs((Double(i) + 0.5) / Double(N) - 0.5) * W - w / 2 + soft * 0.4, y: Double = abs((Double(j) + 0.5) / Double(N) - 0.5) * D - d / 2 + soft * 0.4
            let e: Double = hypot(max(0, x), max(0, y)) / (soft * 1.4), t: Double = max(0, 1 - e); px[(j * N + i) * 4 + 3] = UInt8(255 * dark * t * t * (3 - 2 * t))
        } }
        let g = SCNPlane(width: W, height: D), m = SCNMaterial(); m.lightingModel = .constant; m.writesToDepthBuffer = false; g.materials = [m]
        if let p = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: N, height: N, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: N * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) { m.diffuse.contents = c }
        let n = SCNNode(g, 0, 0.014, 0); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; return n
    }
    static func ear(_ z: Double) -> SCNNode {
        let g = SCNNode(), s = SCNSphere(radius: 0.1); s.segmentCount = 48; let m = Surf.pbr(0x0A84FF, 0.18); m.clearCoat.contents = 1.0 as NSNumber; s.materials = [m]
        let flat = SCNMaterial(); flat.lightingModel = .constant; flat.diffuse.contents = UIColor(hex: 0x0A84FF); flat.transparency = 0.55; flat.isDoubleSided = true
        let pin = SCNNode.rod(0.005, z - 0.3, flat, 0, (z - 0.3) / 2, 0), ring = SCNNode(Mesh.lathe([(0.1, 0), (0.125, 0)], flat), 0, 0.022, 0); pin.castsShadow = false; ring.castsShadow = false
        // Testa e spalle, rivolte verso le casse.
        let c = SCNSphere(radius: 0.2); c.segmentCount = 48; c.materials = [m]; let sh = SCNNode(c, 0, z - 0.3, -0.01); sh.scale = SCNVector3(1.05, 0.75, 0.55); let nose = SCNSphere(radius: 0.022); nose.materials = [m]; g.add(sh, .rod(0.045, 0.1, m, 0, z - 0.12, -0.01), SCNNode(nose, 0, z - 0.01, 0.1))
         g.add(SCNNode(s, 0, z, 0), pin, ring); return g
    }

    // MARK: crossover, unità 1 = 10 cm
    static func coil(_ v: Double) -> (SCNNode, Double) {
        let R = max(0.2, min(0.29, 0.235 * cbrt(v))), h = R * 0.95, wire = R * 0.066, turns = Int((h - 0.03) / (wire * 2)), g = SCNNode(), cu = Surf.pbr(0xD07A3C, 0.24, metal: 0.95), pl = Surf.pbr(0xF5F5F2, 0.45)
        g.add(.rod(R * 1.06, 0.016, pl, 0, 0.012, 0), .rod(R * 1.06, 0.016, pl, 0, h + 0.02, 0), .rod(R - wire * 1.6, h - 0.01, cu, 0, h / 2 + 0.015, 0), .rod(R * 0.34, 0.02, Surf.pbr(0x26282B, 0.7), 0, h + 0.022, 0))
        let path: [SIMD3<Double>] = (0...(turns * 44)).map { i in let a = Double(i) / 44 * 2 * .pi, r = R - wire; return SIMD3(cos(a) * r, 0.025 + wire + Double(i) / 44 * wire * 1.98, sin(a) * r) }
        g.addChildNode(SCNNode(Mesh.tube(path, wire, cu))); return (g, R)
    }
    static func capacitor(_ text: String, _ v: Double) -> (SCNNode, Double, Double) {
        let r = max(0.075, min(0.135, 0.092 * cbrt(v / 4))), L = r * 3.2, f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: f).image { c in
            UIColor(hex: 0x1D55A0).setFill(); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 512)); UIColor(hex: 0xE8EDF3).setFill(); c.fill(CGRect(x: 0, y: 26, width: 1024, height: 12)); c.fill(CGRect(x: 0, y: 474, width: 1024, height: 12))
            let s = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 84, weight: .bold), .foregroundColor: UIColor.white]), z = s.size(), g = c.cgContext
            for i in 0..<4 { g.saveGState(); g.translateBy(x: 128 + Double(i) * 256, y: 256); g.rotate(by: .pi / 2); s.draw(at: CGPoint(x: -z.width / 2, y: -z.height / 2)); g.restoreGState() }
        }
        let m = Surf.pbr(0xFFFFFF, 0.28); m.diffuse.contents = img; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.clearCoat.contents = 0.8 as NSNumber
        let a = SCNNode(); a.addChildNode(SCNNode(Mesh.lathe([(r, -L * 0.465), (r, L * 0.465)], m)))
        a.addChildNode(SCNNode(Mesh.lathe([(0.001, -L / 2), (r * 0.86, -L / 2), (r * 0.985, -L / 2 + r * 0.14), (r * 0.985, L / 2 - r * 0.14), (r * 0.86, L / 2), (0.001, L / 2)], Surf.pbr(0xECE9DF, 0.55))))
        a.eulerAngles.z = .pi / 2; a.position.y = Float(r + 0.015); let g = SCNNode(); g.addChildNode(a); return (g, L / 2 + 0.09, r)
    }
    static let boardDepth = 2.5
    static func boardWidth(_ p: Passive) -> Double { 1.5 + 0.72 * Double(max(2, Audio.parts(p, high: false).count)) }
    static func crossover(_ p: Passive) -> SCNNode {
        let G = SCNNode(), W = boardWidth(p), D = boardDepth, S = 500.0, top = 0.055, inX = -W / 2 + 0.24, outX = W / 2 - 0.24
        var tracks: [(Double, Double, Double)] = [], pads: [(Double, Double)] = [], labels: [(String, Double, Double, Double, Bool)] = []
        let tin = Surf.pbr(0xDDE0E3, 0.2, metal: 0.98), brass = Surf.pbr(0xDDB45C, 0.24, metal: 0.95), copper = Surf.pbr(0xD07A3C, 0.24, metal: 0.95)
        func pad(_ x: Double, _ z: Double) { pads.append((x, z)); let s = SCNSphere(radius: 0.036); s.materials = [tin]; G.addChildNode(SCNNode(s, x, 0.058, z)) }
        func lead(_ q: [(Double, Double, Double)], _ m: SCNMaterial, _ r: Double) { G.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(q.map { SIMD3($0.0, $0.1, $0.2) }), r, m, sides: 10))) }
        func terminal(_ x: Double, _ z: Double) { G.add(.box(0.22, 0.16, 0.2, 0.02, Surf.pbr(0x1F2226, 0.4), x, top + 0.08, z), .rod(0.056, 0.06, brass, x, top + 0.165, z), .box(0.085, 0.014, 0.014, 0.002, Surf.pbr(0x5F4A1D, 0.6), x, top + 0.196, z)) }
        for (high, row, name) in [(false, -0.6, "WOOFER"), (true, 0.6, "TWEETER")] {
            let ps = Audio.parts(p, high: high), sg = row - 0.27, gn = row + 0.4; var from = inX; let span = W - 1.3, dx = span / Double(ps.count)
            tracks.append((inX, outX, gn)); labels += [(name, outX - 0.14, row + 0.57, 44, true), ("+", outX - 0.24, sg, 50, false), ("−", outX - 0.24, gn, 50, false), ("+", inX + 0.24, sg, 50, false), ("−", inX + 0.24, gn, 50, false)]
            for x in [inX, outX] { terminal(x, sg); terminal(x, gn) }
            for (i, q) in ps.enumerated() {
                let x = ps.count == 1 ? 0 : -span / 2 + dx * (Double(i) + 0.5), z = q.series ? sg : (sg + gn) / 2 + 0.05; let n: SCNNode, r: Double, edge: Double
                if q.coil {
                    (n, r) = coil(q.value); edge = r + 0.09
                    if q.series { lead([(x - edge, 0.05, z), (x - r - 0.03, 0.1, z), (x - r * 0.9, 0.12, z)], copper, 0.018); lead([(x + r * 0.9, 0.12, z), (x + r + 0.03, 0.1, z), (x + edge, 0.05, z)], copper, 0.018) }
                    else { lead([(x, 0.12, z - r * 0.9), (x, 0.1, z - r - 0.02), (x, 0.05, sg)], copper, 0.018); lead([(x, 0.12, z + r * 0.9), (x, 0.1, z + r + 0.02), (x, 0.05, gn)], copper, 0.018) }
                } else {
                    let c = capacitor(q.text, q.value); n = c.0; r = c.1; edge = r + 0.06; let y = c.2 + 0.015 + top
                    if q.series { lead([(x - r + 0.02, y, z), (x - r - 0.03, y, z), (x - edge, 0.05, z)], tin, 0.012); lead([(x + r - 0.02, y, z), (x + r + 0.03, y, z), (x + edge, 0.05, z)], tin, 0.012) }
                    else { n.eulerAngles.y = -.pi / 2; lead([(x, y, z - r + 0.02), (x, y, min(z - r - 0.02, sg + 0.02)), (x, 0.05, sg)], tin, 0.012); lead([(x, y, z + r - 0.02), (x, y, max(z + r + 0.02, gn - 0.02)), (x, 0.05, gn)], tin, 0.012) }
                }
                if q.series { tracks.append((from, x - edge, sg)); from = x + edge; pad(x - edge, sg); pad(x + edge, sg) } else { pad(x, sg); pad(x, gn) }
                n.position = SCNVector3(x, top, z); n.name = q.tag; G.addChildNode(n)
                labels.append(("\(q.tag)  \(q.text)", x, q.series ? sg + (q.coil ? r + 0.15 : 0.27) : gn + 0.17, 44, false))
            }
            tracks.append((from, outX, sg))
        }
        labels.append(("INGRESSO", inX + 0.06, 0, 38, true))
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: W * S, height: D * S), format: f).image { c in
            let g = c.cgContext; func X(_ v: Double) -> Double { (v + W / 2) * S }; func Z(_ v: Double) -> Double { (v + D / 2) * S }
            UIColor(hex: 0x15392C).setFill(); c.fill(CGRect(x: 0, y: 0, width: W * S, height: D * S)); UIColor(hex: 0x2C7256).setStroke(); g.setLineWidth(64); g.setLineCap(.round)
            for t in tracks { g.move(to: CGPoint(x: X(t.0), y: Z(t.2))); g.addLine(to: CGPoint(x: X(t.1), y: Z(t.2))); g.strokePath() }
            UIColor(hex: 0xDDE0E3).setFill(); for q in pads { g.fillEllipse(in: CGRect(x: X(q.0) - 25, y: Z(q.1) - 25, width: 50, height: 50)) }
            for l in labels { let s = NSAttributedString(string: l.0, attributes: [.font: UIFont.systemFont(ofSize: l.3, weight: l.4 ? .heavy : .semibold), .foregroundColor: UIColor(white: 0.97, alpha: 1)]), z = s.size(); s.draw(at: CGPoint(x: X(l.1) - z.width / 2, y: Z(l.2) - z.height / 2)) }
        }
        let face = Surf.pbr(0xFFFFFF, 0.78); face.diffuse.contents = img; face.diffuse.mipFilter = .linear; face.diffuse.maxAnisotropy = 16
        let pl = SCNPlane(width: W - 0.05, height: D - 0.05); pl.materials = [face]; let fn = SCNNode(pl, 0, 0.0562, 0); fn.eulerAngles.x = -.pi / 2; fn.castsShadow = false
        G.add(.box(W, 0.055, D, 0.02, Surf.pbr(0x15392C, 0.5), 0, 0.0275, 0), fn)
        for a in [-1.0, 1] { for b in [-1.0, 1] { G.add(.rod(0.045, 0.02, tin, a * (W / 2 - 0.1), 0.07, b * (D / 2 - 0.1)), .rod(0.05, 0.1, brass, a * (W / 2 - 0.1), -0.05, b * (D / 2 - 0.1))) } }
        G.position.y = 0.01; return G
    }
}
