import SceneKit
import SwiftUI

extension Mesh {
    /// Superficie morbida tra sezioni vicine, con le normali calcolate dalla forma.
    static func loft(_ rings: [[SIMD3<Double>]], _ m: SCNMaterial, closed: Bool = true) -> SCNGeometry {
        var o = Mesh(); let n = rings.count, c = rings[0].count; var acc = [SIMD3<Double>](repeating: SIMD3(0, 0, 0), count: n * c)
        let flat = rings.flatMap { $0 }; func face(_ a: Int, _ b: Int, _ d: Int) { let q = cross(flat[b] - flat[a], flat[d] - flat[a]); acc[a] += q; acc[b] += q; acc[d] += q; o.idx += [Int32(a), Int32(b), Int32(d)] }
        for i in 0..<(n - 1) { for j in 0..<(closed ? c : c - 1) { let a = i * c + j, b = i * c + (j + 1) % c, d = a + c, e = b + c; face(a, b, d); face(b, e, d) } }
        let mid = flat.reduce(SIMD3<Double>(0, 0, 0), +) / Double(flat.count)
        for (k, p) in flat.enumerated() { var q = acc[k]; let l = max(1e-12, (q * q).sum().squareRoot()); q /= l; if (q * (p - mid)).sum() < 0 { q *= -1 }; o.p.append(SCNVector3(p.x, p.y, p.z)); o.n.append(SCNVector3(q.x, q.y, q.z)); o.uv.append(CGPoint(x: Double(k % c) / Double(c), y: Double(k / c) / Double(n))) }
        m.isDoubleSided = true; return o.geometry(m)
    }
}

