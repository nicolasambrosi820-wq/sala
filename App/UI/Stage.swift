import SceneKit
import SwiftUI

/// Vista 3D con luci, telecamera a molla e gesti. La usano la stanza e il crossover.
class StageView: SCNView {
    let world = SCNNode(), rig = SCNNode(), sun = SCNNode()
    var az = -0.56, el = 0.62, dist = 9.0, target = SIMD3<Double>(0, 0, 0)
    private var goal: (az: Double, el: Double, dist: Double, target: SIMD3<Double>)?
    private var spin = SIMD2<Double>(0, 0), link: CADisplayLink?, last = 0.0, inset = 0.0, insetGoal = 0.0, side = 0.0, sideGoal = 0.0
    var maxEl = 1.5, limits = 2.0...30.0, topInset = 0.0, azLimit = Double.infinity, azMid = 0.0
    /// Se c'è, la vista tiene sempre dentro questi punti: `zoom` è quello scelto da te con le dita.
    var hull: [SIMD3<Double>] = [], zoom = 1.0
    /// Verso dove sta andando l'inquadratura: i punti scivolano dai vecchi ai nuovi.
    private var hullGoal: [SIMD3<Double>]?
    func reframe(_ h: [SIMD3<Double>], animated: Bool) { target = SIMD3(0, 0, 0); if animated, h.count == hull.count, !UIAccessibility.isReduceMotionEnabled { hullGoal = h; wake() } else { hullGoal = nil; hull = h; place() } }

    // Seduti sul divano: la telecamera entra nella testa di chi ascolta.
    var eye: SIMD3<Double>? { didSet { if eye != nil { seatAt = eye! } } }
    var yaw = 0.0, pitch = 0.0, turned = (0.0, 0.0)
    private(set) var inside = 0.0
    private var seatAt = SIMD3<Double>(0, 1, 0), lens = 66.0, fill = SCNLight()
    var seated: Bool { eye != nil }
    func sit(_ e: SIMD3<Double>?, facing a: Double, animated: Bool) {
        if e != nil, eye == nil { yaw = a; pitch = CommandLine.arguments.contains("travi") ? 0.5 : -0.04; turned = (0, 0); lens = 66 }; let change = (e != nil) != (eye != nil); eye = e; guard change else { place(); return }; goal = nil; spin = .zero
        if animated, !UIAccessibility.isReduceMotionEnabled { wake() } else { inside = e == nil ? 0 : 1; place() }
    }
    func look(_ a: Double, _ b: Double) { guard seated else { return }; turned = (a, b); if link == nil { place() } }
    private(set) var dim: Bool?
    /// Giorno o sera: cambiano fondo, luci e quello che si riflette.
    @discardableResult func night(_ on: Bool) -> Bool {
        guard dim != on else { return false }; dim = on; Surf.night = on; let paper = Theme.stage(on); backgroundColor = paper; isOpaque = true; scene?.background.contents = paper; scene?.lightingEnvironment.contents = on ? Surf.evening : Surf.studio; scene?.lightingEnvironment.intensity = on ? 0.5 : 1.05
        fill.intensity = on ? 50 : 120; sun.light?.intensity = on ? 110 : 430; sun.light?.color = UIColor(hex: on ? 0xC3D0F0 : 0xFFF1E0); sun.light?.shadowColor = UIColor(hex: on ? 0x000000 : 0x2A2620, on ? 0.4 : 0.27); setNeedsDisplay(); return true
    }

