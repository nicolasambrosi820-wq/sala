import SceneKit
import UIKit

/// Casse, mobili e crossover in 3D.
enum Objects3D {
    private static func arc(_ n: Int, _ f: (Double) -> (Double, Double)) -> [(Double, Double)] { (0...n).map { f(Double($0) / Double(n)) } }
    /// Fibra intrecciata: due fili che passano uno sopra l'altro.
    static func weave(_ hex: UInt32) -> UIImage? {
        if let i = woven[hex] { return i }; let N = 64, c = [Double(hex >> 16 & 255), Double(hex >> 8 & 255), Double(hex & 255)]; var px = [UInt8](repeating: 255, count: N * N * 4)
        for y in 0..<N { for x in 0..<N { let a = (x / 16 + y / 16) % 2 == 1, u = Double((a ? x : y) % 16) / 16, k: Double = (a ? 1.06 : 0.92) * (0.8 + 0.24 * sin(u * .pi)); for j in 0..<3 { px[(y * N + x) * 4 + j] = UInt8(min(255, c[j] * k)) } } }
        guard let g = Surf.bitmap(px, N, N) else { return nil }; let i = UIImage(cgImage: g); woven[hex] = i; return i
    }
    private static var woven: [UInt32: UIImage] = [:]
    /// Un altoparlante. Il piano zero è il frontale: anello a filo, cono che scende dentro.
    static func driver(_ dia: Double, _ kind: Cone.Kind?, _ b: Brand) -> SCNNode {
        let R = dia / 2, g = SCNNode(), s = Gloss.current, plate = s.skin(0x1B1C1F, 0.28), silver = s.skin(0xC9CCD2, 0.16, metal: 1); func add(_ p: [(Double, Double)], _ m: SCNMaterial, _ flat: Double = 0) { g.addChildNode(Mesh.turn(p, m, flat: flat)) }
        switch kind ?? (dia < 0.04 ? .dome : nil) {
        case .dome:
            let big = dia > 0.04, F = big ? 0.66 : 1.0
            add([(R * 1.0, -0.003), (R * (1 + 0.15 * F), -0.0018), (R * (1 + 0.6 * F), 0.0004), (R * (1 + 0.95 * F), 0.0016), (R * (1 + 1.03 * F), 0.0014), (R * (1 + 1.05 * F), -0.0004)], plate)
            add(arc(16) { (R * 0.99 * sin($0 * .pi / 2) + 0.0001, -0.003 + R * 0.5 * cos($0 * .pi / 2)) }, b.softDome || big ? s.skin(0x1C1D1F, 0.6) : silver); return g
        case .horn: // tromba quadrata che si stringe verso la gola
            let k = horn(dia), gola = R * 1.05; var m = Mesh(); let N = 48, steps = 10, hole = Mesh.Hole(x: 0, y: 0, a: k.a, b: k.b, square: true), end = Mesh.Hole(x: 0, y: 0, a: gola, b: gola)
            for j in 0...steps { let t = Double(j) / Double(steps), e = pow(t, 0.62), z = -k.deep * t; for i in 0...N { let a = Double(i) / Double(N) * 2 * .pi, r = hole.edge(a) * (1 - e) + end.edge(a) * e, q = 0.55 + 0.3 * t, l = (1 + q * q).squareRoot(); m.p.append(SCNVector3(r * cos(a), r * sin(a), z)); m.n.append(SCNVector3(-cos(a) / l, -sin(a) / l, q / l)); m.uv.append(CGPoint(x: Double(i) / Double(N), y: t)) } }
            for j in 0..<steps { for i in 0..<N { let a = Int32(j * (N + 1) + i), c = a + Int32(N + 1); m.idx += [a, a + 1, c + 1, a, c + 1, c] } }
            g.addChildNode(SCNNode(m.geometry(s.skin(0x17181A, 0.38)))); let dome = Mesh.turn(arc(12) { (gola * sin($0 * .pi / 2) + 0.0001, R * 0.5 * cos($0 * .pi / 2)) }, b.copper ? s.skin(0xC98A55, 0.2, metal: 1) : silver); dome.position.z = Float(-k.deep - 0.001); g.addChildNode(dome); return g
        case .ribbon:
            let h = max(0.044, dia * 1.45), w = h * 0.62, p = Mesh.shell(w * 1.5, h * 1.22, 0.005, 0.0022, [], plate, plate), gold = s.skin(b.ribbon, 0.3, metal: 1); p.position = SCNVector3(0, -h * 0.61, 0.001); g.addChildNode(p)
            for i in 0..<9 { let r = SCNNode(SCNCapsule(capRadius: w * 0.042, height: h * 0.86), (Double(i) - 4) * w * 0.092, 0, 0.0034); r.geometry?.materials = [gold]; g.addChildNode(r) }; return g
        case .panel: return g
        default: break
        }
        let D = R * 0.34, coax = kind == .coax, cone = b.metal ? s.skin(b.cone, 0.3, metal: 0.9) : s.skin(b.cone, 0.42, metal: 0.25, map: weave(b.cone)), rubber = s.skin(0x0C0C0D, 0.6)
        add([(R * 1.0, -0.002), (R * 1.02, 0.002), (R * 1.045, 0.003), (R * 1.12, 0.0028), (R * 1.13, 0.0018), (R * 1.13, -0.0005)], b.bright ? s.skin(0xB9BDC4, 0.26, metal: 1) : plate)
        add(arc(18) { (R * (0.91 - 0.09 * cos($0 * .pi)), -0.002 - R * 0.02 * (1 - $0) + R * 0.07 * sin($0 * .pi)) }, rubber)
        add(arc(20) { (R * (0.29 + 0.531 * $0), -R * 0.02 - D * pow(1 - $0, 0.85)) }, cone, 95)
        if coax { add([(R * 0.2, -D * 1.02), (R * 0.27, -D * 0.93), (R * 0.31, -D * 0.96)], plate); add(arc(12) { (R * 0.2 * sin($0 * .pi / 2) + 0.0001, -D * 1.02 + R * 0.1 * cos($0 * .pi / 2)) }, silver) }
        else if b.bullet { add(arc(14) { (R * 0.24 * pow($0, 0.7) + 0.0001, -D + R * 0.42 * (1 - pow($0, 1.7))) }, b.bright ? silver : s.skin(0x141517, 0.2)); add([(R * 0.2, -D), (R * 0.3, -D)], rubber) }
        else { add(arc(14) { (R * 0.3 * sin($0 * .pi / 2) + 0.0001, -D + R * 0.19 * cos($0 * .pi / 2)) }, b.sameCap ? (b.metal ? s.skin(b.cone, 0.26, metal: 0.9) : s.skin(b.cone, 0.4)) : s.skin(0x111214, 0.25)) }
        return g
    }
    private static func horn(_ dia: Double) -> (a: Double, b: Double, deep: Double) { let big = dia > 0.03, w = big ? min(0.3, dia * 4.6) : min(0.13, dia * 4.4); return (w / 2, (big ? w * 0.42 : w * 0.8) / 2, big ? 0.07 : 0.034) }
    /// Vernice del mobile della cassa.
    static func paint(_ f: Finish) -> SCNMaterial { switch f { case .nero: Gloss.current.skin(0x0D0E10, 0.17); case .bianco: Gloss.current.skin(0xEFEFEC, 0.2); case .legno: Gloss.current.skin(0xFFFFFF, 0.36, map: Surf.plank) } }
    static func speaker(_ m: SpeakerModel, _ f: Finish, sub: Bool, port: Double = 0) -> SCNNode {
        let g = SCNNode(), w = m.w / 1000, h = m.h / 1000, d = m.d / 1000, b = Brand.of(m), z = d / 2, q = Dress(m), soft = q.shape == .smusso ? min(w, h) * 0.11 : max(0.005, min(b.round, min(w, h) * 0.12)), body = q.skin(f), s = Gloss.current
        if q.rounded { return pod(m, f, q) }
        let bow = q.shape == .curvo ? 0.42 : 0, lean = q.shape == .inclinato ? 0.09 : 0, tilt = Float(-atan(lean)), wood = q.cheeks ? 0.022 : 0, cw = w - wood * 2
        if m.cones.contains(where: { $0.kind == .panel }) { // pannello planare: telaio sottile e tela
            let t = max(0.03, min(d, 0.05)); g.addChildNode(Mesh.shell(w, h, t, 0.008, [], body, body)); let c = Mesh.shell(w * 0.86, h * 0.9, 0.006, 0.002, [], s.skin(f == .bianco ? 0xD9DADC : 0x2C2E31, 0.95), s.skin(f == .bianco ? 0xD9DADC : 0x2C2E31, 0.95)); c.position = SCNVector3(0, h * 0.07, t / 2); let p = Mesh.shell(w * 1.05, 0.03, 0.36, 0.01, [], s.skin(0x17181A, 0.3), s.skin(0x17181A, 0.3)); g.add(c, p); return g
        }
        var holes: [Mesh.Hole] = []
        for c in m.cones {
            let D = min(c.mm / 1000, min(cw, h) * 0.95 / 1.13), n = driver(D, c.kind, b), x = (c.x ?? 0.5) * w - w / 2, y = c.y * h; n.position = SCNVector3(x, y, z - lean * y); n.eulerAngles.x = tilt; if q.grille == nil { g.addChildNode(n) }; let kind = c.kind ?? (D < 0.04 ? .dome : nil)
            switch kind { case .horn: let k = horn(D); holes.append(Mesh.Hole(x: x, y: y, a: k.a, b: k.b, square: true)); case .ribbon, .panel: break; case .dome: let r = D / 2 * (D > 0.04 ? 1.6 : 1.95); holes.append(Mesh.Hole(x: x, y: y, a: r, b: r)); default: holes.append(Mesh.Hole(x: x, y: y, a: D * 0.545, b: D * 0.545)) }
        }
        if port > 0 {
            let r = port / 2, x = w / 2 - r - 0.035, y = r + 0.04, p = Mesh.turn([(r, -0.12), (r, -0.02), (r * 1.06, -0.006), (r * 1.2, 0.0012), (r * 1.26, 0.0008)], s.skin(0x141517, 0.45)), k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(white: 0.02, alpha: 1)
            let end = Mesh.turn([(0.0001, -0.119), (r, -0.119)], k); if !holes.contains(where: { $0.y - $0.b < y + r * 1.25 && w <= h * 1.25 }) { holes.append(Mesh.Hole(x: x, y: y, a: r * 1.2, b: r * 1.2)) }; p.position = SCNVector3(x, y, z); end.position = SCNVector3(x, y, z); g.add(p, end)
        }
        let face = q.face(f) ?? (f == .nero || sub || b.whole ? body : s.skin(0x121316, 0.42))
        if q.cheeks { // fianchi di legno e in mezzo il mobile foderato
            g.addChildNode(Mesh.shell(cw, h - 0.008, d - 0.012, 0.006, holes, face, face))
            for x in [-1.0, 1] { let t = Mesh.shell(wood, h, d, 0.007, [], body, body); t.position.x = Float(x * (w - wood) / 2); g.addChildNode(t) }
        } else if let k = q.grille { // la griglia copre i coni
            g.addChildNode(Mesh.shell(w, h, d, max(soft, 0.006), [], body, body)); let cloth = Dress.stuff(k, f), t = Mesh.shell(w - 0.012, h - 0.014, 0.014, 0.006, [], cloth, cloth); t.position = SCNVector3(0, 0.007, z + 0.004); g.addChildNode(t)
        } else { g.addChildNode(Mesh.shell(w, h, d, sub ? max(soft, 0.01) : soft, holes, body, face, bow: bow, lean: lean)) }
        // Le torri poggiano su uno zoccolo.
        if m.form == "f" { let k = s.skin(0x111214, 0.3); g.addChildNode(Mesh.shell(w + 0.05, 0.018, d + 0.04, 0.006, [], k, k)) }
        return g
    }
    /// Cassa da parete, da soffitto o centrale.
    static func extra(_ e: Extra, _ f: Finish, _ u: Surround) -> SCNNode {
        let g = SCNNode()
        if e.ch.top {
            g.add(.rod(0.115, 0.018, Surf.pbr(0xFBFBFA, 0.5), 0, e.z - 0.009, 0)); g.add(.rod(0.1, 0.004, Surf.pbr(0xE3E5E8, 0.8), 0, e.z - 0.02, 0))
            let line = SCNMaterial(); line.lightingModel = .constant; line.diffuse.contents = UIColor(hex: 0x0A84FF); line.transparency = 0.35; let r = SCNNode.rod(0.004, e.z, line, 0, e.z / 2, 0), q = SCNNode(Mesh.lathe([(0.1, 0), (0.115, 0)], line), 0, 0.022, 0); r.castsShadow = false; q.castsShadow = false; g.add(r, q); g.enumerateChildNodes { n, _ in n.castsShadow = false }; return g
        }
        if e.ch != .c, let q = u.model { // modello scelto, col suo piedistallo se serve
            let n = speaker(q, f, sub: false), low = e.z - q.h / 2000; n.position.y = Float(max(0, low)); g.addChildNode(n); if low > 0.12, u.mount == .piedistallo { g.addChildNode(stand(low, q)) }; return g
        }
        // Il centrale è basso e largo, coi coni ai lati: non una cassa normale messa in mezzo.
        let c = e.ch == .c, q = c ? u.centre ?? SpeakerModel(brand: "", name: "", h: 170, w: 460, d: 240, f3: 65, cones: Catalog.lay(["130", "t25", "130"], 170, 460, "c"), form: "c") : SpeakerModel(brand: "", name: "", h: 280, w: 170, d: 160, f3: 70, cones: Catalog.lay(["t25", "130"], 280, 170, "s"), form: "s")
        let n = speaker(q, f, sub: false), low = e.z - q.h / 2000; n.position.y = Float(max(0, low)); g.addChildNode(n)
        if low > 0.12, c ? abs(e.z - 0.6) < 0.001 : u.mount == .piedistallo { g.addChildNode(stand(low, q)) }
        return g
    }
    static func stand(_ z: Double, _ m: SpeakerModel) -> SCNNode {
        let g = SCNNode(), k = Gloss.current.skin(0x141517, 0.3), w = m.w / 1000, d = m.d / 1000, plate = Mesh.shell(max(0.14, w - 0.03), 0.008, d * 0.72, 0.003, [], k, k); plate.position.y = Float(z - 0.009)
        let foot = Mesh.turn([(0.149, 0), (0.151, 0.004), (0.15, 0.015), (0.146, 0.0185), (0.12, 0.02), (0.0001, 0.02)], k), pole = Mesh.turn([(0.0165, 0.018), (0.0165, z - 0.012)], k); for n in [foot, pole] { n.eulerAngles.x = -.pi / 2 }; g.add(plate, foot, pole); return g
    }
    static func furniture(_ f: Furniture, busy: Set<Int> = []) -> SCNNode {
        if let n = Stock.node(f) { return n }
        let g = SCNNode(), k = f.kind, w = f.w, d = f.d, h = f.h, own = f.color.map { Surf.coat(Surf.pbr($0, 0.5), 0.25, 0.3) }, wood = own ?? Surf.finish(.legno), white = k == .armadio ? own ?? Surf.pbr(0xFAFAF8, 0.4) : Surf.pbr(0xFAFAF8, 0.4)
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
            let c = Surf.cloth(f.color ?? 0xAEB7C0), pad = Surf.cloth(f.color.map { shade($0, 1.12) } ?? 0xC4CBD2), arm = 0.21, back = 0.23
            g.add(.box(w - 0.02, 0.2, d - 0.02, 0.05, c, 0, 0.2, 0), .box(w - 0.03, h - 0.06, back, 0.1, c, 0, 0.1 + (h - 0.06) / 2, -d / 2 + back / 2)); for x in [-1.0, 1] { g.addChildNode(.box(arm, 0.5, d, 0.095, c, x * (w / 2 - arm / 2), 0.35, 0)) }
            let n = w > 2.3 ? 3 : 2, W = (w - arm * 2) / Double(n)
            for i in 0..<n { let x = (Double(i) - Double(n - 1) / 2) * W; g.addChildNode(.box(W - 0.008, 0.18, d - back + 0.05, 0.078, pad, x, 0.38, back / 2 + 0.005)); let b = SCNNode.box(W - 0.04, 0.42, 0.21, 0.1, pad, x, 0.64, -d / 2 + back + 0.07); b.eulerAngles.x = -0.17; g.addChildNode(b) }
            let k = SCNNode.box(0.42, 0.38, 0.15, 0.072, Surf.cloth(0x8FA9C4), -w / 2 + arm + 0.24, 0.64, -d / 2 + back + 0.24); k.eulerAngles = SCNVector3(-0.34, 0.22, 0); g.addChildNode(k); legs(0.12, 0.1, 0.11, 0.018)
        case .libreria:
            for x in [-1.0, 1] { g.addChildNode(.box(0.025, h, d, 0.006, wood, x * (w / 2 - 0.0125), h / 2, 0)) }; g.addChildNode(.box(w - 0.03, h, 0.012, 0.003, wood, 0, h / 2, -d / 2 + 0.006))
            var r = Surf.RNG(); let cs = [0xD9DDE2, 0x8FA3B8, 0xE8D9C0, 0x5B6B7C, 0xC98F74, 0xF4F4F2, 0xA8B5A0].map { Surf.pbr(UInt32($0), 0.8) }
            g.addChildNode(.box(w - 0.03, 0.022, d, 0.005, wood, 0, h - 0.011, 0))
            for (i, bay) in f.bays.enumerated() {
                let y = bay.y - f.z; g.addChildNode(.box(w - 0.03, 0.022, d, 0.005, wood, 0, y - 0.011, 0)); if busy.contains(i) { continue }
                var x = -w / 2 + 0.04; let end = w / 2 - 0.05 - r.next() * 0.3; while x < end { let t = 0.018 + r.next() * 0.028, H = min(bay.free - 0.03, 0.2 + r.next() * 0.09); if H < 0.08 { break }; g.addChildNode(.box(t, H, min(0.19, d - 0.05), 0.003, cs[min(6, Int(r.next() * 7))], x + t / 2, y + H / 2, 0.02)); x += t + 0.002 }
            }
        case .mobileTV:
            let t = min(0.14, h * 0.3), n = max(2, Int((w / 0.6).rounded())), W = w / Double(n), iron = Surf.pbr(0x232528, 0.4, metal: 0.5); g.addChildNode(.box(w, h - t, d - 0.02, 0.014, wood, 0, t + (h - t) / 2, -0.01))
            for i in 0..<n { g.addChildNode(.box(W - 0.014, h - t - 0.03, 0.018, 0.007, white, (Double(i) - Double(n - 1) / 2) * W, t + (h - t) / 2, d / 2 - 0.012)) }
            for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.013, t, iron, x * (w / 2 - 0.14), t / 2, z * (d / 2 - 0.07))) } }
        case .comodino:
            g.add(.box(w, h - 0.1, d, 0.012, wood, 0, 0.1 + (h - 0.1) / 2, 0)); for i in [0.0, 1] { let H = (h - 0.13) / 2; g.add(.box(w - 0.03, H - 0.008, 0.014, 0.005, white, 0, 0.115 + H * (i + 0.5), d / 2 + 0.005), .box(0.1, 0.012, 0.016, 0.005, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), 0, 0.115 + H * (i + 0.5), d / 2 + 0.018)) }; legs(0.06, 0.06, 0.1, 0.014)
        case .tavolo: g.addChildNode(.box(w, 0.04, d, 0.014, wood, 0, h - 0.02, 0)); legs(0.09, 0.09, h - 0.04, 0.028)
        case .poltrona:
            let c = Surf.cloth(f.color ?? 0xB9A58E), pad = Surf.cloth(f.color.map { shade($0, 1.1) } ?? 0xC9B8A4); g.add(.box(w - 0.02, 0.2, d - 0.02, 0.06, c, 0, 0.23, 0), .box(w - 0.3, 0.17, d - 0.2, 0.075, pad, 0, 0.4, 0.07), .box(0.16, 0.44, d, 0.076, c, w / 2 - 0.08, 0.35, 0), .box(0.16, 0.44, d, 0.076, c, -w / 2 + 0.08, 0.35, 0)); let b = SCNNode.box(w - 0.05, h - 0.18, 0.21, 0.1, c, 0, h / 2 + 0.09, -d / 2 + 0.12); b.eulerAngles.x = -0.1; g.addChildNode(b); legs(0.12, 0.12, 0.13, 0.016)
        case .tv: let k = Gloss.current.skin(0x0C0D0F, 0.3), scr = Gloss.current.skin(0x020203, 0.03, shine: 0.13), c = Mesh.shell(w, h, d * 0.6, 0.006, [], k, scr); g.addChildNode(c)
        case .pianta:
            let r = min(w, d) / 2; g.addChildNode(SCNNode(Mesh.lathe([(0.001, 0), (r * 0.62, 0), (r * 0.8, 0.28), (r * 0.74, 0.28), (r * 0.7, 0.24), (0.001, 0.24)], Surf.pbr(f.color ?? 0xF1EEE8, 0.6)))); let leaf = Surf.pbr(0x4E8054, 0.55); leaf.isDoubleSided = true; var q = Surf.RNG()
            for i in 0..<16 { let a = Double(i) * 2.4, L = (h - 0.3) * (0.55 + q.next() * 0.45), out = r * (0.5 + q.next() * 0.9), p: [SIMD3<Double>] = [SIMD3(0, 0.24, 0), SIMD3(cos(a) * out * 0.35, 0.24 + L * 0.6, sin(a) * out * 0.35), SIMD3(cos(a) * out, 0.24 + L, sin(a) * out)]; g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(p), 0.006, leaf, sides: 6))); let s = SCNSphere(radius: 1); s.segmentCount = 20; s.materials = [leaf]; let n = SCNNode(s, cos(a) * out, 0.24 + L, sin(a) * out); n.scale = SCNVector3(0.045, 0.012, 0.13); n.eulerAngles = SCNVector3(Float(0.5), Float(.pi / 2 - a), 0); g.addChildNode(n) }
        case .tappeto: // bordo più scuro e pelo in rilievo
            let hex = f.color ?? 0xDCD6CC, pile = Surf.cloth(hex); Surf.relief(pile, .cloth, 0.9, scale: 9)
            g.add(.box(w, 0.016, d, 0.008, Surf.cloth(shade(hex, 0.8)), 0, 0.012, 0), .box(w - 0.12, 0.02, d - 0.12, 0.009, pile, 0, 0.013, 0))
        case .quadro:
            g.add(.box(w, h, d * 0.7, 0.006, own ?? Surf.coat(Surf.pbr(0x2B2724, 0.5), 0.3, 0.3), 0, h / 2, -d * 0.1)); let m = Surf.pbr(0xFFFFFF, 0.7); m.diffuse.contents = art(f); m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
            let p = SCNPlane(width: w - 0.05, height: h - 0.05); p.materials = [Surf.coat(m, 0.5, 0.05)]; let n = SCNNode(p, 0, h / 2, d * 0.25 + 0.003); n.castsShadow = false; g.addChildNode(n)
        case .lampada: // filo, rosone e paralume; di sera si accende
            let hex = f.color ?? 0xF4EFE6, on = Surf.night, tall = min(0.3, h * 0.55), r = w / 2, cloth = Surf.pbr(hex, 0.8), black = Surf.pbr(0x26272A, 0.4, metal: 0.4); cloth.isDoubleSided = true; if on { cloth.emission.contents = UIColor(hex: 0xB98C58) }
            g.add(.rod(0.05, 0.025, black, 0, h - 0.0125, 0), .rod(0.0035, max(0.02, h - tall), black, 0, tall + (h - tall) / 2, 0), SCNNode(Mesh.lathe([(r, 0), (r * 0.72, tall)], cloth)))
            let b = SCNSphere(radius: 0.045), bulb = SCNMaterial(); b.segmentCount = 24; bulb.lightingModel = .constant; bulb.diffuse.contents = UIColor(hex: on ? 0xFFF1D6 : 0xF7F7F5); b.materials = [bulb]; g.addChildNode(SCNNode(b, 0, tall * 0.45, 0)); if on { g.addChildNode(glow(0.0, tall * 0.3, 620)) }
            g.enumerateChildNodes { n, _ in n.castsShadow = false }
        }
        return g
    }
    static func glow(_ x: Double, _ y: Double, _ power: Double) -> SCNNode { let l = SCNLight(), n = SCNNode(); l.type = .omni; l.color = UIColor(hex: 0xFFD3A0); l.intensity = power; l.castsShadow = false; l.attenuationStartDistance = 0.4; l.attenuationEndDistance = 8; l.attenuationFalloffExponent = 2; n.light = l; n.position = SCNVector3(x, y, 0); return n }
    static func shade(_ hex: UInt32, _ k: Double) -> UInt32 { func c(_ s: UInt32) -> UInt32 { UInt32(Double((hex >> s) & 255) * k) << s }; return c(16) | c(8) | c(0) }
    /// Disegno astratto inventato qui: forme semplici, diverso per ogni quadro.
    static func art(_ f: Furniture) -> UIImage {
        let q = f.id.uuid, seed = Int(q.0) + Int(q.1) * 7, W = 512.0, H = max(160, W * f.h / max(0.2, f.w)), sets: [[UInt32]] = [[0xF3EBDD, 0xD98E5F, 0x2F4858, 0xE8C07D], [0xEFF1EC, 0x8AA68B, 0x33594B, 0xE6B89C], [0xF4EDE8, 0xC8553D, 0x588B8B, 0xF2D0A4], [0xECEFF4, 0x5B7DB1, 0x1F2F4A, 0xE9C46A]], c = sets[seed % sets.count].map { UIColor(hex: $0) }
        let r = UIGraphicsImageRendererFormat(); r.scale = 1; r.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: r).image { x in
            c[0].setFill(); x.fill(CGRect(x: 0, y: 0, width: W, height: H)); let g = x.cgContext, m = min(W, H); func disc(_ a: Double, _ b: Double, _ d: Double, _ k: Int) { c[k].setFill(); g.fillEllipse(in: CGRect(x: a - d / 2, y: b - d / 2, width: d, height: d)) }
            switch (seed / 4) % 3 {
            case 0: disc(W * 0.64, H * 0.36, m * 0.42, 1); for (i, y) in [0.6, 0.74].enumerated() { let p = UIBezierPath(); p.move(to: CGPoint(x: 0, y: H * (y + 0.06))); p.addCurve(to: CGPoint(x: W, y: H * y), controlPoint1: CGPoint(x: W * 0.35, y: H * (y - 0.16)), controlPoint2: CGPoint(x: W * 0.65, y: H * (y + 0.18))); p.addLine(to: CGPoint(x: W, y: H)); p.addLine(to: CGPoint(x: 0, y: H)); p.close(); c[i == 0 ? 3 : 2].setFill(); p.fill() }
            case 1: for i in 0..<4 { let d = m * (0.86 - 0.2 * Double(i)); c[[2, 1, 3, 0][i]].setFill(); UIBezierPath(roundedRect: CGRect(x: W / 2 - d / 2, y: H * 0.94 - d, width: d, height: d * 1.6), cornerRadius: d / 2).fill() }; c[0].setFill(); x.fill(CGRect(x: 0, y: H * 0.9, width: W, height: H * 0.1))
            default: for i in 0..<3 { c[i + 1].setFill(); UIBezierPath(roundedRect: CGRect(x: W * (0.14 + 0.25 * Double(i)), y: H * [0.2, 0.36, 0.12][i], width: W * 0.2, height: H * [0.62, 0.46, 0.7][i]), cornerRadius: W * 0.1).fill() }
            }
        }
    }
    /// Tenda a onde con il suo bastone. Aperta si raccoglie ai lati.
    static func curtain(_ o: Opening, _ c: Curtain, floor: Double = 0.03) -> SCNNode {
        let g = SCNNode(), wide = o.w + 0.36, top = o.z + o.h + 0.12, z = 0.13, heavy = c == .pesante, m = Surf.cloth(heavy ? 0x8D95A3 : 0xF6F3EC); m.isDoubleSided = true; if !heavy { m.transparency = 0.78 }
        let rod = SCNNode.rod(0.011, wide + 0.1, Surf.pbr(0xB9BCC2, 0.25, metal: 0.9), 0, top + 0.02, z); rod.eulerAngles.z = .pi / 2; g.addChildNode(rod)
        for s in [-1.0, 1] {
            let span = o.closed ? wide / 2 : min(0.32, wide * 0.17), folds = o.closed ? max(4, (span / 0.13).rounded()) : 5, amp = o.closed ? 0.028 : 0.045, n = Int(folds) * 12; var v = Mesh()
            for i in 0...n { let t = Double(i) / Double(n), a = t * folds * 2 * .pi, x = s * (wide / 2 - span * t), q = z + amp * sin(a), k = amp * cos(a) * folds * 2 * .pi / span, l = (1 + k * k).squareRoot(); for (y, e) in [(floor, 1.12), (top, 0.9)] { v.p.append(SCNVector3(x, y, z + (q - z) * e)); v.n.append(SCNVector3(s * k / l, 0, 1 / l)); v.uv.append(CGPoint(x: t * span * 1.6, y: y * 0.7)) } }
            for i in 0..<Int32(n) { let a = i * 2; v.idx += s < 0 ? [a, a + 2, a + 1, a + 1, a + 2, a + 3] : [a, a + 1, a + 2, a + 1, a + 3, a + 2] }
            g.addChildNode(SCNNode(v.geometry(m)))
        }
        return g
    }
    static func cloud(_ c: Cloud, _ high: Double) -> SCNNode {
        let s = Cloud.size, g = SCNNode(), y = high - s.gap - s.h / 2, wire = Surf.pbr(0x9A9EA6, 0.4, metal: 0.6); g.addChildNode(.box(s.w, s.h, s.d, 0.012, Surf.cloth(0xD9DDE3), 0, y, 0)); for a in [-1.0, 1] { for b in [-1.0, 1] { g.addChildNode(.rod(0.003, s.gap, wire, a * (s.w / 2 - 0.08), high - s.gap / 2, b * (s.d / 2 - 0.08))) } }
        g.position = SCNVector3(c.x, 0, c.y); if c.turned { g.eulerAngles.y = .pi / 2 }; return g
    }
    /// Porta o finestra appoggiata alla parete, dalle due parti.
    static func opening(_ o: Opening) -> SCNNode {
        let g = SCNNode(), white = Surf.pbr(0xFFFFFF, 0.45), t = 0.06, deep = 0.11
        g.add(.box(o.w + 2 * t, t, deep, 0.006, white, 0, o.z + o.h + t / 2, 0), .box(t, o.h, deep, 0.006, white, -o.w / 2 - t / 2, o.z + o.h / 2, 0), .box(t, o.h, deep, 0.006, white, o.w / 2 + t / 2, o.z + o.h / 2, 0))
        let void = SCNMaterial(); void.lightingModel = .constant; void.diffuse.contents = UIColor(hex: Surf.night ? (o.kind == .porta ? 0x23262B : 0x1B2738) : o.kind == .porta ? 0xC9CDD3 : 0xDCEBF6); if o.open || o.kind == .finestra { g.addChildNode(.box(o.w, o.h, 0.085, 0.001, void, 0, o.z + o.h / 2, 0)) }
        if o.kind == .finestra { g.addChildNode(.box(o.w + 2 * t + 0.06, 0.04, deep + 0.05, 0.008, white, 0, o.z - 0.02, 0)) }
        let leaf = SCNNode(), glass = Surf.coat(Surf.pbr(Surf.night ? 0x22344A : 0xDCEAF6, 0.05), 1, 0.02)
        func wing(_ w: Double, _ hinge: Double) { // hinge -1 a sinistra, 1 a destra
            let n = SCNNode(), c = -hinge * w / 2
            if o.kind == .porta { n.add(.box(w - 0.006, o.h - 0.006, 0.04, 0.006, white, c, o.z + o.h / 2, 0), .box(w * 0.66, o.h * 0.34, 0.05, 0.01, white, c, o.z + o.h * 0.73, 0), .box(w * 0.66, o.h * 0.34, 0.05, 0.01, white, c, o.z + o.h * 0.27, 0), .box(0.11, 0.02, 0.1, 0.008, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), -hinge * (w - 0.1), o.z + 1.0, 0)) }
            else { n.add(.box(w - 0.004, o.h, 0.012, 0.002, glass, c, o.z + o.h / 2, 0)); for y in [0.02, o.h - 0.02] { n.addChildNode(.box(w, 0.045, 0.05, 0.005, white, c, o.z + y, 0)) }; for x in [0.02, w - 0.02] { n.addChildNode(.box(0.045, o.h, 0.05, 0.005, white, -hinge * x, o.z + o.h / 2, 0)) } }
            n.position = SCNVector3(hinge * w * (o.kind == .porta ? 0.5 : 1), 0, 0.045); if o.open { n.eulerAngles.y = Float(hinge * 1.25) }; leaf.addChildNode(n)
        }
        if o.kind == .porta { wing(o.w, -1) } else { wing(o.w / 2, -1); wing(o.w / 2, 1) }; g.addChildNode(leaf); if o.kind == .finestra, let c = o.curtain { g.addChildNode(curtain(o, c)) }; return g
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
    /// Chi ascolta: una persona seduta, senza volto, girata verso le casse. Il primo nodo è la testa, all'altezza delle orecchie.
    static func ear(_ z: Double) -> SCNNode {
        let g = SCNNode(), body = Surf.coat(Surf.pbr(0x2F7FE6, 0.5), 0.3, 0.3), skin = Surf.pbr(0xEAD9CB, 0.6), dark = Surf.pbr(0x37475C, 0.7); func ball(_ r: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ q: Double, _ s: SIMD3<Double> = SIMD3(1, 1, 1)) -> SCNNode { let o = SCNSphere(radius: r); o.segmentCount = 36; o.materials = [m]; let n = SCNNode(o, x, y, q); n.scale = SCNVector3(s.x, s.y, s.z); return n }
        func limb(_ p: [SIMD3<Double>], _ r: Double, _ m: SCNMaterial) { g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(p, 8), r, m, sides: 18))); for e in [p[0], p[p.count - 1]] { g.addChildNode(ball(r, m, e.x, e.y, e.z)) } }
        let hip = max(0.16, z - 0.66), neck = z - 0.13, foot = 0.06
        g.addChildNode(ball(0.098, skin, 0, z, 0, SIMD3(0.88, 1.12, 1))); g.addChildNode(ball(0.102, dark, 0, z + 0.03, -0.018, SIMD3(0.92, 1, 0.98)))
        g.addChildNode(.rod(0.042, 0.12, skin, 0, neck + 0.02, -0.015))
        let tall = max(0.2, neck - hip), torso = SCNNode(Mesh.lathe([(0.001, 0), (0.13, 0.01), (0.155, tall * 0.18), (0.15, tall * 0.4), (0.175, tall * 0.75), (0.165, tall * 0.88), (0.1, tall * 0.97), (0.04, tall), (0.001, tall)], body)); torso.position = SCNVector3(0, hip, -0.03); torso.scale = SCNVector3(1.12, 1, 0.72); g.addChildNode(torso)
        for s in [-1.0, 1] {
            let knee = SIMD3(s * 0.12, hip + 0.06, 0.43)
            limb([SIMD3(s * 0.09, hip + 0.06, 0), SIMD3(s * 0.11, hip + 0.07, 0.22), knee], 0.066, dark)
            if hip > 0.22 { limb([knee, SIMD3(s * 0.12, (hip + foot) / 2, 0.45), SIMD3(s * 0.12, foot + 0.02, 0.43)], 0.05, dark) }
            g.addChildNode(ball(0.05, Surf.pbr(0xF3F3F1, 0.6), s * 0.12, foot - 0.01, hip > 0.22 ? 0.48 : 0.52, SIMD3(0.9, 0.8, 1.9)))
            limb([SIMD3(s * 0.185, neck - 0.09, -0.03), SIMD3(s * 0.235, hip + tall * 0.42, 0.02), SIMD3(s * 0.15, hip + 0.16, 0.24)], 0.042, body); g.addChildNode(ball(0.045, skin, s * 0.145, hip + 0.15, 0.27))
        }
        return g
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

