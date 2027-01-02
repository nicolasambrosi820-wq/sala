import SceneKit
import SwiftUI

/// Il banco delle attività con le mani. Ogni passo è un gesto: trascina, gira, strofina, tieni, tocca, segui o regola.
final class HandView: StageView {
    enum Gesto { case porta(String, SCNVector3, Double), gira(String, SCNVector3, Double), strofina(String, [SCNVector3], Double, Double), tieni(String, Double), tocca([String]), segui(String, [SCNVector3]), regola(Double, Double) }
    var onStep: (Int) -> Void = { _ in }, onNote: (String?) -> Void = { _ in }
    private var mano: Mano?, step = 0, bits: [String: SCNNode] = [:], now: Gesto?, held = false, last: CGPoint?, angle: Double?, done = 0.0, rubbed: [Double] = [], left: Set<String> = [], slip = SCNVector3Zero, value = 0.0, ring: SCNNode?, clock: Timer?, framed = CGSize.zero, upright = false, settled = 0, home = SCNVector3Zero
    private static let big: Set<String> = ["piano", "aperta", "cavo", "braccio"]
    private func v(_ x: Double, _ y: Double, _ z: Double) -> SCNVector3 { SCNVector3(x, y, z) }
    func show(_ m: Mano) { guard m != mano else { return }; mano = m; build(m); shot(false) }
    func close() { clock?.invalidate(); clock = nil; Rumori.shared.hush() }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != framed { framed = bounds.size; shot(false) } }
    private func shot(_ animated: Bool) {
        guard bounds.height > 60, let m = mano else { return }; limits = 0.3...8; maxEl = 1.5
        let q: (Double, Double, Double, SIMD3<Double>) = switch m { case .testina: (0.5, 0.62, 0.22, SIMD3(0, 0.05, 0.02)); case .lavaggio: (0.1, 0.85, 0.29, SIMD3(0.06, 0.03, 0)); case .sospensione: (0.1, 0.9, 0.21, SIMD3(0, 0.08, 0)); case .cassa: (0.35, 0.72, 0.31, SIMD3(0, 0.08, 0)); case .apri: (0.1, 0.22, 0.36, SIMD3(0, 0.19, 0)); case .cavo: (0, 0.95, 0.22, SIMD3(0.02, 0.02, 0.01)); case .testine: (0.1, 0.5, 0.25, SIMD3(0.03, 0.05, 0)); case .livella: (0.15, 0.75, 0.25, SIMD3(0, 0.03, 0.01)); case .pannello: (0.1, 0.95, 0.3, SIMD3(0.04, 0.02, 0)); case .cantina: (0.15, 0.55, 0.3, SIMD3(0, 0.06, 0)) }
        var target = q.3, span = q.2
        if case .tocca(let keys) = now, !keys.isEmpty {
            let pts = keys.compactMap { bits[$0]?.worldPosition }
            if !pts.isEmpty {
                target = .zero
                for p in pts { target += SIMD3(Double(p.x), Double(p.y), Double(p.z)) }
                target /= Double(pts.count)
                var radius = 0.0
                for p in pts {
                    let dx = Double(p.x) - target.x
                    let dy = upright ? Double(p.y) - target.y : Double(p.z) - target.z
                    radius = max(radius, hypot(dx, dy))
                }
                span = min(span, max(0.115, radius + 0.06))
            }
        } else if case .regola = now { span *= 0.84 }
        go(az: q.0, el: q.1, dist: fit(span), target: target, animated: animated)
    }
    // MARK: Pezzi
    @discardableResult private func add(_ key: String, _ piece: String, _ at: SCNVector3, _ turn: SCNVector3 = SCNVector3Zero, hidden: Bool = false) -> SCNNode {
        let g = SCNNode(), n = piece; if let q = Cotta.piece(n.hasPrefix("sc_") ? n : "sc_l_" + n) { let k = HandView.big.contains(n) ? 0.2 : 0.1; q.scale = SCNVector3(k, k, k); g.addChildNode(q) }; g.position = at; g.eulerAngles = turn; g.opacity = hidden ? 0 : 1; world.addChildNode(g); bits[key] = g; return g
    }
    @discardableResult private func add(_ key: String, _ at: SCNVector3, _ turn: SCNVector3 = SCNVector3Zero, hidden: Bool = false) -> SCNNode { add(key, key, at, turn, hidden: hidden) }
    private func put(_ key: String, _ g: SCNGeometry, _ at: SCNVector3, hidden: Bool = false) { let n = SCNNode(geometry: g); n.position = at; n.opacity = hidden ? 0 : 1; n.castsShadow = false; world.addChildNode(n); bits[key] = n }
    /// Sporco o acqua: una macchia trasparente sopra le cose, che se ne va strofinando.
    private func stain(_ hex: UInt32, _ amount: Double, round: Bool, hole: Double = 0) -> SCNMaterial {
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; let i = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512), format: fmt).image { c in
            var r = Foley.Noise(s: 11); let col = UIColor(hex: hex); if round { UIBezierPath(ovalIn: CGRect(x: 2, y: 2, width: 508, height: 508)).addClip() }; col.withAlphaComponent(amount * 0.45).setFill(); c.fill(CGRect(x: 0, y: 0, width: 512, height: 512))
            for _ in 0..<900 { let x = 256 + r.next() * 256, y = 256 + r.next() * 256, d = 1 + abs(r.next()) * 9; col.withAlphaComponent(amount * 0.35 * abs(r.next())).setFill(); c.cgContext.fillEllipse(in: CGRect(x: x, y: y, width: d, height: d * 0.8)) }
            if hole > 0 { c.cgContext.setBlendMode(.clear); let h = 512 * hole; c.cgContext.fillEllipse(in: CGRect(x: 256 - h / 2, y: 256 - h / 2, width: h, height: h)) }
        }
        let m = SCNMaterial(); m.diffuse.contents = i; m.lightingModel = .physicallyBased; m.roughness.contents = 0.9; m.blendMode = .alpha; m.writesToDepthBuffer = false; m.isDoubleSided = true; return m
    }
    private func sheet(_ key: String, _ w: Double, _ d: Double, _ at: SCNVector3, _ m: SCNMaterial, flat: Bool = true, hidden: Bool = false) { let p = SCNPlane(width: w, height: d); p.materials = [m]; put(key, p, at, hidden: hidden); if flat { bits[key]?.eulerAngles.x = -.pi / 2 }; bits[key]?.renderingOrder = 5 }
    private func fade(_ k: String, _ o: Double, _ t: Double = 0.4) { bits[k]?.runAction(.fadeOpacity(to: o, duration: t)) }
    private func slide(_ k: String, _ to: SCNVector3, _ t: Double = 0.4) { let a = SCNAction.move(to: to, duration: t); a.timingMode = .easeInEaseOut; bits[k]?.runAction(a) }
    // La mappa è locale al piano. Si ridisegna solo quando si entra in una cella nuova.
    private var strokes = Set<Int>()
    private func clean(_ point: SCNVector3) {
        let key: String
        switch (mano, step) {
        case (.lavaggio, 2): key = "sporco"
        case (.lavaggio, 4): key = "acqua"
        case (.cantina, 0): key = "polvere"
        case (.cantina, 3): key = "dentro"
        default: return
        }
        guard let node = bits[key], let plane = node.geometry as? SCNPlane,
              let mat = plane.firstMaterial, let old = mat.diffuse.contents as? UIImage else { return }
        let local = node.convertPosition(point, from: world)
        let x = 0.5 + CGFloat(local.x) / plane.width
        let y = 0.5 - CGFloat(local.y) / plane.height
        guard x >= 0, x <= 1, y >= 0, y <= 1,
              strokes.insert(Int(x * 32) + 33 * Int(y * 32)).inserted else { return }
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let rect = CGRect(x: 0, y: 0, width: 256, height: 256)
        mat.diffuse.contents = UIGraphicsImageRenderer(size: rect.size, format: fmt).image { ctx in
            old.draw(in: rect)
            ctx.cgContext.setBlendMode(.clear)
            ctx.cgContext.fillEllipse(in: CGRect(x: x * 256 - 42, y: y * 256 - 42, width: 84, height: 84))
        }
    }
    private func bolts(_ points: [SCNVector3], vertical: Bool) {
        var keys: [String] = []
        for (i, point) in points.enumerated() {
            let key = "bolt" + String(step) + "-" + String(i)
            let n = BenchDetail.screw()
            n.position = point
            if vertical { n.eulerAngles.x = .pi / 2 }
            bits[key] = n
            world.addChildNode(n)
            keys.append(key)
        }
        now = .tocca(keys)
    }
    private func boards() {
        let wood = Gloss.studio.skin(0xC59A70, 0.62)
        wood.diffuse.contents = BenchDetail.oak
        wood.diffuse.mipFilter = .linear
        wood.diffuse.maxAnisotropy = 8
        let sizes: [(Double,Double,Double,Double,Double,Double)] = [
            (0.198,0.016,0.316,0,0.008,0),
            (0.016,0.184,0.316,-0.091,0.108,0),
            (0.016,0.184,0.316,0.091,0.108,0),
            (0.166,0.184,0.016,0,0.108,-0.15),
            (0.166,0.184,0.016,0,0.108,0.15)]
        for (i,b) in sizes.enumerated() {
            let node = SCNNode.box(b.0,b.1,b.2,0.0012,wood,b.3,b.4,b.5)
            node.opacity = i == 0 ? 1 : 0
            bits["board" + String(i)] = node
            world.addChildNode(node)
        }
    }

    private func offerBoard() {
        let key = "board" + String(step)
        guard let n = bits[key] else { return }
        let target = n.position
        n.position.x = step % 2 == 1 ? -0.21 : 0.21
        n.position.z = 0
        fade(key, 1, 0.22)
        now = .porta(key, target, 0.041)
    }

    private func copper(_ u: Double) {
        let frame = Int(min(1, max(0, u)) * 30)
        guard frame != lastTwist else { return }
        lastTwist = frame
        let bundle = BenchDetail.copper(Double(frame) / 30)
        for side in ["r","n"] {
            guard let holder = bits["rame_" + side] else { continue }
            holder.childNodes.forEach { $0.removeFromParentNode() }
            holder.addChildNode(bundle.clone())
        }
    }
    private var lastTwist = -1

    private func leads(_ driver: SCNVector3) {
        for j in [-1,1] {
            let key = "lead" + String(j)
            bits[key]?.removeFromParentNode()
            let x = Double(j) * 0.022
            let a = SIMD3<Double>(x,0.06,0.045)
            let b = SIMD3<Double>(Double(driver.x) + x,Double(driver.y) - 0.02,Double(driver.z) - 0.048)
            let wire = BenchDetail.lead(a,b,red:j == 1)
            world.addChildNode(wire)
            bits[key] = wire
        }
    }
    private func bead(_ a: SCNVector3, _ b: SCNVector3) {
        let x = SIMD3(Double(a.x),Double(a.y),Double(a.z))
        let y = SIMD3(Double(b.x),Double(b.y),Double(b.z))
        let path = [x, (x + y) * 0.5, y]
        let n = SCNNode(Mesh.tube(path, 0.002, Gloss.studio.skin(0xF3E2C3, 0.16), sides: 8))
        n.position.y = 0.001
        world.addChildNode(n)
        bits["bead" + String(Int(done))] = n
    }
    private func build(_ m: Mano) {
        world.childNodes.forEach { $0.removeFromParentNode() }; bits = [:]; step = 0; upright = m == .apri; Gloss.current = .studio
        scene?.rootNode.childNode(withName: "terra", recursively: false)?.position.y = -0.037; add("piano", v(0, 0, 0)); let s = Gloss.studio
        switch m {
        case .testina: add("braccio", v(0.02, 0.095, -0.17)); add("testina", v(0.14, 0.062, 0.1)); add("vite0", "vitina", v(-0.0125, 0.125, 0.128), hidden: true); add("vite1", "vitina", v(0.0125, 0.125, 0.128), hidden: true); add("contrappeso", v(-0.14, 0.026, -0.05)); add("bilancina", v(-0.15, 0, 0.1)); grams(0)
        case .lavaggio:
            add("lavadischi", v(-0.05, 0, 0)); let g = SCNNode(); let black = s.skin(0x0C0C0E, 0.3); s.grooves(black, cd: false); g.addChildNode(SCNNode(geometry: Mesh.lathe([(0.0036, 0), (0.15, 0), (0.151, 0.001), (0.15, 0.002), (0.0036, 0.002)], black, sides: 120))); g.addChildNode(SCNNode(geometry: Mesh.lathe([(0.0036, 0.0021), (0.05, 0.0021), (0.05, 0.0024), (0.0036, 0.0024)], s.skin(0xC9452F, 0.7), sides: 72)))
            for (k, c, a) in [("sporco", UInt32(0xB9A98A), 0.9), ("acqua", 0xBFE0F5, 0.8)] { let p = SCNPlane(width: 0.298, height: 0.298); p.materials = [stain(c, a, round: true, hole: 0.36)]; if k == "acqua" { p.materials[0].roughness.contents = 0.05 }; let n = SCNNode(geometry: p); n.eulerAngles.x = -.pi / 2; n.position.y = k == "acqua" ? 0.0034 : 0.0028; n.opacity = k == "acqua" ? 0 : 1; n.castsShadow = false; g.addChildNode(n); bits[k] = n }
            g.position = v(0.3, 0.004, 0.02); world.addChildNode(g); bits["disco"] = g; add("flacone", v(0.25, 0, -0.14)); add("setole", v(0.22, 0.02, 0.12), hidden: true); add("panno", v(0.22, 0.02, 0.12), hidden: true)
        case .sospensione:
            add("woofer", v(0, 0.1, 0)); add("cono", v(0, 0.1, 0)); add("schiuma", v(0.27, 0, 0.05)); add("fioc", v(0.2, 0.02, 0.1)); add("colla", v(0.23, 0, -0.12))
            for i in 0..<8 {
                for residue in [false,true] {
                    let part = BenchDetail.foam(i, residue: residue)
                    bits[(residue ? "residue" : "foam") + String(i)] = part
                    world.addChildNode(part)
                }
            }
        case .cassa:
            add("foglio", v(0, 0, 0)); add("foglio2", v(0, 0, 0)); let p = SCNPlane(width: 0.002, height: 0.25), k = SCNMaterial(); k.diffuse.contents = UIColor(hex: 0x2A2A2A); p.materials = [k]; put("riga", p, v(0, 0.0163, 0)); bits["riga"]?.eulerAngles.x = -.pi / 2; add("sega", v(0, 0.016, 0.2))
            add("mobile", v(0, 0, 0), hidden: true); add("frontale", v(0.27, 0, 0), hidden: true); add("colla", v(0.2, 0, 0.1), hidden: true); add("morsetto", v(0, 0.25, 0), hidden: true); add("altoparlante", v(0.25, 0.065, 0.08), hidden: true); add("tweeter", v(0.25, 0.03, -0.1), hidden: true)
        case .apri: add("aperta", v(0, 0, 0)); let padding = add("lana", v(0, 0.155, -0.048))
            // Keep the filling in the rear compartment, clear of the woofer basket.
            if let mesh = padding.childNodes.first {
                let lining = SCNNode()
                mesh.removeFromParentNode()
                lining.addChildNode(mesh)
                lining.eulerAngles = v(1.35, 0, 0)
                padding.addChildNode(lining)
                let (lo, hi) = padding.boundingBox
                let size = SIMD3<Float>(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
                if size.x > 0, size.y > 0, size.z > 0 {
                    padding.simdScale = SIMD3<Float>(0.208, 0.17, 0.052) / size
                    lining.position = SCNVector3(-(hi.x + lo.x)/2, -(hi.y + lo.y)/2, -(hi.z + lo.z)/2)
                }
            }
            add("filtro", v(0, 0.03, -0.03), v(0.6, 0, 0)); add("basso", v(0, 0.13, 0.096), v(.pi / 2, 0, 0)); add("tromba", v(0, 0.315, 0.096), v(.pi / 2, 0, 0))
        case .cavo:
            add("cavo", v(0, 0, 0)); add("fili", v(0, 0, 0), hidden: true); add("guaina", v(-0.1, 0.03, 0)); add("spella", v(-0.06, 0.05, 0.04), v(0, 0.3, 0))
            for (k, z) in [("r", -0.062), ("n", 0.062)] { add("rame_" + k, "rame", v(0.1, 0.026, z), hidden: true); add("tre_" + k, "rame2", v(0.1, 0.026, z), hidden: true); add("pelle_" + k, v(0.1, 0.026, z), hidden: true); add("ban_" + k, "banana", v(0.02 + (k == "r" ? 0 : 0.05), 0.016, k == "r" ? -0.14 : 0.14), hidden: true); add("vite_" + k, "vite", v(0.135, 0.07, z), hidden: true) }
        case .testine:
            add("testine", v(-0.03, 0, 0)); add("rullino", v(0.132, 0.014, 0.065)); add("alcol", v(0.25, 0, 0.04)); add("fioc", v(0.1, 0.02, 0.15), v(0, 0.5, 0))
            for (i, x) in [-0.115, -0.03, 0.055].enumerated() { sheet("s\(i)", 0.04, 0.05, v(x, 0.055, 0.0425), stain(0x6B3A18, 1, round: true), flat: false) }; put("s3", Mesh.lathe([(0.0079, 0.03), (0.0079, 0.11)], stain(0x6B3A18, 1, round: false), sides: 40), v(0.132, 0, 0.018)); put("s4", Mesh.lathe([(0.0284, 0.018), (0.0284, 0.08)], stain(0xA9805A, 0.9, round: false), sides: 60), v(0.132, 0, 0.065))
        case .livella:
            let b = SCNNode(); b.position = v(0, 0.034, -0.01); world.addChildNode(b); bits["base"] = b; if let q = Cotta.piece("sc_g_giradischi") { q.scale = SCNVector3(0.1, 0.1, 0.1); b.addChildNode(q) }; for (k, x, z) in [("p0", -0.15, 0.1), ("p1", 0.15, 0.1), ("p2", 0.15, -0.12)] { add(k, "piedino", v(x, -0.02, z)) }
            let g = add("bolla", v(0.24, 0.0, 0.12)); let d = SCNMaterial(); d.diffuse.contents = UIColor(hex: 0xF4FFD8); d.transparency = 0.85; d.roughness.contents = 0.05; d.lightingModel = .physicallyBased; let q = SCNNode(geometry: Mesh.lathe([(0.0075, 0), (0.006, 0.0025), (0.0001, 0.003)], d, sides: 40)); q.position = v(0.015, 0.0162, -0.013); g.addChildNode(q); bits["aria"] = q
        case .pannello:
            add("telaio", v(-0.03, 0, 0)); add("fibra", v(0.3, 0.0, 0), hidden: true); add("tela", v(0.33, 0.0, 0), hidden: true); add("rivestito", v(-0.03, 0, 0), hidden: true); add("graffatrice", v(0.2, 0.06, 0.1), hidden: true)
            for (i, c) in [(-0.14, -0.171), (0.08, -0.171), (-0.14, 0.171), (0.08, 0.171)].enumerated() { add("v\(i)", "vite", v(c.0, 0.075, c.1)) }; for (i, c) in [(-0.14, -0.1), (-0.14, 0.1), (0.08, -0.1), (0.08, 0.1), (-0.03, -0.171), (-0.03, 0.171)].enumerated() { add("g\(i)", "graffetta", v(c.0, 0.064, c.1), hidden: true) }
        case .cantina:
            add("vecchio", v(0, 0, 0)); let c = add("coperchio", v(0, 0, 0)); add("volume", "manopolona", v(0.162, 0.108, 0.161)); add("rotta", "lampadina_ko", v(-0.03, 0.118, 0.13)); add("lampada", "lampadina", v(0.24, 0.02, 0.12), hidden: true); add("panno", v(0.2, 0.15, 0.1)); add("pennello", v(0.15, 0.12, 0.1), hidden: true); add("spray", v(0.25, 0.0, 0.1), hidden: true)
            sheet("polvere", 0.44, 0.3, v(0, 0, 0), stain(0xB5AC9C, 1, round: false)); if let p = bits["polvere"] { p.removeFromParentNode(); p.position = v(0, 0.1428, 0); c.addChildNode(p) }; sheet("dentro", 0.4, 0.27, v(0, 0.045, 0), stain(0xA89F90, 0.9, round: false)); let l = SCNMaterial(); l.lightingModel = .constant; l.diffuse.contents = UIColor(hex: 0x9CFFB0); l.blendMode = .add; let p = SCNPlane(width: 0.25, height: 0.048); p.materials = [l]; put("scala", p, v(-0.03, 0.11, 0.1608), hidden: true); let b = SCNSphere(radius: 0.012); let inv = SCNMaterial(); inv.transparency = 0.001; b.materials = [inv]; put("tasto", b, v(-0.145, 0.042, 0.17))
        }
        aimSun(SIMD3(0, 0.05, 0), 0.42); isPlaying = true; rendersContinuously = true; stage(); if CommandLine.arguments.contains("auto") { clock = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in DispatchQueue.main.async { self?.force() } } }
    }
    private func grams(_ g: Double) {
        let i = UIGraphicsImageRenderer(size: CGSize(width: 232, height: 188)).image { c in UIColor(hex: 0x0A1410).setFill(); c.fill(CGRect(x: 0, y: 0, width: 232, height: 188)); (num(g, 2) as NSString).draw(at: CGPoint(x: 28, y: 50), withAttributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 78, weight: .semibold), .foregroundColor: UIColor(hex: 0x7CF0C0)]) }
        if let m = bits["grammi"]?.geometry?.firstMaterial { m.diffuse.contents = i; return }; let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = i; sheet("grammi", 0.056, 0.045, v(-0.171, 0.0142, 0.0965), m)
    }
    // MARK: Passi
    private func stage() {
        guard let m = mano else { return }; strokes.removeAll(keepingCapacity: true); held = false; last = nil; done = 0; rubbed = []; left = []; angle = nil; value = 0; settled = 0; let rim = (0...24).map { i in let a = Double(i) / 24 * 2 * .pi; return v(0.128 * sin(a), 0.11, 0.128 * cos(a)) }
        let zones = (0..<10).map { i in
            let a = Double(i) * Double.pi / 5
            return v(-0.05 + 0.10 * sin(a), 0.056, 0.10 * cos(a))
        }
        switch (m, step) {
        case (.testina, 0): now = .porta("testina", v(0, 0.0905, 0.128), 0.04)
        case (.testina, 1): ["vite0", "vite1"].forEach { fade($0, 1) }; now = .tocca(["vite0", "vite1"])
        case (.testina, 2): now = .porta("contrappeso", v(0.02, 0.095, -0.205), 0.05)
        case (.testina, 3): if let a = bits["braccio"] { for k in ["contrappeso", "testina", "vite0", "vite1"] { if let n = bits[k] { let p = a.convertPosition(n.position, from: world); n.removeFromParentNode(); n.position = p; a.addChildNode(n) } } }; now = .regola(0.62, 0.02); tuned()
        case (.lavaggio, 0): now = .porta("disco", v(-0.05, 0.052, 0), 0.07)
        case (.lavaggio, 1): slide("flacone", v(0.1, 0.1, 0.05)); now = .tieni("flacone", 1.6)
        case (.lavaggio, 2): slide("flacone", v(0.25, 0, -0.14)); fade("setole", 1); now = .strofina("setole", zones, 0.065, 0.125)
        case (.lavaggio, 3): fade("setole", 0); slide("flacone", v(0.1, 0.1, 0.05)); now = .tieni("flacone", 1.6)
        case (.lavaggio, 4): slide("flacone", v(0.25, 0, -0.14)); fade("panno", 1); now = .strofina("panno", zones, 0.065, 0.125)
        case (.sospensione, 0): now = .strofina("fioc", stride(from: 0, to: 24, by: 3).map { rim[$0] }, 0.05, 0.07)
        case (.sospensione, 1): now = .strofina("fioc", stride(from: 0, to: 24, by: 3).map { rim[$0] }, 0.05, 0.07)
        case (.sospensione, 2): slide("fioc", v(-0.24, 0.01, 0.1)); now = .segui("colla", rim)
        case (.sospensione, 3): slide("colla", v(0.23, 0, -0.12)); now = .porta("schiuma", v(0, 0.1, 0), 0.05)
        case (.sospensione, 4): now = .tieni("schiuma", 2.2)
        case (.sospensione, 5): now = .tocca(["cono"])
        case (.cassa, 0): now = .segui("sega", (0...10).map { v(0, 0.016, 0.15 - Double($0) * 0.03) })
        case (.cassa, 1):
            ["foglio","foglio2","sega","riga"].forEach { fade($0,0) }
            boards()
            offerBoard()
        case (.cassa, 2), (.cassa, 3), (.cassa, 4): offerBoard()
        case (.cassa, 5): fade("colla", 1); now = .segui("colla", [v(0.09, 0.2, 0.15), v(0.09, 0.2, 0), v(0.09, 0.2, -0.15), v(0, 0.2, -0.15), v(-0.09, 0.2, -0.15), v(-0.09, 0.2, 0), v(-0.09, 0.2, 0.15), v(0, 0.2, 0.15), v(0.09, 0.2, 0.15)])
        case (.cassa, 6): fade("colla", 0); fade("frontale", 1); now = .porta("frontale", v(0, 0.2, 0), 0.06)
        case (.cassa, 7): fade("morsetto", 1); now = .gira("morsetto", SCNVector3Zero, 3)
        case (.cassa, 8): fade("morsetto", 0); fade("altoparlante", 1); fade("tweeter", 1); now = .porta("altoparlante", v(0, 0.216, 0.055), 0.05)
        case (.cassa, 9): now = .porta("tweeter", v(0, 0.216, -0.085), 0.05)
        case (.cassa, 10):
            bolts([v(-0.054,0.244,0.109),v(0.054,0.244,0.109),v(-0.054,0.244,0.001),v(0.054,0.244,0.001),
                   v(-0.029,0.244,-0.114),v(0.029,0.244,-0.114),v(-0.029,0.244,-0.056),v(0.029,0.244,-0.056)], vertical: false)
        case (.apri, 0): bolts([v(-0.066,0.064,0.104),v(0.066,0.064,0.104),v(-0.066,0.196,0.104),v(0.066,0.196,0.104)], vertical: true)
        case (.apri, 1): leads(v(0,0.13,0.096)); now = .porta("basso", v(0.26, 0.12, 0.13), 0.09)
        case (.apri, 2): now = .porta("tromba", v(-0.28, 0.25, 0.13), 0.09)
        case (.apri, 3): now = .porta("lana", v(-0.27, 0.09, 0.12), 0.09)
        case (.apri, 4): if let f = bits["filtro"] { f.runAction(.group([.move(to: v(0, 0.05, 0.14), duration: 0.5), .rotateTo(x: 0.75, y: 0, z: 0, duration: 0.5)])); for (k, x, z) in [("bobina", -0.06, -0.028), ("condensatore", 0.052, -0.034), ("resistenza", -0.008, -0.005), ("morsetti", 0.052, 0.051)] { let s = SCNSphere(radius: 0.02), t = SCNMaterial(); t.transparency = 0.001; s.materials = [t]; let n = SCNNode(geometry: s); n.position = v(x, 0.02, z); f.addChildNode(n); bits[k] = n } }; now = .tocca(["bobina", "condensatore", "resistenza", "morsetti"])
        case (.cavo, 0): now = .gira("spella", v(0, 0, 0), 2)
        case (.cavo, 1): fade("spella", 0); now = .porta("guaina", v(0.17, 0.03, 0.13), 0.09)
        case (.cavo, 2): lastTwist = -1; copper(0); ["fili", "rame_r", "rame_n", "pelle_r", "pelle_n"].forEach { fade($0, 1) }; now = .porta("pelle_r", v(0.22, 0.012, -0.12), 0.06)
        case (.cavo, 3): now = .porta("pelle_n", v(0.24, 0.012, 0.06), 0.06)
        case (.cavo, 4): now = .gira("rame_r", v(1, 0, 0), 3)
        case (.cavo, 5): copper(1); ["r", "n"].forEach {  fade("ban_" + $0, 1) }; now = .porta("ban_r", v(0.1, 0.026, -0.062), 0.05)
        case (.cavo, 6): now = .porta("ban_n", v(0.1, 0.026, 0.062), 0.05)
        case (.cavo, 7): ["vite_r", "vite_n"].forEach { fade($0, 1) }; now = .tocca(["vite_r", "vite_n"])
        case (.testine, 0): now = .porta("fioc", v(0.25, 0.12, 0.04), 0.06)
        case (.testine, 1): now = .strofina("fioc", [v(-0.115, 0.06, 0.05), v(-0.03, 0.06, 0.05), v(0.055, 0.06, 0.05)], 0.06, 0.28)
        case (.testine, 2): now = .strofina("fioc", [v(0.132, 0.09, 0.03), v(0.132, 0.06, 0.1)], 0.06, 0.28)
        case (.livella, 0): now = .porta("bolla", v(-0.045, 0.048, -0.01), 0.05)
        case (.livella, 1): now = .regola(0.55, 0.03); tuned()
        case (.livella, 2): now = .regola(0.45, 0.03); tuned()
        case (.pannello, 0): now = .tocca((0..<4).map { "v\($0)" })
        case (.pannello, 1): fade("fibra", 1); now = .porta("fibra", v(-0.03, 0.012, 0), 0.07)
        case (.pannello, 2): bits["tela"]?.scale = v(0.82,1,0.91); fade("tela", 1); now = .porta("tela", v(-0.03, 0.056, 0), 0.07)
        case (.pannello, 3): fade("graffatrice", 1); now = .tocca((0..<6).map { "g\($0)" })
        case (.pannello, _): now = nil; (["telaio", "fibra", "tela", "graffatrice"] + (0..<4).map { "v\($0)" } + (0..<6).map { "g\($0)" }).forEach { fade($0, 0) }; fade("rivestito", 1)
        case (.cantina, 0): now = .strofina("panno", [v(-0.13, 0.15, 0), v(0, 0.15, 0), v(0.13, 0.15, 0)], 0.13, 0.5)
        case (.cantina, 1):
            fade("panno", 0)
            bolts([v(-0.194,0.144,-0.122), v(0.194,0.144,-0.122), v(-0.194,0.144,0.122), v(0.194,0.144,0.122)], vertical: false)
        case (.cantina, 2): now = .porta("coperchio", v(0, 0.02, -0.3), 0.12)
        case (.cantina, 3): fade("coperchio", 0); fade("pennello", 1); now = .strofina("pennello", [v(-0.1, 0.05, 0.03), v(0.04, 0.05, 0.03)], 0.13, 0.55)
        case (.cantina, 4): fade("pennello", 0); fade("spray", 1); slide("spray", v(0.162, 0.05, 0.02)); now = .tieni("spray", 1.5)
        case (.cantina, 5): slide("spray", v(0.27, 0, -0.1)); now = .gira("volume", v(0, 0, 1), 2)
        case (.cantina, 6): fade("rotta", 0); fade("lampada", 1); now = .porta("lampada", v(-0.03, 0.118, 0.13), 0.06)
        case (.cantina, 7): now = .tocca(["tasto"])
        default: now = nil
        }
        mark()
        if step > 0 { shot(true) }
        if step >= m.steps.count - 1 { Rumori.shared.hush() }
    }
    private func mark() {
        ring?.removeFromParentNode(); ring = nil; var at: SCNVector3?, r = 0.022
        switch now { case .porta(_, let g, _): at = g; r = 0.03; case .strofina(_, let l, _, let need): at = l.indices.first { (rubbed.indices.contains($0) ? rubbed[$0] : 0) < need }.map { l[$0] }; case .segui(_, let l): at = l[min(l.count - 1, Int(done) )]; case .tocca(let l): at = l.first { !left.contains($0) }.flatMap { bits[$0]?.worldPosition }; default: break }
        guard let p = at else { return }; let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); c.readsFromDepthBuffer = false; let g = SCNNode(geometry: Mesh.tube(Mesh.outline(r * 2, r * 2, r), 0.0014, c, sides: 8)); g.position = SCNVector3(p.x, p.y + 0.004, p.z); if upright { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.renderingOrder = 20; g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))); world.addChildNode(g); ring = g
    }
    private func next() {
        guard let m = mano, step < m.steps.count - 1 else { return }; now = nil; held = false; if !CommandLine.arguments.contains("auto") { clock?.invalidate(); clock = nil }; Rumori.shared.loop("fruscio", 0); onNote(nil); UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); step += 1; onStep(step); stage()
    }
    private func later(_ t: Double, _ f: @escaping (HandView) -> Void) { let s = step; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in if let self, self.step == s, self.window != nil { f(self) } } }
    /// Quello che si vede mentre il passo va avanti, da 0 a 1.
    private func progress(_ u: Double) {
        switch (mano, step) {
        case (.lavaggio, 1): bits["acqua"]?.opacity = u; case (.lavaggio, 2): if u >= 0.999 { fade("sporco", 0) }; case (.lavaggio, 4): if u >= 0.999 { fade("acqua", 0) }
        case (.sospensione, 0), (.sospensione, 1):
            if u >= 0.999 {
                for j in 0..<8 { fade((step == 0 ? "foam" : "residue") + String(j),0,0.12) }
            }
        case (.sospensione, 5):
            bits["schiuma"]?.scale.y = Float(1 - 0.09 * u)
        case (.cassa, 0): if u >= 1 { for i in 0...10 { fade("cut" + String(i),0) }; slide("foglio", v(-0.03, 0, 0)); slide("foglio2", v(0.03, 0, 0)); fade("riga", 0) }
        case (.cantina, 0): if u >= 0.999 { fade("polvere", 0) }; case (.cantina, 3): if u >= 0.999 { fade("dentro", 0) }
        default: break
        }
    }
    private func tuned() {
        guard case .regola(let goal, let near) = now else { return }; let e = value - goal
        if mano == .testina { let g = max(0, 1.8 + e * 5); grams(g); bits["braccio"]?.eulerAngles.x = Float(max(-0.05, min(0.05, e * 0.12))); bits["contrappeso"]?.eulerAngles.z = Float(value * 12); bits["contrappeso"]?.position.z = Float(-0.035 + e * 0.044) }
        if mano == .livella {
            let k = step == 1
            SCNTransaction.begin()
            SCNTransaction.disableActions = false
            SCNTransaction.animationDuration = 0.26
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(controlPoints: 0.18, 0.95, 0.48, 1.22)
            defer { SCNTransaction.commit() }
            bits[k ? "p0" : "p1"]?.position.y = Float(-0.02 + e * 0.008)
             if k { bits["aria"]?.position.x = Float(max(-0.018, min(0.018, e * 0.03))); bits["base"]?.eulerAngles.z = Float(-e * 0.05) } else { bits["aria"]?.position.z = Float(max(-0.018, min(0.018, e * 0.03))); bits["base"]?.eulerAngles.x = Float(e * 0.05) }; bits[k ? "p0" : "p1"]?.eulerAngles.y = Float(value * 14) }
        settled += 1; guard abs(e) < near else { return }; let mine = settled; later(0.8) { if $0.settled == mine { Rumori.shared.click(); $0.next() } }
    }
    private func land(_ k: String, _ g: SCNVector3) {
        guard let n = bits[k] else { return }; now = nil; held = false; ring?.removeFromParentNode(); ring = nil; var l: [SCNAction] = []; if mano == .testine { l.append(.moveBy(x: 0, y: -0.02, z: 0, duration: 0.2)) }
        let place = SCNAction.move(to: g, duration: 0.25)
        place.timingMode = .easeInEaseOut
        if k == "tela" || k == "fibra" {
            let from = k == "tela" ? v(0.82,1,0.91) : v(1,1.12,1)
            n.scale = from
            l.append(.customAction(duration: 0.18) { node, time in
                let t = min(Float(1), Float(time) / 0.18)
                node.scale = SCNVector3(from.x + (1 - from.x) * t, from.y + (1 - from.y) * t, from.z + (1 - from.z) * t)
            })
        }
        n.runAction(.sequence([place] + l)); later(0.46) { view in
            if k == "basso" { view.leads(g) }
            if k == "fioc" {
                let drop = SCNSphere(radius: 0.004)
                let glass = Gloss.studio.skin(0xB9DBE1,0.06)
                glass.transparency = 0.58
                drop.materials = [glass]
                let wet = SCNNode(geometry:drop)
                n.addChildNode(wet)
                wet.runAction(.sequence([.fadeOut(duration: 2),.removeFromParentNode()]))
            }
            Rumori.shared.click()
            view.next()
        }
    }
    private func hit(_ k: String) {
        guard case .tocca(let all) = now, all.contains(k), left.insert(k).inserted, let n = bits[k] else { return }; UIImpactFeedbackGenerator(style: .medium).impactOccurred(); var wait = 0.5
        if k.hasPrefix("bolt") && mano != .cassa {
            let vertical = mano == .apri
            let twist = SCNAction.rotateBy(x: 0, y: vertical ? 0 : 10, z: vertical ? 10 : 0, duration: 0.55)
            n.runAction(.sequence([.group([twist, .moveBy(x: 0, y: vertical ? 0 : 0.024, z: vertical ? 0.024 : 0, duration: 0.55)]), .fadeOut(duration: 0.16)]))
            Rumori.shared.click()
            if left.count == all.count { ring?.removeFromParentNode(); later(0.72) { $0.next() } } else { mark() }
            return
        }
        switch mano {
        case .sospensione: n.runAction(.sequence([.repeat(.sequence([.moveBy(x: 0, y: 0.006, z: 0, duration: 0.08), .moveBy(x: 0, y: -0.012, z: 0, duration: 0.16), .moveBy(x: 0, y: 0.006, z: 0, duration: 0.08)]), count: 4)])); Rumori.shared.thump(); wait = 1.3
        case .apri: onNote(k == "bobina" ? L("Bobina: lascia passare solo i bassi.") : k == "condensatore" ? L("Condensatore: ferma i bassi prima della tromba.") : k == "resistenza" ? L("Resistenza: abbassa la tromba, che suona più forte.") : L("Morsetti: qui arrivano i fili dalle prese dietro.")); wait = 2.6
        case .cantina: fade("scala", 0.55, 0.9); let g = SCNLight(); g.type = .omni; g.color = UIColor(hex: 0xFFC27A); g.intensity = 0; g.attenuationEndDistance = 0.4; let o = SCNNode(); o.light = g; o.position = v(-0.03, 0.13, 0.12); world.addChildNode(o); o.runAction(.customAction(duration: 1.1) { n, t in n.light?.intensity = 120 * min(1, t / 1.1) }); Rumori.shared.snap(); wait = 1.2
        case .pannello where step == 3: let p = n.position; n.runAction(.sequence([.wait(duration: 0.12), .fadeIn(duration: 0.03)])); bits["graffatrice"]?.runAction(.sequence([.move(to: SCNVector3(p.x, p.y + 0.012, p.z - 0.02), duration: 0.12), .moveBy(x: 0, y: 0.04, z: 0, duration: 0.15)])); n.runAction(.sequence([.wait(duration: 0.12), .moveBy(x: 0, y: -0.003, z: 0, duration: 0.06)])); Rumori.shared.snap()
        default: let down = mano == .testina ? -0.027 : mano == .cavo ? -0.030 : mano == .cassa ? -0.023 : -0.019; n.runAction(.group([.rotateBy(x: 0, y: -12, z: 0, duration: 0.7), .moveBy(x: 0, y: CGFloat(down), z: 0, duration: 0.7)])); Rumori.shared.click(); wait = 0.8
        }
        if left.count == all.count { ring?.removeFromParentNode(); ring = nil; later(wait) { $0.next() } } else { mark() }
    }
    private func spray() { guard let n = bits["flacone"] ?? bits["spray"] else { return }; let p = SCNParticleSystem(); p.birthRate = 260; p.particleLifeSpan = 0.35; p.particleSize = 0.0016; p.particleVelocity = 0.35; p.spreadingAngle = 16; p.emittingDirection = mano == .cantina ? SCNVector3(0, -0.1, 1) : SCNVector3(-1, -0.45, -0.1); p.particleColor = UIColor(white: 1, alpha: 0.75); p.blendMode = .alpha; p.emissionDuration = 0.1; p.loops = false; let e = SCNNode(); e.position = mano == .cantina ? v(0, 0.17, 0.095) : v(0, 0.166, 0.04); n.addChildNode(e); e.addParticleSystem(p); e.runAction(.sequence([.wait(duration: 0.7), .removeFromParentNode()])) }
    private func press(_ k: String, _ sec: Double) {
        clock?.invalidate(); let wet = k != "schiuma"; clock = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in DispatchQueue.main.async { guard let self, self.held, case .tieni = self.now else { return }; self.done += 0.1; if wet { self.spray() }; self.progress(min(1, self.done / sec)); if self.done >= sec { self.clock?.invalidate(); self.clock = nil; self.next() } } }
    }
    // MARK: Dita
    private func plane(_ q: CGPoint, _ at: SCNVector3) -> SCNVector3? {
        let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = upright ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((upright ? at.z : at.y) - (upright ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k)
    }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func on(_ q: CGPoint, _ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
    private func gap(_ a: SCNVector3, _ b: SCNVector3) -> Double { upright ? hypot(Double(a.x - b.x), Double(a.y - b.y)) : hypot(Double(a.x - b.x), Double(a.z - b.z)) }
    override func grab(_ q: CGPoint) -> Bool {
        last = q; angle = nil
        switch now {
        case .porta(let k, let g, _): guard let n = bits[k], on(q, n) || far(q, n.worldPosition) < 70 else { return false }; let h = upright ? n.position : SCNVector3(n.position.x, g.y, n.position.z); guard let w = plane(q, h) else { return false }; n.removeAllActions(); home = n.position; slip = SCNVector3(n.position.x - w.x, upright ? n.position.y - w.y : 0, n.position.z - w.z); held = true
        case .strofina(_, let l, _, _): guard l.contains(where: { far(q, $0) < 200 }) else { return false }; held = true
        case .segui(let k, let l): guard let n = bits[k], far(q, l[min(l.count - 1, Int(done))]) < 90 || on(q, n) else { return false }; held = true
        case .tieni(let k, let s):
            guard let n = bits[k], on(q,n) || far(q,n.worldPosition) < 92 else { return false }
            held = true; press(k,s)
        case .gira, .regola: held = true
        default: return false
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    override func lift(_ q: CGPoint) -> Bool { grab(q) }
    override func drag(_ q: CGPoint) {
        guard held else { return }; let was = last; last = q; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit() }
        switch now {
        case .porta(let k, let g, _): guard let n = bits[k], let w = plane(q, upright ? n.position : SCNVector3(0, g.y, 0)) else { return }; n.position = upright ? SCNVector3(w.x + slip.x, max(0.02, w.y + slip.y), max(n.position.z, g.z)) : SCNVector3(w.x + slip.x, max(g.y + 0.006, n.position.y), w.z + slip.z)
            if k == "basso" { leads(n.position) }
            if k.hasPrefix("board") { n.position.y = g.y + 0.02 }
            if k == "coperchio" { n.position.y = max(n.position.y,0.055) }
        case .strofina(let k, let l, let r, let need):
            guard let w = plane(q, l[0]), let o = was.flatMap({ plane($0, l[0]) }) else { return }; bits[k]?.position = SCNVector3(w.x, l[0].y, w.z); if rubbed.isEmpty { rubbed = Array(repeating: 0, count: l.count) }; let d = min(0.05, gap(w, o)); guard let i = l.indices.filter({ gap(l[$0], w) < r }).min(by: { gap(l[$0], w) < gap(l[$1], w) }) else { return }
            clean(w)
            if k == "setole" { bits[k]?.eulerAngles.y = atan2(w.x + 0.05, w.z) }
            let full = rubbed[i] >= need; rubbed[i] = min(need, rubbed[i] + d); Rumori.shared.loop("fruscio", min(0.35, d * 14)); if mano == .sospensione && step < 2 {
                let part = bits[(step == 0 ? "foam" : "residue") + String(i)]
                let fraction = rubbed[i] / need
                part?.opacity = 1 - fraction
                if step == 0 { part?.position.y = Float(0.016 * fraction) }
            }
            let u = rubbed.reduce(0, +) / (need * Double(l.count)); progress(u); if mano == .testine {
                if bits["fioc"]?.childNode(withName: "ossido", recursively: false) == nil {
                    let spot = SCNSphere(radius: 0.005)
                    spot.segmentCount = 12
                    spot.materials = [Gloss.studio.skin(0x805133, 0.85)]
                    let n = SCNNode(geometry: spot)
                    n.name = "ossido"; n.opacity = 0
                    bits["fioc"]?.addChildNode(n)
                }
                bits["fioc"]?.childNode(withName: "ossido", recursively: false)?.opacity = min(1, (step == 1 ? 0 : 0.5) + u * 0.5)
                let b = step == 1 ? 0 : 3; bits["s\(b + i)"]?.opacity = 1 - rubbed[i] / need }; if !full, rubbed[i] >= need { UISelectionFeedbackGenerator().selectionChanged(); mark() }; if u >= 0.999 { next() }
        case .segui(let k, let l): guard let w = plane(q, l[0]) else { return }; let i = min(l.count - 1, Int(done)), p = l[i], onSaw = k == "sega"; bits[k]?.position = onSaw ? SCNVector3(0, p.y, max(-0.17, min(0.2, w.z))) : SCNVector3(w.x, p.y + 0.012, w.z); guard gap(w, p) < 0.045 || onSaw && abs(w.x) < 0.055 && w.z <= p.z else { return }
            if !onSaw && i > 0 { bead(l[i - 1], p) }
            if onSaw {
                let cut = SCNNode.box(0.0018,0.0006,0.031,0.0001,Gloss.studio.skin(0x5C3925,0.9),0,0.0166,Double(p.z))
                bits["cut" + String(i)] = cut
                world.addChildNode(cut)
                let dust = SCNParticleSystem()
                dust.birthRate = 90; dust.particleLifeSpan = 0.24; dust.particleSize = 0.0014
                dust.emissionDuration = 0.1; dust.loops = false; dust.particleVelocity = 0.3
                dust.acceleration = v(0, -2, 0); dust.spreadingAngle = 65
                dust.particleColor = UIColor(hex: 0xD6B389)
                let n = SCNNode(); n.position = p; world.addChildNode(n); n.addParticleSystem(dust)
                n.runAction(.sequence([.wait(duration: 0.5), .removeFromParentNode()]))
            }
            done += 1; Rumori.shared.loop("fruscio", onSaw ? 0.6 : 0.08); progress(min(1, done / Double(l.count))); if Int(done) >= l.count { Rumori.shared.loop("fruscio", 0); next() } else { mark() }
        case .gira(let k, let ax, let need):
            guard let n = bits[k] else { return }
            let center = projectPoint(k == "spella" ? v(-0.06,0.03,0) : n.worldPosition)
            let dx = Double(q.x) - Double(center.x), dy = Double(q.y) - Double(center.y)
            guard hypot(dx,dy) > 12 else { angle = nil; return }
            let a = atan2(dy,dx)
            defer { angle = a }
            guard let o = angle else { return }
            let d = atan2(sin(a-o),cos(a-o))
            guard abs(d) < 1.5 else { return }
            let b = Int(done * 6)
            done += abs(d) / (2 * .pi)
            if k == "rame_r" { copper(done / need) }
            if k == "spella" { let t = done * 2 * .pi; n.position = v(-0.06, 0.03 + 0.045 * cos(t), 0.045 * sin(t)) } else if k == "morsetto" { n.position.y = Float(0.25 - min(1, done / need) * 0.016); for i in 1...8 { bits["bead" + String(i)]?.scale.y = Float(1 - 0.55 * min(1, done / need)) } } else if k != "rame_r" { n.eulerAngles = SCNVector3(n.eulerAngles.x + ax.x * Float(d), n.eulerAngles.y + ax.y * Float(d), n.eulerAngles.z - ax.z * Float(d)) }; if Int(done * 6) != b { Rumori.shared.click(); UISelectionFeedbackGenerator().selectionChanged() }; if done >= need { next() }
        case .regola: if let o = was { value = max(0, min(1, value + Double(q.x - o.x) / 520)); tuned() }
        default: break
        }
    }
    override func drop() {
        guard held else { return }; held = false; Rumori.shared.loop("fruscio", 0); if case .tieni = now { clock?.invalidate(); clock = nil }
        if case .porta(let k, let g, let r) = now, let n = bits[k] { if gap(n.position, g) < r { land(k, g) } else if !upright { n.runAction(.move(to: SCNVector3(n.position.x, home.y, n.position.z), duration: 0.2)) } }
    }
    override func tap(_ q: CGPoint) { switch now { case .tocca(let l): if let k = l.filter({ !left.contains($0) && bits[$0] != nil }).min(by: { far(q, bits[$0]!.worldPosition) < far(q, bits[$1]!.worldPosition) }), far(q, bits[k]!.worldPosition) < 80 || on(q, bits[k]!) { hit(k) }; case .porta(let k, let g, _): if UIAccessibility.isVoiceOverRunning, let n = bits[k], on(q, n) { land(k, g) }; default: break } }
    /// Con VoiceOver, e nelle prove, il passo si fa da solo.
    func force() { switch now { case .porta(let k, let g, _): land(k, g); case .tocca(let l): l.forEach { hit($0) }; case .regola(let g, _): value = g; tuned(); case .strofina, .segui, .tieni: if mano == .testine { (step == 1 ? 0...2 : 3...4).forEach { bits["s\($0)"]?.opacity = 0 } }; progress(1); next(); case .gira: next(); case nil: break } }
}
struct HandStage: UIViewRepresentable {
    let mano: Mano, inset: Double, force: Int
    let step: (Int) -> Void, note: (String?) -> Void
    @Environment(\.colorScheme) private var scheme
    final class Memo { var n = 0 }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> HandView { let v = HandView(); v.topInset = 60; v.setInset(inset, animated: false); return v }
    func updateUIView(_ v: HandView, context: Context) { v.onStep = step; v.onNote = note; v.night(scheme == .dark); v.show(mano); v.setInset(inset, animated: true); if context.coordinator.n != force { context.coordinator.n = force; v.force() } }
    static func dismantleUIView(_ v: HandView, coordinator: Memo) { v.close() }
}
struct HandRoom: View {
    let mano: Mano
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var note: String?
    @State private var high = 180.0
    @State private var push = 0
    var body: some View {
        let l = mano.steps, n = l.count - 1, now = l[min(step, n)]
        ZStack(alignment: .bottom) {
            HandStage(mano: mano, inset: high, force: push) { k in withAnimation(.sala) { step = k }; if k >= n { Notebook.shared.edit { $0.feats.insert("mani." + mano.rawValue) } } } note: { t in if note != t { withAnimation(.sala) { note = t } } }.ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(now.0))
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 5) { ForEach(0..<n, id: \.self) { i in Capsule().fill(i < step ? Theme.ink : Theme.ink.opacity(0.13)).frame(height: 4) } }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) { Text(now.0).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); Text(note ?? now.1).font(.body).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                if step >= n { BigButton(title: L("Finito")) { dismiss() } } else if UIAccessibility.isVoiceOverRunning { BigButton(title: L("Fatto")) { push += 1 } }
            }.padding(20).frame(maxWidth: 560).background(Theme.form, in: .rect(cornerRadius: Theme.round, style: .continuous)).shadow(color: .black.opacity(0.08), radius: 16, y: -3).padding(.horizontal, 12).padding(.bottom, 10).onGeometryChange(for: Double.self) { Double($0.size.height) } action: { high = $0 + 20 }
        }
        .background(Theme.back.ignoresSafeArea()).overlay(alignment: .topTrailing) { CloseKey { dismiss() }.padding(16).accessibilityLabel(Text(L("Chiudi"))) }.sensoryFeedback(.success, trigger: step) { _, k in k >= n }
    }
}
