import SceneKit
import SwiftUI

/// Vista 3D con luci, telecamera a molla e gesti. La usano la stanza e il crossover.
class StageView: SCNView {
    let world = SCNNode(), rig = SCNNode(), sun = SCNNode()
    var az = -0.56, el = 0.62, dist = 9.0, target = SIMD3<Double>(0, 0, 0)
    private var goal: (az: Double, el: Double, dist: Double, target: SIMD3<Double>)?
    private var spin = SIMD2<Double>(0, 0), link: CADisplayLink?, last = 0.0, inset = 0.0, insetGoal = 0.0, side = 0.0, sideGoal = 0.0
    var maxEl = 1.5, limits = 2.0...30.0, topInset = 0.0, azLimit = Double.infinity
    /// Se c'è, la vista tiene sempre dentro questi punti: `zoom` è quello scelto da te con le dita.
    var hull: [SIMD3<Double>] = [], zoom = 1.0

    // Seduti sul divano: la telecamera entra nella testa di chi ascolta.
    var eye: SIMD3<Double>? { didSet { if eye != nil { seatAt = eye! } } }
    var yaw = 0.0, pitch = 0.0, turned = (0.0, 0.0)
    private(set) var inside = 0.0
    private var seatAt = SIMD3<Double>(0, 1, 0), lens = 66.0, fill = SCNLight()
    var seated: Bool { eye != nil }
    func sit(_ e: SIMD3<Double>?, facing a: Double, animated: Bool) {
        if e != nil, eye == nil { yaw = a; pitch = -0.04; turned = (0, 0); lens = 66 }; let change = (e != nil) != (eye != nil); eye = e; guard change else { place(); return }; goal = nil; spin = .zero
        if animated, !UIAccessibility.isReduceMotionEnabled { wake() } else { inside = e == nil ? 0 : 1; place() }
    }
    func look(_ a: Double, _ b: Double) { guard seated else { return }; turned = (a, b); if link == nil { place() } }
    private(set) var dim: Bool?
    /// Giorno o sera: cambiano fondo, luci e quello che si riflette.
    @discardableResult func night(_ on: Bool) -> Bool {
        guard dim != on else { return false }; dim = on; Surf.night = on; let c = Theme.stage(on); backgroundColor = c; scene?.background.contents = c; scene?.lightingEnvironment.contents = on ? Surf.evening : Surf.studio; scene?.lightingEnvironment.intensity = on ? 0.62 : 0.72
        fill.intensity = on ? 70 : 210; sun.light?.intensity = on ? 130 : 480; sun.light?.color = UIColor(hex: on ? 0xC3D0F0 : 0xFFF1E0); sun.light?.shadowColor = UIColor(hex: on ? 0x000000 : 0x2A2620, on ? 0.4 : 0.27); setNeedsDisplay(); return true
    }