/// Auto di base disegnata dal codice: carrozzeria di vetro, dentro si vede tutto.
enum Car3D {
    /// Profilo laterale: dove cominciano e finiscono i vetri, da muso a coda.
    private static func glass(_ k: CarKind) -> (a: Double, b: Double, c: Double, d: Double) { switch k { case .utilitaria: (0.2, 0.37, 0.87, 0.985); case .compatta: (0.27, 0.43, 0.82, 0.975); case .berlina: (0.27, 0.43, 0.68, 0.87); case .familiare: (0.27, 0.42, 0.91, 0.985); case .suv: (0.25, 0.41, 0.88, 0.985); case .furgone: (0.1, 0.23, 0.96, 0.995) } }
    private static func line(_ p: [(Double, Double)], _ t: Double) -> Double { if t <= p[0].0 { return p[0].1 }; for i in 1..<p.count where t <= p[i].0 { let u = (t - p[i - 1].0) / (p[i].0 - p[i - 1].0), s = u * u * (3 - 2 * u); return p[i - 1].1 + (p[i].1 - p[i - 1].1) * s }; return p[p.count - 1].1 }
    private static func ring(_ x: Double, _ hw: Double, _ y0: Double, _ y1: Double, _ e: Double) -> [SIMD3<Double>] { (0..<48).map { j in let a = Double(j) / 48 * 2 * .pi, c = cos(a), s = sin(a), px = pow(abs(c), 2 / e) * (c < 0 ? -1 : 1), py = pow(abs(s), 2 / e) * (s < 0 ? -1 : 1); return SIMD3(x, (y0 + y1) / 2 + (y1 - y0) / 2 * py, hw * px) } }
    static func belt(_ k: CarKind) -> Double { k == .suv ? 1.05 : k == .furgone ? 1.1 : 0.93 }
    static func body(_ c: CarKind, _ size: (l: Double, w: Double, h: Double, base: Double)) -> SCNNode {
        let g = SCNNode(), (L, W, H, B) = size, q = glass(c), yb = belt(c), low = c == .suv ? 0.3 : c == .furgone ? 0.26 : 0.22, hood = c == .furgone ? yb * 0.92 : yb * 0.86
        // Carrozzeria velata: non deve coprire casse, sub e sedili. La forma la danno i contorni.
        let paint = SCNMaterial(), pane = SCNMaterial(), edge = Surf.pbr(0x4A4744, 0.4); for (m, c, a) in [(paint, UInt32(0xA39A8E), 0.2), (pane, 0xC9C6C0, 0.16)] { m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: c); m.transparency = CGFloat(a); m.writesToDepthBuffer = false }
        func veil(_ n: SCNNode) { n.renderingOrder = 20; n.castsShadow = false; g.addChildNode(n) }
        func trace(_ p: [SIMD3<Double>], _ r: Double = 0.009) { let n = SCNNode(Mesh.tube(p, r, edge, sides: 8)); n.castsShadow = false; g.addChildNode(n) }
        let top: [(Double, Double)] = [(0, yb * 0.62), (0.035, yb * 0.74), (q.a * 0.9, hood), (q.b, yb), (q.c, yb + 0.03), (0.97, c == .berlina ? yb * 1.0 : yb), (1, yb * 0.72)], wide: [(Double, Double)] = [(0, 0.74), (0.07, 0.93), (0.22, 1), (0.84, 1), (0.95, 0.94), (1, 0.8)], under: [(Double, Double)] = [(0, low + 0.14), (0.08, low), (0.9, low), (1, low + 0.16)]
        let shell = (0...60).map { i -> [SIMD3<Double>] in let t = Double(i) / 60; return ring(-L / 2 + L * t, W / 2 * line(wide, t), line(under, t), line(top, t), 5) }; veil(SCNNode(Mesh.loft(shell, paint)))
        // Muso e coda chiusi.
        for (e, dir) in [(shell[0], -1.0), (shell[60], 1)] { let m = e.reduce(SIMD3<Double>(0, 0, 0), +) / Double(e.count); veil(SCNNode(Mesh.loft([e, e.map { m + ($0 - m) * 0.6 + SIMD3(dir * 0.02, 0, 0) }, e.map { m + ($0 - m) * 0.01 + SIMD3(dir * 0.025, 0, 0) }], paint))) }
        let roof: [(Double, Double)] = [(q.a, yb * 0.84), (q.b, H - 0.03), ((q.b + q.c) / 2, H), (q.c, H - 0.05), (q.d, yb * 0.96)]
        let cabin = (0...44).map { i -> [SIMD3<Double>] in let t = q.a + (q.d - q.a) * Double(i) / 44, y0 = yb * 0.82, h = max(y0 + 0.01, line(roof, t)), hw = W / 2 * line(wide, t) * 0.95; return (0..<40).map { j in let u = Double(j) / 39 * .pi, s = sin(u), co = cos(u), lift = pow(s, 0.45), w = hw * (1 - 0.2 * lift * min(1, (h - y0) / 0.4)); return SIMD3(-L / 2 + L * t, y0 + (h - y0) * lift, w * pow(abs(co), 0.45) * (co < 0 ? -1 : 1)) } }
        veil(SCNNode(Mesh.loft(cabin, pane, closed: false)))
        for s in [-1.0, 1] {
            func side(_ y: [(Double, Double)], _ a: Double, _ b: Double, _ k: Double) -> [SIMD3<Double>] { (0...40).map { i in let t = a + (b - a) * Double(i) / 40; return SIMD3(-L / 2 + L * t, line(y, t), s * W / 2 * line(wide, t) * k) } }
            trace(side(top, 0, 1, 0.93), 0.011); trace(side(under, 0, 1, 0.93), 0.011); trace(side(roof, q.a, q.d, 0.72))
            for t in [q.b + 0.02, (q.b + q.c) / 2 + 0.03] { let z = s * W / 2 * line(wide, t); trace([SIMD3(-L / 2 + L * t, low + 0.12, z * 0.985), SIMD3(-L / 2 + L * t, line(top, t), z * 0.95), SIMD3(-L / 2 + L * (t + 0.01), line(roof, t), z * 0.74)], 0.007) }
        }
        for t in [q.b, q.c] { let z = W / 2 * line(wide, t) * 0.74, y = line(roof, t); trace([SIMD3(-L / 2 + L * t, y, -z), SIMD3(-L / 2 + L * t, y + 0.015, 0), SIMD3(-L / 2 + L * t, y, z)]) }
        for t in [0.0, 1] { let z = W / 2 * line(wide, t) * 0.93; for y in [line(top, t), line(under, t)] { trace([SIMD3(-L / 2 + L * t, y, -z), SIMD3(-L / 2 + L * t, y, z)], 0.011) } }
        let white = SCNMaterial(), red = SCNMaterial(); for (m, v) in [(white, UInt32(0xFFF8E8)), (red, 0xE0352B)] { m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: v) }
        for s in [-1.0, 1] { g.add(.box(0.05, 0.07, W * 0.19, 0.03, white, -L / 2 + 0.015, yb * 0.62, s * W * 0.27), .box(0.05, 0.1, W * 0.16, 0.03, red, L / 2 - 0.01, yb * 0.7, s * W * 0.3)) }
        // Ruote
        let r = c == .suv || c == .furgone ? 0.35 : 0.31, tyre = Surf.pbr(0x222326, 0.75), rim = Surf.pbr(0xC9CDD2, 0.25, metal: 0.9)
        for x in [-B / 2 - 0.05, B / 2 - 0.05] { for s in [-1.0, 1] { let w = SCNNode(); let t = SCNNode(Mesh.lathe([(r * 0.62, -0.1), (r * 0.94, -0.1), (r, -0.06), (r, 0.06), (r * 0.94, 0.1), (r * 0.62, 0.1)], tyre)), d = SCNNode(Mesh.lathe([(0.001, 0.075), (r * 0.14, 0.08), (r * 0.5, 0.06), (r * 0.64, 0.095)], rim)); for i in 0..<5 { let k = SCNNode.box(r * 0.52, 0.03, 0.06, 0.012, rim, 0, 0.082, 0); let h = SCNNode(); k.position.x = Float(r * 0.34); h.addChildNode(k); h.eulerAngles.y = Float(Double(i) * 2 * .pi / 5); w.addChildNode(h) }; w.add(t, d); w.eulerAngles.x = Float(s * .pi / 2); w.position = SCNVector3(x, r, s * (W / 2 - 0.09)); g.addChildNode(w) } }
        // Interni
        let trim = Surf.cloth(0x4B4845), seat = Surf.cloth(0xB9B2A8), floor = Surf.cloth(0x8A8278), fx = -L / 2 + L * q.b + 0.45, rx = fx + (c == .utilitaria ? 0.72 : 0.86)
        g.addChildNode(.box(L * 0.8, 0.04, W * 0.84, 0.02, floor, L * 0.04, low + 0.1, 0)); g.addChildNode(.box(0.34, 0.22, W * 0.8, 0.09, trim, -L / 2 + L * q.b - 0.12, yb - 0.1, 0))
        func chair(_ x: Double, _ z: Double, _ w: Double) { let n = SCNNode(); n.add(.box(0.5, 0.16, w, 0.07, seat, 0, low + 0.3, 0), .box(0.15, 0.62, w * 0.96, 0.07, seat, 0.28, low + 0.62, 0), .box(0.1, 0.17, min(w * 0.55, 0.28), 0.045, seat, 0.35, low + 1.02, 0)); n.childNodes[1].eulerAngles.z = -0.2; n.position = SCNVector3(x, 0, z); g.addChildNode(n) }
        chair(fx, -W * 0.2, 0.48); chair(fx, W * 0.2, 0.48); if c != .furgone { chair(rx, 0, W * 0.72) }
        let wheel = SCNTorus(ringRadius: 0.17, pipeRadius: 0.014); wheel.materials = [tyre]; let v = SCNNode(wheel, fx - 0.5, yb - 0.02, W * 0.2); v.eulerAngles.z = 1.15; g.addChildNode(v)
        return g
    }
    struct Spots { var front: SIMD3<Double>; var rear: SIMD3<Double>; var tweeter: SIMD3<Double>; var trunk: SIMD3<Double> }
    static func spots(_ car: Car) -> Spots { let c = car.kind, (L, W, _, _) = car.size, side = car.spec?.side == true, high = car.spec?.high ?? .typical, q = glass(c), fx = -L / 2 + L * q.b, low = c == .suv || c == .furgone ? 0.55 : 0.46; return Spots(front: SIMD3(fx + 0.12, low, W / 2 - 0.1), rear: SIMD3(fx + (side ? 1.3 : 1.12), low + (side ? 0.2 : 0.04), W / 2 - (side ? 0.14 : 0.1)), tweeter: high == .dash ? SIMD3(fx - 0.22, belt(c) + 0.04, W / 2 - 0.32) : high == .handle ? SIMD3(fx + 0.16, belt(c) - 0.12, W / 2 - 0.1) : SIMD3(fx - 0.08, belt(c) + 0.06, W / 2 - 0.16), trunk: SIMD3(L / 2 - (c == .furgone ? 0.8 : 0.55), c == .suv || c == .furgone ? 0.5 : 0.42, 0)) }
}

