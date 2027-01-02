import SceneKit
import SwiftUI

// I giochi con le mani: un oggetto per volta sul tavolo, si prende e si muove col dito.

final class GameView: StageView {
    var onStep: (Int) -> Void = { _ in }, onNote: (String?) -> Void = { _ in }
    private(set) var game: Gioco?
    private var step = 0, bits: [String: SCNNode] = [:], carry: SCNNode?, goal = SCNVector3Zero, reach = 0.05, held = false, slip = SIMD2<Double>(0, 0), ring: SCNNode?, framed = CGSize.zero, clock: Timer?, last: SIMD2<Double>?, x = 0.0, still = 0.0, turns = 0.0, angle: Double?, path: [SIMD3<Double>] = [], heat = 0.0, popped = 0, ropes: [SCNNode] = []
    private static let marks = CommandLine.arguments.contains("fermo")
    func show(_ g: Gioco) { guard g != game else { return }; game = g; step = 0; build(g); shot(false) }
    func close() { clock?.invalidate(); clock = nil; Rumori.shared.hush() }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != framed { framed = bounds.size; shot(false) } }
    private func shot(_ animated: Bool) {
        guard bounds.height > 60, let g = game else { return }; limits = 0.4...8; maxEl = 1.5
        let v: (Double, Double, Double, SIMD3<Double>) = switch g { case .radio: (0.12, 0.16, 0.255, SIMD3(0, 0.135, 0)); case .singolo: (0.16, 0.95, 0.27, SIMD3(0, 0, 0)); case .bobina: (0, 1.15, 0.25, SIMD3(0, 0, 0)); case .matita: (0.05, 1.0, 0.125, SIMD3(0, 0, 0.02)); case .vhs: (0.32, 0.42, 0.25, SIMD3(0, 0.03, 0.06)); case .popcorn: (0.2, 0.72, 0.2, SIMD3(0.04, 0.05, 0)) }
        go(az: v.0, el: v.1, dist: fit(v.2), target: v.3, animated: animated)
    }
    private func piece(_ n: String, _ x: Double = 0, _ y: Double = 0, _ z: Double = 0) -> SCNNode { let g = SCNNode(); if let q = Cotta.piece("sc_g_" + n) { q.scale = SCNVector3(0.1, 0.1, 0.1); g.addChildNode(q) }; g.position = SCNVector3(x, y, z); return g }
    private func put(_ k: String, _ n: SCNNode) { world.addChildNode(n); bits[k] = n }
    private func halo(_ r: Double, _ at: SCNVector3, up: Bool = false) {
        ring?.removeFromParentNode(); let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); let g = SCNNode(Mesh.tube(Mesh.outline(r * 2, r * 2, r), 0.0014, c, sides: 8)); g.position = at; if up { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.renderingOrder = 8; g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))); world.addChildNode(g); ring = g
    }
    private func give(_ n: SCNNode, to g: SCNVector3, within r: Double) { carry = n; goal = g; reach = r }
    private func every(_ dt: Double, _ f: @escaping (GameView) -> Void) { clock?.invalidate(); clock = Timer.scheduledTimer(withTimeInterval: dt, repeats: true) { [weak self] _ in self.map(f) } }
    private func after(_ t: Double, _ f: @escaping () -> Void) { let g = game; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in if self?.game == g, self?.window != nil { f() } } }
    private func next() { step += 1; carry = nil; held = false; ring?.removeFromParentNode(); ring = nil; onNote(nil); UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); onStep(step); if let g = game { stage(g) } }

    // MARK: Oggetti
    private static let tuned = [0.31, 0.62, 0.90], loops = ["orario", "morse", "nave"]
    private static let gate: [SIMD3<Double>] = [SIMD3(-0.095, 0.012, 0.087), SIMD3(0, 0.010, 0.107), SIMD3(0.095, 0.012, 0.092), SIMD3(0.1, 0.016, -0.034)]
    private func build(_ g: Gioco) {
        world.childNodes.forEach { $0.removeFromParentNode() }; bits = [:]; ropes = []; path = []; x = 0.04; still = 0; turns = 0; heat = 0; popped = 0; angle = nil; Gloss.current = .studio; let s = Gloss.studio
        let ground = scene?.rootNode.childNode(withName: "terra", recursively: false); ground?.position.y = g == .bobina ? -0.062 : g == .singolo ? -0.077 : -0.001
        switch g {
        case .radio:
            put("radio", piece("radio")); for (k, a) in [("mano", 0.145), ("volume", -0.145)] { put(k, piece("radio_mano", a, 0.046, 0.0045)) }
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xD0341F); put("ago", .box(0.0022, 0.031, 0.0014, 0.0004, m, 0, 0.092, 0.0045))
        case .singolo:
            put("base", piece("giradischi")); let disc = piece("45", 0.02, 0.012, 0.17); put("disco", disc); put("adatta", piece("adatta", 0.145, 0.002, 0.075)); let pivot = SCNNode(); pivot.position = SCNVector3(0.145, 0.012, -0.095); pivot.addChildNode(piece("braccio", 0, 0, 0.034)); put("braccio", pivot)
        case .bobina:
            put("base", piece("bobine")); let full = piece("bobina", -0.1, 0, -0.062); full.addChildNode(pack(0.078)); put("piena", full); put("vuota", piece("bobina", 0.1, 0.03, 0.13))
        case .matita:
            put("cassetta", piece("cassetta")); for (k, a, r) in [("sinistra", -0.0215, 0.0135), ("destra", 0.0215, 0.0215)] { let h = piece("mozzo", a); let t = SCNNode(Mesh.lathe([(0.0105, 0.003), (r, 0.003), (r, 0.009), (0.0105, 0.009)], tape, sides: 48)); t.name = "nastro"; h.addChildNode(t); put(k, h) }
            put("matita", { let n = piece("matita", 0.045, 0.012, 0.075); n.eulerAngles = SCNVector3(0, 0.5, -1.25); return n }()); loose()
        case .vhs:
            put("lettore", piece("vhs_lettore", 0, 0, 0)); put("vhs", piece("vhs", -0.02, 0.012, 0.17)); clockface("--:--")
        case .popcorn:
            put("padella", piece("padella")); let fire = SCNMaterial(); fire.diffuse.contents = UIColor(hex: 0x17181A); fire.roughness.contents = 0.5; put("fornello", SCNNode(Mesh.turnFlat(0.115, 0.004, fire))); bits["fornello"]?.position.y = -0.004
            var r = Foley.Noise(s: 5); for i in 0..<GameView.corn { let a = r.next() * .pi, d = 0.088 * abs(r.next()).squareRoot(), n = piece("chicco", cos(a) * d, 0.003, sin(a) * d); n.eulerAngles.y = Float(r.next() * 3); put("c\(i)", n) }
        }
        aimSun(SIMD3(0, 0.05, 0), 0.32); isPlaying = true; rendersContinuously = true; _ = s; stage(g)
        if CommandLine.arguments.contains("auto") { every(1.4) { $0.force() } }
    }
    private static let corn = 46
    private var tape: SCNMaterial { Gloss.studio.skin(0x4A2A1C, 0.25) }
    private func pack(_ r: Double) -> SCNNode { let n = SCNNode(Mesh.lathe([(0.022, 0.0078), (r, 0.0078), (r, 0.0222), (0.022, 0.0222)], tape, sides: 72)); n.name = "nastro"; return n }
    /// Il pasticcio di nastro fuori dalla cassetta: si accorcia mentre giri.
    private func loose() {
        ropes.forEach { $0.removeFromParentNode() }; ropes = []; let k = max(0, 1 - turns / 8); guard k > 0.02 else { return }
        for q in 0..<3 { let a = Double(q) * 1.1, l = 0.05 * k, p: [SIMD3<Double>] = [SIMD3(-0.02 + Double(q) * 0.018, 0.005, 0.034), SIMD3(-0.05 + a * 0.03, 0.006, 0.036 + l), SIMD3(0.01 + sin(a) * 0.04 * k, 0.012, 0.036 + l * 1.5), SIMD3(0.045 - a * 0.02, 0.004, 0.036 + l * 0.8), SIMD3(0.024 - Double(q) * 0.02, 0.005, 0.034)]; let n = SCNNode(Mesh.tube(Mesh.smooth(p, 14), 0.0008, tape, sides: 6)); world.addChildNode(n); ropes.append(n) }
    }
    private func clockface(_ t: String) {
        bits["ora"]?.removeFromParentNode(); let i = UIGraphicsImageRenderer(size: CGSize(width: 260, height: 55)).image { c in UIColor(hex: 0x04100C).setFill(); c.fill(CGRect(x: 0, y: 0, width: 260, height: 55)); (t as NSString).draw(at: CGPoint(x: 40, y: 4), withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 38, weight: .bold), .foregroundColor: UIColor(hex: 0x5CF0B4)]) }
        let m = SCNMaterial(), l = SCNPlane(width: 0.100, height: 0.0205); m.lightingModel = .constant; m.diffuse.contents = i; l.materials = [m]; put("ora", SCNNode(l, 0.120, 0.061, 0.0040))
    }
    /// Prepara il passo: cosa si prende, dove va, cosa si illumina.
    private func stage(_ g: Gioco) {
        switch (g, step) {
        case (.radio, 0...2): if step == 0 { halo(0.030, SCNVector3(0.145, 0.046, 0.026), up: true); tune() }
        case (.radio, _): Rumori.shared.loop("nave", 0.5); Rumori.shared.loop("fruscio", 0)
        case (.singolo, 0): give(bits["adatta"]!, to: SCNVector3(-0.045, 0.002, 0), within: 0.03); halo(0.02, SCNVector3(-0.045, 0.006, 0))
        case (.singolo, 1): give(bits["disco"]!, to: SCNVector3(-0.045, 0.002, 0), within: 0.045); halo(0.088, SCNVector3(-0.045, 0.004, 0))
        case (.singolo, 2): halo(0.012, SCNVector3(-0.012, 0.012, 0.077))
        case (.singolo, _): for k in ["disco", "adatta"] { bits[k]?.runAction(Objects3D.transport(period: 60 / 45.0), forKey: "giro") }; Rumori.shared.loop("solco", 0.8)
        case (.bobina, 0): give(bits["vuota"]!, to: SCNVector3(0.1, 0, -0.062), within: 0.05); halo(0.088, SCNVector3(0.1, 0.004, -0.062))
        case (.bobina, 1): path = [SIMD3(-0.176, 0.015, -0.045)]; halo(0.010, SCNVector3(-0.150, 0.016, 0.060)); thread(SIMD3(-0.150, 0.015, 0.060)); target(0)
        case (.bobina, _): thread(nil); for k in ["piena", "vuota"] { bits[k]?.runAction(Objects3D.transport(period: k == "piena" ? 2.4 : 2.4 * 0.03 / 0.078), forKey: "giro") }; bits["vuota"]?.addChildNode(pack(0.03)); Rumori.shared.loop("nastro", 0.8)
        case (.matita, 0): give(bits["matita"]!, to: SCNVector3(-0.0215, 0.002, 0), within: 0.03); halo(0.013, SCNVector3(-0.0215, 0.013, 0))
        case (.matita, 1): break
        case (.vhs, 0): give(bits["vhs"]!, to: SCNVector3(-0.055, 0.044, 0.075), within: 0.055); halo(0.018, SCNVector3(-0.055, 0.058, 0.006), up: true)
        case (.vhs, _): break
        case (.popcorn, 0): every(1.0 / 20) { $0.cook() }
        case (.popcorn, _): Rumori.shared.loop("padella", 0)
        default: break
        }
    }

    // MARK: Regole
    private func tune() {
        bits["ago"]?.position.x = Float(-0.160 + x * 0.322); bits["mano"]?.eulerAngles.z = Float(-x * 9); guard step < 3 else { return }; let d = abs(x - GameView.tuned[step]), near = exp(-pow(d / 0.016, 2)); Rumori.shared.loop("fruscio", (1 - near * 0.95) * 0.5); Rumori.shared.loop(GameView.loops[step], near)
        for (k, l) in GameView.loops.enumerated() where k != step { Rumori.shared.loop(l, 0) }
        if d < 0.011 { if still == 0 { still = CACurrentMediaTime(); UISelectionFeedbackGenerator().selectionChanged(); let mine = still; after(1.1) { [weak self] in guard let self, self.still == mine, self.step < 3 else { return }; self.still = 0; self.next(); if self.step < 3 { self.tune() } } } } else { still = 0 }
    }
    private func target(_ n: Int) { guard GameView.gate.indices.contains(n) else { return }; let g = GameView.gate[n]; bits["meta"]?.removeFromParentNode(); let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); let q = SCNNode(Mesh.tube(Mesh.outline(0.026, 0.026, 0.013), 0.0014, c, sides: 8)); q.position = SCNVector3(g.x, 0.026, g.z); q.castsShadow = false; q.renderingOrder = 8; q.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.6), .fadeOpacity(to: 1, duration: 0.6)]))); put("meta", q) }
    private func thread(_ p: SIMD3<Double>?) { ropes.forEach { $0.removeFromParentNode() }; ropes = []; let l = path + (p.map { [$0] } ?? []); guard l.count > 1 else { return }; let n = SCNNode(Mesh.tube(l, 0.0011, tape, sides: 6)); world.addChildNode(n); ropes = [n]; if let p { ring?.position = SCNVector3(p.x, p.y + 0.002, p.z) } }
    /// Il fuoco scalda finché tieni il dito: i chicchi saltano prima piano, poi tutti insieme.
    private func cook() {
        guard step == 0 else { return }; heat = max(0, min(20, heat + (held ? 0.05 : -0.1))); Rumori.shared.loop("padella", held ? 0.5 : 0); let left = GameView.corn - popped
        let rate = heat < 2 ? 0 : min(0.75, (heat - 2) * 0.12) * min(1, Double(left) / 14)
        if left > 0, Double.random(in: 0..<1) < rate * 0.9 { burst() }
        if heat > 11.5 { onNote(L("Bruciati! Riprova, togli il dito un po' prima.")); held = false; heat = 0; popped = 0; Rumori.shared.loop("padella", 0); if let g = game { build(g) }; return }
        if popped >= Int(Double(GameView.corn) * 0.8), !held { next(); return }
        if popped >= Int(Double(GameView.corn) * 0.8), held { onNote(L("Togli il dito!")) }
    }
    private func burst() {
        guard let k = (0..<GameView.corn).map({ "c\($0)" }).filter({ bits[$0] != nil }).randomElement(), let o = bits[k] else { return }; bits[k] = nil; popped += 1; let n = piece("pop\(popped % 3)"), p = o.position, a = Double.random(in: 0..<(2 * .pi)), d = Double.random(in: 0...0.075), up = Double.random(in: 0.05...0.13), end = SCNVector3(cos(a) * d, 0.004 + Double(popped) * 0.0009, sin(a) * d); o.removeFromParentNode(); n.position = p; world.addChildNode(n); Rumori.shared.pop(); if popped % 3 == 0 { UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6) }
        n.scale = SCNVector3(0.4, 0.4, 0.4); n.runAction(.group([.scale(to: CGFloat.random(in: 0.85...1.1), duration: 0.08), .rotateBy(x: CGFloat.random(in: -5...5), y: 3, z: CGFloat.random(in: -5...5), duration: 0.55), .customAction(duration: 0.55) { q, t in let u = Float(t / 0.55); q.position = SCNVector3(p.x + (end.x - p.x) * u, p.y + (end.y - p.y) * u + Float(up) * 4 * u * (1 - u), p.z + (end.z - p.z) * u) }]))
    }
    private func land() {
        guard let c = carry, let g = game else { return }; carry = nil; held = false; c.removeAllActions(); ring?.removeFromParentNode(); ring = nil
        if g == .vhs { let a = SCNAction.move(to: SCNVector3(-0.055, 0.044, 0.066), duration: 0.25); let b = SCNAction.move(to: SCNVector3(-0.055, 0.044, -0.075), duration: 0.9); b.timingMode = .easeInEaseOut; c.runAction(.sequence([a, b, .run { _ in DispatchQueue.main.async { Rumori.shared.thump() } }])); after(1.5) { [weak self] in self?.clockface("PLAY"); self?.next() }; return }
        if g == .matita { c.runAction(.group([.move(to: goal, duration: 0.35), .rotateTo(x: 0, y: 0, z: 0, duration: 0.35)])) } else { let a = SCNAction.move(to: SCNVector3(goal.x, goal.y + 0.012, goal.z), duration: 0.18), b = SCNAction.move(to: goal, duration: 0.16); b.timingMode = .easeIn; c.runAction(.sequence([a, b])) }
        after(0.34) { [weak self] in Rumori.shared.click(); self?.next() }
    }
    private func needle(_ a: Double, _ s: SCNNode) { s.eulerAngles.y = Float(max(-0.80, min(0, a))) }
    private func drop45() { guard let a = bits["braccio"] else { return }; a.removeAllActions(); let r = SCNAction.rotateTo(x: 0, y: -0.665, z: 0, duration: 0.3); r.timingMode = .easeInEaseOut; let lower = SCNAction.moveBy(x: 0, y: -0.012, z: 0, duration: 0.5); lower.timingMode = .easeInEaseOut; a.runAction(.sequence([r, lower])); after(0.85) { [weak self] in guard let self, self.step == 2 else { return }; Rumori.shared.thump(); self.next() } }
    /// Il polso che gira: conta gli angoli intorno al mozzo.
    private func wind(_ d: Double) {
        turns += abs(d) / (2 * .pi); for k in ["sinistra", "matita"] { bits[k]?.eulerAngles.y += Float(d) }; if Int(turns * 6) != Int((turns - abs(d) / (2 * .pi)) * 6) { Rumori.shared.click(); UISelectionFeedbackGenerator().selectionChanged() }
        loose(); let r = 0.0135 + min(1, turns / 8) * 0.006; if let h = bits["sinistra"], let t = h.childNode(withName: "nastro", recursively: false) { t.geometry = Mesh.lathe([(0.0105, 0.003), (r, 0.003), (r, 0.009), (0.0105, 0.009)], tape, sides: 48) }; if turns >= 8, step == 1 { next() }
    }

    // MARK: Dita
    private func floor(_ q: CGPoint, _ at: SCNVector3, upright: Bool = false) -> SCNVector3? {
        let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = upright ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((upright ? at.z : at.y) - (upright ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k)
    }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func on(_ q: CGPoint, _ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
    private var tip: SCNVector3 { path.count == 1 && ropes.first != nil ? (ring?.position ?? SCNVector3Zero) : (ring?.position ?? SCNVector3Zero) }
    override func grab(_ q: CGPoint) -> Bool {
        guard let g = game else { return false }; last = SIMD2(Double(q.x), Double(q.y))
        switch (g, step) {
        case (.radio, 0...2): guard let k = bits["mano"], far(q, k.worldPosition) < 90 || on(q, bits["radio"]!) else { return false }; ring?.removeFromParentNode(); ring = nil; held = true
        case (.popcorn, 0): guard let p = bits["padella"], on(q, p) || far(q, p.worldPosition) < 130 else { return false }; held = true; onNote(nil)
        case (.singolo, 2): guard let a = bits["braccio"], on(q, a) || far(q, a.convertPosition(SCNVector3(-0.02, 0, 0.237), to: nil)) < 80 else { return false }; held = true
        case (.bobina, 1): guard far(q, tip) < 80 else { return false }; held = true
        case (.matita, 1): held = true; angle = nil
        default: guard let c = carry, on(q, c) || far(q, c.worldPosition) < 80, let w = floor(q, c.position, upright: g == .vhs) else { return false }; c.removeAllActions(); slip = SIMD2(Double(c.position.x - w.x), g == .vhs ? Double(c.position.y - w.y) : Double(c.position.z - w.z)); held = true
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    override func drag(_ q: CGPoint) {
        guard held, let g = game else { return }; let now = SIMD2(Double(q.x), Double(q.y)); defer { last = now }; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit() }
        switch (g, step) {
        case (.radio, 0...2): if let l = last { x = max(0, min(1, x + (now.x - l.x) / 700)); tune() }
        case (.popcorn, _): break
        case (.singolo, 2): if let a = bits["braccio"], let w = floor(q, SCNVector3(0, 0.02, 0)) { needle(atan2(Double(w.x - a.position.x), Double(w.z - a.position.z)) + 0.084, a) }
        case (.bobina, 1):
            guard let w = floor(q, SCNVector3(0, 0.015, 0)) else { return }; let p = SIMD3(Double(w.x), 0.015, Double(w.z)), k = path.count - 1; thread(p)
            if GameView.gate.indices.contains(k), hypot(p.x - GameView.gate[k].x, p.z - GameView.gate[k].z) < 0.017 { path.append(GameView.gate[k]); Rumori.shared.click(); UISelectionFeedbackGenerator().selectionChanged(); if path.count > GameView.gate.count { bits["meta"]?.removeFromParentNode(); held = false; next() } else { target(path.count - 1) } }
        case (.matita, 1): guard let h = bits["sinistra"] else { return }; let c = projectPoint(h.worldPosition), a = atan2(now.y - Double(c.y), now.x - Double(c.x)); if let o = angle { var d = a - o; if d > .pi { d -= 2 * .pi }; if d < -.pi { d += 2 * .pi }; if abs(d) < 1.5 { wind(-d) } }; angle = a
        default: guard let c = carry, let w = floor(q, c.position, upright: g == .vhs) else { return }; c.position.x = w.x + Float(slip.x); if g == .vhs { c.position.y = max(0.006, w.y + Float(slip.y)); let d = hypot(Double(c.position.x - goal.x), Double(c.position.y - goal.y)); c.position.z = Float(0.105 + min(0.065, d * 0.5)) } else { c.position.z = w.z + Float(slip.y); c.position.y = goal.y + 0.03 }
        }
    }
    /// Anche il dito fermo conta: la padella e il saldatore si tengono premuti.
    override func lift(_ q: CGPoint) -> Bool { grab(q) }
    override func drop() {
        guard held, let g = game else { return }; held = false; angle = nil
        if g == .singolo, step == 2, let a = bits["braccio"] { if Double(a.eulerAngles.y) < -0.55 { drop45() } else { a.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.4)) }; return }
        guard let c = carry else { return }; let d = g == .vhs ? hypot(Double(c.position.x - goal.x), Double(c.position.y - goal.y)) : hypot(Double(c.position.x - goal.x), Double(c.position.z - goal.z)); if d < reach { land() }
    }
    override func tap(_ q: CGPoint) { if let c = carry, on(q, c) { land() } }
    /// Con VoiceOver, e nelle foto di prova, il passo si fa da solo.
    func force() {
        guard let g = game, step < g.steps else { clock?.invalidate(); return }
        switch (g, step) { case (.radio, _): x = GameView.tuned[step]; tune(); case (.singolo, 2): drop45(); case (.bobina, 1): path += GameView.gate; bits["meta"]?.removeFromParentNode(); next(); case (.matita, 1): turns = 7.99; wind(0.2); case (.popcorn, _): while popped < Int(Double(GameView.corn) * 0.85) { burst() }; next(); default: if carry != nil { land() } }
    }
}
extension Mesh { static func turnFlat(_ r: Double, _ h: Double, _ m: SCNMaterial) -> SCNGeometry { lathe([(0.0001, 0), (r, 0), (r, h * 0.8), (r * 0.98, h), (0.0001, h)], m, sides: 72) } }
struct GameStage: UIViewRepresentable {
    let game: Gioco, inset: Double, force: Int
    let step: (Int) -> Void, note: (String?) -> Void
    @Environment(\.colorScheme) private var scheme
    final class Memo { var n = 0 }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> GameView { let v = GameView(); v.topInset = 60; v.setInset(inset, animated: false); return v }
    func updateUIView(_ v: GameView, context: Context) { v.onStep = step; v.onNote = note; v.night(scheme == .dark); v.show(game); v.setInset(inset, animated: true); if context.coordinator.n != force { context.coordinator.n = force; v.force() } }
    static func dismantleUIView(_ v: GameView, coordinator: Memo) { v.close() }
}
struct GameRoom: View {
    let game: Gioco, done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var note: String?
    @State private var high = 180.0
    @State private var push = 0
    var body: some View {
        ZStack(alignment: .bottom) {
            GameStage(game: game, inset: high, force: push) { n in withAnimation(.sala) { step = n }; if n >= game.steps { Notebook.shared.edit { $0.feats.insert("gioco." + game.rawValue) } } } note: { t in if note != t { withAnimation(.sala) { note = t } } }.ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(game.title(step)))
            VStack(alignment: .leading, spacing: 12) {
                if game.steps > 1 { HStack(spacing: 5) { ForEach(0..<game.steps, id: \.self) { i in Capsule().fill(i < step ? Theme.ink : Theme.ink.opacity(0.13)).frame(height: 4) } }.accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 4) { Text(game.title(step)).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); Text(note ?? game.say(step)).font(.body).foregroundStyle(note == nil ? Theme.soft : Theme.near) }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                if step >= game.steps { BigButton(title: next, icon: nil) { dismiss(); done() } } else if UIAccessibility.isVoiceOverRunning { BigButton(title: L("Fatto")) { push += 1 } }
            }.padding(20).frame(maxWidth: 560).background(Theme.form, in: .rect(cornerRadius: Theme.round, style: .continuous)).shadow(color: .black.opacity(0.08), radius: 16, y: -3).padding(.horizontal, 12).padding(.bottom, 10).onGeometryChange(for: Double.self) { Double($0.size.height) } action: { high = $0 + 20 }
        }
        .background(Theme.back.ignoresSafeArea()).overlay(alignment: .topTrailing) { CloseKey { dismiss() }.padding(16).accessibilityLabel(Text(L("Chiudi"))) }
        .sensoryFeedback(.success, trigger: step) { _, n in n >= game.steps }
    }
    private var next: String { switch game { case .vhs, .popcorn: L("Guarda la scena"); case .matita: L("Mettila su"); default: L("Finito") } }
}
