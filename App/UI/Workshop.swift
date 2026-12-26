import SceneKit
import SwiftUI

enum Shop: String, CaseIterable, Identifiable { case sub, casse; var id: String { rawValue }; var name: String { Ld(rawValue.capitalized) } }

/// Catalogo di altoparlanti incluso nell'app.
enum Drivers {
    static let all: [Driver] = { guard let u = Bundle.main.url(forResource: "drivers", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }; return (try? JSONDecoder().decode([Driver].self, from: d)) ?? [] }()
    static let brands = Array(Set(all.map(\.brand))).sorted()
    static let credit = L("Dati di driver-base (github.com/JonathanDCohen/driver-base), licenza CC BY 4.0, presi dai siti dei produttori. Prima di comprare controlla la scheda.")
}

/// Cassa smontabile in 3D.
final class BoxView: StageView {
    private var sig = "", open = 0.0, moving: [(SCNNode, SCNVector3, SIMD3<Double>, Int)] = [], step: Int?, framed = false, size = CGSize.zero, R = 1.0
    func show(_ b: Box, _ w: Woofer, _ f: Finish, tweeter: Bool, open o: Double, step s2: Int?, air on: Bool = false) {
        airy = on
        let s = "\(b)\(w.sd)\(f)\(tweeter)"
        if s != sig { let first = sig.isEmpty; sig = s; build(b, w, f, tweeter); open = -1; seen = nil; if !first, framed { frame(animated: true) } }
        breathe(on, b, w, tweeter)
        if let k = s2 { assemble(k); return }; if step != nil { step = nil; moving.forEach { $0.0.opacity = 1 }; open = -2 }
        guard o != open else { return }; let jump = open < 0; open = o; if framed { frame(animated: !jump) }
        SCNTransaction.begin(); SCNTransaction.animationDuration = jump ? 0 : 0.55; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        for m in moving { m.0.position = place(m, o) }
        SCNTransaction.commit()
    }
    private func place(_ m: (SCNNode, SCNVector3, SIMD3<Double>, Int), _ o: Double) -> SCNVector3 { SCNVector3(Double(m.1.x) + m.2.x * o, Double(m.1.y) + m.2.y * o, Double(m.1.z) + m.2.z * o) }
    /// I pezzi del passo entrano al loro posto, quelli dopo non si vedono ancora.
    private func assemble(_ k: Int) {
        guard step != k else { return }; step = k; open = -2
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        for m in moving { let now = m.3 == k && k > 0; m.0.position = place(m, k == 0 || now ? 1 : 0); m.0.opacity = k == 0 || m.3 < k ? 1 : 0; if now { m.0.opacity = 0.01 } }
        SCNTransaction.commit(); SCNTransaction.flush(); guard k > 0 else { return }
        SCNTransaction.begin(); SCNTransaction.animationDuration = 1.1; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        for m in moving where m.3 == k { m.0.position = place(m, 0); m.0.opacity = 1 }
        SCNTransaction.commit()
    }
    func frame(animated: Bool) { if lab != nil { limits = 1...900; go(az: 0.80, el: 0.34, dist: fit(1.62 * unit), target: SIMD3(0, (tip.y - 0.22 * unit), (front + 0.72 * unit)), animated: animated); return }; limits = 1...40; go(az: airy ? 1.05 : 0.6, el: airy ? 0.26 : 0.36, dist: fit(R * (open > 0.5 ? 1.32 : 1)), target: SIMD3(0, 0, 0), animated: animated) }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size, !sig.isEmpty { size = bounds.size; let first = !framed; framed = true; frame(animated: !first) } }
    // MARK: camera anecoica
    private var lab: Lab?, unit = 5.0, front = 1.0, tip = SIMD3<Double>(0, 0, 0), foot = -1.0, hall: SCNNode?, sides: [(SCNNode, SIMD3<Double>, SIMD3<Double>)] = [], arm = SCNNode(), mast = SCNNode(), hallSig = ""
    /// Entra ed esce dalla camera, gira la cassa e alza il microfono.
    func test(_ l: Lab?) {
        let was = lab; lab = l; let g = l == nil ? "" : sig; if g != hallSig { hallSig = g; hall?.removeFromParentNode(); hall = nil; sides = []; if l != nil { raise() } else { world.eulerAngles.y = 0; aimSun(SIMD3(0, 0, 0), R * 1.5) } }
        if let l, l != was || was == nil {
            SCNTransaction.begin(); SCNTransaction.disableActions = true; world.eulerAngles.y = Float(l.side * .pi / 180); arm.eulerAngles.x = Float(-l.up * .pi / 180)
            let y: Double = tip.y + 2 * unit * sin(l.up * .pi / 180), z: Double = front + 2.08 * unit * cos(l.up * .pi / 180), low: Double = foot - 1.0 * unit; mast.position = SCNVector3(0, (y + low) / 2, z); mast.scale = SCNVector3(1, Float(max(0.01, y - low)), 1); SCNTransaction.commit()
        }
        if (was == nil) != (l == nil), framed { frame(animated: true) }; moved(); setNeedsDisplay()
    }
    /// Lana dei cunei: scura in fondo, dove la luce non arriva, chiara sulla punta. Così si legge la forma.
    private static let foam: SCNMaterial = {
        let i = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 64), format: .plain()).image { r in for y in 0..<64 { let t = pow(1 - Double(y) / 63, 1.3); UIColor(red: 0.13 + 0.50 * t, green: 0.12 + 0.48 * t, blue: 0.11 + 0.44 * t, alpha: 1).setFill(); r.fill(CGRect(x: 0, y: y, width: 4, height: 1)) } }
        let m = Surf.pbr(0xFFFFFF, 0.96); m.diffuse.contents = i; m.diffuse.wrapS = .clamp; m.diffuse.wrapT = .clamp; return m
    }()
    /// Pareti e pavimento coperti di cunei, rete su cui si cammina, piatto girevole e microfono a due metri.
    private func raise() {
        let u = unit, g = SCNNode(), wool = Self.foam, shell = Surf.pbr(0xDAD5CB, 0.9), steel = Surf.pbr(0xB9BCC1, 0.35, metal: 0.7), dark = Surf.pbr(0x222326, 0.5), deep = Surf.pbr(0x2A2825, 0.96); hall = g; scene?.rootNode.addChildNode(g)
        let c = 0.46 * u, x = 1.38 * u, z0 = front - 1.4 * u, nz = 9, z1 = z0 + Double(nz) * c, y0 = foot - 1.0 * u, ny = Int(((tip.y + 0.95 * u - y0) / c).rounded(.up)), y1 = y0 + Double(ny) * c
        func field(_ o: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ n: SIMD3<Double>, _ i: Int, _ j: Int) -> SCNNode {
            var m = Mesh(); let base = 0.10 * u, peak = 0.52 * u, slope = [CGPoint(x: 0, y: 0.98), CGPoint(x: 1, y: 0.98), CGPoint(x: 1, y: 0.02), CGPoint(x: 0, y: 0.02)]; func v(_ q: SIMD3<Double>) -> SCNVector3 { SCNVector3(q.x, q.y, q.z) }
            for r in 0..<i { for s in 0..<j {
                let turn = (r + s) % 2 == 0, e = turn ? a : b, f = turn ? b : a, k: SIMD3<Double> = o + a * (Double(r) * c) + b * (Double(s) * c)
                for w in 0..<2 {
                    let p0: SIMD3<Double> = k + e * (Double(w) * c / 2) + n * base, p1: SIMD3<Double> = p0 + e * (c / 2), q0: SIMD3<Double> = p0 + f * c, q1: SIMD3<Double> = p1 + f * c, t0: SIMD3<Double> = p0 + e * (c / 4) + n * (peak - base), t1: SIMD3<Double> = t0 + f * c, side: Double = (peak - base) / (c / 4), len: Double = (1 + side * side).squareRoot()
                    m.quad(v(p0), v(q0), v(t1), v(t0), v((n - e * side) / len), slope); m.quad(v(p1), v(q1), v(t1), v(t0), v((n + e * side) / len), slope)
                    m.quad(v(p0), v(p1), v(t0), v(t0), v(f * -1), slope); m.quad(v(q0), v(q1), v(t1), v(t1), v(f), slope)
                }
            } }
            return SCNNode(m.geometry(wool))
        }
        let X = SIMD3<Double>(1, 0, 0), Y = SIMD3<Double>(0, 1, 0), Z = SIMD3<Double>(0, 0, 1), th = 0.08 * u, W = 2 * x, L = z1 - z0, H = y1 - y0, nx = 6
        g.addChildNode(field(SIMD3(-x, y0, z0), X, Z, Y, nx, nz)); g.addChildNode(.box(W, th, L, 0.001, shell, 0, y0 - th / 2, (z0 + z1) / 2)); g.addChildNode(.box(W - 0.02, 0.11 * u, L - 0.02, 0.001, deep, 0, y0 + 0.055 * u, (z0 + z1) / 2))
        let plan: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>, Int)] = [(SIMD3(-x, y0, z0), Z, X, nz), (SIMD3(x, y0, z0), Z, X * -1, nz), (SIMD3(-x, y0, z0), X, Z, nx), (SIMD3(-x, y0, z1), X, Z * -1, nx)]
        for (o, a, n, i) in plan {
            let w = field(o, a, Y, n, i, ny), span = Double(i) * c, mid: SIMD3<Double> = o + a * (span / 2) + Y * (H / 2); w.castsShadow = false
            for (t, d, m) in [(th, -th / 2, shell), (0.11 * u, 0.055 * u, deep)] { let q: SIMD3<Double> = mid + n * d, b: SCNNode = .box(a.x > 0.5 ? span : t, H, a.x > 0.5 ? t : span, 0.001, m, q.x, q.y, q.z); b.castsShadow = false; w.addChildNode(b) }
            g.addChildNode(w); sides.append((w, mid, n))
        }
        let net = SCNNode(), ny0 = y0 + 0.56 * u, r = 0.0045 * u; var q = -x + 0.55 * u; while q < x - 0.5 * u { let n = SCNNode.rod(r, L - 1.1 * u, steel, q, ny0, (z0 + z1) / 2); n.eulerAngles.x = .pi / 2; net.addChildNode(n); q += 0.2 * u }
        q = z0 + 0.55 * u; while q < z1 - 0.5 * u { let n = SCNNode.rod(r, W - 1.1 * u, steel, 0, ny0, q); n.eulerAngles.z = .pi / 2; net.addChildNode(n); q += 0.2 * u }; g.addChildNode(net)
        let post: Double = foot - y0 - 0.03 * u; g.addChildNode(.rod(0.03 * u, post, steel, 0, y0 + post / 2, 0)); g.addChildNode(.rod(min(0.16 * u, 0.9), 0.03 * u, dark, 0, foot - 0.016 * u, 0))
        mast = .rod(0.011 * u, 1, dark, 0, 0, 0); g.addChildNode(mast); arm = SCNNode(); arm.position = SCNVector3(0, tip.y, front); g.addChildNode(arm)
        let mic = SCNNode.rod(0.012 * u, 0.2 * u, steel, 0, 0, 2.1 * u), nose = SCNNode.rod(0.0065 * u, 0.05 * u, dark, 0, 0, 1.985 * u), glow = SCNMaterial(); glow.lightingModel = .constant; glow.diffuse.contents = UIColor(Theme.ember); let ray = SCNNode.rod(0.004 * u, 1.9 * u, glow, 0, 0, 1.0 * u); ray.castsShadow = false
        for n in [mic, nose, ray] { n.eulerAngles.x = .pi / 2; arm.addChildNode(n) }
        aimSun(SIMD3(0, tip.y - 0.4 * u, front + 0.7 * u), 3.0 * u)
    }
    /// Le pareti tra te e la cassa spariscono, come nella stanza.
    override func moved() { super.moved(); guard lab != nil else { return }; let e = SIMD3(Double(rig.position.x), Double(rig.position.y), Double(rig.position.z)); for w in sides { w.0.isHidden = ((e - w.1) * w.2).sum() < 0 } }
    // MARK: aria
    private var airy = false, seen: Bool?, grains: [Grain] = [], ways: [(p: [SIMD3<Double>], a: Double, b: Double)] = [], clock = 0.0
    /// Un granello d'aria: dove sta a riposo, da che parte si muove, quanto, quanto è grande e quanto si vede.
    private struct Grain { var at: SIMD3<Float>, way: SIMD3<Float>, move: Float, phase: Float, size: Float, seen: Float }
    /// Dodici puntini sfumati, dall'aria ferma, chiara e quasi trasparente, a quella che corre.
    private static let mist: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 32 * 12, height: 32), format: f).image { x in
            for i in 0..<12 { let t = CGFloat(i) / 11, a = 0.34 + 0.6 * t, c = UIColor(red: 0.36 + 0.55 * t, green: 0.55 - 0.18 * t, blue: 0.66 - 0.5 * t, alpha: 1), at = CGPoint(x: 32 * i + 16, y: 16)
                if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c.withAlphaComponent(a).cgColor, c.withAlphaComponent(a * 0.75).cgColor, c.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 0.42, 1]) { x.cgContext.drawRadialGradient(g, startCenter: at, startRadius: 0, endCenter: at, endRadius: 14, options: []) } }
        }
    }()
    private let fog: SCNMaterial = { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = BoxView.mist; m.isDoubleSided = true; m.writesToDepthBuffer = false; m.blendMode = .alpha; return m }()
    private var fogMesh: SCNGeometryElement?
    private static func far(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { let d = b - a; return (d * d).sum().squareRoot() }
    private let breath = SCNNode()
    /// Toglie il fianco destro e fa vedere l'aria: avanti e indietro, tanto più quanto più si muove in quel punto alla nota di accordo.
    private func breathe(_ on: Bool, _ b: Box, _ w: Woofer, _ tw: Bool) {
        guard seen != on else { return }; let was = seen; seen = on; breath.childNodes.forEach { $0.removeFromParentNode() }; grains = []; ways = []; breath.geometry = nil
        world.childNodes.filter { $0.name == "fianco" }.forEach { $0.isHidden = on }; if was != nil, framed { frame(animated: true) }; guard on else { return }
        if breath.parent !== world { breath.removeFromParentNode(); world.addChildNode(breath) }
        let k = 2 / max(b.w, max(b.h, b.d)), H = b.h * k, D = b.d * k, t = b.t * k, iw = (b.w - 2 * b.t) * k, plan = Build.drawings(b, w, main: tw), y0: Double = ((plan[0].cuts.first { $0.id == "cono" }?.y ?? b.h / 2) - b.h / 2) * k, R = min(H, (w.sd / .pi).squareRoot() * k)
        // Ogni cono ha la sua corrente. Niente punti dentro il legno, sopra e sotto.
        let rows = plan[0].cuts.filter { $0.id.hasPrefix("cono") }.map { ($0.y - b.h / 2) * k }, each = b.single || rows.isEmpty ? [y0] : rows, lim = H / 2 - t - 0.05; func safe(_ y: Double) -> Double { min(lim, max(-lim, y)) }
        let holes = plan[0].cuts.filter { $0.id.hasPrefix("tubo") }.map { ($0.x - b.w / 2) * k }, outs = b.slotted || holes.isEmpty ? [0.0] : holes, slot = (H / 2 - t) / Double(each.count)
        let port: Double = b.slotted ? -H / 2 + t + b.slot * k / 2 : ((plan[0].cuts.first { $0.id == "tubo0" }?.y ?? b.h / 2) - b.h / 2) * k, tube = min(D * 0.8, max(3, Audio.portLength(b)) * k), front = D / 2
        // Ogni strada: punti, quanto si muove l'aria all'inizio e alla fine, verso.
        switch b.kind {
        case .chiusa: for c in each { for y in [-0.55, 0, 0.55] { ways.append(([SIMD3(0, safe(c + y * R), front - t - R * 0.5), SIMD3(0, safe(c + y * slot * 1.4), -front + t + 0.04)], 1, 0.05)) } }
        case .reflex:
            for c in each { for x in outs { ways.append(([SIMD3(0, safe(c), front - t - R * 0.5), SIMD3(x / 2, safe((c + port) / 2), -front + t + (D - tube) * 0.35), SIMD3(x, port, front - tube)], 0.3, 0.55)) } }
            for x in outs { ways.append(([SIMD3(x, port, front - tube), SIMD3(x, port, front + D * 0.35)], 1, 1)) }
        case .passabanda:
            let wall = -front + t + (D - 2 * t) * b.rear; for y in [-0.5, 0.5] { ways.append(([SIMD3(0, y * R, wall - R * 0.4), SIMD3(0, y * H * 0.7, -front + t)], 0.8, 0.05)) }
            ways.append(([SIMD3(0, 0, wall + t), SIMD3(0, port, front - tube)], 0.4, 0.6)); ways.append(([SIMD3(0, port, front - tube), SIMD3(0, port, front + D * 0.35)], 1, 1))
        case .labirinto:
            let a = b.maze.deep * k, n = b.channels; var p: [SIMD3<Double>] = [SIMD3(0, H / 2 - t - a / 2, front - t - a / 2)]
            for i in 0..<n { let z: Double = front - t - a / 2 - Double(i) * (a + t), y: Double = (Build.mazeUp(b, i) ? 1 : -1) * (H / 2 - t - a / 2); if i > 0 { p.append(SIMD3(0, -y, z)) }; p.append(SIMD3(0, y, z)) }
            p.append(SIMD3(0, p.last!.y, -front - D * 0.3)); ways.append((p, 0.15, 1))
        case .tromba: let e = b.horn * 100 * k, o = -e / 2; ways.append(([SIMD3(0, y0, front + o), SIMD3(0, y0, front + e + o)], 1, 0.35))
        }
        // Quanto è larga la corrente all'inizio e alla fine di ogni strada, di lato e in altezza.
        let hole = b.slotted ? iw * 0.42 : b.port * k * 0.4, thin = b.slotted ? b.slot * k * 0.36 : b.port * k * 0.4, fat = iw * 0.42; var dice = Surf.RNG(s: 41); func roll() -> Double { Double(dice.next()) }
        func reach(_ q: (p: [SIMD3<Double>], a: Double, b: Double), _ u: Double) -> (Double, Double) {
            if q.a == 1, q.b == 1 { let open = 1 + max(0, u - 0.3) * 0.5; return (hole * open, thin * open) }; func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * u }
            switch b.kind { case .chiusa: return (mix(min(fat, R * 0.85), fat), mix(R * 0.28, slot * 0.32)); case .reflex: let belly = sin(u * .pi) * iw * 0.14; return (mix(min(fat, R * 0.85), hole) + belly, mix(R * 0.7, thin) + belly); case .passabanda: return q.b < 0.1 ? (fat, R * 0.45) : (mix(min(fat, R * 0.85), hole), mix(R * 0.7, thin)); case .labirinto: return (fat, b.maze.deep * k * 0.38); case .tromba: return (mix(R * 0.4, fat), mix(R * 0.4, H * 0.32)) }
        }
        let share = max(60, 1000 / max(1, ways.count)), back = -front + t + 0.02
        for q in ways {
            let l = max(0.05, zip(q.p, q.p.dropFirst()).map { BoxView.far($0, $1) }.reduce(0, +)), port_ = q.a == 1 && q.b == 1
            for n in 0..<share {
                let u = (Double(n) + 0.5) / Double(share), c = spot(q.p, u), e = spot(q.p, min(1, u + 0.02)) - spot(q.p, max(0, u - 0.02)), len = max(1e-6, (e * e).sum().squareRoot()), d = e / len, up = SIMD3(0, -d.z, d.y), (rx, ry) = reach(q, u)
                // Un punto a caso nel tondo, più fitto al centro della corrente.
                let a = roll() * 2 * .pi, m = roll().squareRoot(); var v = c + SIMD3(1, 0, 0) * (cos(a) * m * rx) + up * (sin(a) * m * ry); let out = v.z > front - 0.01 || v.z < -front
                if !out, b.kind != .tromba { v.x = min(iw / 2 - 0.02, max(-iw / 2 + 0.02, v.x)); v.y = safe(v.y); v.z = max(back, v.z) }
                let move = (q.a + (q.b - q.a) * sin(u * .pi / 2)) * (1 - 0.35 * m * m), far = port_ ? min(1, (1 - u) * 2.2) : 1
                grains.append(Grain(at: SIMD3(Float(v.x), Float(v.y), Float(v.z)), way: SIMD3(Float(d.x), Float(d.y), Float(d.z)), move: Float(0.12 * move * min(1, l)), phase: Float(u * l * 1.1 + roll() * 0.25), size: Float(0.012 + 0.012 * roll()), seen: Float(far)))
            }
        }
        var idx: [Int32] = []; idx.reserveCapacity(grains.count * 6); for n in 0..<Int32(grains.count) { let a = n * 4; idx += [a, a + 1, a + 2, a + 2, a + 1, a + 3] }; fogMesh = SCNGeometryElement(indices: idx, primitiveType: .triangles)
        breath.castsShadow = false; breath.renderingOrder = 20
        clock = 0; _ = settle(0); wake()
    }
    private func spot(_ p: [SIMD3<Double>], _ u: Double) -> SIMD3<Double> {
        let l = zip(p, p.dropFirst()).map { BoxView.far($0, $1) }; var s = max(0, min(1, u)) * l.reduce(0, +)
        for i in l.indices { if s <= l[i] || i == l.count - 1 { return p[i] + (p[i + 1] - p[i]) * (l[i] > 1e-9 ? min(1, s / l[i]) : 0) }; s -= l[i] }; return p[0]
    }
    override func settle(_ dt: Double) -> Bool {
        guard seen == true, window != nil, !grains.isEmpty, let mesh = fogMesh else { return super.settle(dt) }; if dt > 1 { return false }; clock += dt
        // Tutta l'aria è una forma sola, rifatta a ogni fotogramma: mille granelli costano come un mobile.
        let still = UIAccessibility.isReduceMotionEnabled, now = still ? 0.8 : Float(clock * 4.2), side = breath.simdConvertVector(rig.simdWorldRight, from: nil), up = breath.simdConvertVector(rig.simdWorldUp, from: nil)
        let corners: [(Float, Float)] = [(-1, -1), (1, -1), (-1, 1), (1, 1)]; var p: [SCNVector3] = [], uv: [CGPoint] = []; p.reserveCapacity(grains.count * 4); uv.reserveCapacity(grains.count * 4)
        for g in grains {
            let w = now - g.phase, c = g.at + g.way * (g.move * sin(w)), speed = abs(cos(w)) * g.move / 0.12, tail = g.way * (g.size * 1.9 * speed), r = g.size * (0.8 + 0.35 * speed) * g.seen, cell = Double(min(11, Int(speed * 11.99)))
            for (x, y) in corners { let e = side * (x * r) + up * (y * r), q = c + e + ((e * g.way).sum() >= 0 ? tail : -tail) * g.seen; p.append(SCNVector3(q.x, q.y, q.z)); uv.append(CGPoint(x: (cell + (x < 0 ? 0.04 : 0.96)) / 12, y: y < 0 ? 0.96 : 0.04)) }
        }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: p), SCNGeometrySource(textureCoordinates: uv)], elements: [mesh]); g.materials = [fog]
        SCNTransaction.begin(); SCNTransaction.disableActions = true; breath.geometry = g; SCNTransaction.commit(); return !still
    }
    /// Tutto è scalato perché il lato più lungo misuri 2: luci e ombre restano uguali per ogni misura.
    private func build(_ b: Box, _ w: Woofer, _ f: Finish, _ tw: Bool) {
        world.childNodes.forEach { $0.removeFromParentNode() }; moving = []; let long = max(b.w, max(b.h, b.d)), k = 2 / long, W = b.w * k, H = b.h * k, D = b.d * k, t = b.t * k, m = Dress.ply, inner = m, e = 0.75
        step = nil; func part(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double, _ d: SIMD3<Double>, _ order: Int) { n.position = SCNVector3(x, y, z); world.addChildNode(n); moving.append((n, n.position, d, order)) }
        func board(_ a: Double, _ h: Double, _ d: Double, _ mm: SCNMaterial) -> SCNNode { Dress.board(a, h, d) }
        let dia = (w.sd / .pi).squareRoot() * 2 * 1.1 / 100, band = b.kind == .passabanda
        let sc = Float(k * 100)
        func woofer() -> SCNNode { let cone = SCNNode(); let dr = Objects3D.driver(min(dia, min(b.w, b.h) / 100 * 0.93 / 1.13), nil, Brand(cone: 0x222224, sameCap: true)); dr.scale = SCNVector3(sc, sc, sc); cone.addChildNode(dr); let mag = dia * k * 100 * 0.3; let motor = SCNNode.rod(mag, mag * 0.75, Surf.pbr(0x2A2B2F, 0.35, metal: 0.6), 0, 0, -mag * 1.25); motor.eulerAngles.x = .pi / 2; cone.addChildNode(motor); return cone }
        let plan = Build.drawings(b, w, main: tw), spots = plan[0].cuts.filter { $0.id.hasPrefix("cono") }, low: Double = ((spots.first?.y ?? b.h / 2) - b.h / 2) * k, sunk = b.sink > 0 ? 0.004 : 0
        let hollow = SCNMaterial(); hollow.lightingModel = .constant; hollow.diffuse.contents = UIColor(hex: 0x1A1714)
        /// I fori si vedono smontando: scuri dalle due parti del pannello, svasatura più chiara.
        func punch(_ n: SCNNode, _ d: Build.Drawing) { for c in d.cuts { let x: Double = (c.x - d.w / 2) * k, y: Double = (c.y - d.h / 2) * k; for s in c.deep > 0 ? [1.0] : [-1.0, 1] { let z: Double = s * (t / 2 + (c.deep > 0 ? 0.0012 : 0.002)); if c.round { let q = SCNNode(Mesh.lathe([(c.w / 2 * k, 0), (0.0001, 0)], c.deep > 0 ? Surf.pbr(0x8A6A48, 0.8) : hollow), x, y, z); q.eulerAngles.x = .pi / 2; n.addChildNode(q) } else { n.addChildNode(.box(c.w * k, c.h * k, 0.002, 0.0005, hollow, x, y, z)) } } } }
        // Il frontale ha i buchi veri: il cono si vede scendere dentro.
        let through = plan[0].cuts.filter { $0.deep == 0 }.map { c -> Mesh.Hole in let r = c.id.hasPrefix("cono") ? min(c.w / 2, min(dia, min(b.w, b.h) / 100 * 0.93 / 1.13) * 54.5) : c.w / 2; return Mesh.Hole(x: (c.x - b.w / 2) * k, y: c.y * k, a: r * k, b: (c.round ? r : c.h / 2) * k, square: !c.round) }.sorted { $0.y < $1.y }, clean = through.count < 2 || W <= H * 1.25 && zip(through, through.dropFirst()).allSatisfy { $0.y + $0.b <= $1.y - $1.b }
        let front = SCNNode(), slab = Mesh.shell(W, H, t, 0.004, clean ? through : [], Gloss.current.skin(0xBC9C76, 0.6, shine: 0.03), m, open: true); slab.position.y = Float(-H / 2); front.addChildNode(slab); if !clean { punch(front, plan[0]) }
        if !band { for q in spots { part(woofer(), 0, (q.y - b.h / 2) * k, D / 2 + 0.003 - sunk, SIMD3(0, 0, e * 1.7), 6) } }
        if tw { let q = Objects3D.driver(min(0.027, b.dome.hole / 100 * 0.6), .dome, Brand(), plate: b.dome.rim / 100); q.scale = SCNVector3(sc, sc, sc); let g = SCNNode(); g.addChildNode(q); part(g, 0, ((plan[0].cuts.first { $0.id == "tweeter" }?.y ?? b.h * 0.83) - b.h / 2) * k, D / 2 + 0.003, SIMD3(0, 0, e * 1.7), 6) }
        part(front, 0, 0, D / 2 - t / 2, SIMD3(0, 0, e), 4); let rearBoard = board(W, H, t, m), kit = plan[1].cuts[0], kx: Double = (kit.x - b.w / 2) * k, ky: Double = (kit.y - b.h / 2) * k; punch(rearBoard, plan[1]); part(rearBoard, 0, 0, -D / 2 + t / 2, SIMD3(0, 0, -e), 3)
        let plate = SCNNode(), dark = Surf.pbr(0x1D1E21, 0.45), gold = Surf.pbr(0xDDB45C, 0.24, metal: 0.95)
        switch b.back {
        case .vaschetta:
            let r = kit.w / 2 * k; let cup = SCNNode(Mesh.lathe([(r * 1.25, 0.004), (r * 1.25, 0.012), (r * 0.98, 0.014), (r * 0.9, -0.03), (0.0001, -0.03)], dark)); cup.eulerAngles.x = -.pi / 2; plate.addChildNode(cup)
            for (sx, c) in [(-1.0, UInt32(0xC0392B)), (1, 0x222222)] { let post = SCNNode.rod(r * 0.2, r * 0.5, gold, sx * r * 0.38, 0, 0.012), cap = SCNNode.rod(r * 0.26, r * 0.3, Surf.pbr(c, 0.4), sx * r * 0.38, 0, -r * 0.24); post.eulerAngles.x = .pi / 2; cap.eulerAngles.x = .pi / 2; plate.add(post, cap) }
        case .piastra:
            let a = kit.w * k * 1.1, h = kit.h * k * 1.1; plate.add(.box(a, h, 0.014, 0.006, dark, 0, 0, -0.007), .box(a * 0.86, h * 0.86, 6 * k, 0.01, Surf.pbr(0x55585E, 0.5), 0, 0, 3 * k + t))
            for i in 0..<9 { plate.addChildNode(.box(a * 0.028, h * 0.5, 0.03, 0.002, Surf.pbr(0x3A3C41, 0.35, metal: 0.7), a * (Double(i) - 4) * 0.075, h * 0.17, -0.026)) }
            for i in 0..<3 { let n = SCNNode.rod(a * 0.055, 0.04, Surf.pbr(0xB9BDC3, 0.25, metal: 0.9), a * (Double(i) - 1) * 0.24, -h * 0.26, -0.03); n.eulerAngles.x = .pi / 2; plate.addChildNode(n) }
        case .passante: let n = SCNNode.rod(1.1 * k, 2 * k, dark, 0, 0, -k); n.eulerAngles.x = .pi / 2; plate.addChildNode(n)
        }
        part(plate, kx, ky, -D / 2 - 0.002, SIMD3(0, 0, -e * 1.5), 5)
        for s in [-1.0, 1] { let flank = board(t, H - 0.002, D - 2 * t, m); if b.joint == .fresata { for y in Build.braceHeights(b, w, main: tw) { flank.addChildNode(.box(0.003, t, D - 2 * t, 0.0005, Surf.pbr(0x6B4F33, 0.85), -s * (t / 2 + 0.0005), (y - b.h / 2) * k, 0)) } }; if s > 0 { flank.name = "fianco" }; part(flank, s * (W / 2 - t / 2), 0, 0, SIMD3(s * e, 0, 0), 1); part(Dress.board(W - 2 * t, t, D - 2 * t, across: true), 0, s * (H / 2 - t / 2), 0, SIMD3(0, s * e, 0), s < 0 ? 1 : 2) }
        if band { let z = -D / 2 + t + (D - 2 * t) * b.rear; part(board(W - 2 * t, H - 2 * t, t, inner), 0, 0, z, SIMD3(0, 0, 0), 2); part(woofer(), 0, 0, z + t / 2, SIMD3(0, 0, e * 0.35), 2) }
        for y in Build.braceHeights(b, w, main: tw) { // cornice: quattro listelli, con la finestra per l'aria
            let g = SCNNode(), a = W - 2 * t, d = D - 2 * t, l = min(a, d) * 0.18
            g.add(.box(a, t, l, 0.004, inner, 0, 0, d / 2 - l / 2), .box(a, t, l, 0.004, inner, 0, 0, -d / 2 + l / 2), .box(l, t, d - 2 * l, 0.004, inner, a / 2 - l / 2, 0, 0), .box(l, t, d - 2 * l, 0.004, inner, -a / 2 + l / 2, 0, 0)); part(g, 0, (y - b.h / 2) * k, 0, SIMD3(0, 0, 0), 2)
        }
        if b.kind == .labirinto { // setti in piedi, aperti una volta sotto e una sopra
            let a = b.maze.deep * k, h = H - 2 * t - a
            for i in 0..<(b.channels - 1) { part(Dress.board(W - 2 * t, h, t), 0, (Build.mazeUp(b, i) ? -1 : 1) * a / 2, D / 2 - t - a - t / 2 - Double(i) * (a + t), SIMD3(0, 0, 0), 2) }
        }
        if b.kind == .reflex || band {
            let pl = Build.portPlan(b), black = Surf.pbr(0x1B1C1F, 0.42)
            if b.slotted {
                let L = min(max(5, pl.length), b.d - 2 * b.t - b.slot - 1) * k, g = SCNNode(); g.addChildNode(Dress.board(W - 2 * t, t, L)); part(g, 0, -H / 2 + t + b.slot * k + t / 2, D / 2 - t - L / 2, SIMD3(0, 0, e * 0.4), 4)
            } else {
                let r = b.port / 2 * k, n = max(1, b.ports), s1 = max(r, pl.straight * k), bend = pl.elbow ? max(0, (pl.length - pl.straight) * k) : 0
                for i in 0..<n {
                    // Bocca svasata fuori e dentro: l'aria gira senza soffiare.
                    let g = SCNNode(), tube = SCNNode(Mesh.lathe([(r * 1.42, 0.004), (r * 1.4, 0.014), (r * 1.18, 0.008), (r * 1.05, -r * 0.18), (r, -r * 0.5), (r, -s1 + (pl.elbow ? 0 : r * 0.4))] + (pl.elbow ? [] : [(r * 1.06, -s1 + r * 0.12), (r * 1.3, -s1)]), black)); tube.eulerAngles.x = .pi / 2; g.addChildNode(tube)
                    let hole = SCNMaterial(); hole.lightingModel = .constant; hole.diffuse.contents = UIColor(hex: 0x0B0B0C); let h = SCNNode(Mesh.lathe([(r * 0.99, -s1 * 0.8), (0.0001, -s1 * 0.8)], hole)); h.eulerAngles.x = .pi / 2; g.addChildNode(h)
                    if pl.elbow {
                        let c = r * 1.5, path: [SIMD3<Double>] = (0...10).map { let a = Double($0) / 10 * .pi / 2; return SIMD3(0, c - c * cos(a), -s1 - c * sin(a)) } + [SIMD3(0, c + max(0.02, bend - c), -s1 - c)]; g.addChildNode(SCNNode(Mesh.tube(path, r * 1.02, black, sides: 36))); let end = SCNNode(Mesh.lathe([(r * 1.02, -r * 0.3), (r * 1.08, -r * 0.08), (r * 1.3, 0.004)], black), 0, c + max(0.02, bend - c), -s1 - c); g.addChildNode(end)
                    }
                    part(g, (Double(i) - Double(n - 1) / 2) * r * 2.8, ((plan[0].cuts.first { $0.id == "tubo0" }?.y ?? b.h / 2) - b.h / 2) * k, D / 2 + 0.002, SIMD3(0, 0, e * 1.35), 4)
                }
            }
        }
        R = hypot(W, hypot(H, D)) / 2 + e * 0.55
        if b.kind == .tromba { // la tromba distesa, vista com'è prima di piegarla
            let pr = Build.profile(b, steps: 30), q = pr.map { (($0.1 / .pi).squareRoot() * k, $0.0 * 100 * k) }, n = SCNNode(Mesh.lathe(q, Surf.finish(f))); n.eulerAngles.x = .pi / 2; part(n, 0, low, D / 2, SIMD3(0, 0, e), 7); R = max(R, (b.horn * 100 * k + D) / 2 * 1.05)
            for i in moving.indices { moving[i].1.z -= Float(b.horn * 100 * k / 2) }
        }
        unit = k * 100; self.front = D / 2; foot = -H / 2; tip = SIMD3(0, ((plan[0].cuts.first { $0.id == "tweeter" }?.y ?? b.h * 0.83) - b.h / 2) * k, D / 2)
        aimSun(SIMD3(0, 0, 0), R * 1.5); scene?.rootNode.childNode(withName: "terra", recursively: false)?.isHidden = true
        let sh = Objects3D.blob(W, D, 0.5, 0.3); sh.position = SCNVector3(0, -H / 2 - 0.01, 0); world.addChildNode(sh)
    }
}
struct BoxStage: UIViewRepresentable {
    var box: Box, woofer: Woofer, finish: Finish, tweeter: Bool, open: Double, step: Int?, air = false, lab: Lab? = nil, inset: Double, side: Double
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> BoxView { let v = BoxView(); v.topInset = context.environment.dynamicTypeSize.isAccessibilitySize ? 132 : 100; v.setInset(inset, side: side, animated: false); return v }
    func updateUIView(_ v: BoxView, context: Context) { v.night(scheme == .dark); v.show(box, woofer, finish, tweeter: tweeter, open: open, step: step, air: air); v.test(lab); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
}

struct TemplatesPage: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Page(title: L("Progetti pronti")) {
            Section { ForEach(Template.all.filter { $0.sub == sub }) { t in
                Button { withAnimation { store.edit { p in _ = t.apply(&p, Drivers.all) } }; dismiss() } label: { VStack(alignment: .leading, spacing: 3) { HStack { Text(t.name).font(.headline); Spacer(); Text("\(t.kind.name), \(num(t.litres, 0)) l").font(.subheadline).foregroundStyle(Theme.soft) }; Text(t.info).font(.subheadline).foregroundStyle(Theme.soft) }.foregroundStyle(Color.primary).padding(.vertical, 4).contentShape(.rect) }.buttonStyle(.plain)
            } } footer: { Text(L("Sostituisce quello che hai in Costruisci, la stanza non cambia. Misure calcolate dall'app: prima di tagliare fai una prova a secco.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section(L("Per ispirarti")) {
                link(L("Paul Carmody, piani gratuiti"), "https://www.sites.google.com/site/undefinition/diy2"); link(L("Trombe per bassi, raccolta diyAudio"), "https://www.diyaudio.com/archive/oldwiki/index.php@page=Bass+Horn+projects+online.html"); link(L("Galleria di progetti Parts Express"), "https://projectgallery.parts-express.com/category/speaker-projects")
            }
        }
    }
    @ViewBuilder private func link(_ t: String, _ u: String) -> some View { if let u = URL(string: u) { Link(destination: u) { Label(t, systemImage: "safari") } } }
}
/// Lo stesso altoparlante in ogni tipo di cassa, a parità di watt.
struct KindsPage: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @State private var rows: [Row] = []
    struct Row: Identifiable { var box: Box, db: [Double], f3: Double, low: Double; var id: String { box.kind.id } }
    private static let hue: [BoxKind: Color] = [.chiusa: Color(uiColor: Theme.pair(0x3D6B9E, 0x7FA9D8)), .reflex: Color(uiColor: Theme.pair(0xCB4A17, 0xF07A45)), .passabanda: Color(uiColor: Theme.pair(0xB08A2E, 0xD9B45A)), .labirinto: Color(uiColor: Theme.pair(0x4A8A68, 0x7FC09C)), .tromba: Color(uiColor: Theme.pair(0x8A5F82, 0xC096B8))]
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    private var top: Double { sub ? 200 : 400 }
    var body: some View {
        let now = store.shopBox.kind, ref = sub ? 30 : 50
        Page(title: L("Confronta i tipi")) {
            Section { chart.frame(height: 190) } footer: { Text(L("Quanto suona ogni cassa a 1 metro con 2,83 volt, senza la stanza. Ogni cassa ha le misure giuste per il tuo altoparlante.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                ForEach(rows) { r in
                    Button { withAnimation { store.edit { $0[keyPath: bk] = r.box } } } label: {
                        HStack(spacing: 12) {
                            Capsule().fill(Self.hue[r.box.kind] ?? .gray).frame(width: 5, height: 40)
                            VStack(alignment: .leading, spacing: 2) { Text(r.box.kind.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(L("Scende a \(num(r.f3, 0)) Hz, \(num(r.low, 0)) dB a \(ref) Hz")).font(.subheadline).foregroundStyle(Theme.soft); Text(Units.turn("\(num(r.box.w, 0)) × \(num(r.box.h, 0)) × \(num(r.box.d, 0)) cm")).font(.subheadline).foregroundStyle(Theme.soft) }
                            Spacer(minLength: 0); if r.box.kind == now { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) }
                        }.contentShape(.rect)
                    }.buttonStyle(.plain)
                }
            } footer: { Text(L("I dB sono il massimo prima che il cono o l'ampli arrivino al limite. Tocca un tipo per usarlo.")).font(.footnote).foregroundStyle(Theme.soft) }
        }.onAppear(perform: work)
    }
    private func work() {
        let b = store.shopBox, w = store.shopWoofer
        rows = BoxKind.allCases.map { k in
            var q = b; q.kind = k; q.reach = 0; q = Build.auto(q, w, main: !sub)
            return Row(box: q, db: (0...90).map { Enclosure.spl(Enclosure.at(w, q, 15 * pow(top / 15, Double($0) / 90), volts: 2.83).p) }, f3: Audio.f3(w, q), low: Enclosure.maxSPL(w, q, sub ? 30 : 50, watt: q.watt).db)
        }
    }
    private var chart: some View {
        Canvas { x, s in
            let hi = ((rows.flatMap(\.db).max() ?? 90) / 5).rounded(.up) * 5, lo = hi - 35, l = 32.0, W: Double = Double(s.width) - l - 78, H: Double = Double(s.height) - 20
            func X(_ f: Double) -> Double { l + W * log(f / 15) / log(top / 15) }; func Y(_ d: Double) -> Double { 4 + (H - 4) * (hi - max(lo, d)) / (hi - lo) }
            for d in stride(from: hi, through: lo, by: -10) { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: l + W, y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text(num(d, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for f in [20.0, 40, 80, 160] { x.draw(Text("\(num(f, 0)) Hz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }
            // Le parti sotto la scala non si disegnano, e ogni linea porta il suo nome alla fine.
            var names: [(String, Color, Bool, Double, Double)] = []
            for r in rows.sorted(by: { a, _ in a.box.kind != store.shopBox.kind }) {
                let on = r.box.kind == store.shopBox.kind, tone = Self.hue[r.box.kind] ?? .gray; var p = Path(), pen = false, end = CGPoint.zero
                for i in r.db.indices { guard r.db[i] >= lo else { pen = false; continue }; end = CGPoint(x: X(15 * pow(top / 15, Double(i) / 90)), y: Y(r.db[i])); if pen { p.addLine(to: end) } else { p.move(to: end); pen = true } }
                x.stroke(p, with: .color(tone.opacity(on ? 1 : 0.55)), style: StrokeStyle(lineWidth: on ? 3.6 : 1.8, lineCap: .round, lineJoin: .round)); if end != .zero { names.append((r.box.kind.name, tone, on, Double(end.x), Double(end.y))) }
            }
            names.sort { $0.4 < $1.4 }; var y = -20.0
            for q in names { y = max(q.4, y + 14); x.draw(Text(q.0).font(.caption.weight(q.2 ? .bold : .regular)).foregroundStyle(q.1), at: CGPoint(x: min(q.3 + 5, l + W + 5), y: min(H - 6, y)), anchor: .leading) }
        }.accessibilityLabel(Text(L("Confronta i tipi")))
    }
}
struct SpeakerStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    var body: some View {
        let w = store.shopWoofer
        Page(title: L("Altoparlante")) {
            Section { LabeledContent(L("In uso")) { Text(w.name).lineLimit(1) }; NavigationLink(L("Parametri")) { WooferPanel(key: sub ? \.woofer : \.mainWoofer) } }
            Section {
                NavigationLink { ChooserPanel(sub: sub) } label: { IconRow(title: L("Consigliami il migliore"), detail: L("In base alla tua stanza"), icon: "wand.and.sparkles") }
                NavigationLink { DriverList(sub: sub) } label: { IconRow(title: L("Catalogo"), detail: L("\(Drivers.all.count) altoparlanti"), icon: "magnifyingglass", color: .gray) }
                if !sub { NavigationLink { TweeterList() } label: { IconRow(title: "Tweeter", detail: store.project.tweeter, icon: "circle.circle", color: .orange) } }
            }
        }
    }
}
struct BoxStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer
        Page(title: (Lingua.italian ? "Cassa" : "Box")) {
            Section {
                Picker(L("Tipo"), selection: store.bind(bk.appending(path: \.kind))) { ForEach(BoxKind.allCases) { Text($0.name).tag($0) } }.pickerStyle(.menu)
                BuildCurve(woofer: w, box: b, graph: .risposta, top: sub ? 200 : 1000).frame(height: 130)
            } footer: { Text(b.kind.info).font(.footnote).foregroundStyle(Theme.soft) }
            Section { MainButton(title: L("Calcola le misure giuste"), icon: "ruler") { withAnimation { store.edit { $0[keyPath: bk] = Build.auto(b, w, main: !sub) } } } }
            let bad = Build.problems(b, w, main: !sub); if !bad.isEmpty { Section { ForEach(bad, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } } }
            Section { NavigationLink { BackStep(sub: sub) } label: { LabeledContent(L("Retro e ampli"), value: b.back.name) } }
            Section(L("Misure esterne")) { row(L("Larghezza"), "cm", \.w, 12...150); row(L("Altezza"), "cm", \.h, 12...200); row(L("Profondità"), "cm", \.d, 12...150); if b.kind != .labirinto { row(L("Litri occupati dentro"), "l", \.loss, 0...80) } }
            if b.kind == .reflex || b.kind == .passabanda {
                let pl = Build.portPlan(b), v = (b.watt * w.re).squareRoot(), air = (0...30).map { Enclosure.at(w, b, 12 * pow(8, Double($0) / 30), volts: v).air }.max() ?? 0
                Section {
                    Picker(L("Condotto"), selection: store.bind(bk.appending(path: \.slotted))) { Text(L("Tubo")).tag(false); Text(L("Feritoia")).tag(true) }.pickerStyle(.segmented)
                    row(L("Accordo"), "Hz", \.fb, 12...120)
                    if b.slotted { row(L("Altezza feritoia"), "cm", \.slot, 1...15) } else { row(L("Diametro"), "cm", \.port, 3...25); Stepper(L("Tubi: \(b.ports)"), value: store.bind(bk.appending(path: \.ports)), in: 1...4) }
                    LabeledContent(L("Lunghezza")) { Text(pl.length > 1 ? "\(num(pl.length)) cm" : L("troppo stretto")).foregroundStyle(pl.length > 1 ? Color.secondary : Color.orange) }
                    LabeledContent(L("Dentro la cassa")) { Text(!pl.fits ? L("Non ci sta") : pl.elbow ? L("Col gomito: \(num(pl.straight, 0)) + \(num(pl.length - pl.straight, 0)) cm") : L("Dritto")).foregroundStyle(pl.fits ? Color.secondary : Color.orange) }
                    LabeledContent(L("Aria al massimo")) { Text("\(num(air, 0)) m/s").foregroundStyle(air > 20 ? Color.orange : Color.secondary) }
                    if b.kind == .passabanda { SliderRow(label: L("Volume dietro il cono"), text: "\(num(b.rear * 100, 0)) %", value: store.bind(bk.appending(path: \.rear)), range: 0.2...0.8, step: 0.05) }
                } header: { Text("Reflex") } footer: { Text(air > 20 ? L("Sopra i 20 m/s il tubo soffia: fallo più largo, mettine due o usa la feritoia.") : L("Svasato ai due capi: l'aria gira senza soffiare. Taglialo 2 cm più lungo e accorcialo provando.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
            if b.kind == .labirinto {
                let m = b.maze
                Section {
                    NumberRow(label: L("Nota da rinforzare"), unit: "Hz", value: Binding(get: { m.note }, set: { v in withAnimation { store.edit { $0[keyPath: bk] = Build.labyrinth(b, w, main: !sub, note: max(15, min(90, v))) } } }), digits: 0, range: 15...90)
                    Stepper(L("Canali: \(b.channels)"), value: Binding(get: { b.channels }, set: { n in withAnimation { store.edit { $0[keyPath: bk].folds = n } } }), in: 2...6)
                    LabeledContent(L("Lunghezza"), value: Units.turn("\(num(m.long, 2)) m")); LabeledContent(L("Passaggio"), value: Units.turn("\(num(b.w - 2 * b.t)) × \(num(m.deep)) cm"))
                } header: { Text(b.kind.name) } footer: { Text(L("Il condotto è lungo un quarto dell'onda: più bassa è la nota, più è lungo. Metti la fibra sulle pareti della prima metà. La bocca è sul retro: lascia almeno 15 cm dal muro.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
            if b.kind == .tromba {
                Section { row(L("Gola"), "cm²", \.throat, 20...3000); row(L("Bocca"), "cm²", \.mouth, 200...20000); row(L("Lunghezza"), "m", \.horn, 0.3...8); NavigationLink(L("Sezione ogni tratto")) { Page(title: L("Sezione")) { Section { ForEach(Build.profile(b), id: \.0) { q in LabeledContent(L("A \(num(q.0, 2)) m"), value: "\(num(q.1, 0)) cm²") } } } } } header: { Text(L("Tromba")) } footer: { Text(L("Guida bene da circa \(num(Build.hornLimit(b), 0)) Hz in su. Le misure sopra sono della camera dietro il cono.")).font(.footnote).foregroundStyle(Theme.soft) }
            }
        }
    }
    private func row(_ t: String, _ u: String, _ k: WritableKeyPath<Box, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: u, value: store.number(bk.appending(path: k), r), digits: 1, range: r) }
}
/// Retro della cassa e potenza che serve davvero.
struct BackStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer, need = Reach.useful(w, b), ohm = w.re < 3 ? 2 : w.re < 5 ? 4 : 8
        Page(title: L("Retro e ampli")) {
            Section { Picker(L("Retro"), selection: store.bind(bk.appending(path: \.back))) { ForEach(Back.allCases) { Text($0.name).tag($0) } }; LabeledContent(L("Foro"), value: b.back.round ? "\(num(b.back.cut.w * 10, 0)) mm" : "\(num(b.back.cut.w * 10, 0)) × \(num(b.back.cut.h * 10, 0)) mm") } footer: { Text(b.back.info + L(" Il foro cambia da un modello all'altro: misura il tuo prima di tagliare.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                NumberRow(label: L("Watt dell'ampli"), unit: "W", value: store.number(bk.appending(path: \.watt), 1...5000), digits: 0, range: 1...5000)
                LabeledContent(L("Carico"), value: "\(ohm) Ω"); LabeledContent(L("Il cono regge"), value: "\(num(w.pe, 0)) W"); if sub { LabeledContent(L("Ne sfrutta")) { Text("\(num(need, 0)) W").foregroundStyle(b.watt > need * 1.5 ? Color.orange : Color.green) } }
            } header: { Text(L("Ampli")) } footer: { if sub { Text(b.watt > need * 1.5 ? L("Oltre \(num(need, 0)) W il cono è già a fine corsa: spendere di più non lo fa suonare più forte in basso.") : b.watt < need * 0.6 ? L("Con \(num(need, 0)) W suonerebbe più forte.") : L("Potenza giusta per questa cassa.")) } }
        }
    }
}
/// Quanto regge davvero spinto in basso, da solo e nella tua stanza.
struct ReachStep: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.box, w = p.woofer, g: (Double) -> Double = p.car.map { c in { c.boost($0) } } ?? Chooser.roomGain(p, store.solution), here = p.car != nil || (store.solution != nil && !p.subs.isEmpty), alone = Reach.table(w, b), in2 = Reach.table(w, b, room: g), c = Reach.closed(w, b), push = Reach.boost(w, b)
        Page(title: L("Quanto fa col DSP")) {
            Section {
                HStack { Text(L("Piatto fino a")).frame(maxWidth: .infinity, alignment: .leading); Text(L("A 1 metro")).frame(width: 82, alignment: .trailing); if here { Text(p.car == nil ? L("Da te") : L("In auto")).frame(width: 66, alignment: .trailing) } }.font(.footnote).foregroundStyle(Theme.soft)
                ForEach(alone.indices, id: \.self) { i in HStack { VStack(alignment: .leading, spacing: 1) { Text("\(num(alone[i].hz, 0)) Hz").fontWeight(.medium); Text(alone[i].limit == "corsa" ? L("limite: corsa") : alone[i].limit == "tubo" ? L("limite: tubo") : L("limite: ampli")).font(.footnote).foregroundStyle(Theme.soft) }.frame(maxWidth: .infinity, alignment: .leading); Text("\(num(alone[i].db, 0)) dB").monospacedDigit().frame(width: 82, alignment: .trailing); if here { Text("\(num(in2[i].db, 0)) dB").monospacedDigit().fontWeight(.semibold).foregroundStyle(in2[i].db >= 100 ? Color.green : in2[i].db >= 90 ? Color.primary : Color.orange).frame(width: 66, alignment: .trailing) } } }
            } footer: { Text(L("Volume massimo restando piatto fino a quella frequenza, con \(num(b.watt, 0)) W. Per i film a volume alto servono circa 105 dB, per la musica in camera ne bastano 90.")).font(.footnote).foregroundStyle(Theme.soft) }
            if b.kind == .chiusa {
                Section {
                    Toggle(L("Spingilo in basso"), isOn: Binding(get: { b.reach > 0 }, set: { v in withAnimation { store.edit { $0.box.reach = v ? min(20, max(10, (c.f * 0.6).rounded())) : 0 } } }))
                    if b.reach > 0 { SliderRow(label: L("Fino a"), text: "\(num(b.reach, 0)) Hz", value: store.bind(\.box.reach), range: 10...max(20, c.f.rounded()), step: 1); LabeledContent(L("Spinta massima"), value: "\(num(push)) dB"); LabeledContent(L("Watt in più in fondo"), value: L("\(num(pow(10, push / 10), 0)) volte")); ReachCurve(woofer: w, box: b).frame(height: 140) }
                } header: { Text(L("Filtro")) } footer: { Text(b.reach > 0 ? L("Grigio com'è, arancione col DSP. È già nella curva della stanza e nei filtri per miniDSP e CamillaDSP.") : L("Da sola scende fino a \(num(c.f, 0)) Hz circa. Il DSP la allunga, ma ogni 3 dB raddoppia i watt.")).font(.footnote).foregroundStyle(Theme.soft) }
            } else { Section { Text(L("Sotto l'accordo, \(num(b.tune, 0)) Hz, il cono gira a vuoto: qui il DSP non deve spingere ma tagliare. La protezione è già tra i filtri.")).foregroundStyle(Theme.soft) } }
            Section {} footer: { Text(L("I filtri da mandare all'impianto sono in Strumenti, Equalizzatore.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
}
struct ReachCurve: View {
    var woofer: Woofer, box: Box
    var body: some View {
        Canvas { x, s in
            let l = 28.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - 20; func X(_ f: Double) -> Double { l + W * log(f / 10) / log(20) }; func Y(_ d: Double) -> Double { let q: Double = (6 - max(-30, min(6, d))) / 36; return 4 + (H - 4) * q }
            for d in [0.0, -10, -20] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text(num(d, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for f in [20.0, 40, 80] { x.draw(Text(num(f, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }
            for on in [false, true] { var p = Path(); for i in 0...100 { let f = 10 * pow(20, Double(i) / 100), r = Audio.response(woofer, box, f), v = dB((on ? r * Reach.gain(woofer, box, f) : r).abs), q = CGPoint(x: X(f), y: Y(v)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; x.stroke(p, with: .color(on ? Theme.ember : .gray), style: StrokeStyle(lineWidth: on ? 2.8 : 1.8, lineCap: .round, lineJoin: .round)) }
        }.accessibilityLabel(Text(L("Risposta prima e dopo il DSP")))
    }
}
struct ResultStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @State private var graph = Graph.risposta
    init(sub: Bool) { self.sub = sub }
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer
        Page(title: L("Come suona")) {
            if !sub { Section { NavigationLink { ChamberPage() } label: { IconRow(title: L("Camera anecoica"), detail: L("Davanti, di lato, sopra e sotto"), icon: "waveform.path.ecg.rectangle") } } }
            if sub { Section { NavigationLink { ReachStep() } label: { IconRow(title: L("Quanto fa col DSP"), detail: b.reach > 0 && b.kind == .chiusa ? L("Spinto fino a \(num(b.reach, 0)) Hz") : L("Volume vero a 16, 20 e 30 Hz"), icon: "slider.vertical.3", color: .green) } } }
            Section {
                Picker(L("Grafico"), selection: $graph) { ForEach(Graph.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                BuildCurve(woofer: w, box: b, graph: graph, top: sub ? 200 : 1000).frame(height: 165)
            } footer: { Text(graph.info).font(.footnote).foregroundStyle(Theme.soft) }
            results(b, w)
        }
    }
    @ViewBuilder private func results(_ b: Box, _ w: Woofer) -> some View {
        let lo = sub ? 15.0 : 40.0, fs = (0...60).map { lo * pow(10, Double($0) / 60) }, v = (b.watt * w.re).squareRoot(), pts = fs.map { Enclosure.at(w, b, $0, volts: v) }, x = pts.map(\.mm).max() ?? 0, air = pts.map(\.air).max() ?? 0, pipe = Audio.portLength(b), vent = b.kind == .reflex || b.kind == .passabanda, ref = sub ? 30.0 : 60, top = Enclosure.maxSPL(w, b, ref, watt: b.watt)
        Section {
            LabeledContent(L("Scende fino a"), value: "\(num(Audio.f3(w, b), 0)) Hz")
            LabeledContent(L("Volume utile"), value: L("\(num(b.litres, 0)) litri"))
            LabeledContent(L("Livello a \(num(ref, 0)) Hz, a 1 m"), value: "\(num(top.db, 0)) dB")
            LabeledContent(L("Si ferma per"), value: top.limit == "corsa" ? L("corsa del cono") : top.limit == "tubo" ? L("aria nel tubo") : L("potenza"))
            LabeledContent(L("Corsa massima")) { Text(L("\(num(x)) di \(num(w.xmax)) mm")).foregroundStyle(x > w.xmax ? Color.orange : Color.secondary) }
            if vent { LabeledContent(L("Lunghezza del tubo")) { Text(pipe > 1 ? "\(num(pipe)) cm" : L("Tubo troppo stretto")).foregroundStyle(Build.portPlan(b).fits ? Color.secondary : Color.orange) }; LabeledContent(L("Aria nel tubo")) { Text("\(num(air, 0)) m/s").foregroundStyle(air > 20 ? Color.orange : Color.secondary) } }
            NumberRow(label: L("Potenza dell'ampli"), unit: "W", value: store.number(bk.appending(path: \.watt), 1...5000), digits: 0, range: 1...5000)
        } footer: {
            let warn = [x > w.xmax ? L("Il cono esce dalla sua corsa: meno potenza, cassa più piccola o filtro in basso.") : nil, vent && air > 20 ? L("Il tubo soffia: fallo più largo o mettine due.") : nil, vent && !Build.portPlan(b).fits ? L("Il condotto non ci sta: guarda la pagina Cassa.") : nil].compactMap { $0 }
            if !warn.isEmpty { Text(warn.joined(separator: " ")).foregroundStyle(Color.orange) }
        }
    }
}
enum Graph: String, CaseIterable, Identifiable {
    case risposta, massimo, corsa, impedenza
    var id: String { rawValue }
    var name: String { Ld(rawValue.capitalized) }
    var info: String { switch self { case .risposta: L("Quanto suona a ogni frequenza, senza la stanza."); case .massimo: L("Il livello più alto prima di superare corsa, potenza o aria nel tubo, a 1 metro sul pavimento."); case .corsa: L("Quanto si muove il cono alla potenza scelta. La riga tratteggiata è il suo limite."); case .impedenza: L("Il carico che vede l'amplificatore, in ohm.") } }
}
struct BuildCurve: View {
    var woofer: Woofer, box: Box, graph: Graph, top: Double
    var body: some View {
        let n = 120, v = (box.watt * woofer.re).squareRoot(), fs = (0...n).map { 10 * pow(top / 10, Double($0) / Double(n)) }
        let y: [Double] = fs.map { f in switch graph { case .risposta: dB(Audio.response(woofer, box, f).abs); case .massimo: Enclosure.maxSPL(woofer, box, f, watt: box.watt).db; case .corsa: Enclosure.at(woofer, box, f, volts: v).mm; case .impedenza: Enclosure.at(woofer, box, f, volts: 1).ohm } }
        let peak = y.max() ?? 1, r: (Double, Double, Double) = graph == .risposta ? (-24, max(6, (peak / 6).rounded(.up) * 6), 6) : graph == .massimo ? ((peak / 10).rounded(.up) * 10 - 40, (peak / 10).rounded(.up) * 10, 10) : graph == .corsa ? (0, max(woofer.xmax * 1.25, peak * 1.05), nice(max(woofer.xmax * 1.25, peak))) : (0, peak * 1.08, nice(peak))
        Canvas { x, s in
            let l = 32.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b
            func X(_ f: Double) -> Double { l + W * log(f / 10) / log(top / 10) }
            func Y(_ d: Double) -> Double { let t: Double = (r.1 - d) / (r.1 - r.0); return 6 + (H - 6) * t }
            var q = r.0; while q <= r.1 + 0.001 { var p = Path(); p.move(to: CGPoint(x: l, y: Y(q))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(q))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text(num(q, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(q)), anchor: .trailing); q += r.2 }
            for f in top > 300 ? [20.0, 50, 100, 300] : [20.0, 40, 80] { x.draw(Text(num(f, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }; x.draw(Text("\(num(top, 0)) Hz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
            if graph == .corsa { var p = Path(); p.move(to: CGPoint(x: l, y: Y(woofer.xmax))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(woofer.xmax))); x.stroke(p, with: .color(.orange), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
            var c = x; c.clip(to: Path(CGRect(x: l, y: 0, width: W, height: H + 1))); var p = Path(); for i in fs.indices { let z = CGPoint(x: X(fs[i]), y: Y(y[i])); if i == 0 { p.move(to: z) } else { p.addLine(to: z) } }; c.stroke(p, with: .color(Theme.ember), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
        }
        .accessibilityLabel(Text(graph.info))
    }
    private func nice(_ m: Double) -> Double { let e = pow(10, floor(log10(max(0.1, m / 4)))), k = m / 4 / e; return (k < 1.5 ? 1 : k < 3.5 ? 2 : k < 7.5 ? 5 : 10) * e }
}

struct CutPanel: View {
    let sub: Bool
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    private var box: Box { store.project[keyPath: bk] }
    init(sub: Bool) { self.sub = sub }
    @Environment(Store.self) private var store
    @State private var price = 0.0
    @State private var sw = 250.0
    @State private var sh = 125.0
    var body: some View {
        let n = sub ? max(1, store.project.subs.count) : 2, ps = Build.pieces(box), l = Build.layout(ps, copies: n, sheet: (sw, sh))
        PanelForm {
            Section {
                Picker(L("Legno"), selection: store.bind(bk.appending(path: \.wood))) { ForEach(Wood.allCases) { Text($0.name).tag($0) } }
                Picker(L("Spessore"), selection: store.bind(bk.appending(path: \.t))) { ForEach([1.2, 1.5, 1.8, 1.9, 2.2, 2.5, 3.0], id: \.self) { Text("\(num($0 * 10, 0)) mm").tag($0) } }
                Stepper(L("Rinforzi: \(box.braces)"), value: store.bind(bk.appending(path: \.braces)), in: 0...4)
                Picker(L("Rinforzi"), selection: store.bind(bk.appending(path: \.joint))) { ForEach(Joint.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                Toggle(L("Cono a filo"), isOn: Binding(get: { box.sink > 0 }, set: { v in store.edit { $0[keyPath: bk].sink = v ? 0.6 : 0 } }))
            } footer: { Text(box.wood.info + (box.joint == .fresata ? L(" Le fresate da 6 mm tengono i rinforzi in posizione e raddoppiano la presa della colla.") : "")).font(.footnote).foregroundStyle(Theme.soft) }
            let bad = Build.problems(box, sub ? store.project.woofer : store.project.mainWoofer, main: !sub); if !bad.isEmpty { Section { ForEach(bad, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } } header: { Text(L("Prima di tagliare")) } }
            Section { ForEach(plans) { d in VStack(alignment: .leading, spacing: 8) { Text(d.name).font(.subheadline.weight(.semibold)); DrawingView(drawing: d); ForEach(d.cuts) { c in Text(line(c)).font(.footnote).foregroundStyle(Theme.soft) } }.padding(.vertical, 4) } } header: { Text(L("Fori e fresate")) } footer: { Text(box.hole > 0 ? L("Foro preso dalla scheda dell'altoparlante. Distanze dal bordo sinistro e dal basso, guardando il pannello da fuori.") : L("Foro stimato dal cono: misura il tuo altoparlante prima di tagliare. Distanze dal bordo sinistro e dal basso.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { ForEach(ps) { p in LabeledContent("\(p.n * n) × \(p.name)", value: Units.turn("\(num(p.w)) × \(num(p.h)) cm")) } } header: { Text(L("Pezzi per \(n) \(n == 1 ? L("cassa") : L("casse"))")) } footer: { Text(box.kind == .tromba ? L("Solo la camera dietro il cono. Le pieghe della tromba vanno disegnate sullo spazio che hai, seguendo la tabella delle sezioni.") : L("Misure con fronte e retro a tutta larghezza. Il foro si prende dalla scheda dell'altoparlante.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                ForEach(l.sheets.indices, id: \.self) { i in VStack(alignment: .leading, spacing: 8) { Text(L("Foglio \(i + 1)")).font(.subheadline.weight(.semibold)); SheetView(spots: l.sheets[i], w: sw, h: sh) }.padding(.vertical, 4) }
                if !l.tooBig.isEmpty { Label(L("Non entra nel foglio: \(l.tooBig.joined(separator: ", "))"), systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                NumberRow(label: L("Lato lungo"), unit: "cm", value: $sw, digits: 0, range: 50...400, quick: [122, 244, 250, 280]); NumberRow(label: L("Lato corto"), unit: "cm", value: $sh, digits: 0, range: 30...250, quick: [61, 122, 125, 207])
            } header: { Text(L("Come tagliare")) } footer: { Text(L("Conta 4 mm di lama per ogni taglio.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section(L("Spesa e peso")) {
                NumberRow(label: L("Prezzo di un foglio"), unit: "€", value: $price, zero: L("Da scrivere")); if price > 0 { LabeledContent(L("Legno"), value: "\(num(price * Double(l.sheets.count), 2)) €") }
                LabeledContent(L("Peso del legno, per cassa"), value: "\(num(Build.weight(box))) kg")
            }
            Section(L("Altro materiale, per cassa")) { ForEach(Build.extras(box), id: \.0) { e in LabeledContent(e.0, value: e.1) } }
            Section { ShareLink(L("Condividi la distinta"), item: text(ps, l.sheets.count, n)) }
        }
        .navigationTitle(L("Tagli e fori")).navigationBarTitleDisplayMode(.inline)
    }
    private var plans: [Build.Drawing] { let w: Woofer = sub ? store.project.woofer : store.project.mainWoofer; return Build.drawings(box, w, main: !sub) }
    private func line(_ c: Build.Cut) -> String {
        let size: String = c.round ? Units.turn("Ø \(num(c.w)) cm") : Units.turn("\(num(c.w)) × \(num(c.h)) cm")
        let deep: String = c.deep > 0 ? L(", profonda \(num(c.deep * 10, 0)) mm") : ""
        return L("\(c.note): \(size), centro a \(num(c.x)) e \(num(c.y)) cm\(deep)")
    }
    private func text(_ ps: [Build.Piece], _ sheets: Int, _ n: Int) -> String {
        var o: [String] = [L("DISTINTA DI TAGLIO"), L("\(box.wood.name), \(num(box.t * 10)) mm, \(sheets) fogli da \(num(sw, 0)) × \(num(sh, 0)) cm"), ""]
        for p in ps { o.append("\(p.n * n) × \(p.name): " + Units.turn("\(num(p.w)) × \(num(p.h)) cm")) }
        o += ["", L("Fori, distanze da sinistra e dal basso:")]
        for d in plans { for c in d.cuts { o.append("\(d.name), \(line(c))") } }
        o += ["", L("Per ogni cassa:")]
        for e in Build.extras(box) { o.append("\(e.0): \(e.1)") }
        return o.joined(separator: "\n")
    }
}
/// Pannello quotato.
struct DrawingView: View {
    var drawing: Build.Drawing
    var body: some View {
        Canvas { x, s in
            let d = drawing, k: Double = min((Double(s.width) - 60) / d.w, (Double(s.height) - 24) / d.h), ox: Double = (Double(s.width) - d.w * k) / 2, oy = 2.0, blue = Theme.ember
            let board = CGRect(x: ox, y: oy, width: d.w * k, height: d.h * k); x.fill(Path(roundedRect: board, cornerRadius: 3), with: .color(Color(uiColor: UIColor(hex: 0xEFE3D0)))); x.stroke(Path(roundedRect: board, cornerRadius: 3), with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
            for c in d.cuts {
                let r = CGRect(x: ox + (c.x - c.w / 2) * k, y: oy + (d.h - c.y - c.h / 2) * k, width: c.w * k, height: c.h * k), p = c.round ? Path(ellipseIn: r) : Path(roundedRect: r, cornerRadius: 1.5)
                x.fill(p, with: .color(c.deep > 0 ? Color.orange.opacity(0.25) : Theme.cell)); x.stroke(p, with: .color(c.deep > 0 ? .orange : blue), style: StrokeStyle(lineWidth: 1.5, dash: c.deep > 0 ? [4, 3] : []))
                if c.round, c.deep == 0 { let m = CGPoint(x: r.midX, y: r.midY); for (a, b) in [(6.0, 0.0), (0, 6)] { var q = Path(); q.move(to: CGPoint(x: Double(m.x) - a, y: Double(m.y) - b)); q.addLine(to: CGPoint(x: Double(m.x) + a, y: Double(m.y) + b)); x.stroke(q, with: .color(blue), lineWidth: 1) } }
                if c.deep == 0, r.width > 46, r.height > 30 { x.draw(Text(c.round ? "Ø \(num(c.w))" : "\(num(c.w)) × \(num(c.h))").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink), at: CGPoint(x: Double(r.midX), y: Double(r.midY) + 14)) }
            }
            x.draw(Text(num(d.w)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: ox + d.w * k / 2, y: Double(s.height)), anchor: .bottom); x.draw(Text(num(d.h)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: ox + d.w * k + 8, y: oy + d.h * k / 2), anchor: .leading)
        }
        .frame(height: min(230, max(110, 220 * drawing.h / drawing.w))).accessibilityLabel(Text(L("Disegno del pannello \(drawing.name)")))
    }
}
struct SheetView: View {
    var spots: [Build.Spot], w: Double, h: Double
    var body: some View {
        Canvas { x, s in
            let k = Double(s.width) / w, c: [Color] = [Theme.ember, Color(uiColor: UIColor(hex: 0xC29C72)), Color(uiColor: UIColor(hex: 0x6F7F6A)), Color(uiColor: UIColor(hex: 0x8D7F93)), Color(uiColor: UIColor(hex: 0x7C8F95)), Color(uiColor: UIColor(hex: 0xB98A7D))]; let names = spots.reduce(into: [String]()) { if !$0.contains($1.piece) { $0.append($1.piece) } }
            x.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w * k, height: h * k), cornerRadius: 4), with: .color(Color(uiColor: UIColor(hex: 0xEFE3D0))))
            for q in spots {
                let r = CGRect(x: q.x * k + 0.5, y: q.y * k + 0.5, width: q.w * k - 1, height: q.h * k - 1), col = c[(names.firstIndex(of: q.piece) ?? 0) % c.count]
                x.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(col.opacity(0.28))); x.stroke(Path(roundedRect: r, cornerRadius: 3), with: .color(col), lineWidth: 1)
                if r.width > 44, r.height > 26 { x.draw(Text("\(num(q.w, 0)) × \(num(q.h, 0))").font(.caption2.weight(.semibold)).foregroundStyle(Color.black.opacity(0.8)), at: CGPoint(x: r.midX, y: r.midY)) }
            }
        }
        .aspectRatio(w / max(1, h), contentMode: .fit).accessibilityLabel(Text(L("Disposizione dei pezzi sul foglio")))
    }
}

struct ChooserPanel: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @State private var wish = Wish()
    @State private var picks: [Pick]?
    @State private var busy = false
    @State private var ready = false
    var body: some View {
        PanelForm {
            Section {
                NumberRow(label: L("Litri al massimo"), unit: "l", value: $wish.litres, digits: 0, range: 3...400)
                SliderRow(label: L("Deve scendere a"), text: "\(num(wish.low, 0)) Hz", value: $wish.low, range: sub ? 15...60 : 35...120, step: 1)
                SliderRow(label: L("Diametro massimo"), text: L("\(num(wish.maxInch)) pollici"), value: $wish.maxInch, range: 4...21, step: 0.5)
                NumberRow(label: L("Potenza dell'ampli"), unit: "W", value: $wish.amp, digits: 0, range: 5...3000)
                Picker((Lingua.italian ? "Cassa" : "Box"), selection: $wish.kind) { Text(L("La migliore")).tag(BoxKind?.none); Text(L("Chiusa")).tag(BoxKind?.some(.chiusa)); Text("Reflex").tag(BoxKind?.some(.reflex)) }
                Picker(L("Marca"), selection: $wish.brand) { Text(L("Tutte")).tag(String?.none); ForEach(Drivers.brands, id: \.self) { Text($0).tag(String?.some($0)) } }
                NumberRow(label: L("Prezzo massimo"), unit: "€", value: Binding(get: { wish.budget ?? 0 }, set: { wish.budget = $0 > 0 ? $0 : nil }), digits: 0, zero: L("Libero"))
            } header: { Text(L("Cosa cerchi")) } footer: { Text(L("I prezzi cambiano ogni giorno, quindi non sono inclusi: li scrivi tu nella scheda di ogni altoparlante e il filtro usa quelli.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { MainButton(title: busy ? L("Li provo tutti") : L("Trova i migliori"), icon: "wand.and.sparkles", busy: busy, action: run) }
            if let r = picks {
                Section { if r.isEmpty { Text(L("Nessuno ci riesce. Dai più litri o alza la frequenza.")).foregroundStyle(.secondary) }; ForEach(r) { q in NavigationLink { DriverDetail(driver: q.driver, sub: sub, pick: q) } label: { PickRow(pick: q, price: store.project.prices[q.driver.id]) } } } header: { Text(L("Consigliati, dal migliore")) } footer: { Text(L("Per ognuno ho provato casse diverse e calcolato quanto forte suona nel tuo punto d'ascolto. ") + Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) }
            }
        }
        .navigationTitle(L("Consigliami")).navigationBarTitleDisplayMode(.inline)
        .onAppear { guard !ready else { return }; ready = true; wish.sub = sub; if !sub { wish.litres = 15; wish.low = 50; wish.maxInch = 7; wish.amp = 80 } }
        .onChange(of: wish) { _, _ in picks = nil }
    }
    private func run() { busy = true; let w = wish, p = store.project, s = store.solution; DispatchQueue.global(qos: .userInitiated).async { let r = Chooser.pick(Drivers.all, w, prices: p.prices, gain: Chooser.roomGain(p, s)); DispatchQueue.main.async { busy = false; withAnimation { picks = r } } } }
}
struct PickRow: View {
    var pick: Pick, price: Double?
    var body: some View { VStack(alignment: .leading, spacing: 3) { HStack { Text(pick.driver.name).fontWeight(.medium).lineLimit(1); Spacer(); if let c = price { Text("\(num(c, 0)) €").foregroundStyle(.secondary) } }; Text(L("\(num(pick.driver.inches)) pollici, \(pick.box.kind.name.lowercased()) da \(num(pick.box.litres, 0)) l")).font(.subheadline).foregroundStyle(.secondary); Text(L("Scende a \(num(pick.f3, 0)) Hz, \(num(pick.db, 0)) dB dove ascolti")).font(.subheadline).foregroundStyle(.secondary) }.padding(.vertical, 2) }
}
struct DriverDetail: View {
    let driver: Driver, sub: Bool
    var pick: Pick?
    @Environment(Store.self) private var store
    @State private var done = false
    var body: some View {
        let d = driver
        PanelForm {
            if let q = pick, let w = d.woofer { Section { BuildCurve(woofer: w, box: q.box, graph: .risposta, top: sub ? 200 : 1000).frame(height: 150); LabeledContent((Lingua.italian ? "Cassa" : "Box"), value: L("\(q.box.kind.name), \(num(q.box.litres, 0)) litri")); LabeledContent(L("Scende fino a"), value: "\(num(q.f3, 0)) Hz"); if q.box.kind == .reflex { LabeledContent(L("Accordo"), value: "\(num(q.box.fb, 0)) Hz") }; LabeledContent(L("Livello dove ascolti"), value: "\(num(q.db, 0)) dB") } header: { Text(L("Nella tua stanza")) } }
            Section { if d.woofer != nil { Button(done ? L("In uso") : L("Usa questo altoparlante"), systemImage: done ? "checkmark" : "plus") { use() }.fontWeight(.semibold) } else { Text(L("Il produttore non pubblica tutti i parametri: non si può simulare.")).foregroundStyle(.secondary) } }
            Section(L("Prezzo")) {
                NumberRow(label: L("Quanto costa"), unit: "€", value: Binding(get: { store.project.prices[d.id] ?? 0 }, set: { v in store.edit("prezzo") { $0.prices[d.id] = v > 0 ? v : nil } }), zero: L("Da scrivere"))
                if let u = search { Link(destination: u) { Label(L("Cerca il prezzo"), systemImage: "cart") } }
                if let u = d.url.flatMap(URL.init(string:)) { Link(destination: u) { Label(L("Scheda del produttore"), systemImage: "doc.text") } }
            }
            Section { ForEach(rows, id: \.0) { r in LabeledContent(r.0, value: r.1) } } header: { Text(L("Dati")) } footer: { Text(Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .navigationTitle(d.model).navigationBarTitleDisplayMode(.inline)
    }
    private var search: URL? { var c = URLComponents(string: "https://www.google.com/search"); c?.queryItems = [URLQueryItem(name: "q", value: driver.name + L(" prezzo")), URLQueryItem(name: "tbm", value: "shop")]; return c?.url }
    private var rows: [(String, String)] {
        let d = driver, v: [(String, Double?, String, Int)] = [(L("Diametro"), d.mm > 0 ? d.inches : nil, "pollici", 1), (L("Impedenza"), d.ohm, "Ω", 0), ("Fs", d.fs, "Hz", 1), ("Qts", d.qts, "", 2), ("Vas", d.vas, "l", 1), ("Sd", d.sd, "cm²", 0), ("Xmax", d.xmax, "mm", 1), (L("Potenza AES"), d.pe, "W", 0), (L("Sensibilità"), d.sens, "dB", 1), (L("Arriva fino a"), d.hi, "Hz", 0), (L("Foro"), d.hole, "mm", 0), (L("Diametro esterno"), d.out, "mm", 0), (L("Profondità"), d.depth, "mm", 0), (L("Peso"), d.kg, "kg", 1)]
        return v.compactMap { r in r.1.map { (r.0, num($0, r.3) + (r.2.isEmpty ? "" : " " + r.2)) } }
    }
    private func use() { guard let w = driver.woofer else { return }; store.edit { p in let old = sub ? p.box : p.mainBox; var b = pick?.box ?? old; b.hole = driver.hole ?? 0; b.rim = driver.out ?? 0; b.depth = driver.depth ?? 0; b.back = old.back; b.joint = old.joint; b.wood = old.wood; b.braces = old.braces; b.reach = 0; b = pick == nil ? Build.auto(b, w, main: !sub) : Build.fit(b, w, main: !sub, litres: b.litres)
            if sub { p.woofer = w; p.box = b } else { p.mainWoofer = w; p.mainBox = b }; p.tidy() }; done = true }
}
struct DriverList: View {
    let sub: Bool
    @State private var query = ""
    @State private var brand: String?
    @State private var full = true
    var body: some View {
        let words = query.lowercased().split(separator: " "), r = Drivers.all.filter { d in (brand == nil || d.brand == brand) && (!full || d.woofer != nil) && (words.isEmpty || { let n = d.name.lowercased(); return words.allSatisfy { n.contains($0) } }()) }
        PanelForm {
            Section { Picker(L("Marca"), selection: $brand) { Text(L("Tutte")).tag(String?.none); ForEach(Drivers.brands, id: \.self) { Text($0).tag(String?.some($0)) } }; Toggle(L("Solo quelli che si possono simulare"), isOn: $full) }
            Section { ForEach(r) { d in NavigationLink { DriverDetail(driver: d, sub: sub) } label: { VStack(alignment: .leading, spacing: 2) { Text(d.name).lineLimit(1); Text(line(d)).font(.subheadline).foregroundStyle(.secondary) } } } } header: { Text(L("\(r.count) altoparlanti")) } footer: { Text(Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .searchable(text: $query, prompt: L("Marca o modello")).navigationTitle(L("Catalogo")).navigationBarTitleDisplayMode(.inline)
    }
    private func line(_ d: Driver) -> String { ([d.mm > 0 ? L("\(num(d.inches)) pollici") : nil, d.ohm.map { "\(num($0, 0)) Ω" }, d.fs.map { L("Fs \(num($0, 0)) Hz") }, d.sens.map { "\(num($0, 0)) dB" }] as [String?]).compactMap { $0 }.joined(separator: ", ") }
}
struct TweeterList: View {
    @Environment(Store.self) private var store
    @State private var query = ""
    var body: some View {
        let r = Drivers.all.filter { $0.kind == "tweeter" && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
        PanelForm { Section { ForEach(r) { d in Button { store.edit { $0.fit(tweeter: d) } } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(d.name).foregroundStyle(Color.primary); Text((["\(num(d.mm, 0)) mm", d.sens.map { "\(num($0, 0)) dB" }, d.lo.map { L("da \(num($0, 0)) Hz") }] as [String?]).compactMap { $0 }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Theme.soft) }; Spacer(); if store.project.tweeter == d.name { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) } }.contentShape(.rect) }.buttonStyle(.plain) } } footer: { Text(L("Sceglilo con una sensibilità uguale o un po' più alta del woofer. ") + Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) } }
            .searchable(text: $query, prompt: L("Marca o modello")).navigationTitle("Tweeter").navigationBarTitleDisplayMode(.inline)
    }
}

/// Le proposte già pronte per la tua stanza: un tocco e la cassa sopra cambia.
struct ProposalsPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let kind: Style = store.shop == .sub ? .sub : store.project.style ?? .scaffale, w = store.shopWoofer, b = store.shopBox
        PanelForm {
            Section {
                if store.designing { HStack(spacing: 10) { ProgressView(); Text(L("Provo \(Drivers.all.count) altoparlanti")) } }
                ForEach(Designer.distinct(store.designs), id: \.design.id) { q in let d = q.design
                    Button { withAnimation { store.take(d) } } label: {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(q.why).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ember)
                                Text(d.pick.driver.name).fontWeight(.semibold).foregroundStyle(Color.primary); Text("\(d.words)\(d.tweeter.map { L(", tweeter ") + $0.name } ?? "")").font(.subheadline).foregroundStyle(Theme.soft)
                                Text(L("Scende a \(num(d.pick.f3, 0)) Hz, \(num(d.pick.db, 0)) dB, \(num(d.pick.box.w, 0)) × \(num(d.pick.box.h, 0)) × \(num(d.pick.box.d, 0)) cm")).font(.subheadline).foregroundStyle(Theme.soft)
                            }
                            Spacer(); if d.pick.driver.name == w.name, d.pick.box.count == b.count { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) }
                        }.padding(.vertical, 3).contentShape(.rect)
                    }.buttonStyle(.plain)
                }
            } header: { Text(L("\(kind.name) per la tua stanza")) } footer: { Text(L("Ho provato ogni altoparlante del catalogo nella grandezza che hai scelto, per una stanza da \(num(store.project.room.volume, 0)) m³. Tante arrivano allo stesso volume perché a fermarle è l'aria nel tubo, non il cono. I prezzi non li conosco.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section { NavigationLink(L("Progetti pronti")) { TemplatesPage(sub: store.shop == .sub) }; NavigationLink(L("Scegli con i tuoi limiti")) { ChooserPanel(sub: store.shop == .sub) } }
        }.onAppear { if store.designs.first?.style != kind, !store.designing { store.design(kind, store.size(kind), apply: false) } }
    }
}