final class CarView: StageView {
    private var sig = "", kind: String?, parts = SCNNode(), framed = false, size = CGSize.zero
    var onPart: (String) -> Void = { _ in }
    func show(_ p: Project) {
        guard let c = p.car else { return }
        let shape = c.kind.rawValue + (c.model ?? "")
        if shape != kind {
            kind = shape; world.childNodes.forEach { $0.removeFromParentNode() }; world.addChildNode(Car3D.body(c.kind, c.size)); let (L, W, H, _) = c.size; var pts: [SIMD3<Double>] = []; for x in [-0.5, 0.5] { for z in [-0.5, 0.5] { pts.append(SIMD3(x * L, 0, z * W)); pts.append(SIMD3(x * L, H, z * W)) } }; hull = pts; aimSun(SIMD3(0, H / 2, 0), 3.4); scene?.rootNode.childNode(withName: "terra", recursively: false)?.isHidden = true
            let sh = Objects3D.blob(L * 0.94, W * 0.9, 0.5, 0.42); sh.position = SCNVector3(0, 0.004, 0); world.addChildNode(sh); world.addChildNode(parts); waveNode = nil; waveKey = 0; sig = ""; limits = 0.5...60; if framed { go(dist: 1, target: middleOfCar, animated: true) } else { target = middleOfCar }
        }
        let look = p.subLook, s = "\(c.rear)\(c.tweeter)\(c.sub)\(look)\(p.subFinish)\(c.woofer.sd)\(c.rearW.sd)\(p.box.port)\(p.box.reflex)"; guard s != sig else { return }; sig = s; parts.childNodes.forEach { $0.removeFromParentNode() }
        let at = Car3D.spots(c), d = min(0.27, (c.woofer.sd / .pi).squareRoot() * 0.02 * 1.4), back = min(0.25, (c.rearW.sd / .pi).squareRoot() * 0.02 * 1.4)
        for z in [-1.0, 1] {
            func put(_ q: SIMD3<Double>, _ dia: Double, _ tw: Bool, _ name: String) { let n = SCNNode(), dr = Objects3D.driver(dia, tw ? .dome : nil, Brand(cone: 0xF0F0EC)); dr.eulerAngles.y = Float(z > 0 ? Double.pi : 0); n.addChildNode(dr); let r = tw ? dia * 1.5 : dia * 0.6, ring = SCNNode(Mesh.lathe([(r, 0), (r + (tw ? 0.012 : 0.02), 0)], glow)), halo = SCNNode(Mesh.lathe([(r + 0.012, 0), (r + 0.06, 0)], aura)); for k in [ring, halo] { k.eulerAngles.x = .pi / 2; k.position.z = Float(-z * 0.03); k.castsShadow = false; k.renderingOrder = 40; n.addChildNode(k) }; n.position = SCNVector3(q.x, q.y, q.z * z); n.name = name; parts.addChildNode(n) }
            put(at.front, d, false, "porte"); if c.rear { put(at.rear, back, false, "porte") }; if c.tweeter { put(at.tweeter, 0.045, true, "porte") }
        }
        if c.sub { let n = Objects3D.speaker(look, p.subFinish, sub: true, port: p.subModel == nil && p.box.reflex && !p.box.slotted ? p.box.port / 100 : 0); let g = SCNNode(); g.addChildNode(n); g.eulerAngles.y = .pi / 2; g.position = SCNVector3(at.trunk.x, at.trunk.y, at.trunk.z); g.name = "sub"; let w = look.w / 1000, l = look.d / 1000; for (o, m) in [(0.03, glow), (0.055, aura)] { let k = SCNNode(Mesh.tube(Mesh.outline(w + o * 2, l + o * 2, 0.05), o == 0.03 ? 0.009 : 0.02, m, sides: 10), 0, 0.01, 0); k.castsShadow = false; k.renderingOrder = 40; g.addChildNode(k) }; parts.addChildNode(g) }
        setNeedsDisplay()
    }
    /// L'onda nell'abitacolo: esce dalle porte e riempie l'aria.
    private var waveNode: SCNNode?, waveKey = 0.0
    func wave(_ w: Bubble?, _ c: Car?) {
        let k = w.map { $0.long + $0.ear * 100 + Double($0.near.v.count) } ?? 0; guard k != waveKey else { return }; waveKey = k; waveNode?.removeAllActions(); waveNode?.removeFromParentNode(); waveNode = nil
        if let w, let c { let n = SCNNode(); n.addChildNode(Sight3D.front(w, speed: 0.55, start: 0.1)); let q = Cabin.inside(c), low = c.kind == .suv ? 0.3 : c.kind == .furgone ? 0.26 : 0.22; n.position = SCNVector3(Car3D.spots(c).front.x - 0.42, low, -q.w / 2); world.addChildNode(n); waveNode = n }
        rendersContinuously = waveNode != nil; isPlaying = waveNode != nil; setNeedsDisplay()
    }
    private var aura: SCNMaterial { let m = glow; m.transparency = 0.28; m.writesToDepthBuffer = false; return m }
    private var glow: SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xD9531E); m.isDoubleSided = true; return m }
    private var middleOfCar: SIMD3<Double> { SIMD3(0, 0, 0) }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size { size = bounds.size; if !framed { framed = true; go(az: -0.75, el: 0.42, dist: 1, target: middleOfCar, animated: false) } } }
    override func tap(_ p: CGPoint) { for h in hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]) { var n: SCNNode? = h.node; while let q = n { if let s = q.name, s == "porte" || s == "sub" { onPart(s); return }; n = q.parent } } }
}
struct CarStage: UIViewRepresentable {
    var inset: Double, side: Double
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> CarView { let v = CarView(), s = store; v.topInset = context.environment.dynamicTypeSize.isAccessibilitySize ? 132 : 100; v.setInset(inset, side: side, animated: false); v.onPart = { _ in s.panel = .system }; return v }
    func updateUIView(_ v: CarView, context: Context) { _ = Rete.shared.fresh; v.setInset(inset, side: side, animated: true); v.night(scheme == .dark); v.show(store.project); v.wave(store.cabin, store.project.car) }
}

