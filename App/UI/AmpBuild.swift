import SceneKit
import SwiftUI

// L'ampli a valvole costruito da zero: telaio nudo, zoccoli, trasformatori, poi si gira e si tirano i fili uno per uno.

final class AmpView: StageView {
    var onDone: () -> Void = {}
    private var n = -1, lit = false, body = SCNNode(), carry: SCNNode?, goal = SCNVector3Zero, upright = false, held = false, slip = SIMD2<Double>(0, 0), framed = CGSize.zero, rope: SCNNode?, end: SCNNode?, iron: SCNNode?, blob: SCNNode?, warm = 0.0, clock: Timer?, screw: SCNNode?, needle: SCNNode?, level = 0.12, good = 0.0, last: Double?, busy = false
    private static let top = 0.075, finals: [Double] = [-0.105, -0.045, 0.045, 0.105], lift = 0.010
    private var pass: Passo? { Passo.all.indices.contains(n) ? Passo.all[n] : nil }
    private static func under(_ n: Int) -> Bool { n > 12 && n <= 31 }
    func show(_ k: Int, _ on: Bool) {
        guard k != n || on != lit else { return }; let old = n, was = lit; n = k; lit = on; build(); let turned = old >= 0 && AmpView.under(old) != AmpView.under(k)
        if old < 0 || turned || on != was || pass == .taratura || AmpView.zone(old) != AmpView.zone(k) { shot(old >= 0) }
    }
    func close() { clock?.invalidate(); clock = nil; Rumori.shared.hush() }
    /// La vista si avvicina dove si lavora.
    private static func zone(_ k: Int) -> Int { guard Passo.all.indices.contains(k) else { return 0 }; switch Passo.all[k] { case .stagno(let q): return 10 + q; case .taratura: return 2; case .giu, .pezzo, .filo, .su: return 1; default: return 0 } }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != framed { framed = bounds.size; shot(false) } }
    private func shot(_ animated: Bool) {
        guard bounds.height > 60 else { return }; limits = 0.3...6; maxEl = 1.5
        if case .stagno(let q) = pass, let e = Filo.all[q].path.last { let c = AmpView.low(e); go(az: 0.15, el: 0.85, dist: fit(0.10), target: SIMD3(c.x, c.y, c.z), animated: animated) }
        else if pass == .taratura { go(az: 0.10, el: 0.42, dist: fit(0.345), target: SIMD3(-0.085, 0.09, 0.03), animated: animated) }
        else if AmpView.under(n) { go(az: 0.10, el: 1.02, dist: fit(0.215), target: SIMD3(0, 0.02, 0.02), animated: animated) }
        else { go(az: 0.30, el: lit ? 0.42 : 0.66, dist: fit(0.245), target: SIMD3(0, 0.06, 0.035), animated: animated) }
    }
    private static func low(_ p: SIMD3<Double>) -> SIMD3<Double> { SIMD3(p.x * 0.1, p.z * 0.1 + lift, p.y * 0.1) }
    private func spot(_ p: Passo) -> SCNVector3 {
        let t = AmpView.top
        switch p {
        case .zoccolo(let k): return k < 4 ? SCNVector3(AmpView.finals[k], t, 0.018) : SCNVector3(k == 4 ? -0.034 : 0.034, t, 0.085)
        case .trafo: return SCNVector3(0, t, -0.078); case .uscita(let k): return SCNVector3(k == 0 ? -0.125 : 0.125, t, -0.078); case .cond(let k): return SCNVector3(k == 0 ? -0.158 : 0.158, t, 0.018); case .volume: return SCNVector3(0.13, 0.052, 0.131)
        case .valvola(let k): return k < 2 ? SCNVector3(k == 0 ? -0.034 : 0.034, t + 0.005, 0.085) : SCNVector3(AmpView.finals[k - 2], t + 0.005, 0.018)
        case .pezzo(let k): let q = AmpView.low(Filo.pieces[k]); return SCNVector3(q.x, q.y, q.z); default: return SCNVector3Zero
        }
    }
    private func make(_ p: Passo) -> SCNNode? {
        switch p {
        case .zoccolo(let k): return TubeView.piece(k < 4 ? "zoccolo_g" : "zoccolo_p"); case .trafo: return TubeView.piece("trafo"); case .uscita: return TubeView.piece("uscita"); case .cond: return TubeView.piece("cond"); case .volume: return TubeView.piece("manopola")
        case .valvola(let k): return TubeView.tube(k >= 2, lit: lit); case .pezzo(let k): return TubeView.piece(k < 2 ? "resistenza" : "carta"); default: return nil
        }
    }
    private func ring(_ r: Double, _ at: SCNVector3, up: Bool = false, _ into: SCNNode) -> SCNNode {
        let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.mark); let g = SCNNode(Mesh.tube(Mesh.outline(r * 2, r * 2, r), min(0.0015, r * 0.16), c, sides: 8)); g.position = at; if up { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.renderingOrder = 8; g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))); into.addChildNode(g); return g
    }
    private func wire(_ f: Filo, to p: SIMD3<Double>? = nil) -> SCNNode {
        let a = AmpView.low(f.path[0]), z = p ?? AmpView.low(f.path[f.path.count - 1]), m = p == nil ? AmpView.low(f.path[1]) : SIMD3((a.x + z.x) / 2, max(a.y, z.y) + 0.016, (a.z + z.z) / 2); let s = Gloss.studio, g = SCNNode()
        g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth([a, m, z], 16), 0.00125, s.skin(f.hue, 0.38), sides: 10))); let copper = s.skin(0xC9793A, 0.3, metal: 0.9); for q in [a, z] { g.addChildNode(SCNNode(Mesh.tube([q, q + SIMD3(0, -0.0035, 0)], 0.0008, copper, sides: 8))) }; return g
    }
    private func tin(_ p: SIMD3<Double>, _ k: Double = 1) -> SCNNode { let q = AmpView.low(p), n = SCNNode(SCNSphere(radius: 0.0026)); n.geometry?.firstMaterial = Gloss.studio.skin(0xD6D9DD, 0.14, metal: 0.95); n.position = SCNVector3(q.x, q.y - 0.0025, q.z); n.scale = SCNVector3(k, k * 0.8, k); return n }

    private func build() {
        clock?.invalidate(); clock = nil; busy = false; Rumori.shared.loop("stagno", 0); world.childNodes.forEach { $0.removeFromParentNode() }; body = SCNNode(); carry = nil; held = false; rope = nil; end = nil; iron = nil; blob = nil; screw = nil; needle = nil; last = nil; good = 0; warm = 0; Gloss.current = .studio
        scene?.rootNode.childNode(withName: "terra", recursively: false)?.position.y = -0.016; let table = TubeView.piece("banco", 0, 0.2); table.position.y = -0.0002; world.addChildNode(table); let shadow = Objects3D.blob(0.40, 0.29, 0.05, 0.45); shadow.position = SCNVector3(0, -0.0005, 0); shadow.castsShadow = false; world.addChildNode(shadow); world.addChildNode(body)
        if AmpView.under(n) { low() } else { high() }
        if lit { scene?.lightingEnvironment.intensity = 0.45; sun.light?.intensity = 45 }
        aimSun(SIMD3(0, 0.05, 0), 0.32); isPlaying = true; rendersContinuously = true
        if CommandLine.arguments.contains("auto") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.force() } }
    }
    private func hold(_ p: Passo, _ at: SCNVector3, _ r: Double, up: Bool = false) {
        guard let c = make(p) else { return }; goal = spot(p); upright = up; _ = ring(r, SCNVector3(goal.x, goal.y + (up ? 0 : 0.004), goal.z + (up ? 0.003 : 0)), up: up, world); c.position = at; c.opacity = 0; c.runAction(.fadeIn(duration: 0.3)); world.addChildNode(c); carry = c
    }
    private func high() {
        body.addChildNode(TubeView.piece("nudo")); for q in Passo.all.prefix(n) { if case .pezzo = q { continue }; if let c = make(q) { c.position = spot(q); body.addChildNode(c) } }; guard let p = pass, !lit else { return }
        let o = spot(p)
        switch p {
        case .zoccolo(let k): hold(p, SCNVector3(o.x * 0.7, 0.03, 0.215), k < 4 ? 0.024 : 0.017)
        case .trafo: hold(p, SCNVector3(0, 0.004, 0.225), 0.055); case .uscita: hold(p, SCNVector3(o.x * 0.8, 0.004, 0.22), 0.046); case .cond: hold(p, SCNVector3(o.x * 0.7, 0.004, 0.215), 0.019)
        case .volume: hold(p, SCNVector3(0.05, 0.03, 0.205), 0.024, up: true); case .valvola(let k): hold(p, SCNVector3(o.x * 0.75, 0.004, 0.22), k < 2 ? 0.016 : 0.024)
        case .giu: _ = ring(0.03, SCNVector3(0, 0.082, 0.05), world)
        case .taratura:
            let t = SCNNode(); t.addChildNode(TubeView.piece("tester")); t.position = SCNVector3(-0.265, 0, 0.02); t.eulerAngles = SCNVector3(-0.12, 0.3, 0); world.addChildNode(t); let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xC9302A); let a = SCNNode(); a.position = SCNVector3(0, 0.1218, 0.0046); a.addChildNode(.box(0.0012, 0.049, 0.0006, 0.0002, m, 0, 0.0245, 0)); t.addChildNode(a); needle = a
            let v = TubeView.piece("trimmer"); v.position = SCNVector3(0, AmpView.top, 0.055); world.addChildNode(v); screw = v; _ = ring(0.016, SCNVector3(0, AmpView.top + 0.009, 0.055), world); let s = Gloss.studio
            for (x, c) in [(-0.045, UInt32(0x17181A)), (0.045, 0xC9302A)] { world.addChildNode(SCNNode(Mesh.tube(Mesh.smooth([SIMD3(-0.265 + x, 0.022, 0.03), SIMD3(-0.24 + x * 0.6, 0.05, 0.12), SIMD3(-0.12, 0.10, 0.12), SIMD3(-0.105 + x * 0.2, 0.082, 0.04)], 16), 0.0016, s.skin(c, 0.5), sides: 8))) }
            clock = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.gauge() }
        default: break
        }
    }
    private func low() {
        let s = TubeView.piece("sotto"); s.position.y = Float(AmpView.lift); body.addChildNode(s)
        for q in Passo.all.prefix(n) { switch q { case .pezzo: if let c = make(q) { c.position = spot(q); body.addChildNode(c) }; case .filo(let k): body.addChildNode(wire(Filo.all[k])); case .stagno(let k): body.addChildNode(tin(Filo.all[k].path[0])); if let e = Filo.all[k].path.last { body.addChildNode(tin(e)) }; default: break } }
        guard let p = pass else { return }
        switch p {
        case .pezzo(let k): hold(p, SCNVector3(k % 2 == 0 ? -0.06 : 0.06, 0.012, 0.20), 0.03)
        case .filo(let k): let f = Filo.all[k], a = AmpView.low(f.path[0]), z = AmpView.low(f.path[f.path.count - 1]); end = ring(0.0075, SCNVector3(a.x, a.y + 0.004, a.z), world); _ = ring(0.0095, SCNVector3(z.x, z.y + 0.004, z.z), world)
        case .stagno(let k): guard let e = Filo.all[k].path.last else { break }; let q = AmpView.low(e), i = TubeView.piece("saldatore"); blob = tin(e, 0.1); world.addChildNode(blob!); _ = ring(0.010, SCNVector3(q.x, q.y + 0.002, q.z), world); i.position = SCNVector3(q.x + 0.03, q.y + 0.03, q.z + 0.03); i.eulerAngles = SCNVector3(0.75, 0, -0.5); world.addChildNode(i); iron = i; clock = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.melt() }
        case .su: _ = ring(0.03, SCNVector3(0, 0.07, 0.02), world)
        default: break
        }
    }

    // MARK: Lavori
    private func done(_ t: Double = 0) { guard !busy else { return }; busy = true; let k = n; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in guard let self, self.n == k else { return }; self.busy = false; UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); self.onDone() } }
    private func land() {
        guard let c = carry, let p = pass else { return }; carry = nil; held = false; c.removeAllActions(); c.opacity = 1; let a = SCNAction.move(to: SCNVector3(goal.x, goal.y + (upright ? 0 : 0.015), goal.z + (upright ? 0.012 : 0)), duration: 0.2), b = SCNAction.move(to: goal, duration: 0.18); a.timingMode = .easeOut; b.timingMode = .easeIn; c.runAction(.sequence([a, b]))
        let heavy: Bool = switch p { case .trafo, .uscita: true; default: false }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.37) { heavy ? Rumori.shared.thump() : Rumori.shared.click() }; done(0.45)
    }
    /// Si alza, gira su sé stesso e torna giù dall'altra parte.
    private func flip() { guard !busy else { return }; let a = SCNAction.group([.rotateBy(x: .pi / 2, y: 0, z: 0, duration: 0.45), .moveBy(x: 0, y: 0.13, z: 0, duration: 0.45)]); a.timingMode = .easeIn; body.runAction(a); done(0.45); DispatchQueue.main.asyncAfter(deadline: .now() + 0.47) { [weak self] in guard let self else { return }; self.body.removeAllActions(); self.body.eulerAngles.x = -.pi / 2; self.body.position.y = 0.13; let b = SCNAction.group([.rotateBy(x: .pi / 2, y: 0, z: 0, duration: 0.45), .moveBy(x: 0, y: -0.13, z: 0, duration: 0.45)]); b.timingMode = .easeOut; self.body.runAction(.sequence([b, .run { _ in DispatchQueue.main.async { Rumori.shared.thump() } }])) } }
    private func melt() {
        guard case .stagno(let k) = pass, let e = Filo.all[k].path.last, let i = iron, let b = blob, !busy else { return }; let q = AmpView.low(e), d = held ? 0.0 : 0.03, t = SCNVector3(q.x + d, q.y + d, q.z + d); i.position = SCNVector3(i.position.x + (t.x - i.position.x) * 0.3, i.position.y + (t.y - i.position.y) * 0.3, i.position.z + (t.z - i.position.z) * 0.3)
        warm = max(0, min(1, warm + (held ? 0.028 : -0.02))); let v = 0.1 + 1.0 * max(0, warm - 0.3) / 0.7; b.scale = SCNVector3(v, v * 0.8, v); b.geometry?.firstMaterial?.emission.contents = UIColor(hex: 0xFF7A2A, held ? warm * 0.5 : 0); Rumori.shared.loop("stagno", held && warm > 0.2 ? 0.7 : 0)
        if held, warm > 0.25, Int(warm * 100) % 9 == 0 { puff(q) }; if warm >= 1 { b.geometry?.firstMaterial?.emission.contents = UIColor.black; Rumori.shared.loop("stagno", 0); held = false; done(0.15) }
    }
    private func puff(_ q: SIMD3<Double>) { let m = SCNMaterial(), l = SCNPlane(width: 0.008, height: 0.008); m.lightingModel = .constant; m.diffuse.contents = UIColor(white: 0.85, alpha: 0.35); m.blendMode = .alpha; m.writesToDepthBuffer = false; l.cornerRadius = 0.004; l.materials = [m]; let s = SCNNode(l, q.x, q.y + 0.004, q.z); s.castsShadow = false; s.constraints = [SCNBillboardConstraint()]; world.addChildNode(s); s.runAction(.sequence([.group([.moveBy(x: CGFloat.random(in: -0.006...0.006), y: 0.035, z: 0, duration: 1.1), .scale(to: 2.6, duration: 1.1), .fadeOut(duration: 1.1)]), .removeFromParentNode()])) }
    private func gauge() {
        guard let a = needle, !busy else { return }; let v = max(0, min(1, level + sin(CACurrentMediaTime() * 9) * 0.006)), t = (50 - 100 * v) * .pi / 180; a.eulerAngles.z += (Float(t) - a.eulerAngles.z) * 0.18; screw?.eulerAngles.y = Float(-level * 9)
        good = abs(level - 0.5) < 0.07 ? good + 1.0 / 30 : 0; if good > 1.1 { done() }
    }

    // MARK: Dita
    private func floor(_ q: CGPoint, _ at: SCNVector3, _ up: Bool) -> SCNVector3? { let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = up ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((up ? at.z : at.y) - (up ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k) }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func on(_ q: CGPoint, _ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
    override func grab(_ q: CGPoint) -> Bool {
        guard let p = pass, !lit, !busy else { return false }
        switch p {
        case .filo: guard let e = end, far(q, e.worldPosition) < 60 else { return false }; held = true
        case .stagno(let k): guard let e = Filo.all[k].path.last else { return false }; let w = AmpView.low(e); guard far(q, SCNVector3(w.x, w.y, w.z)) < 90 else { return false }; held = true
        case .taratura: guard let s = screw, far(q, s.worldPosition) < 90 else { return false }; held = true; last = Double(q.x)
        case .giu, .su: return false
        default: guard let c = carry, on(q, c) || far(q, c.worldPosition) < 70, let w = floor(q, c.position, upright) else { return false }; c.removeAllActions(); c.opacity = 1; slip = SIMD2(Double(c.position.x - w.x), upright ? Double(c.position.y - w.y) : Double(c.position.z - w.z)); held = true
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    override func drag(_ q: CGPoint) {
        guard held, let p = pass, !busy else { return }; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit() }
        switch p {
        case .filo(let k):
            let f = Filo.all[k], z = AmpView.low(f.path[f.path.count - 1]); guard let w = floor(q, SCNVector3(0, z.y, 0), false) else { return }; rope?.removeFromParentNode(); let r = wire(f, to: SIMD3(Double(w.x), z.y, Double(w.z))); world.addChildNode(r); rope = r
            if hypot(Double(w.x) - z.x, Double(w.z) - z.z) < 0.009 { held = false; r.removeFromParentNode(); rope = nil; world.addChildNode(wire(f)); Rumori.shared.click(); done(0.2) }
        case .stagno: break
        case .taratura: if let l = last { level = max(0, min(1, level + (Double(q.x) - l) / 420)); last = Double(q.x) }
        default: guard let c = carry, let w = floor(q, c.position, upright) else { return }; c.position.x = w.x + Float(slip.x); if upright { c.position.y = max(0.004, w.y + Float(slip.y)) } else { c.position.z = w.z + Float(slip.y); let over = abs(c.position.x) < 0.2 && c.position.z < 0.16; c.position.y += (Float(AmpView.under(n) ? 0.05 : over ? 0.105 : 0.03) - c.position.y) * 0.35 }
        }
    }
    /// Anche il dito fermo conta: la padella e il saldatore si tengono premuti.
    override func lift(_ q: CGPoint) -> Bool { grab(q) }
    override func drop() {
        guard held, let p = pass else { return }; held = false; last = nil; if case .filo = p { rope?.removeFromParentNode(); rope = nil; return }; guard let c = carry else { return }
        let d = upright ? hypot(Double(c.position.x - goal.x), Double(c.position.y - goal.y)) : hypot(Double(c.position.x - goal.x), Double(c.position.z - goal.z)); if d < (AmpView.under(n) ? 0.03 : 0.035) { land() }
    }
    override func tap(_ q: CGPoint) { guard !lit else { return }; if pass == .giu || pass == .su { if on(q, body) { flip() } } else if let c = carry, on(q, c) { land() } }
    /// Con VoiceOver il passo si fa col pulsante.
    func force() { guard !lit, let p = pass else { return }; switch p { case .giu, .su: flip(); case .filo, .stagno, .taratura: done(); default: land() } }
}
struct AmpStage: UIViewRepresentable {
    let step: Int, on: Bool, inset: Double, force: Int, done: () -> Void
    @Environment(\.colorScheme) private var scheme
    final class Memo { var n = 0 }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> AmpView { let v = AmpView(); v.topInset = 60; v.setInset(inset, animated: false); return v }
    func updateUIView(_ v: AmpView, context: Context) { v.onDone = done; v.night(scheme == .dark || on); v.show(step, on); v.setInset(inset, animated: true); if context.coordinator.n != force { context.coordinator.n = force; v.force() } }
    static func dismantleUIView(_ v: AmpView, coordinator: Memo) { v.close() }
}
struct AmpRoom: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    /// Il lavoro resta sul banco: si riprende da dove eri.
    @State private var step: Int = {
        let a = CommandLine.arguments; if let k = a.firstIndex(of: "-passo"), a.indices.contains(k + 1), let n = Int(a[k + 1]) { return min(n, Passo.all.count) }; if a.contains("-shot") { return 0 }
        return min(Passo.all.count, max(0, UserDefaults.standard.integer(forKey: "ampli.passo")))
    }()
    @State private var on = CommandLine.arguments.contains("banco_acceso")
    @State private var high = 200.0
    @State private var push = 0
    private var pass: Passo? { Passo.all.indices.contains(step) ? Passo.all[step] : nil }
    var body: some View {
        ZStack(alignment: .bottom) {
            AmpStage(step: step, on: on, inset: high, force: push) { go(step + 1) }.ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(pass?.title ?? L("Montato")))
            VStack(alignment: .leading, spacing: 12) {
                if !on { bar }
                VStack(alignment: .leading, spacing: 4) { Text(on ? L("Si scalda") : pass?.title ?? L("Montato")).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); Text(on ? L("I filamenti diventano arancioni e dopo mezzo minuto suona. In quelli veri ci sono centinaia di volt, anche da spenti: li apre solo un tecnico.") : pass?.say ?? L("L'hai fatto tutto tu. Accendilo.")).font(.body).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                if on { BigButton(title: L("Finito"), icon: "checkmark") { dismiss() } }
                else if pass == nil { BigButton(title: L("Accendilo"), icon: "power") { withAnimation(.sala) { on = true }; UserDefaults.standard.set(0, forKey: "ampli.passo"); Notebook.shared.edit { $0.feats.insert("officina.monta") } } }
                else if UIAccessibility.isVoiceOverRunning { BigButton(title: L("Fatto")) { push += 1 } }
                else if step == 0 { Text(L("Schema semplificato: quello vero ha più fili e più pezzi.")).font(.footnote).foregroundStyle(Theme.soft) }
            }.padding(20).frame(maxWidth: 560).background(Theme.form, in: .rect(cornerRadius: Theme.round, style: .continuous)).shadow(color: .black.opacity(0.08), radius: 16, y: -3).environment(\.colorScheme, on ? .dark : scheme).padding(.horizontal, 12).padding(.bottom, 10).onGeometryChange(for: Double.self) { Double($0.size.height) } action: { high = $0 + 20 }
        }
        .background(Theme.back.ignoresSafeArea())
        .overlay(alignment: .top) { HStack { if step > 0, !on { Button { withAnimation(.sala) { go(0) } } label: { Text(L("Ricomincia")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 16).frame(minHeight: 44).background(Theme.form, in: .capsule) }.buttonStyle(.plain) }; Spacer(); CloseKey { dismiss() }.accessibilityLabel(Text(L("Chiudi"))) }.padding(16) }
        .sensoryFeedback(.success, trigger: on) { _, v in v }
    }
    private func go(_ n: Int) { withAnimation(.sala) { step = n }; if !CommandLine.arguments.contains("-shot") { UserDefaults.standard.set(n, forKey: "ampli.passo") } }
    /// Un tratto per capitolo, che si riempie passo per passo.
    private var bar: some View {
        let l = Passo.parts, all = Passo.all.count
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) { ForEach(l.indices, id: \.self) { k in let a = l[k].from, b = k + 1 < l.count ? l[k + 1].from : all, f = min(1, max(0, Double(step - a) / Double(b - a))); GeometryReader { g in Capsule().fill(Theme.ink.opacity(0.13)).overlay(alignment: .leading) { Capsule().fill(Theme.ink).frame(width: g.size.width * f) } }.frame(height: 4) } }
            Text(l.last { step >= $0.from }?.name ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.soft)
        }.accessibilityElement().accessibilityLabel(Text(L("Passo \(min(step + 1, all)) di \(all)")))
    }
}