    init() {
        super.init(frame: .zero, options: nil)
        let s = SCNScene(); scene = s; backgroundColor = UIColor(hex: 0xEEF0F3); s.background.contents = UIColor(hex: 0xEEF0F3); s.lightingEnvironment.contents = Surf.studio; s.lightingEnvironment.intensity = 0.68
        antialiasingMode = .multisampling4X; rendersContinuously = false; preferredFramesPerSecond = 60; autoenablesDefaultLighting = false; isPlaying = false
        let c = SCNCamera(); c.fieldOfView = 34; c.projectionDirection = .vertical; c.zNear = 0.1; c.zFar = 120; c.wantsHDR = false
        fill.type = .directional; fill.intensity = 210; fill.color = UIColor(hex: 0xFFFFFF); let fn = SCNNode(); fn.light = fill; rig.addChildNode(fn)
        rig.camera = c; s.rootNode.addChildNode(rig); pointOfView = rig; s.rootNode.addChildNode(world)
        let l = SCNLight(); l.type = .directional; l.intensity = 460; l.color = UIColor(hex: 0xFFF3E4); l.castsShadow = true; l.shadowMode = .forward; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowSampleCount = 32; l.shadowRadius = 15; l.shadowColor = UIColor(hex: 0x2A2620, 0.27); l.shadowBias = 4; l.automaticallyAdjustsShadowProjection = false; l.orthographicScale = 5; l.zNear = 0.1; l.zFar = 60
        sun.light = l; s.rootNode.addChildNode(sun)
        let g = SCNPlane(width: 90, height: 90), gm = SCNMaterial(); gm.lightingModel = .shadowOnly; g.materials = [gm]; let gn = SCNNode(g, 0, -0.09, 0); gn.eulerAngles.x = -.pi / 2; gn.name = "terra"; s.rootNode.addChildNode(gn)
        let p = UIPanGestureRecognizer(target: self, action: #selector(onPan)); p.maximumNumberOfTouches = 1; let q = UIPanGestureRecognizer(target: self, action: #selector(onSlide)); q.minimumNumberOfTouches = 2; q.maximumNumberOfTouches = 2
        let z = UIPinchGestureRecognizer(target: self, action: #selector(onPinch)), t = UITapGestureRecognizer(target: self, action: #selector(onTap)); [p, q, z, t].forEach { $0.delegate = self; addGestureRecognizer($0) }
        place()
    }
    required init?(coder: NSCoder) { fatalError() }
    func aimSun(_ c: SIMD3<Double>, _ R: Double) { sun.position = SCNVector3(c.x - R * 1.1, c.y + R * 2.1, c.z + R * 1.3); sun.look(at: SCNVector3(c.x, c.y, c.z)); sun.light?.orthographicScale = R; sun.light?.zFar = R * 6 }

    // Telecamera
    private var fovY: Double { 34 * .pi / 180 }
    func place() {
        el = max(0.08, min(maxEl, el)); az = max(-azLimit, min(azLimit, az)); dist = max(limits.lowerBound, min(limits.upperBound, dist)); var ox = 0.0, oy = 0.0
        if !hull.isEmpty { zoom = max(0.12, min(2.2, zoom)); let n = need(); dist = n.0 * zoom; ox = n.1; oy = n.2 }
        rig.camera?.zNear = max(0.2, dist * 0.22); rig.camera?.zFar = dist * 3 + 25
        let dir = SIMD3(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3(-sin(el) * sin(az), cos(el), -sin(el) * cos(az))
        // Il pannello copre la parte bassa: si alza l'inquadratura della metà di quello spazio.
        let unit: Double = dist * tan(fovY / 2) / max(1, Double(bounds.height)), right = SIMD3<Double>(cos(az), 0, -sin(az))
        let v = inside * inside * (3 - 2 * inside); rig.camera?.fieldOfView = CGFloat(34 + (view() - 34) * v)
        var t = target; if hull.isEmpty { t += up * (-(inset - topInset) * unit); t += right * (side * unit) } else { t += right * (ox * zoom); t += up * (oy * zoom) }; var e = t + dir * dist, head = up
        if v > 0 { // tra fuori e dentro la testa si passa volando, senza salti
            let h: Double = max(1, Double(bounds.height)), half: Double = tan(view() * .pi / 360), a: Double = yaw + turned.0 - atan(side / h * half), b: Double = max(-1.2, min(1.2, pitch + turned.1)) - atan((inset - topInset * 0.5) / h * half), see = SIMD3(cos(b) * sin(a), sin(b), cos(b) * cos(a))
            e += (seatAt - e) * v; t += (seatAt + see * 2 - t) * v; head += (SIMD3(0, 1, 0) - head) * v; rig.camera?.zNear = 0.06 + max(0.14, dist * 0.22) * (1 - v)
        }
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        rig.position = SCNVector3(e.x, e.y, e.z); rig.look(at: SCNVector3(t.x, t.y, t.z), up: SCNVector3(head.x, head.y, head.z), localFront: SCNVector3(0, 0, -1)); SCNTransaction.commit(); moved(); setNeedsDisplay()
    }
    func moved() {}
    /// In verticale serve più campo per vedere tutte e due le casse.
    private func view() -> Double { let wide = Double(bounds.width) / max(1, Double(bounds.height)); return max(30, min(96, lens + (wide < 0.8 ? 14 : 0))) }
    /// Distanza e centro che fanno stare tutti i punti nello spazio libero, con la vista di adesso.
    private func need() -> (Double, Double, Double) {
        let h: Double = max(1, Double(bounds.height)), w: Double = max(1, Double(bounds.width)), tv: Double = tan(fovY / 2), tx: Double = tv * max(120, w - side - 36) / h, ty: Double = tv * max(120, h - inset - topInset - 24) / h
        let c = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count), dir = SIMD3<Double>(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3<Double>(-sin(el) * sin(az), cos(el), -sin(el) * cos(az)), right = SIMD3<Double>(cos(az), 0, -sin(az))
        let q: [SIMD3<Double>] = hull.map { let v = $0 - c; return SIMD3<Double>((v * right).sum(), (v * up).sum(), (v * dir).sum()) }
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
    private func wake() { if link == nil { let l = CADisplayLink(target: self, selector: #selector(tick)); l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120); l.add(to: .main, forMode: .common); link = l } }
    @objc private func tick(_ l: CADisplayLink) {
        let now = l.targetTimestamp, dt = min(0.2, max(0.001, last > 0 ? now - last : 1 / 60)); last = now; let k = 1 - exp(-dt * 7.5); var busy = false
        if let g = goal { az += (g.az - az) * k; el += (g.el - el) * k; if hull.isEmpty { dist += (g.dist - dist) * k } else { zoom += (g.dist - zoom) * k }; let far = abs(g.dist - (hull.isEmpty ? dist : zoom)); target += (g.target - target) * k; let r = g.target - target; if abs(g.az - az) + abs(g.el - el) + far / 10 + (r * r).sum().squareRoot() < 0.003 { goal = nil } else { busy = true } }
        let full = seated ? 1.0 : 0.0; if inside != full { inside += (full > inside ? 1 : -1) * dt / 0.85; inside = max(0, min(1, inside)); busy = true }
        if abs(insetGoal - inset) > 0.5 { inset += (insetGoal - inset) * k; busy = true } else { inset = insetGoal }
        if abs(sideGoal - side) > 0.5 { side += (sideGoal - side) * k; busy = true } else { side = sideGoal }
        if goal == nil, abs(spin.x) + abs(spin.y) > 0.01 { az += spin.x * dt; el += spin.y * dt; spin *= exp(-dt * 5); busy = true }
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
        case .changed: if holding { drag(p) } else if seated { let t = g.translation(in: self), k = view() * .pi / 180 / max(1, Double(bounds.height)); yaw += Double(t.x) * k; pitch = max(-1.1, min(1.1, pitch + Double(t.y) * k)); g.setTranslation(.zero, in: self); place() } else { let t = g.translation(in: self); az -= t.x * 0.0062; el += t.y * 0.0052; g.setTranslation(.zero, in: self); place(); orbited() }
        case .ended, .cancelled: if holding { drop() } else if !seated { let v = g.velocity(in: self); spin = SIMD2(-v.x * 0.0062, v.y * 0.0052); wake() }; holding = false
        default: break
        }
    }
    @objc private func onSlide(_ g: UIPanGestureRecognizer) { guard !seated else { return }; goal = nil; let t = g.translation(in: self); g.setTranslation(.zero, in: self)
        let h: Double = max(1, Double(bounds.height)), k: Double = dist * tan(fovY / 2) * 2 / h, dx: Double = Double(t.x) * k, dy: Double = Double(t.y) * k / max(0.4, sin(el))
        let c: Double = cos(az), s: Double = sin(az); target.x -= c * dx + s * dy; target.z += s * dx - c * dy; place() }
    @objc private func onPinch(_ g: UIPinchGestureRecognizer) { if seated { lens = max(35, min(85, lens / Double(g.scale))); g.scale = 1; place(); return }; goal = nil; if hull.isEmpty { dist /= g.scale } else { zoom /= g.scale }; g.scale = 1; place() }
    @objc private func onTap(_ g: UITapGestureRecognizer) { tap(g.location(in: self)) }
}
extension StageView: UIGestureRecognizerDelegate { func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool { a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer || b is UIPinchGestureRecognizer && a is UIPanGestureRecognizer } }

enum Hit: Equatable { case item(Item), wall(Int), floor, nothing }

final class RoomView: StageView {
    var onTapHit: (Hit) -> Void = { _ in }, onGrab: (Item) -> Void = { _ in }, onDrag: (Item, Pt) -> Pt = { $1 }, onDrop: () -> Void = {}
    private var nodes: [Item: (sig: String, node: SCNNode)] = [:], walls: [(node: SCNNode, n: SIMD3<Double>, p: SIMD3<Double>)] = [], room: Room?, halo = SCNNode(), heatNode: SCNNode?, held: (Item, SIMD2<Double>, Double)?, framed = false, top = false
    private var roof: SCNNode?, clouds: [SCNNode] = []
    private var middle = SIMD3<Double>(0, 0, 0), radius = 3.0, faded: [Bool] = []
    var onLeaveTop: () -> Void = {}
    /// Girando dalla vista dall'alto si torna in 3D: il tasto deve saperlo.
    override func orbited() { if top, el < 1.35 { top = false; onLeaveTop() } }

    func show(_ p: Project, selected: Item?, top: Bool, night n: Bool, animated: Bool) {
        let relit = night(n); if relit || room.map({ $0.poly != p.room.poly || $0.ceiling != p.room.ceiling || $0.walls != p.room.walls || $0.floor != p.room.floor || $0.panels != p.room.panels || $0.openings != p.room.openings || $0.clouds != p.room.clouds || $0.top != p.room.top || $0.wallColor != p.room.wallColor || $0.floorColor != p.room.floorColor }) ?? true {
            let shape = room.map { $0.poly != p.room.poly || $0.ceiling != p.room.ceiling } ?? true; build(p.room); if shape, framed { frame(animated: animated) }
        }
        room = p.room; objects(p); mark(selected, p); if top != self.top { self.top = top; frame(animated: animated) }
    }
    func frame(animated: Bool) { limits = 0.5...80; go(az: top ? 0 : -0.56, el: top ? 1.5 : 0.62, dist: 1, target: middle, animated: animated) }
    private var lastSize = CGSize.zero
    override func layoutSubviews() {
        super.layoutSubviews(); guard bounds.height > 100, room != nil, bounds.size != lastSize else { return }
        lastSize = bounds.size; let first = !framed; framed = true; if first { frame(animated: false) } else { place() }
    }

    private func build(_ r: Room) {
        walls.forEach { $0.node.removeFromParentNode() }; walls = []; faded = []; clouds = []; roof = nil; world.childNodes.filter { $0.name == "floor" || $0.name == "lastra" }.forEach { $0.removeFromParentNode() }
        let b = r.bounds; middle = SIMD3((b.x0 + b.x1) / 2, r.ceiling.high * 0.5, (b.y0 + b.y1) / 2); hull = r.poly.flatMap { q in [SIMD3(q.x, -0.08, q.y), SIMD3(q.x, r.height(min(b.x1 - 0.001, max(b.x0 + 0.001, q.x)), min(b.y1 - 0.001, max(b.y0 + 0.001, q.y))), q.y)] }; let mid = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count); middle = mid; radius = hypot(hypot(b.x1 - b.x0, b.y1 - b.y0), r.ceiling.high * 0.75) / 2; aimSun(SIMD3(middle.x, r.ceiling.high * 0.3, middle.z), radius * 1.55)
        let f = SCNNode(Mesh.floor(r.poly, y: 0, Surf.wall(r.floor, r.floorColor), scale: 0.62)); f.name = "floor"; world.addChildNode(f)
        scene?.rootNode.childNode(withName: "terra", recursively: false)?.isHidden = true
        let sh = Objects3D.shade(r.poly, 0.75, 0.2); sh.position = SCNVector3((b.x0 + b.x1) / 2, -0.1, (b.y0 + b.y1) / 2); sh.name = "lastra"; world.addChildNode(sh)
        let area = r.poly.indices.reduce(0.0) { let a = r.poly[$1], c = r.poly[r.next($1)]; return $0 + a.x * c.y - c.x * a.y }, sg = area > 0 ? 1.0 : -1.0, th = 0.07, edge = Surf.pbr(0xFFFFFF, 0.7), slab = SCNMaterial(); slab.lightingModel = .constant; slab.diffuse.contents = UIColor(hex: Surf.night ? 0x2B2F36 : 0xD3D7DC); edge.isDoubleSided = true; slab.isDoubleSided = true
        // Ombra morbida dove le pareti toccano il pavimento, tagliata a 45 gradi negli angoli.
        let deep: Double = min(0.55, (r.poly.indices.map { r.length($0) }.min() ?? 1) * 0.4); func side(_ i: Int) -> SIMD2<Double> { let a = r.poly[i], b = r.poly[r.next(i)], l = max(1e-6, r.length(i)); return SIMD2(-(b.y - a.y) / l * sg, (b.x - a.x) / l * sg) }
        func inner(_ i: Int) -> SCNVector3 { let a = side((i + r.poly.count - 1) % r.poly.count), b = side(i), k: Double = 1 + (a * b).sum(), m = (a + b) / max(0.25, k) * deep; return SCNVector3(r.poly[i].x + m.x, 0.004, r.poly[i].y + m.y) }
        let gloom = Surf.dusk(Surf.night ? 0.42 : 0.2), low = Surf.dusk(Surf.night ? 0.3 : 0.1)
        for i in r.poly.indices {
            let p = r.poly[i], q = r.poly[r.next(i)], L = r.length(i); if L < 0.02 { continue }
            let ex = (q.x - p.x) / L, ey = (q.y - p.y) / L, nx = ey * sg, ny = -ex * sg, mat = r.walls.indices.contains(i) ? r.walls[i] : .muro, m = Surf.wall(mat, r.wallColor); m.isDoubleSided = true
            var walled = Mesh(), rim = Mesh(); let N = r.ceiling.kind == .flat ? 1 : 24, inN = SCNVector3(-nx, 0, -ny), outN = SCNVector3(nx, 0, ny), up = SCNVector3(0, 1, 0)
            func P(_ s: Double, _ y: Double, _ o: Double) -> SCNVector3 { SCNVector3(p.x + ex * s + nx * o, y, p.y + ey * s + ny * o) }
            func H(_ s: Double) -> Double { let t = min(L - 0.001, max(0.001, s)); return r.height(p.x + ex * t, p.y + ey * t) }
            for k in 0..<N {
                let a = L * Double(k) / Double(N), c = L * Double(k + 1) / Double(N), ha = H(a), hc = H(c), u = 0.62, uv = [CGPoint(x: a * u, y: 1 - 0), CGPoint(x: c * u, y: 1), CGPoint(x: c * u, y: 1 - hc * u), CGPoint(x: a * u, y: 1 - ha * u)]
                walled.quad(P(a, 0, 0), P(c, 0, 0), P(c, hc, 0), P(a, ha, 0), inN, uv); walled.quad(P(a, 0, th), P(c, 0, th), P(c, hc, th), P(a, ha, th), outN, uv); rim.quad(P(a, ha, 0), P(c, hc, 0), P(c, hc, th), P(a, ha, th), up, uv)
            }
            let z = [CGPoint.zero, .zero, .zero, .zero]; rim.quad(P(0, 0, 0), P(0, H(0), 0), P(0, H(0), th), P(0, 0, th), SCNVector3(-ex, 0, -ey), z); rim.quad(P(L, 0, 0), P(L, H(L), 0), P(L, H(L), th), P(L, 0, th), SCNVector3(ex, 0, ey), z)
            let n = SCNNode(); let w = SCNNode(walled.geometry(m)); w.name = "wall\(i)"; n.addChildNode(w)
            if mat.look != .open { n.addChildNode(SCNNode(rim.geometry(edge))); let s = SCNNode.box(L, 0.07, 0.036, 0.004, Surf.pbr(0xFFFFFF, 0.5), (p.x + q.x) / 2 - nx * 0.004, 0.036, (p.y + q.y) / 2 - ny * 0.004); s.eulerAngles.y = Float(-atan2(ey, ex)); n.addChildNode(s) }
            if mat.look != .open {
                let v = [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]; var s = Mesh(), t = Mesh(); s.quad(SCNVector3(p.x, 0.004, p.y), SCNVector3(q.x, 0.004, q.y), inner(r.next(i)), inner(i), up, v); t.quad(P(0, 0.07, -0.004), P(L, 0.07, -0.004), P(L, 0.62, -0.004), P(0, 0.62, -0.004), inN, v)
                n.addChildNode(SCNNode(s.geometry(gloom))); n.addChildNode(SCNNode(t.geometry(low)))
            }
            for o in r.openings where o.wall == i { let d = Objects3D.opening(o); d.position = SCNVector3(p.x + ex * o.s + nx * th / 2, 0, p.y + ey * o.s + ny * th / 2); d.eulerAngles.y = Float(atan2(-nx, -ny)); d.enumerateChildNodes { c, _ in c.castsShadow = false }; n.addChildNode(d) }
            let fabric = Surf.cloth(0xA9AFB8), wood = Surf.finish(.legno)
            for a in r.panels where a.wall == i {
                let k = a.kind.size
                if a.kind == .trappola {
                    let o = r.poly[(i + r.poly.count - 1) % r.poly.count], l2 = max(0.01, hypot(p.x - o.x, p.y - o.y)), fx = (o.x - p.x) / l2, fy = (o.y - p.y) / l2, g = 0.012, h = min(k.h, r.height(p.x - nx * 0.1 + fx * 0.02, p.y - ny * 0.1 + fy * 0.02) - 0.02); var m = Mesh()
                    let c = Pt(x: p.x + (ex + fx) * g, y: p.y + (ey + fy) * g), u = Pt(x: c.x + ex * k.w, y: c.y + ey * k.w), v = Pt(x: c.x + fx * k.w, y: c.y + fy * k.w), q0 = hypot(ex + fx, ey + fy), nn = SCNVector3((ex + fx) / max(0.01, q0), 0, (ey + fy) / max(0.01, q0)), z = [CGPoint(x: 0, y: 0), CGPoint(x: 0.7, y: 0), CGPoint(x: 0.7, y: h), CGPoint(x: 0, y: h)]
                    m.quad(SCNVector3(u.x, 0.02, u.y), SCNVector3(v.x, 0.02, v.y), SCNVector3(v.x, h, v.y), SCNVector3(u.x, h, u.y), nn, z); m.quad(SCNVector3(c.x, h, c.y), SCNVector3(u.x, h, u.y), SCNVector3(v.x, h, v.y), SCNVector3(c.x, h, c.y), up, z); fabric.isDoubleSided = true; n.addChildNode(SCNNode(m.geometry(fabric)))
                } else {
                    let s = min(max(k.w / 2, a.s), max(k.w / 2, L - k.w / 2)), x = p.x + ex * s - nx * (k.d / 2 + 0.004), y = p.y + ey * s - ny * (k.d / 2 + 0.004), b = SCNNode.box(k.w, k.h, k.d, 0.012, a.kind == .accordato ? wood : fabric, x, a.z, y); b.eulerAngles.y = Float(-atan2(ey, ex)); n.addChildNode(b)
                }
            }
            n.childNodes.forEach { $0.castsShadow = false }; world.addChildNode(n); walls.append((n, SIMD3(nx, 0, ny), SIMD3(p.x, 0, p.y)))
            var side = Mesh(); side.quad(P(0, -0.08, 0), P(L, -0.08, 0), P(L, -0.002, 0), P(0, -0.002, 0), outN, z); let sn = SCNNode(side.geometry(slab)); sn.name = "lastra"; world.addChildNode(sn)
        }
        for c in r.clouds { let n = Objects3D.cloud(c, r.height(c.x, c.y)); n.name = "lastra"; n.childNodes.forEach { $0.castsShadow = false }; world.addChildNode(n); clouds.append(n) }
        // Il soffitto si vede solo da seduti: da fuori coprirebbe la stanza.
        let lid = Surf.wall(r.top == .muro ? .gesso : r.top); lid.isDoubleSided = true; let g: SCNGeometry
        if r.ceiling.kind == .flat { g = Mesh.floor(r.poly, y: r.ceiling.high, lid, scale: 0.62) } else {
            var m = Mesh(); let N = 48, dx = (b.x1 - b.x0) / Double(N), dy = (b.y1 - b.y0) / Double(N); func at(_ x: Double, _ y: Double) -> SCNVector3 { SCNVector3(x, r.height(x, y), y) }
            for i in 0..<N { for j in 0..<N { let x = b.x0 + Double(i) * dx, y = b.y0 + Double(j) * dy; if r.contains(x + dx / 2, y + dy / 2) { m.quad(at(x, y), at(x + dx, y), at(x + dx, y + dy), at(x, y + dy), SCNVector3(0, -1, 0), [CGPoint(x: x, y: y), CGPoint(x: x + dx, y: y), CGPoint(x: x + dx, y: y + dy), CGPoint(x: x, y: y + dy)]) } } }; g = m.geometry(lid)
        }
        let n = SCNNode(g); n.name = "lastra"; n.castsShadow = false; world.addChildNode(n); roof = n; moved()
    }
    /// Le pareti tra te e la stanza spariscono con dolcezza.
    override func moved() {
        let deep = inside > 0.55; roof?.isHidden = !deep; clouds.forEach { $0.opacity = deep ? 1 : 0.55 }; nodes[.ear]?.node.isHidden = inside > 0.45
        let e = SIMD3(Double(rig.position.x), Double(rig.position.y), Double(rig.position.z))
        if faded.count != walls.count { faded = walls.map { ((e - $0.p) * $0.n).sum() > 0 } }
        for (i, w) in walls.enumerated() {
            // Serve un po' di margine per cambiare idea: di taglio la parete non sfarfalla.
            let q: Double = ((e - w.p) * w.n).sum(), edge: Double = inside > 0.4 ? 0.01 : dist * 0.05; if faded[i] ? q < -edge : q > edge { faded[i].toggle() }
            let front = faded[i], o: CGFloat = front ? 0 : 1; if w.node.opacity != o, w.node.action(forKey: front ? "via" : "torna") == nil { w.node.removeAllActions(); if framed { w.node.runAction(.fadeOpacity(to: o, duration: 0.16), forKey: front ? "via" : "torna") } else { w.node.opacity = o } }
        }
    }
    private func objects(_ p: Project) {
        var alive = Set<Item>()
        func put(_ i: Item, _ sig: String, _ at: Pt, _ rot: Double, _ make: () -> SCNNode) {
            alive.insert(i); let pos = SCNVector3(at.x, 0, at.y)
            if let o = nodes[i], o.sig == sig { if held?.0 != i { SCNTransaction.begin(); SCNTransaction.animationDuration = 0.45; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut); o.node.position = pos; o.node.eulerAngles.y = Float(rot); SCNTransaction.commit() }; return }
            nodes[i]?.node.removeFromParentNode(); let n = make(); n.position = pos; n.eulerAngles.y = Float(rot); world.addChildNode(n); nodes[i] = (sig, n)
        }
        for (k, s) in p.speakers.enumerated() {
            let i = Item.speaker(k), b = p.base(i), on = p.support(i)
            put(i, "\(p.speaker)\(p.speakerFinish)\(b)\(on == nil)", s, on.map { -Double($0.turns) * .pi / 2 } ?? atan2(p.ear.x - s.x, p.ear.y - s.y)) { let g = SCNNode(), n = Objects3D.speaker(p.speaker, p.speakerFinish, sub: false); n.position.y = Float(b); g.addChildNode(n); let sh = Objects3D.blob(p.speaker.w / 1000, p.speaker.d / 1000, 0.09, 0.34); if on != nil { sh.position.y = Float(b + 0.004) }; g.addChildNode(sh); if b > 0.12, on == nil { g.addChildNode(Objects3D.stand(b, p.speaker)) }; return g }
        }
        let look = p.subLook, port = p.subModel == nil && p.box.reflex ? p.box.port / 100 : 0
        for (k, s) in p.subs.enumerated() {
            let i = Item.sub(k), b = p.base(i), on = p.support(i)
            put(i, "\(look)\(p.subFinish)\(port)\(b)", Pt(x: s.x, y: s.y), on.map { -Double($0.turns) * .pi / 2 } ?? Double(s.turns) * .pi / 2) { let g = SCNNode(), n = Objects3D.speaker(look, p.subFinish, sub: true, port: port); n.position.y = Float(b + 0.02); g.addChildNode(n); let sh = Objects3D.blob(look.w / 1000, look.d / 1000, 0.09, 0.42); if b > 0 { sh.position.y = Float(b + 0.004) }; g.addChildNode(sh); for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.018, 0.022, Surf.pbr(0x111111, 0.8), x * (look.w / 2000 - 0.04), b + 0.011, z * (look.d / 2000 - 0.04))) } }; return g }
        }
        for e in p.extras { put(.extra(e.id), "\(e.ch)\(e.z)\(p.speakerFinish)\(p.surround)", Pt(x: e.x, y: e.y), atan2(p.ear.x - e.x, p.ear.y - e.y)) { Objects3D.extra(e, p.speakerFinish, p.surround) } }
        for f in p.room.furniture {
            let busy = Set(p.rests.values.filter { $0.on == f.id && $0.level >= 0 }.map(\.level))
            put(.furniture(f.id), "\(f.kind)\(f.w)\(f.d)\(f.h)\(f.z)\(f.shelves)\(f.low)\(f.color ?? 0)\(busy.sorted())\(f.kind == .lampada && Surf.night)", Pt(x: f.x, y: f.y), -Double(f.turns) * .pi / 2) { let g = SCNNode(), n = Objects3D.furniture(f, busy: busy); n.position.y = Float(f.z); g.addChildNode(n); if f.kind != .tappeto, !f.kind.airy, f.z < 0.4 { g.addChildNode(Objects3D.blob(f.w, f.d, 0.12, 0.34)) }; return g }
        }
        let look2 = Pt(x: p.speakers.map(\.x).reduce(0, +) / Double(max(1, p.speakers.count)), y: p.speakers.map(\.y).reduce(0, +) / Double(max(1, p.speakers.count)))
        put(.ear, "\(p.earZ)", p.ear, atan2(look2.x - p.ear.x, look2.y - p.ear.y)) { Objects3D.ear(p.earZ) }
        for (i, o) in nodes where !alive.contains(i) { o.node.removeFromParentNode(); nodes[i] = nil }
    }
    private func mark(_ i: Item?, _ p: Project) {
        halo.removeFromParentNode(); guard let i, i != .ear, let o = nodes[i]?.node else { return }
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0x0A84FF); var w = p.speaker.w / 1000, d = p.speaker.d / 1000
        if case .sub = i { w = p.subLook.w / 1000; d = p.subLook.d / 1000 }; if case .extra = i { w = 0.2; d = 0.2 }; if case .furniture(let id) = i, let f = p.room.furniture.first(where: { $0.id == id }) { w = f.w; d = f.d }
        halo = SCNNode(Mesh.tube(Mesh.outline(w + 0.12, d + 0.12, 0.07), 0.011, m, sides: 10), 0, 0.028, 0); halo.castsShadow = false; o.addChildNode(halo)
    }
    func heat(_ h: Project.Heat?, _ s: Solution?) {
        let old = heatNode; heatNode = nil; old?.runAction(.sequence([.fadeOut(duration: 0.25), .removeFromParentNode()])); guard let h, let s, h.nx > 1, h.ny > 1 else { return }
        var px = [UInt8](repeating: 0, count: h.nx * h.ny * 4)
        for (i, v) in h.v.enumerated() { guard let v else { continue }; let lo = SIMD3<Double>(238, 129, 92), md = SIMD3<Double>(247, 206, 112), hi = SIMD3<Double>(94, 196, 130), c = v < 0.5 ? lo + (md - lo) * (v * 2) : md + (hi - md) * (v * 2 - 1); px[i * 4] = UInt8(c.x); px[i * 4 + 1] = UInt8(c.y); px[i * 4 + 2] = UInt8(c.z); px[i * 4 + 3] = 255 }
        guard let d = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: h.nx, height: h.ny, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: h.nx * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: d, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; let img = UIGraphicsImageRenderer(size: CGSize(width: h.nx * 16, height: h.ny * 16), format: f).image { x in x.cgContext.interpolationQuality = .high; UIImage(cgImage: c).draw(in: CGRect(x: 0, y: 0, width: h.nx * 16, height: h.ny * 16)) }
        let w = Double(h.nx) * s.sx, l = Double(h.ny) * s.sy, g = SCNPlane(width: w, height: l), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = img; m.transparency = 0.9; m.writesToDepthBuffer = false; g.materials = [m]
        let n = SCNNode(g, s.x0 + w / 2, 0.008, s.y0 + l / 2); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; let all = SCNNode(); all.addChildNode(n)
        if let b = h.best { let k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(hex: 0xFFFFFF); k.isDoubleSided = true; for (r0, r1) in [(0.0001, 0.05), (0.13, 0.165)] { let q = SCNNode(Mesh.lathe([(r1, 0), (r0, 0)], k), b.x, 0.03, b.y); q.castsShadow = false; all.addChildNode(q) } }
        all.opacity = 0; world.addChildNode(all); all.runAction(.fadeIn(duration: 0.35)); heatNode = all
    }

    // Il suono
    private var sightNode: SCNNode?, sightStamp = -1
    func sound(_ s: Sight?, _ p: Project) {
        guard let s else { if sightNode != nil { sightNode?.removeAllActions(); sightNode?.removeFromParentNode(); sightNode = nil; sightStamp = -1; run() }; return }
        guard s.stamp != sightStamp else { return }; sightStamp = s.stamp; sightMode = s.mode; sightNode?.removeAllActions(); sightNode?.removeFromParentNode(); sightNode = nil; var n: SCNNode?
        switch s.mode {
        case .colpo: n = s.pulse.map(Sight3D.wave)
        case .nota: n = s.tones.map { let m = NoteMap($0, s.tone); return Sight3D.map(m, p.fixSeat(m)?.to) }
        case .alti: n = Sight3D.beams(p, s.tone)
        case .rimbalzi: n = Sight3D.rays(s.echoes, p)
        }
        if let n { world.addChildNode(n); sightNode = n; lower() }; run()
    }
    private func run() { let on = sightNode != nil || filmNode != nil; rendersContinuously = on; isPlaying = on; setNeedsDisplay() }
    /// Da seduti il telo dell'onda sta all'altezza degli occhi e non si vedrebbe: scende sotto di te.
    private func lower() { sightNode?.position.y = seated && (sightMode == .colpo || sightMode == .nota) ? -0.6 : 0 }
    private var sightMode: SightMode?
    func seat(_ p: Project, _ on: Bool, animated: Bool) { let f = p.front; sit(on ? SIMD3(p.ear.x, p.earZ, p.ear.y) : nil, facing: atan2(f.x, f.y), animated: animated); lower(); guard on != watching else { return }; watching = on; if on { gyro.start { [weak self] a, b in self?.look(a, b) } } else { gyro.stop() } }
    private let gyro = Gyro(); private var watching = false
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { gyro.stop(); watching = false } }
    // La scena del film
    private var filmNode: SCNNode?, film: Show?
    func film(_ w: Show?, _ p: Project) { guard w != film else { return }; film = w; filmNode?.removeAllActions(); filmNode?.removeFromParentNode(); filmNode = nil; if let w { let n = Film3D.scene(w, p); world.addChildNode(n); filmNode = n }; run() }

    // Tocchi
    private func hit(_ p: CGPoint) -> (Hit, SCNVector3) {
        let all = hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue, .ignoreHiddenNodes: true, .boundingBoxOnly: false])
        for h in all {
            var n: SCNNode? = h.node; while let q = n { if let i = nodes.first(where: { $0.value.node === q })?.key { return (.item(i), h.worldCoordinates) }; n = q.parent }
            if let name = h.node.name { if name == "floor" { break }; if name == "lastra", inside > 0.5 { continue }; if name.hasPrefix("wall"), let k = Int(name.dropFirst(4)), (h.node.parent?.opacity ?? 0) > 0.5 { return (.wall(k), h.worldCoordinates) } }
        }
        // La sfera è piccola: basta toccarla vicino.
        if !seated, let e = nodes[.ear]?.node { for y in [0.0, 0.5, 1.0] { let q = projectPoint(SCNVector3(e.position.x, Float(y) * (e.childNodes.first?.position.y ?? 1), e.position.z)); if hypot(Double(q.x) - p.x, Double(q.y) - p.y) < 26 { return (.item(.ear), SCNVector3(e.position.x, 0, e.position.z)) } } }
        return (all.contains { $0.node.name == "floor" } ? .floor : .nothing, SCNVector3Zero)
    }
    private func ground(_ p: CGPoint, _ y: Double) -> SIMD2<Double>? {
        let a = unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 0)), b = unprojectPoint(SCNVector3(Float(p.x), Float(p.y), 1)), dy = Double(b.y - a.y); guard abs(dy) > 1e-6 else { return nil }; let t = (y - Double(a.y)) / dy; guard t > 0 else { return nil }
        return SIMD2(Double(a.x) + Double(b.x - a.x) * t, Double(a.z) + Double(b.z - a.z) * t)
    }
    override func grab(_ p: CGPoint) -> Bool {
        guard case (.item(let i), let w) = hit(p), let n = nodes[i]?.node, let g = ground(p, Double(w.y)) else { return false }
        held = (i, SIMD2(g.x - Double(n.position.x), g.y - Double(n.position.z)), Double(w.y)); onGrab(i); return true
    }
    override func drag(_ p: CGPoint) {
        guard let h = held, let n = nodes[h.0]?.node, let g = ground(p, h.2) else { return }
        let q = onDrag(h.0, Pt(x: g.x - h.1.x, y: g.y - h.1.y)); SCNTransaction.begin(); SCNTransaction.disableActions = true; n.position = SCNVector3(q.x, 0, q.y); SCNTransaction.commit(); setNeedsDisplay()
    }
    override func drop() { held = nil; onDrop() }
    override func tap(_ p: CGPoint) { onTapHit(hit(p).0) }
}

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
