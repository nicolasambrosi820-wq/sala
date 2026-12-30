import SceneKit
import SwiftUI

/// Vista 3D con luci, telecamera a molla e gesti. La usano la stanza e il crossover.
class StageView: SCNView {
    /// VoiceOver non deve entrare nei pezzi 3D: mentre la scena cambia li legge a metà e l'app si chiude. Le voci stanno nei pulsanti.
    override var accessibilityElementsHidden: Bool { get { true } set {} }
    override var accessibilityElements: [Any]? { get { [] } set {} }
    override func accessibilityElementCount() -> Int { 0 }
    let world = SCNNode(), rig = SCNNode(), sun = SCNNode()
    var az = -0.56, el = 0.62, dist = 9.0, target = SIMD3<Double>(0, 0, 0)
    /// Dove guarda davvero la vista: due angoli, quanto è lontana e il punto al centro.
    private struct Pose { var az = 0.0, el = 0.0, far = 1.0, t = SIMD3<Double>(0, 0, 0)
        var right: SIMD3<Double> { SIMD3(cos(az), 0, -sin(az)) }
        var up: SIMD3<Double> { SIMD3(-sin(el) * sin(az), cos(el), -sin(el) * cos(az)) }
        var dir: SIMD3<Double> { SIMD3(cos(el) * sin(az), sin(el), cos(el) * cos(az)) }
        /// La stessa inquadratura detta come la vede l'occhio: dove sta `pin` sullo schermo e quanto è grande. Interpolando questi numeri, e non i metri, la cosa toccata va dritta dal dito al suo posto senza mai uscire.
        func seen(_ pin: SIMD3<Double>) -> SIMD8<Double> { let d = (pin - t) / max(1e-6, far); return SIMD8(az, el, log(max(1e-6, far)), (d * right).sum(), (d * up).sum(), (d * dir).sum(), 0, 0) }
        init() {}
        init(_ a: Double, _ e: Double, _ d: Double, _ p: SIMD3<Double>) { az = a; el = e; far = d; t = p }
        init(_ v: SIMD8<Double>, _ pin: SIMD3<Double>) { az = v[0]; el = v[1]; far = exp(v[2]); let a = right * v[3], b = up * v[4], c = dir * v[5]; t = pin - (a + b + c) * far }
    }
    /// L'inquadratura giusta e quanto manca per arrivarci. Quello che manca si chiude come una molla morbida: parte piano, arriva piano, e se nel mezzo cambi idea non dà strappi.
    private var rest: Pose?, now: Pose?, pin = SIMD3<Double>(0, 0, 0), drift = SIMD8<Double>(repeating: 0), rush = SIMD8<Double>(repeating: 0)
    private static let still = SIMD8<Double>(repeating: 0)
    var flying: Bool { drift != StageView.still }
    /// Da dove si guarda in questo istante, e quanto zoom manca all'arrivo.
    var eyeNow: (az: Double, el: Double) { (now?.az ?? az, now?.el ?? el) }
    var toGo: Double { abs(drift[2]) }
    private static let slow = CommandLine.arguments.contains("lento") ? 0.1 : 1.0
    private func glide(_ animated: Bool, on p: SIMD3<Double>? = nil, _ change: () -> Void) {
        let old = now; change(); hush = true; place(); hush = false
        if animated, let old, old.far < 1e4, let new = rest, new.far < 1e4, !UIAccessibility.isReduceMotionEnabled { if let p { pin = p } else if !flying { pin = middle }; drift = old.seen(pin) - new.seen(pin); place(); wake() } else { drift = StageView.still; rush = StageView.still; place() }
    }
    private var middle: SIMD3<Double> { hull.isEmpty ? target : hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count) }
    private var hush = false
    private var spin = SIMD2<Double>(0, 0), link: CADisplayLink?, last = 0.0, inset = 0.0, side = 0.0
    var maxEl = 1.5, limits = 2.0...30.0, topInset = 0.0, azLimit = Double.infinity, azMid = 0.0
    /// Se c'è, la vista tiene sempre dentro questi punti: `zoom` è quello scelto da te con le dita.
    var hull: [SIMD3<Double>] = [], zoom = 1.0
    func reframe(_ h: [SIMD3<Double>], animated: Bool, then: () -> Void = {}) { 
        // Il punto fermo è la cosa più piccola delle due: la cassa, sia quando ci vai sia quando torni indietro.
        func wide(_ q: [SIMD3<Double>]) -> Double { guard let a = q.first else { return .infinity }; return q.map { let d = $0 - a; return (d * d).sum() }.max() ?? 0 }
        let small = !hull.isEmpty && wide(hull) < wide(h) ? hull : h, p = small.reduce(SIMD3<Double>(0, 0, 0), +) / Double(max(1, small.count))
        glide(animated, on: p) { target = SIMD3(0, 0, 0); hull = h; then() }
    }

    // Seduti sul divano: la telecamera entra nella testa di chi ascolta.
    var eye: SIMD3<Double>? { didSet { if eye != nil { seatAt = eye! } } }
    var yaw = 0.0, pitch = 0.0, turned = (0.0, 0.0)
    private(set) var inside = 0.0
    private var seatAt = SIMD3<Double>(0, 1, 0), lens = 66.0, fill = SCNLight()
    var seated: Bool { eye != nil }
    /// Quanto spazio in basso è coperto dalla scheda.
    var sunk: Double { inset }
    var flank: Double { side }
    /// Da seduti, mezzo angolo che serve per vedere intere tutte e due le casse.
    var span = 0.0
    func sit(_ e: SIMD3<Double>?, facing a: Double, tilt: Double = 0, open: Double = 66, again: Bool = false, animated: Bool) {
        if e != nil, eye == nil || again { yaw = a; pitch = CommandLine.arguments.contains("travi") ? 0.5 : tilt; turned = (0, 0); lens = open }; let change = (e != nil) != (eye != nil); eye = e; guard change else { place(); return }; spin = .zero
        if animated, !UIAccessibility.isReduceMotionEnabled { wake() } else { inside = e == nil ? 0 : 1; place() }
    }
    func look(_ a: Double, _ b: Double) { guard seated else { return }; turned = (a, b); if link == nil { place() } }
    private(set) var dim: Bool?
    /// Giorno o sera: cambiano fondo, luci e quello che si riflette.
    @discardableResult func night(_ on: Bool) -> Bool {
        guard dim != on else { return false }; dim = on; Surf.night = on; let paper = Theme.stage(on); backgroundColor = paper; isOpaque = true; scene?.background.contents = paper; scene?.lightingEnvironment.contents = on ? Surf.evening : Surf.studio; scene?.lightingEnvironment.intensity = on ? 0.5 : 1.05
        fill.intensity = on ? 85 : 120; sun.light?.intensity = on ? 110 : 430; sun.light?.color = UIColor(hex: on ? 0xC3D0F0 : 0xFFF8F0); sun.light?.shadowColor = UIColor(hex: on ? 0x000000 : 0x20242A, on ? 0.4 : 0.27); setNeedsDisplay(); return true
    }

    init() {
        super.init(frame: .zero, options: nil)
        let s = SCNScene(); scene = s; backgroundColor = Theme.stage(false); isOpaque = true; s.background.contents = Theme.stage(false); s.lightingEnvironment.contents = Surf.studio; s.lightingEnvironment.intensity = 0.68
        antialiasingMode = .multisampling4X; rendersContinuously = false; preferredFramesPerSecond = 60; autoenablesDefaultLighting = false; isPlaying = false
        let c = SCNCamera(); c.fieldOfView = 20; c.projectionDirection = .vertical; c.categoryBitMask = ~2; c.zNear = 0.1; c.zFar = 120; StageView.lens(c)
        fill.type = .directional; fill.intensity = 210; fill.color = UIColor(hex: 0xFFFFFF); let fn = SCNNode(); fn.light = fill; rig.addChildNode(fn)
        rig.camera = c; s.rootNode.addChildNode(rig); pointOfView = rig; s.rootNode.addChildNode(world)
        let l = SCNLight(); l.type = .directional; l.intensity = 460; l.color = UIColor(hex: 0xFFF8F0); l.castsShadow = true; l.shadowMode = .forward; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowSampleCount = 32; l.shadowRadius = 15; l.shadowColor = UIColor(hex: 0x20242A, 0.27); l.shadowBias = 4; l.automaticallyAdjustsShadowProjection = false; l.orthographicScale = 5; l.zNear = 0.1; l.zFar = 60
        sun.light = l; s.rootNode.addChildNode(sun)
        let g = SCNPlane(width: 90, height: 90), gm = SCNMaterial(); gm.lightingModel = .shadowOnly; g.materials = [gm]; let gn = SCNNode(g, 0, -0.09, 0); gn.eulerAngles.x = -.pi / 2; gn.name = "terra"; s.rootNode.addChildNode(gn)
        let p = UIPanGestureRecognizer(target: self, action: #selector(onPan)); p.maximumNumberOfTouches = 1; let q = UIPanGestureRecognizer(target: self, action: #selector(onSlide)); q.minimumNumberOfTouches = 2; q.maximumNumberOfTouches = 2
        let z = UIPinchGestureRecognizer(target: self, action: #selector(onPinch)), t = UITapGestureRecognizer(target: self, action: #selector(onTap)), h = UILongPressGestureRecognizer(target: self, action: #selector(onHold)); h.minimumPressDuration = 0.35; h.allowableMovement = 8; [p, q, z, t, h].forEach { $0.delegate = self; addGestureRecognizer($0) }
        place()
    }
    required init?(coder: NSCoder) { fatalError() }
    /// Come una foto sviluppata: intorno a finestra, sole, lampade e fuoco la luce sbava un poco. Niente esposizione automatica: la stanza non deve cambiare tinta mentre la giri.
    static func lens(_ c: SCNCamera) { c.wantsHDR = true; c.wantsExposureAdaptation = false; c.bloomThreshold = 1.0; c.bloomIntensity = 0.55; c.bloomBlurRadius = 14 }
    /// `from` è il verso della finestra: anche le ombre fra gli oggetti vengono da lì.
    func aimSun(_ c: SIMD3<Double>, _ R: Double, _ from: (x: Double, y: Double)? = nil) { let px: Double = from.map { $0.x * 1.7 } ?? -1.1, pz: Double = from.map { $0.y * 1.7 } ?? 1.3; sun.position = SCNVector3(c.x + R * px, c.y + R * 2.1, c.z + R * pz); sun.look(at: SCNVector3(c.x, c.y, c.z)); sun.light?.orthographicScale = R; sun.light?.zFar = R * 6 }

    // Telecamera
    /// La stanza si guarda da lontano con un teleobiettivo: i muri restano dritti, come in un disegno. Il resto si guarda da vicino.
    private var tele: Double { hull.isEmpty ? 20 : 5 }
    private var fovY: Double { tele * .pi / 180 }
    func place() {
        el = max(steady ? 0.2 : 0.08, min(maxEl, el)); az = max(azMid - azLimit, min(azMid + azLimit, az)); dist = max(limits.lowerBound, min(limits.upperBound, dist)); var ox = 0.0, oy = 0.0, mid = SIMD3<Double>(0, 0, 0)
        if !hull.isEmpty { zoom = max(0.12, min(2.2, zoom)); let n = need(); calm(); mid = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count); dist = n.0 * zoom; ox = n.1; oy = n.2 }
        var dir = SIMD3(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3(-sin(el) * sin(az), cos(el), -sin(el) * cos(az))
        // Il pannello copre la parte bassa: si alza l'inquadratura della metà di quello spazio.
        let unit: Double = dist * tan(fovY / 2) / max(1, Double(bounds.height)), right = SIMD3<Double>(cos(az), 0, -sin(az))
        var t = target + mid; if hull.isEmpty { t += up * (-(inset - topInset) * unit); t += right * (side * unit) } else { t += right * (ox * zoom); t += up * (oy * zoom) }
        let end = Pose(az, el, dist, t); rest = end; if hush { return }; var far = dist; now = end
        if flying { let p = Pose(end.seen(pin) + drift, pin); now = p; far = p.far; t = p.t; dir = p.dir; up = p.up }
        rig.camera?.zNear = max(0.2, far * 0.22); rig.camera?.zFar = far * 3 + 25
        let v = inside * inside * (3 - 2 * inside); let lensNow = tele + (view() - tele) * v, reach = v > 0 ? far * tan(fovY / 2) / tan(lensNow * .pi / 360) : far; rig.camera?.fieldOfView = CGFloat(lensNow)
        var e = t + dir * reach, head = up
        if v > 0 { // tra fuori e dentro la testa si passa volando, senza salti. Lo sguardo è in piano: se si inclina, i mobili sembrano cadere. È la vista intera che si alza, vedi `SalaApp`.
            let h: Double = max(1, Double(bounds.height)), half: Double = tan(view() * .pi / 360), a: Double = yaw + turned.0 - atan(side / h * half), b: Double = max(-1.2, min(1.2, pitch + turned.1)), see = SIMD3(cos(b) * sin(a), sin(b), cos(b) * cos(a))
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
    private func view() -> Double { let wide = Double(bounds.width) / max(1, Double(bounds.height)); let least = span > 0 ? atan(tan(min(1.15, span)) / max(0.3, wide)) * 360 / .pi : 0; return max(30, min(118, max(66 + (wide < 0.8 ? 34 : 0), least) + lens - 66)) }
    /// La stanza vista come un tamburo tondo: girandola non cambia mai grandezza e non si sposta.
    private func drum(_ c: SIMD3<Double>) -> [SIMD3<Double>] {
        let R = (hull.map { hypot($0.x - c.x, $0.z - c.z) }.max() ?? 1) * 0.985, lo = hull.map(\.y).min() ?? 0, hi = hull.map(\.y).max() ?? 1; var o: [SIMD3<Double>] = []
        for k in 0..<16 { let t = Double(k) * .pi / 8 + az; for y in [lo, hi] { o.append(SIMD3(c.x + R * sin(t), y, c.z + R * cos(t))) } }; return o
    }
    /// Distanza e centro che fanno stare tutti i punti nello spazio libero, con la vista di adesso.
    var steady = false
    private func need() -> (Double, Double, Double) {
        let c = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count); guard steady else { return need(hull) }
        // Dall'alto la stanza non gira: può riempire lo schermo. Tra le due viste si passa con dolcezza.
        let round = need(drum(c)), k: Double = max(0, min(1, (el - 1.15) / 0.3)); guard k > 0 else { return round }
        let flat = need(hull); return (round.0 + (flat.0 - round.0) * k, round.1 + (flat.1 - round.1) * k, round.2 + (flat.2 - round.2) * k)
    }
    private func need(_ solid: [SIMD3<Double>]) -> (Double, Double, Double) {
        let h: Double = max(1, Double(bounds.height)), w: Double = max(1, Double(bounds.width)), tv: Double = tan(fovY / 2), tx: Double = tv * max(120, w - side - max(36, (w - side) * 0.09)) / h, ty: Double = tv * max(120, h - inset - topInset - 24) / h
        let c = hull.reduce(SIMD3<Double>(0, 0, 0), +) / Double(hull.count), dir = SIMD3<Double>(cos(el) * sin(az), sin(el), cos(el) * cos(az)), up = SIMD3<Double>(-sin(el) * sin(az), cos(el), -sin(el) * cos(az)), right = SIMD3<Double>(cos(az), 0, -sin(az))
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
        spin = .zero; glide(animated) { aim(az: a, el: e, dist: d, target: t) }
    }
    func aim(az a: Double? = nil, el e: Double? = nil, dist d: Double, target t: SIMD3<Double>) { if let a { az = a }; if let e { el = e }; if hull.isEmpty { dist = d } else { zoom = d }; target = t }
    /// Solo nelle prove: scrive dove sta guardando la vista.
    static let testing = CommandLine.arguments.contains("-demo")
    private func diary(_ t: String) { guard StageView.testing, let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appending(path: "vista.txt") else { return }; let old = (try? String(contentsOf: u, encoding: .utf8)) ?? ""; try? (old + "\(Int(CACurrentMediaTime() * 10) % 100000) \(type(of: self)) \(t) spazio \(Int(inset)) lato \(Int(side)) misure \(bounds.size) zoom \(zoom) lontano \(dist) ora \(now?.far ?? 0) molla \(drift[2]) orologio \(link != nil)\n").write(to: u, atomically: true, encoding: .utf8) }
    @discardableResult func setInset(_ v: Double, side s: Double = 0, animated: Bool) -> Bool { guard abs(v - inset) > 1 || abs(s - side) > 1 else { return false }; glide(animated) { inset = v; side = s }; diary("nuovo spazio"); return true }
    /// Quello che si vede adesso, senza la parte coperta dal titolo e dalla scheda.
    func portrait() -> UIImage? {
        let i = snapshot(), w = Double(bounds.width) - side, top = max(0, topInset - 12), h = Double(bounds.height) - inset - top + 14; guard w > 80, h > 80, let c = i.cgImage else { return nil }
        let k = Double(c.width) / max(1, Double(bounds.width)); return c.cropping(to: CGRect(x: 0, y: top * k, width: w * k, height: min(Double(bounds.height) - top, h) * k)).map { UIImage(cgImage: $0) }
    }
    /// Distanza che fa stare una sfera di raggio R nella parte libera della vista.
    func fit(_ R: Double) -> Double { let h = max(1, Double(bounds.height)), w = max(1, Double(bounds.width)), free = max(80, min(w - side, h - inset - topInset)); return R / (tan(fovY / 2) * free / h) }
    private var beat = 0.0
    /// Se l'orologio dello schermo si ferma, l'inquadratura arriva comunque dove deve.
    private func finish() {
        link?.invalidate(); link = nil; last = 0; inside = seated ? 1 : 0; drift = StageView.still; rush = StageView.still; _ = settle(9); place(); diary("fermata")
    }
    private func guardian() { DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in guard let self, self.link != nil || self.flying else { return }; if CACurrentMediaTime() - self.beat > 0.8 { self.finish() } else { self.guardian() } } }
    /// Altre cose che si muovono piano insieme alla vista: vero finché non hanno finito.
    func settle(_ dt: Double) -> Bool { false }
    func wake() { if link == nil { guardian()
         let l = CADisplayLink(target: self, selector: #selector(tick)); l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120); l.add(to: .main, forMode: .common); link = l } }
    @objc private func tick(_ l: CADisplayLink) {
        Calm.hold(0.15); beat = CACurrentMediaTime(); let now = l.targetTimestamp, dt = min(0.2, max(0.001, last > 0 ? now - last : 1 / 60)) * StageView.slow; last = now; var busy = false
        if flying {
            let w = 8.0, e = exp(-w * dt), t = (rush + drift * w) * dt; rush = (rush - t * w) * e; drift = (drift + t) * e; var left = 0.0; for i in 0..<6 { left = max(left, (abs(drift[i]) + abs(rush[i]) * 0.1) * (i < 3 ? 1 : 20)) }
            if left < 0.0008 { drift = StageView.still; rush = StageView.still } else { busy = true }
        }
        let full = seated ? 1.0 : 0.0; if inside != full { inside += (full > inside ? 1 : -1) * dt / 0.85; inside = max(0, min(1, inside)); busy = true }
        if settle(dt) { busy = true }
        if abs(spin.x) + abs(spin.y) > 0.01 { az += spin.x * dt; el += spin.y * dt; spin *= exp(-dt * 6.5); busy = true }
        place(); if !busy { link?.invalidate(); link = nil; last = 0; diary("arrivata") }
    }
    override func layoutSubviews() { super.layoutSubviews(); place() }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { link?.invalidate(); link = nil; last = 0; diary("fuori dalla finestra") } else { diary("nella finestra"); if flying { wake() } } }

    // Gesti: le sottoclassi possono prendersi il dito
    func grab(_ p: CGPoint) -> Bool { false }
    func drag(_ p: CGPoint) {}
    func drop() {}
    func tap(_ p: CGPoint) {}
    func orbited() {}
    private var holding = false
    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: self); Calm.hold(0.2)
        switch g.state {
        case .began: spin = .zero; let t = g.translation(in: self); holding = !seated && grab(CGPoint(x: p.x - t.x, y: p.y - t.y)); g.setTranslation(.zero, in: self); if holding { drag(p) }
        case .changed: if holding { drag(p) } else if seated { let t = g.translation(in: self), k = view() * .pi / 180 / max(1, Double(bounds.height)); yaw += Double(t.x) * k; pitch = max(-1.1, min(1.1, pitch + Double(t.y) * k)); g.setTranslation(.zero, in: self); place() } else { let t = g.translation(in: self); let across = abs(t.x) > abs(t.y) * 1.3; az -= t.x * 0.0044; el += t.y * 0.0036 * (across ? 0.25 : 1); g.setTranslation(.zero, in: self); place(); orbited() }
        case .ended, .cancelled: if holding { drop() } else if !seated { let v = g.velocity(in: self); spin = SIMD2(max(-5, min(5, -v.x * 0.0036)), max(-3, min(3, v.y * 0.0026))); wake() }; holding = false
        default: break
        }
    }
    @objc private func onSlide(_ g: UIPanGestureRecognizer) { guard !seated else { return }; let t = g.translation(in: self); g.setTranslation(.zero, in: self)
        let h: Double = max(1, Double(bounds.height)), k: Double = dist * tan(fovY / 2) * 2 / h, dx: Double = Double(t.x) * k, dy: Double = Double(t.y) * k / max(0.4, sin(el))
        let c: Double = cos(az), s: Double = sin(az); target.x -= c * dx + s * dy; target.z += s * dx - c * dy; place() }
    @objc private func onPinch(_ g: UIPinchGestureRecognizer) { Calm.hold(0.2); if seated { lens = max(35, min(85, lens / Double(g.scale))); g.scale = 1; place(); return }; if hull.isEmpty { dist /= g.scale } else { toward(g.location(in: self), Double(g.scale)); zoom /= g.scale }; g.scale = 1; place()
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
        let p = g.location(in: self); switch g.state { case .began: spin = .zero; holding = !seated && lift(p); if holding { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }; case .changed: if holding { drag(p) }; case .ended, .cancelled: if holding { drop() }; holding = false; default: break }
    }
    @objc private func onTap(_ g: UITapGestureRecognizer) { tap(g.location(in: self)) }
}
extension StageView: UIGestureRecognizerDelegate { func gestureRecognizer(_ a: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith b: UIGestureRecognizer) -> Bool { a is UIPinchGestureRecognizer && b is UIPanGestureRecognizer || b is UIPinchGestureRecognizer && a is UIPanGestureRecognizer } }

/// Solo nelle prove: quanto tiene fermo lo schermo ogni pezzo dell'avvio.
@MainActor enum Mark {
    static let on = CommandLine.arguments.contains("scatti"); private(set) static var list: [(String, Double, Double)] = []
    static func note(_ n: String) { if on { list.append((n, CACurrentMediaTime(), 0)) } }
    static func time<T>(_ n: String, _ f: () -> T) -> T { guard on else { return f() }; let a = CACurrentMediaTime(), r = f(), d = CACurrentMediaTime() - a; if d > 0.012 { list.append((n, a, d)) }; return r }
}
/// Solo nelle prove: quante volte e per quanto lo schermo resta fermo dopo l'apertura.
struct Hitches: View {
    private final class Clock: NSObject { var last = 0.0, zero = CACurrentMediaTime(), all: [(Double, Double)] = [], link: CADisplayLink?
        @objc func tick(_ l: CADisplayLink) { let t = CACurrentMediaTime(); if last > 0, t - last > 0.05, t - zero < 12 { all.append((last - zero, t - last)) }; last = t }
        func start() { guard link == nil else { return }; let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l } }
    @State private var clock = Clock()
    @State private var text = "..."
    var body: some View {
        Text(text).font(.system(size: 11, weight: .medium, design: .monospaced)).padding(10).background(.white).foregroundStyle(.black).padding(.top, 60).onAppear { clock.start() }
            .task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(700)); text = report() } }
    }
    private func report() -> String {
        func ms(_ v: Double) -> Int { Int(v * 1000) }
        let a: [(Double, Double)] = clock.all, long: [Double] = a.map { $0.1 }, total: Double = long.reduce(0, +), worst: Double = long.max() ?? 0
        var stops: [String] = [], parts: [String] = []
        for x in a.prefix(24) { stops.append("\(ms(x.0)): \(ms(x.1))") }
        for x in Mark.list.prefix(30) { let at: Int = ms(x.1 - clock.zero), took: Int = ms(x.2); parts.append("\(x.0) \(at): \(took)") }
        let head = "fermate \(a.count), totale \(ms(total)) ms, peggiore \(ms(worst)) ms"
        return head + "\n" + stops.joined(separator: "  ") + "\n" + parts.joined(separator: "  ")
    }
}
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