    init() {
        super.init(frame: .zero, options: nil)
        let s = SCNScene(); scene = s; backgroundColor = Theme.stage(false); isOpaque = true; s.background.contents = Theme.stage(false); s.lightingEnvironment.contents = Surf.studio; s.lightingEnvironment.intensity = 0.68
        antialiasingMode = .multisampling4X; rendersContinuously = false; preferredFramesPerSecond = 60; autoenablesDefaultLighting = false; isPlaying = false
        let c = SCNCamera(); c.fieldOfView = 20; c.projectionDirection = .vertical; c.categoryBitMask = ~2; c.zNear = 0.1; c.zFar = 120; c.wantsHDR = false
        fill.type = .directional; fill.intensity = 210; fill.color = UIColor(hex: 0xFFFFFF); let fn = SCNNode(); fn.light = fill; rig.addChildNode(fn)
        rig.camera = c; s.rootNode.addChildNode(rig); pointOfView = rig; s.rootNode.addChildNode(world)
        let l = SCNLight(); l.type = .directional; l.intensity = 460; l.color = UIColor(hex: 0xFFF3E4); l.castsShadow = true; l.shadowMode = .forward; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowSampleCount = 32; l.shadowRadius = 15; l.shadowColor = UIColor(hex: 0x2A2620, 0.27); l.shadowBias = 4; l.automaticallyAdjustsShadowProjection = false; l.orthographicScale = 5; l.zNear = 0.1; l.zFar = 60
        sun.light = l; s.rootNode.addChildNode(sun)
        let g = SCNPlane(width: 90, height: 90), gm = SCNMaterial(); gm.lightingModel = .shadowOnly; g.materials = [gm]; let gn = SCNNode(g, 0, -0.09, 0); gn.eulerAngles.x = -.pi / 2; gn.name = "terra"; s.rootNode.addChildNode(gn)
        let p = UIPanGestureRecognizer(target: self, action: #selector(onPan)); p.maximumNumberOfTouches = 1; let q = UIPanGestureRecognizer(target: self, action: #selector(onSlide)); q.minimumNumberOfTouches = 2; q.maximumNumberOfTouches = 2
        let z = UIPinchGestureRecognizer(target: self, action: #selector(onPinch)), t = UITapGestureRecognizer(target: self, action: #selector(onTap)), h = UILongPressGestureRecognizer(target: self, action: #selector(onHold)); h.minimumPressDuration = 0.35; h.allowableMovement = 8; [p, q, z, t, h].forEach { $0.delegate = self; addGestureRecognizer($0) }
        place()
    }
    required init?(coder: NSCoder) { fatalError() }
    func aimSun(_ c: SIMD3<Double>, _ R: Double) { sun.position = SCNVector3(c.x - R * 1.1, c.y + R * 2.1, c.z + R * 1.3); sun.look(at: SCNVector3(c.x, c.y, c.z)); sun.light?.orthographicScale = R; sun.light?.zFar = R * 6 }

    // Telecamera
    /// La stanza si guarda da lontano con un teleobiettivo: i muri restano dritti, come in un disegno. Il resto si guarda da vicino.
    private var tele: Double { hull.isEmpty ? 20 : 5 }
    private var fovY: Double { tele * .pi / 180 }
    func place() {
        el = max(steady ? 0.2 : 0.08, min(maxEl, el)); az = max(azMid - azLimit, min(azMid + azLimit, az)); dist = max(limits.lowerBound, min(limits.upperBound, dist)); var ox = 0.0, oy = 0.0, mid = SIMD3<Double>(0, 0, 0)
        if !hull.isEmpty { zoom = max(0.12, min(2.2, zoom)); let n = need(); calm(); mid = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count); dist = n.0 * zoom; ox = n.1; oy = n.2 }
        rig.camera?.zNear = max(0.2, dist * 0.22); rig.camera?.zFar = dist * 3 + 25
        let dir = SIMD3(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3(-sin(el) * sin(az), cos(el), -sin(el) * cos(az))
        // Il pannello copre la parte bassa: si alza l'inquadratura della metà di quello spazio.
        let unit: Double = dist * tan(fovY / 2) / max(1, Double(bounds.height)), right = SIMD3<Double>(cos(az), 0, -sin(az))
        let v = inside * inside * (3 - 2 * inside); let lensNow = tele + (view() - tele) * v, reach = v > 0 ? dist * tan(fovY / 2) / tan(lensNow * .pi / 360) : dist; rig.camera?.fieldOfView = CGFloat(lensNow)
        var t = target + mid; if hull.isEmpty { t += up * (-(inset - topInset) * unit); t += right * (side * unit) } else { t += right * (ox * zoom); t += up * (oy * zoom) }; var e = t + dir * reach, head = up
        if v > 0 { // tra fuori e dentro la testa si passa volando, senza salti
            let h: Double = max(1, Double(bounds.height)), half: Double = tan(view() * .pi / 360), a: Double = yaw + turned.0 - atan(side / h * half), b: Double = max(-1.2, min(1.2, pitch + turned.1)) - atan((inset - topInset * 0.5) / h * half), see = SIMD3(cos(b) * sin(a), sin(b), cos(b) * cos(a))
            e += (seatAt - e) * v; t += (seatAt + see * 2 - t) * v; head += (SIMD3(0, 1, 0) - head) * v; rig.camera?.zNear = 0.06 + max(0.14, reach * 0.22) * (1 - v)
        }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        rig.position = SCNVector3(e.x, e.y, e.z); rig.look(at: SCNVector3(t.x, t.y, t.z), up: SCNVector3(head.x, head.y, head.z), localFront: SCNVector3(0, 0, -1)); SCNTransaction.commit(); moved(); setNeedsDisplay()
    }
    func moved() {}
    /// Intera, la stanza sta sempre al centro. Da vicino ti puoi spostare, ma solo finché resta qualcosa da vedere.
    private func calm() {
        let c = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count), R = hull.map { hypot($0.x - c.x, $0.z - c.z) }.max() ?? 1, most = R * max(0, min(1, (1 - zoom) * 1.25)), l = hypot(target.x, target.z); target.y = 0
        if l > most { let k = l > 1e-9 ? most / l : 0; target.x *= k; target.z *= k }
    }
    /// In verticale serve più campo per vedere tutte e due le casse.
    private func view() -> Double { let wide = Double(bounds.width) / max(1, Double(bounds.height)); return max(30, min(96, lens + (wide < 0.8 ? 14 : 0))) }
    /// La stanza vista come un tamburo tondo: girandola non cambia mai grandezza e non si sposta.
    private func drum(_ c: SIMD3<Double>) -> [SIMD3<Double>] {
        let R = (hull.map { hypot($0.x - c.x, $0.z - c.z) }.max() ?? 1) * 0.985, lo = hull.map(\.y).min() ?? 0, hi = hull.map(\.y).max() ?? 1; var o: [SIMD3<Double>] = []
        for k in 0..<16 { let t = Double(k) * .pi / 8 + az; for y in [lo, hi] { o.append(SIMD3(c.x + R * sin(t), y, c.z + R * cos(t))) } }; return o
    }
    /// Distanza e centro che fanno stare tutti i punti nello spazio libero, con la vista di adesso.
    var steady = false
    private func need() -> (Double, Double, Double) {
        let h: Double = max(1, Double(bounds.height)), w: Double = max(1, Double(bounds.width)), tv: Double = tan(fovY / 2), tx: Double = tv * max(120, w - side - 36) / h, ty: Double = tv * max(120, h - inset - topInset - 24) / h
        let c = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count), solid = steady ? drum(c) : hull, dir = SIMD3<Double>(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3<Double>(-sin(el) * sin(az), cos(el), -sin(el) * cos(az)), right = SIMD3<Double>(cos(az), 0, -sin(az))
        let q: [SIMD3<Double>] = solid.map { let v = $0 - c; return SIMD3<Double>((v * right).sum(), (v * up).sum(), (v * dir).sum()) }
        // Centro dello spazio libero rispetto al centro della vista: il pannello sposta l'inquadratura.
        let mx: Double = -side * tv / h, my: Double = (inset - topInset) * tv / h, near: Double = (q.map(\.z).max() ?? 0) + 0.4
        var ox = 0.0, oy = 0.0, d: Double = near * 3
        for _ in 0..<40 {
            var x0 = 9e9, x1 = -9e9, y0 = 9e9, y1 = -9e9; for p in q { let k: Double = d - p.z, a: Double = (p.x - ox) / k, b: Double = (p.y - oy) / k; x0 = min(x0, a); x1 = max(x1, a); y0 = min(y0, b); y1 = max(y1, b) }
            let r: Double = max((x1 - x0) / (2 * tx), (y1 - y0) / (2 * ty)); ox += ((x0 + x1) / 2 - mx) * d; oy += ((y0 + y1) / 2 - my) * d; d = max(near, d * r)
        }
        return (d, ox, oy)
    }
    func go(az a: Double? = nil, el e: Double? = nil, dist d: Double, target t: SIMD3<Double>, animated: Bool) {
        spin = .zero
        if animated, !UIAccessibility.isReduceMotionEnabled { goal = (a ?? az, e ?? el, d, t); wake() } else { goal = nil; if let a { az = a }; if let e { el = e }; if hull.isEmpty { dist = d } else { zoom = d }; target = t; place() }
    }
    @discardableResult func setInset(_ v: Double, side s: Double = 0, animated: Bool) -> Bool { guard abs(v - insetGoal) > 1 || abs(s - sideGoal) > 1 else { return false }; insetGoal = v; sideGoal = s; if animated { wake() } else { inset = v; side = s; place() }; return true }
    /// Distanza che fa stare una sfera di raggio R nella parte libera della vista.
    func fit(_ R: Double) -> Double { let h = max(1, Double(bounds.height)), w = max(1, Double(bounds.width)), free = max(80, min(w - sideGoal, h - insetGoal - topInset)); return R / (tan(fovY / 2) * free / h) }
    private var beat = 0.0
    /// Se l'orologio dello schermo si ferma, l'inquadratura arriva comunque dove deve.
    private func finish() {
        link?.invalidate(); link = nil; last = 0; inset = insetGoal; side = sideGoal; inside = seated ? 1 : 0; if let h = hullGoal { hull = h; hullGoal = nil }
        if let g = goal { az = g.az; el = g.el; target = g.target; if hull.isEmpty { dist = g.dist } else { zoom = g.dist }; goal = nil }; place()
    }
    private func guardian() { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in guard let self, self.link != nil else { return }; if CACurrentMediaTime() - self.beat > 0.8 { self.finish() } else { self.guardian() } } }
    private func wake() { if link == nil { guardian()
         let l = CADisplayLink(target: self, selector: #selector(tick)); l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120); l.add(to: .main, forMode: .common); link = l } }
    @objc private func tick(_ l: CADisplayLink) {
        beat = CACurrentMediaTime(); let now = l.targetTimestamp, dt = min(0.2, max(0.001, last > 0 ? now - last : 1 / 60)); last = now; let k = 1 - exp(-dt * 7.5); var busy = false
        if let g = goal { az += (g.az - az) * k; el += (g.el - el) * k; if hull.isEmpty { dist += (g.dist - dist) * k } else { zoom += (g.dist - zoom) * k }; let far = abs(g.dist - (hull.isEmpty ? dist : zoom)); target += (g.target - target) * k; let r = g.target - target; if abs(g.az - az) + abs(g.el - el) + far / 10 + (r * r).sum().squareRoot() < 0.003 { goal = nil } else { busy = true } }
        let full = seated ? 1.0 : 0.0; if inside != full { inside += (full > inside ? 1 : -1) * dt / 0.85; inside = max(0, min(1, inside)); busy = true }
        if let h = hullGoal, h.count == hull.count { var far = 0.0; for i in hull.indices { let d = h[i] - hull[i]; hull[i] += d * k; far = max(far, abs(d.x) + abs(d.y) + abs(d.z)) }; if far < 0.004 { hullGoal = nil; hull = h }; busy = true }
        if abs(insetGoal - inset) > 0.5 { inset += (insetGoal - inset) * k; busy = true } else { inset = insetGoal }
        if abs(sideGoal - side) > 0.5 { side += (sideGoal - side) * k; busy = true } else { side = sideGoal }
        if goal == nil, abs(spin.x) + abs(spin.y) > 0.01 { az += spin.x * dt; el += spin.y * dt; spin *= exp(-dt * 6.5); busy = true }
        place(); if !busy { link?.invalidate(); link = nil; last = 0 }
    }
    override func layoutSubviews() { super.layoutSubviews(); place() }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { link?.invalidate(); link = nil } }

    // Gesti: le sottoclassi possono prendersi il dito
    func grab(_ p: CGPoint) -> Bool { false }
    func drag(_ p: CGPoint) {}
    func drop() {}
    func tap(_ p: CGPoint) {}
    func orbited() {}
    private var holding = false
    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: self)
        switch g.state {
        case .began: goal = nil; spin = .zero; let t = g.translation(in: self); holding = !seated && grab(CGPoint(x: p.x - t.x, y: p.y - t.y)); g.setTranslation(.zero, in: self); if holding { drag(p) }
        case .changed: if holding { drag(p) } else if seated { let t = g.translation(in: self), k = view() * .pi / 180 / max(1, Double(bounds.height)); yaw += Double(t.x) * k; pitch = max(-1.1, min(1.1, pitch + Double(t.y) * k)); g.setTranslation(.zero, in: self); place() } else { let t = g.translation(in: self); let across = abs(t.x) > abs(t.y) * 1.3; az -= t.x * 0.0044; el += t.y * 0.0036 * (across ? 0.25 : 1); g.setTranslation(.zero, in: self); place(); orbited() }
        case .ended, .cancelled: if holding { drop() } else if !seated { let v = g.velocity(in: self); spin = SIMD2(max(-5, min(5, -v.x * 0.0036)), max(-3, min(3, v.y * 0.0026))); wake() }; holding = false
        default: break
        }
    }
    @objc private func onSlide(_ g: UIPanGestureRecognizer) { guard !seated else { return }; goal = nil; let t = g.translation(in: self); g.setTranslation(.zero, in: self)
        let h: Double = max(1, Double(bounds.height)), k: Double = dist * tan(fovY / 2) * 2 / h, dx: Double = Double(t.x) * k, dy: Double = Double(t.y) * k / max(0.4, sin(el))
        let c: Double = cos(az), s: Double = sin(az); target.x -= c * dx + s * dy; target.z += s * dx - c * dy; place() }
    @objc private func onPinch(_ g: UIPinchGestureRecognizer) { if seated { lens = max(35, min(85, lens / Double(g.scale))); g.scale = 1; place(); return }; goal = nil; if hull.isEmpty { dist /= g.scale } else { toward(g.location(in: self), Double(g.scale)); zoom /= g.scale }; g.scale = 1; place()
        // Quasi intera? Torna intera: niente stanze tagliate per un soffio.
        if g.state == .ended, !hull.isEmpty, zoom > 0.8, zoom < 1.3 { go(dist: 1, target: target, animated: true) } }
    /// Lo zoom va dove sono le dita, non sempre in mezzo.
    private func toward(_ p: CGPoint, _ s: Double) {
        guard s > 1, zoom < 1.05 else { return }; let h: Double = max(1, Double(bounds.height)), k: Double = dist * tan(fovY / 2) * 2 / h * (1 - 1 / s), dx: Double = (Double(p.x) - (Double(bounds.width) - side) / 2) * k, dy: Double = (Double(p.y) - (h - inset + topInset) / 2) * k / max(0.4, sin(el)), c: Double = cos(az), q: Double = sin(az)
        target.x += c * dx + q * dy; target.z += -q * dx + c * dy
    }
    /// Tieni premuto e trascini: la cosa sotto il dito si stacca e ti segue, senza entrare in nessun menu.
    func lift(_ p: CGPoint) -> Bool { false }
    @objc private func onHold(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: self); switch g.state { case .began: goal = nil; spin = .zero; holding = !seated && lift(p); if holding { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }; case .changed: if holding { drag(p) }; case .ended, .cancelled: if holding { drop() }; holding = false; default: break }
    }
    @objc private func onTap(_ g: UITapGestureRecognizer) { tap(g.location(in: self)) }
}
extension StageView: UIGestureRecognizerDelegate { func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool { a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer || b is UIPinchGestureRecognizer && a is UIPanGestureRecognizer } }