/// Come si presentano le casse di una marca: colori dei coni, bordi, cupole. Niente loghi e niente copie esatte.
struct Brand {
    var cone: UInt32 = 0x3A3C41, metal = false, bright = false, bullet = false, sameCap = false, softDome = false, whole = false, round = 0.006, ribbon: UInt32 = 0xB9BDC4, copper = false
    var horn: SCNMaterial { Surf.pbr(copper ? 0xB87333 : 0xBFC3CA, 0.25, metal: 0.9) }
    static func of(_ m: SpeakerModel) -> Brand {
        let n = m.name
        switch m.brand {
        case "B&W": let new = n.contains("S3") && !n.contains("DM") || n.hasPrefix("60") || n.hasPrefix("70") || n.hasPrefix("80"); return Brand(cone: m.form == "u" ? 0x2C2D31 : new ? 0xB9BCC1 : 0xD6B03A, bright: new, bullet: n.hasPrefix("80"), round: n.hasPrefix("80") ? 0.02 : 0.004)
        case "KEF": return Brand(cone: n.contains("Q") ? 0xB4B8BE : n.hasPrefix("LS50") ? 0xC98A5E : 0x9DA2A9, metal: true, sameCap: true, whole: true, round: n.hasPrefix("LS") || n.hasPrefix("KC") ? 0.02 : 0.004)
        case "Klipsch": return Brand(cone: 0xB87440, metal: true, sameCap: true, copper: true)
        case "Yamaha": return Brand(cone: 0xF2F2EF, bright: false, sameCap: true, round: 0.005)
        case "JBL": return Brand(cone: n.hasPrefix("43") || n.hasPrefix("L") ? 0xE9E7DF : 0x34363B, bright: n.hasPrefix("43") || n.hasPrefix("L"))
        case "Focal": return Brand(cone: n.contains("Aria") || n.contains("Alpha") || n.contains("Shape") || n.contains("Kanta") ? 0xA98F68 : 0x4A4D53, sameCap: true)
        case "Dali": return Brand(cone: 0x6B3F2C, bright: false, softDome: true)
        case "Dynaudio": return Brand(cone: 0x26272B, sameCap: true, softDome: true, round: 0.012)
        case "Monitor Audio": return Brand(cone: 0xC9CCD1, metal: true, sameCap: true, ribbon: 0xC9A24B)
        case "Elac": return Brand(cone: n.contains("BS") ? 0xBFC3C9 : 0x2B2C30, metal: n.contains("BS"), sameCap: true, softDome: true)
        case "Wharfedale": return Brand(cone: 0x33353A, softDome: true)
        case "Q Acoustics": return Brand(cone: 0x5A5D63, bright: true, softDome: true, whole: true, round: 0.018)
        case "Genelec": return Brand(cone: 0x2A2C30, sameCap: true, whole: true, round: 0.028)
        case "Neumann": return Brand(cone: 0x2F3135, sameCap: true, softDome: true, whole: true, round: 0.018)
        case "Adam Audio": return Brand(cone: 0x3B3D42, sameCap: true, ribbon: 0xCDA349)
        case "HEDD", "Eve Audio": return Brand(cone: 0x9A9DA2, sameCap: true, ribbon: 0xD0A84E)
        case "KRK": return Brand(cone: 0xE2C221, softDome: true, whole: true, round: 0.02)
        case "Kali Audio", "Mackie", "Behringer", "M-Audio", "Alesis": return Brand(cone: 0x27282C, softDome: true)
        case "PreSonus": return Brand(cone: 0x2F6FB0, softDome: true)
        case "SVS", "REL", "HSU", "Rythmik", "Velodyne", "JL Audio": return Brand(cone: m.brand == "REL" ? 0xA9ADB4 : 0x232428, metal: m.brand == "REL", sameCap: true, round: 0.014)
        case "Polk", "Jamo", "Infinity": return Brand(cone: m.brand == "Infinity" ? 0xC4C8CE : 0x4C4F55, metal: m.brand == "Infinity", bright: true)
        case "Sonus faber": return Brand(cone: 0x6E645A, bright: true, bullet: true, softDome: true, round: 0.016)
        case "Spendor", "Harbeth", "Graham", "Rogers", "Falcon": return Brand(cone: 0x1E1F22, softDome: true, whole: true, round: 0.003)
        case "Triangle": return Brand(cone: 0xF0EFEA, bullet: true)
        case "Canton", "Revel": return Brand(cone: 0xD3D6DA, metal: true, bright: true)
        case "Tannoy", "Fyne Audio": return Brand(cone: 0x8C7A66, bright: true)
        case "Indiana Line", "Magnat", "Heco": return Brand(cone: m.brand == "Heco" ? 0xB9B0A0 : 0x3B3D42, softDome: true)
        case "Bose", "Sonos", "Apple", "Devialet": return Brand(cone: 0x2E3034, sameCap: true, whole: true, round: 0.03)
        case "Edifier", "Audioengine", "Avantone", "Auratone": return Brand(cone: m.brand == "Audioengine" ? 0xC79A3E : 0x2C2D31, softDome: true)
        case "": return Brand(cone: 0x46494F)
        default: let h = m.brand.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 997 }; return Brand(cone: [0x3A3C41, 0x55585E, 0x2B2C30, 0x7D7468, 0xB9BDC4][h % 5], metal: h % 5 == 4, bright: h % 3 == 0, sameCap: h % 2 == 0, softDome: h % 4 < 3)
        }
    }
}