/// Curva dell'auto, seduti davanti.
struct CarCurveView: View {
    var full = false
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, c = p.car ?? Car(), q = c.curve(p.woofer, p.box), m = zip(Car.freqs, q.sum).filter { $0.0 > 40 && $0.0 < 200 }.map(\.1), mean = m.reduce(0, +) / Double(max(1, m.count))
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(c.sub ? L("Bassi da \(num(c.depth(p.woofer, p.box), 0)) Hz") : L("Senza sub, da \(num(c.depth(p.woofer, p.box), 0)) Hz")).font(full ? .headline : .subheadline.weight(.semibold)); Spacer(); if full { Text(L("abitacolo +\(num(max(0, c.boost(30)), 0)) dB a 30 Hz")).font(.footnote).foregroundStyle(Theme.soft) } }
            Canvas { x, s in
                let l: Double = full ? 28 : 0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - (full ? 20 : 0); func X(_ f: Double) -> Double { l + W * log(f / 16) / log(200.0 / 16) }; func Y(_ d: Double) -> Double { let t: Double = (16 - max(-26, min(16, d - mean))) / 42; return H * t }
                if full { for d in [-20.0, -10, 0, 10] { var g = Path(); g.move(to: CGPoint(x: l, y: Y(d + mean))); g.addLine(to: CGPoint(x: Double(s.width), y: Y(d + mean))); x.stroke(g, with: .color(.primary.opacity(0.08))); x.draw(Text(num(d, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d + mean)), anchor: .trailing) }; for f in [30.0, 50, 100, 160] { x.draw(Text(num(f, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) } }
                func path(_ v: [Double]) -> Path { var g = Path(); for i in v.indices { let z = CGPoint(x: X(Car.freqs[i]), y: Y(v[i])); if i == 0 { g.move(to: z) } else { g.addLine(to: z) } }; return g }
                if full { if c.sub { x.stroke(path(q.sub), with: .color(.orange.opacity(0.8)), style: StrokeStyle(lineWidth: 1.6, dash: [5, 4])) }; x.stroke(path(q.front), with: .color(.gray), style: StrokeStyle(lineWidth: 1.6, dash: [5, 4])) }
                x.stroke(path(q.sum), with: .color(Theme.touch), style: StrokeStyle(lineWidth: full ? 2.8 : 2.4, lineCap: .round, lineJoin: .round))
            }.frame(height: full ? 150 : 46)
            if full { Text(L("Arancione il totale, arancio il sub, grigio le porte")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .accessibilityElement(children: .combine)
    }
}
struct CarPanel: View {
    @Environment(Store.self) private var store
    private var car: Car { store.project.car ?? Car() }
    var body: some View {
        PanelForm {
            Section { NavigationLink { CarCatalog() } label: { choice } }
            if let s = car.spec { stock(s) }
            Section { kinds } header: { Text(L("Non c'è? Scegli il tipo")) }
            inside
            Section { Toggle(L("Porte insonorizzate"), isOn: silent) } footer: { Text(L("Chiudere i buchi della lamiera e mettere l'antivibrante: è la spesa che rende di più, gli altoparlanti davanti ritrovano i bassi.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private var silent: Binding<Bool> { Binding(get: { store.project.car?.silent ?? false }, set: { v in withAnimation { store.edit { $0.car?.silent = v } } }) }
    private var choice: some View {
        let s = car.spec, title: String = s.map { $0.id } ?? L("Scegli la tua auto"), detail: String = s?.years ?? L("\(CarSpec.all.count) modelli, con gli altoparlanti di serie")
        return IconRow(title: title, detail: detail, icon: "car.fill")
    }
    private func stock(_ s: CarSpec) -> some View {
        let front: String = num(Double(s.front) / 10) + L(" cm, nelle porte"), place: String = s.side ? L("nei fianchi") : L("nelle porte"), rear: String = s.rear == 0 ? L("Non indicati") : num(Double(s.rear) / 10) + " cm, " + place
        let note: String = CarSpec.credit + L(" Come suonano non lo pubblica nessuno: il 16,5 cm parte da un altoparlante di serie misurato davvero, gli altri sono valori tipici per la taglia.")
        return Section { LabeledContent(L("Davanti"), value: front); LabeledContent(L("Dietro"), value: rear); LabeledContent("Tweeter", value: s.high.name) } header: { Text(L("Di serie")) } footer: { Text(note).font(.footnote).foregroundStyle(Theme.soft) }
    }
    private var kinds: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) { ForEach(CarKind.allCases) { k in Button { withAnimation { store.edit { $0.car?.kind = k; $0.car?.model = nil } } } label: { tile(k) }.buttonStyle(.plain) } }
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear)
    }
    private func tile(_ k: CarKind) -> some View {
        let on: Bool = k == car.kind && car.spec == nil, icon: String = k == .suv ? "suv.side.fill" : k == .furgone ? "truck.box.fill" : "car.side.fill"
        return VStack(spacing: 6) { Image(systemName: icon).font(.title2); Text(k.name).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }
            .foregroundStyle(on ? Theme.onInk : Theme.ink).frame(maxWidth: .infinity, minHeight: 64).background(RoundedRectangle(cornerRadius: 16).fill(on ? Theme.ink : Theme.quiet))
    }
    private var inside: some View {
        let q = Cabin.inside(car), size: String = num(q.l) + " × " + num(q.w) + " × " + num(q.h) + " m", trunk: String = L("circa ") + num(car.kind.trunk, 0) + L(" litri"), push: String = "+" + num(max(0, car.boost(30)), 0) + " dB"
        return Section { LabeledContent(L("Abitacolo"), value: size); LabeledContent(L("Bagagliaio"), value: trunk); LabeledContent(L("Spinta a 30 Hz"), value: push) } footer: { Text(L("Interno stimato dalle misure esterne. Il calcolo tratta l'abitacolo come una piccola stanza, con ogni altoparlante al suo posto e te al volante.")).font(.footnote).foregroundStyle(Theme.soft) }
    }
}
struct CarCatalog: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    private var shown: [CarSpec] { let words = query.lowercased().split(separator: " "); return CarSpec.all.filter { c in let n = c.id.lowercased(); return words.allSatisfy { n.contains($0) } } }
    var body: some View {
        let list = shown, brands: [String] = list.reduce(into: [String]()) { if !$0.contains($1.brand) { $0.append($1.brand) } }
        PanelForm {
            ForEach(brands, id: \.self) { b in Section(b) { ForEach(list.filter { $0.brand == b }) { c in Button { pick(c) } label: { row(c) }.buttonStyle(.plain) } } }
            Section {} footer: { Text(CarSpec.credit + L(" Misure esterne: vehicle-makes-models, licenza ODbL.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .searchable(text: $query, prompt: L("Marca o modello")).navigationTitle(L("Auto")).navigationBarTitleDisplayMode(.inline)
        .overlay { if list.isEmpty { ContentUnavailableView(L("Non c'è ancora: scegli il tipo di auto"), systemImage: "car") } }
    }
    private func pick(_ c: CarSpec) { withAnimation { store.edit { $0.car?.pick(c) } }; dismiss() }
    private func row(_ c: CarSpec) -> some View {
        let rear: String = c.rear > 0 ? ", " + num(Double(c.rear) / 10) + L(" dietro") : "", line: String = c.years + ", " + num(Double(c.front) / 10) + L(" cm davanti") + rear, on = store.project.car?.model == c.id
        return HStack { VStack(alignment: .leading, spacing: 2) { Text(c.name).foregroundStyle(Color.primary); Text(line).font(.subheadline).foregroundStyle(Theme.soft) }; Spacer(); if on { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) } }.contentShape(.rect)
    }
}
struct CarSystemPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, c = p.car ?? Car(), w = Car.wiring(c.totalWatt + (c.sub ? p.box.watt : 0))
        PanelForm {
            Section {
                NavigationLink { CarDoors() } label: { IconRow(title: L("Porte"), detail: c.stockFront ? L("Di serie, \(num(Double(c.spec?.front ?? 165) / 10)) cm") : Ld(c.front), icon: "hifispeaker.fill") }
                NavigationLink { CarSub() } label: { IconRow(title: L("Sub"), detail: !c.sub ? L("Nessuno") : L("\(p.box.kind.name) da \(num(p.box.litres, 0)) litri, \(p.woofer.name)"), icon: "circle.circle.fill", color: .orange) }
            }
            Section {
                if c.sub { SliderRow(label: L("Taglio"), text: "\(num(c.cut, 0)) Hz", value: car(\.cut, 80), range: 50...120, step: 5); SliderRow(label: L("Livello del sub"), text: "\(num(c.subGain)) dB", value: car(\.subGain, 0), range: -12...12, step: 0.5) }
                Toggle(L("Casse dietro"), isOn: car(\.rear, true)); Toggle(L("Tweeter davanti"), isOn: car(\.tweeter, true)); NumberRow(label: L("Watt per cassa"), unit: "W", value: car(\.frontWatt, 50), digits: 0, range: 10...300, quick: [20, 50, 75, 100])
            }
            Section { LabeledContent(L("Corrente al massimo"), value: "\(num(w.amps, 0)) A"); LabeledContent(L("Cavo di alimentazione"), value: "\(num(w.mm2, 0)) mm²"); LabeledContent(L("Fusibile vicino alla batteria"), value: "\(num(w.fuse, 0)) A"); if w.amps > 120 { Label(L("Oltre 120 A un'auto normale non regge: servono alternatore e batteria più grandi. Chiedi a un installatore."), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } } header: { Text(L("Impianto elettrico")) } footer: { Text(L("Per 5 metri di cavo in rame e ampli in classe D. Il fusibile va entro 20 cm dalla batteria: protegge dall'incendio, non saltarlo.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func car<V: Equatable>(_ k: WritableKeyPath<Car, V>, _ none: V) -> Binding<V> { Binding(get: { store.project.car?[keyPath: k] ?? none }, set: { v in store.edit(k) { $0.car?[keyPath: k] = v } }) }
}
struct CarDoors: View {
    @Environment(Store.self) private var store
    @State private var picks: [(driver: Driver, f3: Double, db: Double)]?
    @State private var busy = false
    var body: some View {
        let p = store.project, c = p.car ?? Car()
        Page(title: L("Porte")) {
            Section { LabeledContent(L("Montate")) { Text(Ld(c.front)).lineLimit(1) }; if c.front != "Di serie" { Button(L("Torna a quelle di serie")) { store.edit { let w = CarSpec.stock($0.car?.spec?.front ?? 165); $0.car?.front = "Di serie"; $0.car?.frontW = w } } }; Button(L("Usa il woofer di Costruisci"), systemImage: "hammer") { store.edit { $0.car?.front = $0.mainWoofer.name; $0.car?.frontW = $0.mainWoofer } } }
            Section { MainButton(title: L("Consigliami le migliori"), icon: "wand.and.sparkles", busy: busy) { busy = true; DispatchQueue.global(qos: .userInitiated).async { let r = Chooser.carDoor(Drivers.all, c, prices: p.prices); DispatchQueue.main.async { busy = false; withAnimation { picks = r } } } } } footer: { Text(L("Cerca tra quelli da 4 ohm che entrano: fino a \(num(c.doorInch)) pollici e \(num(c.kind.door.depth, 0)) mm di profondità.")).font(.footnote).foregroundStyle(Theme.soft) }
            if let r = picks { Section { if r.isEmpty { Text(L("Nessuno entra con queste misure.")).foregroundStyle(.secondary) }; ForEach(r, id: \.driver.id) { q in Button { withAnimation { store.edit { $0.car?.front = q.driver.name; if let w = q.driver.woofer { $0.car?.frontW = w } } } } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(q.driver.name).foregroundStyle(Color.primary); Text(L("\(num(q.driver.inches)) pollici, \(num(q.driver.depth ?? 0, 0)) mm, \(num(q.db, 0)) dB")).font(.subheadline).foregroundStyle(Theme.soft) }; Spacer(); if c.front == q.driver.name { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) } }.contentShape(.rect) }.buttonStyle(.plain) } } footer: { Text(L("Sono altoparlanti da casa e professionali adatti anche in auto: controlla che reggano l'umidità della porta. ") + Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) } }
        }
    }
}
struct CarSub: View {
    @Environment(Store.self) private var store
    @State private var litres = 30.0
    @State private var picks: [Pick]?
    @State private var busy = false
    var body: some View {
        let p = store.project, c = p.car ?? Car()
        Page(title: L("Sub in auto")) {
            Section { Toggle(L("Monta un sub"), isOn: Binding(get: { c.sub }, set: { v in withAnimation { store.edit { $0.car?.sub = v } } })); if c.sub { LabeledContent(L("Occupa"), value: L("\(num(p.box.w * p.box.h * p.box.d / 1000, 0)) litri, il \(num(p.box.w * p.box.h * p.box.d / 1000 / c.kind.trunk * 100, 0))% del bagagliaio")); Button(L("Apri in Costruisci"), systemImage: "hammer") { store.openShop(.sub) } } }
            Section { NumberRow(label: L("Litri che gli dai"), unit: "l", value: $litres, digits: 0, range: 10...min(200, max(20, c.kind.trunk * 0.4)), quick: [15, 25, 35, 50]); MainButton(title: L("Consigliami il migliore"), icon: "wand.and.sparkles", busy: busy) { busy = true; let l = litres, a = p.box.watt; DispatchQueue.global(qos: .userInitiated).async { let r = Chooser.carSub(Drivers.all, c, litres: l, amp: max(200, a), prices: p.prices); DispatchQueue.main.async { busy = false; withAnimation { picks = r } } } } } footer: { Text(L("In auto basta una cassa piccola: sotto i \(num(c.knee, 0)) Hz ci pensa l'abitacolo.")).font(.footnote).foregroundStyle(Theme.soft) }
            if let r = picks { Section { ForEach(r) { q in NavigationLink { DriverDetail(driver: q.driver, sub: true, pick: q) } label: { PickRow(pick: q, price: p.prices[q.driver.id]) } } } footer: { Text(Drivers.credit).font(.footnote).foregroundStyle(Theme.soft) } }
        }
    }
}
/// Cosa rende di più in auto, in ordine.
/// La cosa che rende di più nella tua auto, già sulla prima schermata.
struct CarBest: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, c = p.car ?? Car(), q = c.curve(p.woofer, p.box)
        if !c.silent { card(L("Insonorizza le porte"), L("Costa poche decine di euro. ") + gain(q.front, 80, true) { $0.silent = true }) { $0.silent = true } }
        else if !c.sub { card(L("Aggiungi un sub"), L("Anche piccolo, l'abitacolo lo aiuta. ") + gain(q.sum, 40, false) { $0.sub = true }) { $0.sub = true } }
        else if c.rear { card(L("Spegni le casse dietro"), L("La scena torna davanti a te. Non costa niente.")) { $0.rear = false } }
        else { Sheetlet(title: L("La tua auto è a buon punto"), say: L("Restano le casse davanti e i filtri.")) {} foot: { Actions(title: L("Apri i consigli")) { store.back = nil; store.panel = .improve } } }
    }
    private func card(_ t: String, _ say: String, _ f: @escaping (inout Car) -> Void) -> some View {
        Sheetlet(title: t, say: say) {} foot: { Actions(title: L("Provalo")) { store.edit { if var c = $0.car { f(&c); $0.car = c } } } }
    }
    private func gain(_ now: [Double], _ hz: Double, _ front: Bool, _ f: (inout Car) -> Void) -> String {
        let p = store.project; var c = p.car ?? Car(); f(&c); let q = c.curve(p.woofer, p.box), v = front ? q.front : q.sum, i = Car.freqs.firstIndex { $0 >= hz } ?? 0, d = v[i] - now[i]; return d >= 0.5 ? L("Circa \(num(d, 0)) dB in più a \(num(hz, 0)) Hz, stimati.") : ""
    }
}
struct CarAdvice: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, c = p.car ?? Car(), base = c.curve(p.woofer, p.box)
        PanelForm {
            Section { CarCurveView(full: true) }
            Section { Toggle(isOn: Binding(get: { store.cabin != nil || store.cabinBusy }, set: { store.seeCabin($0) })) { IconRow(title: L("Vedi l'onda"), detail: store.cabinBusy ? L("La calcolo") : L("Dalle porte alle tue orecchie"), icon: "dot.radiowaves.left.and.right", color: .pink) } }
            Section {
                if !c.silent { row(L("Insonorizza le porte"), L("Poche decine di euro"), "square.stack.3d.down.right.fill", .green, gain(base.front, { $0.silent = true }, p, front: true), 80) { $0.silent = true } }
                if !c.sub { row(L("Aggiungi un sub"), L("Anche piccolo, l'abitacolo lo aiuta"), "hifispeaker.fill", .orange, gain(base.sum, { $0.sub = true }, p, front: false), 40) { $0.sub = true } }
                if c.rear { row(L("Spegni le casse dietro"), L("La scena torna davanti a te"), "speaker.slash.fill", .gray, nil, 0) { $0.rear = false } }
                NavigationLink { CarDoors() } label: { IconRow(title: L("Cambia le casse davanti"), detail: c.front == "Di serie" ? L("Quelle di serie sono il limite") : L("Ora: \(c.front)"), icon: "wand.and.sparkles") }
                if c.sub { NavigationLink { ReachStep() } label: { IconRow(title: L("Quanto fa col DSP"), detail: L("Dentro l'abitacolo"), icon: "slider.vertical.3", color: .purple) } }
            } header: { Text(L("Cosa rende di più")) } footer: { Text(L("Calcolo mai confrontato con un'auto vera: prendilo come guida, qualche dB può cambiare.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func gain(_ now: [Double], _ f: (inout Car) -> Void, _ p: Project, front: Bool) -> (Double) -> Double { var c = p.car ?? Car(); f(&c); let q = c.curve(p.woofer, p.box), v = front ? q.front : q.sum; return { hz in let i = Car.freqs.firstIndex { $0 >= hz } ?? 0; return v[i] - now[i] } }
    private func row(_ t: String, _ d: String, _ i: String, _ col: Color, _ g: ((Double) -> Double)?, _ hz: Double, _ f: @escaping (inout Car) -> Void) -> some View { Button { withAnimation { store.edit { if var c = $0.car { f(&c); $0.car = c } } } } label: { HStack { IconRow(title: t, detail: d, icon: i, color: col); Spacer(); if let g { Text(L("+\(num(g(hz), 0)) dB\na \(num(hz, 0)) Hz")).font(.footnote.weight(.semibold)).multilineTextAlignment(.trailing).foregroundStyle(Color.green) } }.contentShape(.rect) }.buttonStyle(.plain) }
}