enum Hit: Equatable { case item(Item), wall(Int), floor, nothing }

final class BoardView: StageView {
    var onPart: (String?) -> Void = { _ in }; private var last: Passive?, framed = false, size = CGSize.zero, glow: SCNNode?
    func show(_ p: Passive, selected: String?) {
        if p != last { last = p; world.childNodes.forEach { $0.removeFromParentNode() }; world.addChildNode(Objects3D.crossover(p)); aimSun(SIMD3(0, 0, 0), 3.1); if framed { frame(animated: true) } }
        glow?.removeFromParentNode(); glow = nil
        if let s = selected, let n = world.childNode(withName: s, recursively: true) { let b = n.boundingBox, R = Double(max(b.max.x - b.min.x, b.max.z - b.min.z)) / 2 + 0.07, m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xFFD60A); m.isDoubleSided = true; let r = SCNNode(Mesh.lathe([(R, 0), (R + 0.035, 0)], m, sides: 96), 0, 0.012, 0); r.castsShadow = false; n.addChildNode(r); glow = r }
        setNeedsDisplay()
    }
    func frame(animated: Bool) { azLimit = 1.1; limits = 1.5...30; go(az: -0.22, el: 0.95, dist: fit(hypot(Objects3D.boardWidth(last ?? Passive()), Objects3D.boardDepth) / 2 * 0.98), target: SIMD3(0, 0.1, 0), animated: animated) }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size { size = bounds.size; let first = !framed; framed = true; frame(animated: !first) } }
    override func tap(_ p: CGPoint) {
        for h in hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]) { var n: SCNNode? = h.node; while let q = n { if let s = q.name, s.count <= 3, s.hasPrefix("L") || s.hasPrefix("C") { onPart(s); return }; n = q.parent } }
        onPart(nil)
    }
}
