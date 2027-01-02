import SceneKit
import SwiftUI

// Il valvolare costruito con le mani: i pezzi si prendono dal cassetto, i fili si tirano dove vuoi tu, lo stagno si scioglie davvero. Se sbagli un filo salta il fusibile e si cerca il guasto.

extension TubeView {
    static func bit(_ n: String, _ k: Double = 0.1) -> SCNNode { let g = SCNNode(); if let q = Cotta.piece("sc_v_" + n) { q.scale = SCNVector3(k, k, k); g.addChildNode(q) }; return g }
    /// Il profilo del vetro: raggio e altezza rispetto alla valvola.
    private static func glass(_ f: Finale) -> [(Double, Double)] {
        switch f {
        case .el84: [(0.90, 0.17), (1, 0.27), (1, 0.76), (0.93, 0.84), (0.80, 0.90), (0.45, 0.975), (0.001, 1)]
        case .el34: [(0.97, 0.17), (1, 0.25), (1, 0.80), (0.94, 0.87), (0.76, 0.93), (0.42, 0.985), (0.001, 1)]
        case .sei: [(0.92, 0.17), (0.97, 0.28), (1, 0.42), (0.98, 0.55), (0.84, 0.67), (0.78, 0.78), (0.74, 0.88), (0.46, 0.97), (0.001, 1)]
        case .l6: [(0.80, 0.17), (0.86, 0.24), (0.98, 0.35), (1, 0.48), (0.93, 0.60), (0.78, 0.71), (0.72, 0.80), (0.68, 0.89), (0.42, 0.975), (0.001, 1)]
        case .kt88: [(0.72, 0.17), (0.88, 0.23), (0.99, 0.34), (1, 0.50), (0.99, 0.66), (0.90, 0.77), (0.74, 0.86), (0.62, 0.92), (0.36, 0.985), (0.001, 1)]
        case .kt150: [(0.65, 0.16), (0.82, 0.23), (0.96, 0.34), (1, 0.45), (0.97, 0.57), (0.86, 0.70), (0.68, 0.82), (0.44, 0.92), (0.20, 0.98), (0.001, 1)]
        }
    }
    /// Una valvola. `heat` da 0 a 1 è quanto è calda; stanca, ha il getter scuro e non si accende bene.
    // La stessa dima governa contatti e boccole. Lo spazio libero orienta il noval.
    private static func contacts(small: Bool, socket: Bool) -> SCNNode {
        let assembly = SCNNode()
        let brass = Gloss.studio.skin(0xDBB579,0.22,metal:0.91)
        let cavity = Gloss.studio.skin(0x191818,0.63)
        let ring = small ? 0.006 : 0.00875
        for i in 0..<(small ? 9 : 8) {
            let a = Double(i) * 2 * Double.pi / (small ? 10 : 8)
            let x = cos(a) * ring, z = sin(a) * ring
            if socket {
                assembly.addChildNode(.rod(0.00155,0.00055,brass,x,0.0045,z))
                assembly.addChildNode(.rod(0.0011,0.00018,cavity,x,0.0048,z))
            } else {
                assembly.addChildNode(.rod(small ? 0.00053 : 0.00093,0.007,brass,x,-0.0032,z))
            }
        }
        return assembly.flattenedClone()
    }

    private static func cage(_ r: Double, _ h: Double) -> SCNNode {
        let frame = SCNNode()
        let steel = Gloss.studio.skin(0x8E8982,0.36,metal:0.82)
        let nickel = Gloss.studio.skin(0xADA59A,0.26,metal:0.94)
        for side in [-1.0,1.0] {
            frame.addChildNode(.rod(0.00034,h * 0.61,steel,r * side * 0.52,h * 0.49,0))
        }
        let spiral: [SIMD3<Double>] = (0...240).map { j in
            let a = Double(j) * Double.pi / 10
            return SIMD3(cos(a) * r * 0.51,h * (0.25 + 0.49 * Double(j) / 240),sin(a) * r * 0.26)
        }
        frame.addChildNode(SCNNode(Mesh.tube(spiral,0.000105,nickel,sides:5)))
        return frame.flattenedClone()
    }

    static func valve(_ f: Finale?, heat: Double = 0, worn: Bool = false) -> SCNNode {
        let small = f == nil || f == .el84, h = f?.size.h ?? 0.052, r = f?.size.r ?? 0.011, h0 = small ? 0.052 : 0.092, r0 = small ? 0.011 : 0.0185, s = Gloss.current, g = SCNNode()
        let inner = TubeView.piece(small ? "segnale" : worn ? "finale_ko" : "finale"), least = glass(f ?? .el84).filter { $0.1 < 0.86 }.map(\.0).min() ?? 1, kx = max(0.84, min(1, r * least / (r0 * 0.9))); inner.scale = SCNVector3(kx, h / h0, kx); g.addChildNode(inner)
        let m = s.skin(0xF3F6F8, 0.02); m.transparency = 0.16; m.writesToDepthBuffer = false; m.isDoubleSided = true; let p = Mesh.smooth(glass(f ?? .el84).map { SIMD3($0.0 * r, $0.1 * h, 0) }, 6).map { (max(0.00001, $0.x), $0.y) }, v = SCNNode(Mesh.lathe(p, m, sides: 64)); v.renderingOrder = 5; v.castsShadow = false; g.addChildNode(v)
        g.addChildNode(contacts(small: small, socket: false))
        g.addChildNode(cage(r,h))
        let c = SCNNode(); c.name = "caldo"; g.addChildNode(c); let o = SCNMaterial(); o.lightingModel = .constant; o.diffuse.contents = UIColor(hex: 0xFFA24A); let R = r0 * kx
        for z in [-1.0, 1] { c.addChildNode(.rod(R * 0.055, h * 0.06, o, z * R * 0.30, h * 0.725, 0)); c.addChildNode(.rod(R * 0.10, h * 0.018, o, z * R * 0.30, h * 0.712, 0)); c.addChildNode(.rod(R * 0.05, h * 0.05, o, z * R * 0.22, h * 0.245, R * 0.1)); c.addChildNode(.box(R * 0.05, h * 0.38, R * 0.02, 0.0001, o, z * R * 0.16, h * 0.475, R * 0.335)) }
        let w = SCNMaterial(), l = SCNPlane(width: r0 * 5, height: h * 1.3); w.lightingModel = .constant; w.diffuse.contents = TubeView.warm; w.blendMode = .add; w.writesToDepthBuffer = false; w.readsFromDepthBuffer = false; l.materials = [w]; let a = SCNNode(l, 0, h * 0.5, 0); a.constraints = [SCNBillboardConstraint()]; a.renderingOrder = 6; a.opacity = worn ? 0.15 : 0.62; c.addChildNode(a)
        c.childNodes.forEach { $0.name = "luce"; $0.castsShadow = false }; c.opacity = heat; return g
    }
    /// Il telaio vuoto coi colori scelti.
    static func shell(_ p: Progetto, _ d: Abito) -> SCNNode {
        let g = SCNNode(), a = bit("piano_" + p.rawValue), b = bit("fianchi_" + p.rawValue); Gloss.tint(a, Abito.metals[d.metal].hex); Gloss.tint(b, Abito.woods[d.wood].hex); for n in [a, b, bit("dettagli_" + p.rawValue)] { g.addChildNode(n) }; return g
    }
    static let top = 0.075
    static func spot(_ q: Passo, _ p: Progetto) -> SCNVector3 {
        let m = p.map; func on(_ c: SIMD2<Double>, _ y: Double = top) -> SCNVector3 { SCNVector3(c.x / 10, y, c.y / 10) }
        switch q {
        case .zoccolo(let k): return k < m.fin.count ? on(m.fin[k]) : on(m.pic[k - m.fin.count]); case .trafo: return on(m.tra); case .uscita(let k): return on(m.usc[k]); case .cond(let k): return on(m.con[k]); case .volume: return SCNVector3(m.vol / 10, 0.052, m.d / 20 + 0.001)
        case .valvola(let k), .via(let k): return k < m.pic.count ? on(m.pic[k], top + 0.005) : on(m.fin[k - m.pic.count], top + 0.005); case .pezzo(let k): let b = p.bits[k]; return AmpView.low(b); default: return SCNVector3Zero
        }
    }
    static func make(_ q: Passo, _ p: Progetto, _ d: Abito, heat: Double = 0) -> SCNNode? {
        switch q {
        case .zoccolo(let k):
            let driver = k >= p.map.fin.count
            let socket = piece(driver ? "zoccolo_p" : "zoccolo_g")
            socket.addChildNode(contacts(small: driver || d.tube == .el84, socket: true))
            return socket
        case .trafo: return piece("trafo"); case .uscita: let n = piece("uscita"); if p == .piccolo { n.scale = SCNVector3(0.9, 0.9, 0.9) }; return n
        case .cond: return piece("cond"); case .volume: let n = piece("manopola"); Gloss.tint(n, Abito.knobs[d.knob].hex); return n; case .valvola(let k): return valve(k < p.map.pic.count ? nil : d.tube, heat: heat); case .via: return valve(d.tube, worn: true); case .pezzo(let k): return piece(k < 2 ? "resistenza" : "carta"); case .fusibile: return fuse(); default: return nil
        }
    }
    static func fuse(_ ok: Bool = true) -> SCNNode { let g = SCNNode(); g.addChildNode(bit(ok ? "fusibile" : "fusibile_ko")); let m = Gloss.studio.skin(0xF3F6F8, 0.03); m.transparency = ok ? 0.20 : 0.42; if !ok { m.diffuse.contents = UIColor(hex: 0x6B6660) }; let t = SCNNode(Mesh.lathe([(0.0044, -0.0108), (0.0044, 0.0108)], m, sides: 40)); t.eulerAngles.z = .pi / 2; t.renderingOrder = 5; t.castsShadow = false; g.addChildNode(t); return g }
    /// L'ampli intero, per la stanza e per scegliere i colori.
    static func whole(_ p: Progetto, _ d: Abito, lit: Bool) -> SCNNode {
        let g = shell(p, d); for q in p.steps { if [.giu, .su, .fusibile, .accensione].contains(q) || q.under { continue }; if let n = make(q, p, d, heat: lit ? 1 : 0) { n.position = spot(q, p); g.addChildNode(n) } }; trims(p).forEach(g.addChildNode); return g
    }
    /// Le viti della taratura, una davanti a ogni finale.
    static func trims(_ p: Progetto) -> [SCNNode] { p.map.fin.map { f in let n = piece("trimmer"); n.position = SCNVector3(f.x / 10, top, f.y / 10 + 0.033); n.scale = SCNVector3(0.7, 0.7, 0.7); return n } }
}

final class AmpView: StageView {
    enum Mode: Equatable { case dress, work, lit }
    var onDone: () -> Void = {}, onWire: (Int, String, [SIMD3<Double>]) -> Void = { _, _, _ in }, onFault: (Lavoro.Esito) -> Void = { _ in }, onTrim: ([Double]) -> Void = { _ in }, onPick: (Int?) -> Void = { _ in }, onSay: (String?) -> Void = { _ in }
    private var job = Lavoro(), mode = Mode.work, ready = false, body = SCNNode(), carry: SCNNode?, goal = SCNVector3Zero, upright = false, held = false, slip = SIMD2<Double>(0, 0), framed = CGSize.zero, busy = false, clock: Timer?, last: Double?, said: String?
    private var tray: [(n: SCNNode, k: Int)] = []
    // Fili e stagno
    private var route: [SIMD3<Double>] = [], rope: SCNNode?, rings: [(c: Capo, n: SCNNode)] = [], wires: [Int: SCNNode] = [:], iron: SCNNode?, blob: SCNNode?, feed: SCNNode?, warm = 0.0, flow = 0.0, burnt = false
    // Corrente
    private var volts = 0.0, heat = 0.0, turn: SCNNode?, bulbs: [SCNNode] = [], glow: SCNNode?, link: SCNNode?, blown = false, needle: SCNNode?, screw: SCNNode?, good = 0.0, pinned = 0.0
    private var pass: Passo? { mode == .work ? job.now : nil }
    private var plan: Progetto { job.plan }
    private var front: Double { plan.map.d / 20 + 0.088 }
    private static let lift = 0.010
    static func low(_ p: SIMD3<Double>) -> SCNVector3 { SCNVector3(p.x * 0.1, p.z * 0.1 + lift, p.y * 0.1) }
    private func flat(_ p: SIMD3<Double>) -> SIMD3<Double> { SIMD3(p.x * 0.1, p.z * 0.1 + AmpView.lift, p.y * 0.1) }

    func show(_ j: Lavoro, _ m: Mode) {
        guard !ready || j != job || m != mode else { return }; let old = zone, first = !ready, was = job, before = mode; job = j; mode = m; ready = true
        // Girando una vite il banco non si rifà: cambiano solo i numeri.
        if !first, was.now == j.now, was.step == j.step, was.extra == j.extra, was.dress == j.dress, was.plan == j.plan, was.wires == j.wires, m == before, j.done == was.done, m == .work { job.currents = was.currents; return }
        build(); if first || zone != old { shot(!first) }
    }
    func close() { clock?.invalidate(); clock = nil; Rumori.shared.hush() }
    /// La vista si avvicina dove si lavora.
    private var zone: String {
        guard let p = pass else { return mode == .lit ? "acceso" : "abito" + plan.rawValue }
        switch p { case .stagno(let k): return "s\(k)"; case .taratura(let k): return "t\(k)"; case .fusibile: return "f"; case .accensione: return "a"; default: return p.under ? "sotto" : "sopra" }
    }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != framed { framed = bounds.size; shot(false) } }
    private func shot(_ animated: Bool) {
        guard bounds.height > 60, ready else { return }; limits = 0.3...6; maxEl = 1.5; let m = plan.map, k = max(0.86, m.w / 3.7)
        switch pass {
        case .stagno(let n): guard let w = job.wires[n], let e = plan.end(w.to) else { return }; let c = flat(e.at); go(az: 0.15, el: 0.80, dist: fit(0.085), target: c, animated: animated)
        case .taratura(let n): let f = m.fin[n]; go(az: 0.10, el: 0.50, dist: fit(0.30 * k), target: SIMD3(f.x / 20 - 0.05, 0.085, 0.05), animated: animated)
        case .fusibile: go(az: 0.2, el: 0.75, dist: fit(0.11), target: SIMD3(0.11, 0.01, front), animated: animated)
        case .accensione: go(az: 0.10, el: 0.68, dist: fit(0.255 * k), target: SIMD3(0, 0.055, 0.075), animated: animated)
        case .some(let p) where p.under: go(az: 0.06, el: 1.10, dist: fit(0.215 * k + (p.tray == nil ? 0 : 0.03)), target: SIMD3(0, 0.02, p.tray == nil ? 0.01 : 0.055), animated: animated)
        case .some: go(az: 0.26, el: 0.70, dist: fit(0.262 * k), target: SIMD3(0, 0.05, 0.055), animated: animated)
        default: go(az: 0.34, el: mode == .lit ? 0.36 : 0.50, dist: fit(0.235 * k), target: SIMD3(0, 0.07, 0.01), animated: animated)
        }
    }

    // MARK: Pezzi sul banco
    private func ring(_ r: Double, _ at: SCNVector3, up: Bool = false, beat: Bool = true, _ hex: UIColor = UIColor(Theme.mark)) -> SCNNode {
        let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = hex; let g = SCNNode(Mesh.tube(Mesh.outline(r * 2, r * 2, r), min(0.0013, r * 0.14), c, sides: 12)); g.position = at; if up { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.renderingOrder = 8; if beat { g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))) }; world.addChildNode(g); return g
    }
    /// Guaina, due punte spelate e il rame che si piega nell'occhiello.
    private func wire(_ hue: UInt32, _ path: [SIMD3<Double>], hooked: Bool) -> SCNNode {
        let s = Gloss.studio, g = SCNNode(), copper = s.skin(0xD08A4E, 0.28, metal: 0.9), skin = s.skin(hue, 0.34); guard path.count > 1 else { return g }
        var route = [path[0]]
        for point in path.dropFirst().dropLast() {
            let delta = point - route[route.count - 1]
            if (delta * delta).sum() > 0.000004 { route.append(point) }
        }
        let end = path[path.count - 1]
        if route.count > 1 {
            let d = end - route[route.count - 1]
            if (d * d).sum() < 0.000001 { route.removeLast() }
        }
        route.append(end)
        let l = Mesh.smooth(route, max(3, min(12, 90 / route.count))); g.addChildNode(SCNNode(Mesh.tube(l, 0.00125, skin, sides: 14)))
        for (e, q) in [(l[0], l[min(2, l.count - 1)]), (l[l.count - 1], l[max(0, l.count - 3)])] {
            let d = e - q, n = max(1e-6, (d * d).sum().squareRoot()), u = d / n, cap = SCNNode(Mesh.tube([e - u * 0.0008, e + u * 0.0002], 0.00138, skin, sides: 14)); g.addChildNode(cap)
            g.addChildNode(SCNNode(Mesh.tube(hooked ? Mesh.smooth([e, e + u * 0.0018 + SIMD3(0, 0.0006, 0), e + u * 0.0032, e + u * 0.0026 + SIMD3(0, -0.0014, 0), e + u * 0.0010 + SIMD3(0, -0.0016, 0)], 5) : [e, e + u * 0.0045], 0.00062, copper, sides: 10)))
        }
        return g
    }
    private func tin(_ c: SIMD3<Double>, _ k: Double = 1, dull: Bool = false) -> SCNNode { let q = flat(c), g = Mesh.lathe([(0.0001, -0.0017), (0.0016, -0.0015), (0.0026, -0.0006), (0.0027, 0.0003), (0.0019, 0.0013), (0.0009, 0.0021), (0.0001, 0.0024)], Gloss.studio.skin(dull ? 0x9A9C9E : 0xDCDFE3, dull ? 0.6 : 0.10, metal: dull ? 0.5 : 0.95), sides: 28), n = SCNNode(g); n.position = SCNVector3(q.x, q.y + 0.0004, q.z); n.scale = SCNVector3(k, k, k); return n }
    private func laid(_ k: Int) -> SCNNode? { guard Progetto.wires.indices.contains(k), let t = job.wires[k] else { return nil }; return wire(Progetto.wires[k].hue, t.path.compactMap { $0.count == 3 ? flat(SIMD3($0[0], $0[1], $0[2])) : nil }, hooked: true) }

    private func build() {
        clock?.invalidate(); clock = nil; busy = false; Rumori.shared.loop("stagno", 0); Rumori.shared.loop("ronzio", 0); world.childNodes.forEach { $0.removeFromParentNode() }; body = SCNNode(); carry = nil; held = false; tray = []; route = []; rope = nil; rings = []; wires = [:]; iron = nil; blob = nil; feed = nil; warm = 0; flow = 0; burnt = false; turn = nil; bulbs = []; glow = nil; link = nil; blown = false; needle = nil; screw = nil; last = nil; good = 0; volts = 0; heat = 0; say(nil); Gloss.current = .studio
        scene?.rootNode.childNode(withName: "terra", recursively: false)?.position.y = -0.016; let table = TubeView.piece("banco", 0, 0.2); table.position.y = -0.0002; world.addChildNode(table)
        let shadow = Objects3D.blob(plan.map.w / 10 + 0.03, plan.map.d / 10 + 0.03, 0.05, 0.45); shadow.position = SCNVector3(0, -0.0005, 0); shadow.castsShadow = false; world.addChildNode(shadow); world.addChildNode(body); scene?.lightingEnvironment.intensity = mode == .lit ? 0.45 : 1; sun.light?.intensity = mode == .lit ? 45 : 460
        if mode != .work || pass == nil { let n = TubeView.whole(plan, job.dress, lit: false); body.addChildNode(n); n.enumerateHierarchy { c, _ in if c.name == "caldo" { self.bulbs.append(c) } }; if mode == .lit { bulbs.forEach { $0.runAction(.sequence([.wait(duration: 0.3), .fadeOpacity(to: 1, duration: 3)])) }
                lamp(0)
                glow?.runAction(.sequence([.wait(duration: 0.6), .customAction(duration: 3.2) { node, elapsed in
                    let t = min(1, elapsed / 3.2)
                    node.light?.intensity = 160 * t * t * (3 - 2 * t)
                }]))
            }
        } else if pass?.under == true { low() } else { high() }
        aimSun(SIMD3(0, 0.05, 0), 0.32); isPlaying = true; rendersContinuously = true; SCNTransaction.flush()
        if CommandLine.arguments.contains("auto") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.force() } }
    }
    /// La luce calda delle finali sul telaio: una sola, costa poco.
    private func lamp(_ k: Double) { if glow == nil { let l = SCNLight(); l.type = .omni; l.color = UIColor(hex: 0xFF9A3C); l.attenuationEndDistance = 0.34; let n = SCNNode(); n.light = l; n.position = SCNVector3(0, 0.15, 0.06); world.addChildNode(n); glow = n }; glow?.light?.intensity = k * 160 }
    private func hold(_ p: Passo, _ at: SCNVector3, _ r: Double, up: Bool = false) {
        guard let c = TubeView.make(p, plan, job.dress) else { return }; goal = TubeView.spot(p, plan); target(r, up); c.position = at; c.opacity = 0; c.runAction(.fadeIn(duration: 0.3)); world.addChildNode(c); carry = c
    }
    private func target(_ r: Double, _ up: Bool) { upright = up; _ = ring(r, SCNVector3(goal.x, goal.y + (up ? 0 : 0.004), goal.z + (up ? 0.003 : 0)), up: up) }
    /// Il cassetto dei pezzi: sei scomparti, e dentro quelli che restano da montare.
    private func drawer(_ p: Passo) {
        let d = TubeView.bit("cassettiera"), z = front; d.position = SCNVector3(0, 0.006, z); world.addChildNode(d); let now = job.extra.isEmpty ? Array(plan.steps.dropFirst(job.step)) : [p]
        for k in 0..<6 {
            let left = now.filter { $0.tray == k }, x = -0.175 + 0.07 * Double(k)
            for (i, q) in left.prefix(2).enumerated() { guard let n = TubeView.make(q, plan, job.dress) else { continue }; n.position = SCNVector3(x, k == 4 ? 0.022 : k == 2 || k == 3 ? 0.010 : 0.0075, z + (left.count == 1 ? 0 : i == 0 ? 0.024 : -0.024)); if k == 4 { n.eulerAngles.x = -.pi / 2; n.position.y = 0.008 }; world.addChildNode(n); tray.append((n, k)); if i == 0, q == p { carry = n } }
        }
        goal = TubeView.spot(p, plan); let r: Double = switch p { case .zoccolo(let k): k < plan.map.fin.count ? 0.024 : 0.017; case .cond: 0.019; case .volume: 0.024; case .valvola(let k): k < plan.map.pic.count ? 0.016 : job.dress.tube.size.r + 0.005; default: 0.03 }; target(r, p == .volume)
    }
    private func high() {
        body.addChildNode(TubeView.shell(plan, job.dress)); for q in job.past where !q.under && job.mounted(q) { if let c = TubeView.make(q, plan, job.dress) { if q == .fusibile { continue }; c.position = TubeView.spot(q, plan); body.addChildNode(c); if case .valvola = q, let w = c.childNode(withName: "caldo", recursively: false) { bulbs.append(w) } } }
        let T = TubeView.top; guard let p = pass else { return }; if job.past.contains(.valvola(0)) { TubeView.trims(plan).forEach(body.addChildNode) }
        switch p {
        case .trafo: hold(p, SCNVector3(0, 0.004, front + 0.02), 0.055); case .uscita: hold(p, SCNVector3(TubeView.spot(p, plan).x * 0.8, 0.004, Float(front) + 0.01), 0.046)
        case .giu: _ = ring(0.03, SCNVector3(0, 0.082, 0.05))
        case .via: goal = TubeView.spot(p, plan); guard let c = TubeView.make(p, plan, job.dress) else { return }; c.position = goal; world.addChildNode(c); carry = c; upright = false; _ = ring(job.dress.tube.size.r + 0.005, SCNVector3(goal.x, goal.y + 0.004, goal.z))
        case .fusibile: holder(nil); goal = SCNVector3(0.11, 0.0125, front); upright = false; let f = TubeView.fuse(); f.position = SCNVector3(0.075, 0.006, front + 0.045); world.addChildNode(f); carry = f; _ = ring(0.020, SCNVector3(0.11, 0.019, front))
        case .accensione: power()
        case .taratura(let k): bias(k, T)
        default: drawer(p)
        }
        if CommandLine.arguments.contains("-shot") { carry?.opacity = 1 }
    }
    private func holder(_ f: SCNNode?) { let h = TubeView.bit("portafusibile"); h.position = SCNVector3(0.11, 0, front); world.addChildNode(h); if let f { f.position = SCNVector3(0.11, 0.0125, front); world.addChildNode(f); link = f }; let s = Gloss.studio, z = front; for (x, c) in [(0.097, UInt32(0x6B4A32)), (0.123, 0x2B5FA8)] { world.addChildNode(SCNNode(Mesh.tube(Mesh.smooth([SIMD3(x, 0.006, z - 0.006), SIMD3(x, 0.004, z - 0.02), SIMD3(x * 1.1, 0.002, z - 0.045), SIMD3(x * 1.25, 0.002, z - 0.075)], 12), 0.0015, s.skin(c, 0.45), sides: 12))) } }
    private func power() {
        holder(TubeView.fuse()); let v = TubeView.bit("variac"); v.position = SCNVector3(-0.01, 0, front + 0.012); world.addChildNode(v); let k = TubeView.bit("variac_mano"); k.position = SCNVector3(-0.01, 0.0725, front + 0.012); world.addChildNode(k); turn = k; aim(); let s = Gloss.studio
        world.addChildNode(SCNNode(Mesh.tube(Mesh.smooth([SIMD3(0.055, 0.02, front), SIMD3(0.075, 0.006, front - 0.01), SIMD3(0.085, 0.003, front - 0.03)], 12), 0.0022, s.skin(0x17181A, 0.5), sides: 12))); _ = ring(0.036, SCNVector3(-0.01, 0.074, front + 0.012)); clock = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.warmUp() }
    }
    private func aim() { turn?.eulerAngles.y = Float(-(-140 + 280 * volts) * .pi / 180) }
    private func bias(_ k: Int, _ T: Double) {
        let f = plan.map.fin[k], x = f.x / 10, z = f.y / 10 + 0.033, at = SIMD3(-plan.map.w / 20 - 0.085, 0, 0.03), t = SCNNode(); t.addChildNode(TubeView.piece("tester")); t.position = SCNVector3(at.x, at.y, at.z); t.eulerAngles = SCNVector3(-0.12, 0.3, 0); world.addChildNode(t)
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xC9302A); let a = SCNNode(); a.position = SCNVector3(0, 0.1218, 0.0046); a.addChildNode(.box(0.0012, 0.049, 0.0006, 0.0002, m, 0, 0.0245, 0)); t.addChildNode(a); needle = a; a.eulerAngles.z = Float((50 - 100 * (job.currents.indices.contains(k) ? job.currents[k] : 0)) * .pi / 180)
        let c = TubeView.bit("cacciavite", 0.062); let g = SCNNode(); g.position = SCNVector3(x, T + 0.0052, z); g.eulerAngles = SCNVector3(0.30, 0, -0.16); g.addChildNode(c); world.addChildNode(g); screw = c; _ = ring(0.012, SCNVector3(x, T + 0.006, z)); let s = Gloss.studio
        for (q, h) in [(-0.045, UInt32(0x17181A)), (0.045, 0xC9302A)] { world.addChildNode(SCNNode(Mesh.tube(Mesh.smooth([SIMD3(at.x + q, 0.022, 0.04), SIMD3(at.x + 0.025 + q * 0.6, 0.05, 0.13), SIMD3((at.x + x) / 2, 0.115, 0.11), SIMD3(x - 0.012 + q * 0.15, T + 0.016, z + 0.006)], 20), 0.0015, s.skin(h, 0.45), sides: 14))) }
        heat = 1; bulbs.forEach { $0.opacity = 1 }; lamp(0.5); clock = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.gauge(k) }
    }
    private func low() {
        let s = TubeView.bit("sotto_" + plan.rawValue); s.position.y = Float(AmpView.lift); body.addChildNode(s); let w = TubeView.bit("fianchi_" + plan.rawValue); Gloss.tint(w, Abito.woods[job.dress.wood].hex); w.eulerAngles.x = .pi; w.position.y = Float(AmpView.lift + TubeView.top + 0.006); body.addChildNode(w)
        for q in job.past { if case .pezzo = q, let c = TubeView.make(q, plan, job.dress) { c.position = TubeView.spot(q, plan); body.addChildNode(c) } }
        for k in job.wires.keys.sorted() { if let n = laid(k) { body.addChildNode(n); wires[k] = n }; if job.soldered(k), let t = job.wires[k] { for e in [Progetto.wires[k].from, t.to] { if let c = plan.end(e) { body.addChildNode(tin(c.at)) } } } }
        guard let p = pass else { return }
        switch p {
        case .pezzo: drawer(p)
        case .filo(let k): let f = Progetto.wires[k], mark = UIColor(Theme.mark); for c in plan.ends where c.key != f.from { let q = flat(c.at); rings.append((c, ring(0.0052, SCNVector3(q.x, q.y + 0.004, q.z), beat: false, UIColor(hex: 0xF4F5F7)))) }; if let c = plan.end(f.from) { let q = flat(c.at); _ = ring(0.0085, SCNVector3(q.x, q.y + 0.004, q.z), mark); goal = SCNVector3(q.x, q.y, q.z) }
        case .stagno(let k): guard let t = job.wires[k], let e = plan.end(t.to) else { break }; let q = flat(e.at); blob = tin(e.at, 0.05); world.addChildNode(blob!); _ = ring(0.0085, SCNVector3(q.x, q.y + 0.002, q.z)); let i = TubeView.piece("saldatore"); i.position = SCNVector3(q.x + 0.03, q.y + 0.03, q.z + 0.03); i.eulerAngles = SCNVector3(0.75, 0, -0.5); world.addChildNode(i); iron = i
            let tip = SCNSphere(radius: 0.00115)
            tip.materials = [Gloss.studio.skin(0xA58972,0.25,metal:0.84)]
            let contact = SCNNode(geometry:tip)
            contact.name = "contact"
            i.addChildNode(contact)
            let l = SCNNode(Mesh.tube(Mesh.smooth([SIMD3(0, 0, 0), SIMD3(-0.012, 0.007, 0.004), SIMD3(-0.03, 0.022, 0.012), SIMD3(-0.05, 0.030, 0.035)], 10), 0.0006, Gloss.studio.skin(0xC4C8CC, 0.22, metal: 0.9), sides: 10)); l.position = SCNVector3(q.x - 0.014, q.y + 0.010, q.z); world.addChildNode(l); feed = l; clock = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.melt() }
        case .su: _ = ring(0.03, SCNVector3(0, 0.07, 0.02))
        default: break
        }
    }

    // MARK: Lavori
    private func say(_ t: String?) { guard t != said else { return }; said = t; DispatchQueue.main.async { [weak self] in self?.onSay(t) } }
    private func later(_ t: Double, _ f: @escaping () -> Void) { guard !busy else { return }; busy = true; let j = job; DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in guard let self, self.job.step == j.step, self.job.extra == j.extra else { return }; self.busy = false; f() } }
    private func done(_ t: Double = 0) { later(t) { [weak self] in UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); self?.onDone() } }
    private func land() {
        guard let c = carry, let p = pass else { return }; if case .via = p { carry = nil; c.runAction(.group([.fadeOut(duration: 0.35), .moveBy(x: 0, y: 0.08, z: 0.04, duration: 0.35)])); Rumori.shared.pop(); done(0.4); return }
        carry = nil; held = false; c.removeAllActions(); c.opacity = 1; let a = SCNAction.group([.move(to: SCNVector3(goal.x, goal.y + (upright ? 0 : 0.018), goal.z + (upright ? 0.014 : 0)), duration: 0.2), .rotateTo(x: 0, y: 0, z: 0, duration: 0.2)]), b = SCNAction.move(to: goal, duration: 0.14); a.timingMode = .easeOut; b.timingMode = .easeIn; var l = [a, b]
        // La lentezza dell'ultimo tratto rende visibile il contatto con il telaio.
        switch p {
        case .trafo, .uscita, .zoccolo, .cond:
            b.timingMode = .easeOut
            l.append(.wait(duration: 0.12))
            let size = c.boundingBox
            let x = Double(size.max.x - size.min.x) * 0.4
            let z = Double(size.max.z - size.min.z) * 0.4
            for sign in [-1.0,1.0] {
                let screw = BenchDetail.screw()
                screw.scale = SCNVector3(0.52,0.52,0.52)
                screw.position = SCNVector3(sign * x,0.019,sign * z)
                screw.opacity = 0
                c.addChildNode(screw)
                l.append(.run { _ in
                    screw.opacity = 1
                    let twist = SCNAction.group([.rotateBy(x:0,y:-4 * .pi,z:0,duration:0.36),
                                                 .moveBy(x:0,y:-0.016,z:0,duration:0.36)])
                    twist.timingMode = .easeInEaseOut
                    screw.runAction(twist)
                })
                l.append(.wait(duration:0.38))
            }
        default: break
        }
        // Il vetro si infila spingendo un poco da una parte e dall'altra.
        if case .valvola = p { l = [a, .move(to: SCNVector3(goal.x, goal.y + 0.006, goal.z), duration: 0.12), .rotateBy(x: 0, y: 0, z: 0.05, duration: 0.07), .rotateBy(x: 0, y: 0, z: -0.09, duration: 0.10), .group([.rotateBy(x: 0, y: 0, z: 0.04, duration: 0.08), b])] }; c.runAction(.sequence(l))
        let t = l.reduce(0) { $0 + $1.duration }, heavy: Bool = switch p { case .trafo, .uscita: true; default: false }; DispatchQueue.main.asyncAfter(deadline: .now() + t) { heavy ? Rumori.shared.thump() : Rumori.shared.click() }; done(t + 0.08)
    }
    /// Si alza, gira su sé stesso e torna giù dall'altra parte.
    private func flip() { guard !busy else { return }; let a = SCNAction.group([.rotateBy(x: .pi / 2, y: 0, z: 0, duration: 0.45), .moveBy(x: 0, y: 0.13, z: 0, duration: 0.45)]); a.timingMode = .easeIn; body.runAction(a); done(0.45); DispatchQueue.main.asyncAfter(deadline: .now() + 0.47) { [weak self] in guard let self else { return }; self.body.removeAllActions(); self.body.eulerAngles.x = -.pi / 2; self.body.position.y = 0.13; let b = SCNAction.group([.rotateBy(x: .pi / 2, y: 0, z: 0, duration: 0.45), .moveBy(x: 0, y: -0.13, z: 0, duration: 0.45)]); b.timingMode = .easeOut; self.body.runAction(.sequence([b, .run { _ in DispatchQueue.main.async { Rumori.shared.thump() } }])) } }
    /// Scaldi il punto, lo stagno entra, si allarga e diventa lucido. Lasciato presto resta grigio e non tiene; tenuto troppo brucia il filo.
    private func touchesJoint(_ a: SCNVector3, _ b: SCNVector3) -> Bool {
        let x = a.x-b.x, y = a.y-b.y, z = a.z-b.z
        return x*x + y*y + z*z < 0.000004
    }
    private func melt() {
        guard case .stagno(let k) = pass, let t = job.wires[k], let e = plan.end(t.to), let i = iron, let b = blob, let l = feed, !busy else { return }; let q = flat(e.at), d = held ? 0.0 : 0.03, w = SCNVector3(q.x + d, q.y + d, q.z + d); i.position = SCNVector3(i.position.x + (w.x - i.position.x) * 0.3, i.position.y + (w.y - i.position.y) * 0.3, i.position.z + (w.z - i.position.z) * 0.3)
        let touching = held && touchesJoint(i.position,w)
        warm = max(0, min(3.4, warm + (touching ? 1 : -1.6) / 30))
        i.childNode(withName:"contact", recursively:false)?.geometry?.firstMaterial?.emission.contents =
            UIColor(red:0.96,green:0.32,blue:0.04,alpha:CGFloat(min(0.46,warm * 0.2)))
        let melting = touching && warm > 0.55 && flow < 1; if melting { flow = min(1, flow + 1 / 30.0 / 0.85) }
        let near = touching && warm > 0.35 && flow < 1, x = q.x - (near ? 0.0012 : 0.014), y = q.y + (near ? 0.0016 : 0.010); l.position = SCNVector3(l.position.x + (Float(x) - l.position.x) * 0.25, l.position.y + (Float(y) - l.position.y) * 0.25, l.position.z)
        let v = 0.05 + 0.95 * sqrt(flow), sag = held && flow >= 1 ? 1 + 0.03 * sin(CACurrentMediaTime() * 7) : 1; b.scale = SCNVector3(v * sag, v * (2 - sag), v * sag)
        b.geometry?.firstMaterial?.roughness.contents = 0.55 - 0.45 * flow
        b.geometry?.firstMaterial?.emission.contents = UIColor(red: 0.95, green: 0.37, blue: 0.08, alpha: CGFloat(min(0.18, warm * 0.08))); Rumori.shared.loop("stagno", melting ? 0.8 : held && warm > 0.4 ? 0.35 : 0)
        if touching, warm > 0.45, Int(warm * 30) % (warm > 2.6 ? 2 : 5) == 0 { puff(q, dark: warm > 2.6) }
        if held { say(warm > 3.3 ? nil : flow >= 1 ? (warm > 2.6 ? L("Basta: si brucia!") : L("Lucido: lascia.")) : warm > 0.55 ? L("Si scioglie…") : L("Si scalda…")) }
        if held, warm >= 3.3 { held = false; burnt = true; say(L("Troppo: la guaina si è bruciata. Lascia raffreddare e rifai.")); UINotificationFeedbackGenerator().notificationOccurred(.warning); warm = 3; flow = 0; Rumori.shared.loop("stagno", 0) }
    }
    private func solder() { guard !burnt else { burnt = false; return }; if flow >= 1 { Rumori.shared.loop("stagno", 0); Rumori.shared.click(); done(0.25) } else if warm > 0.3 { say(L("Fredda: lo stagno è grigio e non tiene. Tieni premuto di più.")); if case .stagno(let k) = pass, let t = job.wires[k], let e = plan.end(t.to), flow > 0.1 { let v = blob?.scale.x ?? 0.3; blob?.removeFromParentNode(); blob = tin(e.at, Double(v), dull: true); world.addChildNode(blob!); flow = 0.1; DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in guard let self, let b = self.blob, !self.held, !self.busy else { return }; let n = self.tin(e.at, 0.1); b.removeFromParentNode(); self.blob = n; self.world.addChildNode(n) } } } }
    private static let cloud: UIImage = { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; return UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: f).image { x in if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(white: 1, alpha: 0.55).cgColor, UIColor(white: 1, alpha: 0.22).cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 0.45, 1]) { x.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: []) } } }()
    private func puff(_ q: SIMD3<Double>, dark: Bool, big: Double = 1) { let m = SCNMaterial(), l = SCNPlane(width: 0.007 * big, height: 0.007 * big); m.lightingModel = .constant; m.diffuse.contents = AmpView.cloud; m.multiply.contents = UIColor(white: dark ? 0.35 : 0.92, alpha: 1); m.blendMode = .alpha; m.writesToDepthBuffer = false; l.materials = [m]; let s = SCNNode(l, q.x, q.y + 0.003, q.z); s.castsShadow = false; s.renderingOrder = 9; s.constraints = [SCNBillboardConstraint()]; s.opacity = dark ? 0.8 : 0.55; world.addChildNode(s); let a = SCNAction.moveBy(x: CGFloat.random(in: -0.010...0.010), y: 0.05, z: CGFloat.random(in: -0.006...0.004), duration: 1.8); a.timingMode = .easeOut; s.runAction(.sequence([.group([a, .scale(to: 4.2, duration: 1.8), .fadeOut(duration: 1.8)]), .removeFromParentNode()])) }
    /// Il regolatore: i filamenti seguono la tensione in ritardo, come quelli veri.
    private func warmUp() {
        guard !busy else { return }; let want = blown ? 0 : min(1.1, volts / 0.92); heat += (want - heat) / 30 / 2.15; if blown { heat = max(0, heat - 0.05) }; bulbs.forEach { $0.opacity = CGFloat(max(0, min(1, (heat - 0.25) / 0.7))) }; lamp(max(0, heat - 0.3) * 0.9); Rumori.shared.loop("ronzio", blown ? 0 : min(0.5, volts * 0.4)); guard !blown else { return }
        let n = Int((volts * 250).rounded())
        switch job.test(volts / 0.92) {
        case .salta: blown = true; burst(); say(L("È saltato il fusibile. C'è un filo sbagliato: lo cerchiamo.")); let e = Lavoro.Esito.salta; DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in guard let self, self.blown else { return }; self.onFault(e) }
        case .muto where heat > 0.8: blown = true; say(L("Si accende, ma dalle casse non esce niente. C'è un filo sbagliato.")); DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in guard let self, self.blown else { return }; self.onFault(.muto) }
        default:
            if volts > 0.955 { say(L("\(n) volt: troppo. Torna a 230.")); good = 0 } else if want - heat > 0.45 { say(L("\(n) volt. Piano: lasciale scaldare.")); good = 0 } else if volts > 0.89 { say(L("230 volt. Le valvole si stanno scaldando.")); good += heat > 0.88 && !held ? 1.0 / 30 : 0; if good > 0.6 { say(L("Funziona.")); done(0.5) } } else if volts > 0.01 { say(L("\(n) volt")) }
        }
    }
    private func burst() {
        Rumori.shared.snap(); UINotificationFeedbackGenerator().notificationOccurred(.error); let at = SIMD3(0.11, 0.0125, front); link?.removeFromParentNode(); let f = TubeView.fuse(false); f.position = SCNVector3(at.x, at.y, at.z); world.addChildNode(f); let m = SCNMaterial(), l = SCNPlane(width: 0.10, height: 0.10); m.lightingModel = .constant; m.diffuse.contents = AmpView.cloud; m.blendMode = .add; m.writesToDepthBuffer = false; l.materials = [m]; let s = SCNNode(l, at.x, at.y, at.z); s.constraints = [SCNBillboardConstraint()]; s.renderingOrder = 10; world.addChildNode(s); s.runAction(.sequence([.scale(to: 1.5, duration: 0.05), .fadeOut(duration: 0.22), .removeFromParentNode()])); for i in 0..<4 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1 + Double(i) * 0.12) { [weak self] in self?.puff(at, dark: false, big: 1.6) } }
        let k = volts; for i in 1...12 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + Double(i) * 0.04) { [weak self] in guard let self, self.blown else { return }; self.volts = k * (1 - Double(i) / 12); self.aim() } }
    }
    private func gauge(_ k: Int) {
        guard let a = needle, !busy, job.currents.indices.contains(k) else { return }; let v = max(0, min(1, job.currents[k] + sin(CACurrentMediaTime() * 9) * 0.006)), t = (50 - 100 * v) * .pi / 180; a.eulerAngles.z += (Float(t) - a.eulerAngles.z) * 0.18; screw?.eulerAngles.y = Float(-job.currents[k] * 9)
        say(L("\(Int(job.milli(k).rounded())) mA. Ne vuole \(Int(job.dress.tube.rest)).")); good = job.tuned(k) && !held ? good + 1.0 / 30 : 0; if good > 0.7 { onTrim(job.currents); done() }
    }

    // MARK: Dita
    private func floor(_ q: CGPoint, _ at: SCNVector3, _ up: Bool) -> SCNVector3? { let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = up ? b.z - a.z : b.y - a.y; guard abs(d) > 1e-5 else { return nil }; let k = ((up ? at.z : at.y) - (up ? a.z : a.y)) / d; guard k > 0, k < 1 else { return nil }; return SCNVector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k) }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func on(_ q: CGPoint, _ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
    /// Il capo più vicino al dito, se è abbastanza vicino da attaccarcisi.
    private func nearest(_ q: CGPoint) -> Capo? { rings.map { ($0.c, far(q, $0.n.worldPosition)) }.min { $0.1 < $1.1 }.flatMap { $0.1 < 26 ? $0.0 : nil } }
    override func grab(_ q: CGPoint) -> Bool {
        guard let p = pass, !busy else { return false }
        switch p {
        case .filo: guard far(q, goal) < 54 else { return false }; held = true; route = [SIMD3(Double(goal.x), Double(goal.y), Double(goal.z))]
        case .stagno(let k): guard let t = job.wires[k], let e = plan.end(t.to) else { return false }; let w = flat(e.at); guard far(q, SCNVector3(w.x, w.y, w.z)) < 90 else { return false }; held = true; burnt = false
        case .accensione: guard !blown, let k = turn, far(q, k.worldPosition) < 95 else { return false }; held = true; last = angle(q, k)
        case .taratura: guard let s = screw, far(q, s.worldPosition) < 120 else { return false }; held = true; last = Double(q.x)
        case .giu, .su, .cerca: return false
        default:
            // Un pezzo che non è ancora il suo turno.
            if let t = tray.first(where: { $0.n !== carry && $0.k != p.tray && on(q, $0.n) }) { say(L("Quello serve dopo.")); let a = SCNAction.moveBy(x: 0, y: 0.006, z: 0, duration: 0.09); t.n.runAction(.sequence([a, a.reversed()])); return true }
            guard let c = carry, on(q, c) || far(q, c.worldPosition) < 64 || tray.contains(where: { $0.k == p.tray && on(q, $0.n) }), let w = floor(q, c.position, upright) else { return false }; say(nil); c.removeAllActions(); c.opacity = 1; c.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: 0.25)); slip = SIMD2(Double(c.position.x - w.x), upright ? Double(c.position.y - w.y) : Double(c.position.z - w.z)); held = true
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    private func angle(_ q: CGPoint, _ n: SCNNode) -> Double { let c = projectPoint(n.worldPosition); return atan2(Double(q.x) - Double(c.x), Double(c.y) - Double(q.y)) }
    override func drag(_ q: CGPoint) {
        guard held, let p = pass, !busy else { return }; SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit() }
        switch p {
        case .filo(let k):
            // Il filo prende la strada del dito, un poco sopra i pezzi.
            let y = 0.038 + Double(k) * 0.0009; guard let w = floor(q, SCNVector3(0, Float(y), 0), false) else { return }; let lim = (plan.map.w / 20 - 0.02, plan.map.d / 20 - 0.006), e = SIMD3(max(-lim.0, min(lim.0, Double(w.x))), y, max(-lim.1, min(lim.1, Double(w.z)))); if let l = route.last, hypot(l.x - e.x, l.z - e.z) > 0.014 { route.append(e); if route.count % 3 == 0 { UISelectionFeedbackGenerator().selectionChanged() } }
            let c = nearest(q); say(c?.name); for r in rings { let big = r.c == c; r.n.scale = big ? SCNVector3(1.5, 1.5, 1.5) : SCNVector3(1, 1, 1); r.n.geometry?.firstMaterial?.diffuse.contents = big ? UIColor(Theme.mark) : UIColor(hex: 0xF4F5F7) }
            rope?.removeFromParentNode(); let r = wire(Progetto.wires[k].hue, route + [c.map { flat($0.at) } ?? e], hooked: false); world.addChildNode(r); rope = r
        case .stagno: break
        case .accensione: guard let k = turn, let l = last else { return }; let a = angle(q, k); var d = a - l; if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }; last = a; let was = Int(volts * 25); volts = max(0, min(1, volts + d / (280 * .pi / 180))); if Int(volts * 25) != was { UISelectionFeedbackGenerator().selectionChanged() }; aim()
        case .taratura(let k): if let l = last { job.trim(k, by: (Double(q.x) - l) / 420); last = Double(q.x) }
        default: guard let c = carry, let w = floor(q, c.position, upright) else { return }; c.position.x = w.x + Float(slip.x); if upright { c.position.y = max(0.004, w.y + Float(slip.y)); c.position.z += (goal.z + 0.02 - c.position.z) * 0.2 } else { c.position.z = w.z + Float(slip.y); let over = Double(c.position.z) < plan.map.d / 20 + 0.03, h: Float = p == .fusibile ? 0.026 : p.under ? 0.05 : over ? 0.105 : 0.045; c.position.y += (h - c.position.y) * 0.35 }
        }
    }
    /// Anche il dito fermo conta: il saldatore si tiene premuto.
    override func lift(_ q: CGPoint) -> Bool { grab(q) }
    override func drop() {
        guard held, let p = pass else { return }; held = false; last = nil
        switch p {
        case .filo(let k):
            rope?.removeFromParentNode(); rope = nil; let hit = rings.first { $0.n.scale.x > 1.2 }?.c; guard let c = hit else { route = []; say(L("Portalo fino a un cerchio.")); return }; let up = { (v: SIMD3<Double>) in SIMD3(v.x * 10, v.z * 10, (v.y - AmpView.lift) * 10) }; let l = route.map(up) + [c.at], n = wire(Progetto.wires[k].hue, route + [flat(c.at)], hooked: true); world.addChildNode(n); Rumori.shared.click(); later(0.2) { [weak self] in UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); self?.onWire(k, c.key, l) }
        case .stagno: solder()
        case .accensione, .taratura: break
        case .via: guard let c = carry else { return }; if hypot(Double(c.position.x - goal.x), Double(c.position.z - goal.z)) > 0.07 { land() } else { c.runAction(.move(to: goal, duration: 0.25)) }
        default: guard let c = carry else { return }; let d = upright ? hypot(Double(c.position.x - goal.x), Double(c.position.y - goal.y)) : hypot(Double(c.position.x - goal.x), Double(c.position.z - goal.z)); if d < (p == .fusibile ? 0.016 : p.under ? 0.03 : 0.035) { land() }
        }
    }
    override func tap(_ q: CGPoint) {
        guard mode == .work, !busy, let p = pass else { return }
        if p == .giu || p == .su { if on(q, body) { flip() } } else if p == .cerca { find(q) } else if let c = carry, p != .fusibile || far(q, c.worldPosition) < 60, on(q, c) { land() }
    }
    /// Il filo sotto il dito, anche se è sottile: conta quanto passa vicino.
    private func find(_ q: CGPoint) {
        let l = job.wires.compactMap { k, t -> (Int, Double)? in let d = t.path.compactMap { $0.count == 3 ? flat(SIMD3($0[0], $0[1], $0[2])) : nil }.map { far(q, SCNVector3($0.x, $0.y, $0.z)) }.min(); return d.map { (k, $0) } }.min { $0.1 < $1.1 }; guard let k = l, k.1 < 44 else { mark(nil); onPick(nil); return }; mark(k.0); onPick(k.0); UISelectionFeedbackGenerator().selectionChanged()
    }
    private func mark(_ k: Int?) { for (i, n) in wires { n.opacity = k == nil || i == k ? 1 : 0.25; n.position.y = i == k ? 0.004 : 0 }; if let k, let t = job.wires[k], let a = plan.end(Progetto.wires[k].from), let b = plan.end(t.to) { say(L("Da: \(a.name). A: \(b.name).")) } else { say(nil) } }
    /// Con VoiceOver il passo si fa col pulsante.
    func force() {
        guard mode == .work, let p = pass else { return }
        switch p {
        case .giu, .su: flip(); case .filo(let k): let f = Progetto.wires[k]; if let a = plan.end(f.from), let b = plan.end(f.to) { let m = (a.at + b.at) / 2; onWire(k, f.to, [a.at, SIMD3(m.x, m.y, 0.29), b.at]) }
        case .stagno, .accensione: done(); case .taratura(let k): job.currents[k] = 0.5; onTrim(job.currents); done(); case .cerca: if let k = job.wrong.first { onPick(k) }; default: land()
        }
    }
}
struct AmpStage: UIViewRepresentable {
    let job: Lavoro, mode: AmpView.Mode, inset: Double, force: Int, set: (AmpView) -> Void
    @Environment(\.colorScheme) private var scheme
    final class Memo { var n = 0 }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> AmpView { let v = AmpView(); v.topInset = 60; v.setInset(inset, animated: false); return v }
    func updateUIView(_ v: AmpView, context: Context) { set(v); v.night(scheme == .dark || mode == .lit); v.show(job, mode); v.setInset(inset, animated: true); if context.coordinator.n != force { context.coordinator.n = force; v.force() } }
    static func dismantleUIView(_ v: AmpView, coordinator: Memo) { v.close() }
}
struct AmpRoom: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private enum Page { case choose, dress, work, play }
    /// Il lavoro resta sul banco: si riprende da dove eri.
    @State private var job: Lavoro
    @State private var page: Page
    @State private var high = 200.0
    @State private var push = 0
    @State private var hint: String?
    @State private var picked: Int?
    @State private var shelf = 0
    @State private var placed = false
    init() {
        let a = CommandLine.arguments; var j = Lavoro.load() ?? Lavoro(.classico), p = Page.work
        if a.contains("-shot") || a.contains("banco_acceso") {
            func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
            j = Lavoro(arg("-progetto").flatMap(Progetto.init(rawValue:)) ?? .classico); let n = min(arg("-passo").flatMap(Int.init) ?? 0, j.plan.steps.count); j.step = n; if a.contains("abito") { p = .dress } else if a.contains("progetti") { p = .choose } else if a.contains("banco_acceso") { j.step = j.plan.steps.count; j.done = .now; p = .play }
            for (k, f) in Progetto.wires.enumerated() where j.past.contains(.filo(k)) { if let x = j.plan.end(f.from), let y = j.plan.end(f.to) { let m = (x.at + y.at) / 2; j.wires[k] = Tratto(to: f.to, path: [x.at, SIMD3(m.x, x.at.y, 0.29), SIMD3(m.x, y.at.y, 0.29), y.at].map { [$0.x, $0.y, $0.z] }) } }; if a.contains("guasto") { j.wires[0]?.to = "morsetto"; j.extra = ["cerca"] }
        } else if Lavoro.load() == nil { p = .choose } else if j.done != nil, j.extra.isEmpty { p = .play }
        _job = State(initialValue: j); _page = State(initialValue: p)
    }
    private var pass: Passo? { job.now }
    private var mode: AmpView.Mode { switch page { case .choose, .dress: .dress; case .work: .work; case .play: .lit } }
    private var tired: Bool { job.worn(spins: Notebook.shared.book.diary.count) || CommandLine.arguments.contains("stanca") }
    var body: some View {
        ZStack(alignment: .bottom) {
            AmpStage(job: job, mode: mode, inset: high, force: push) { v in
                v.onDone = { step() }; v.onSay = { hint = $0 }; v.onTrim = { l in job.currents = l }; v.onPick = { picked = $0 }
                v.onWire = { k, to, l in withAnimation(.sala) { job.pull(k, to: to, l); keep() } }; v.onFault = { e in withAnimation(.sala) { job.fault(e); keep() } }
            }.ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(title))
            VStack(alignment: .leading, spacing: 14) {
                if page == .work { bar }
                VStack(alignment: .leading, spacing: 4) { Text(title).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink).contentTransition(.opacity); Text(say).font(.body).foregroundStyle(Theme.soft); if page == .work, let hint { Text(hint).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).monospacedDigit() } }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                foot
            }.padding(20).frame(maxWidth: 560).background(Theme.form, in: .rect(cornerRadius: Theme.round, style: .continuous)).shadow(color: .black.opacity(0.08), radius: 16, y: -3).environment(\.colorScheme, page == .play ? .dark : scheme).padding(.horizontal, 12).padding(.bottom, 10).onGeometryChange(for: Double.self) { Double($0.size.height) } action: { high = $0 + 20 }
        }
        .background(Theme.back.ignoresSafeArea())
        .overlay(alignment: .top) { HStack { if page == .work, job.done == nil { Button { restart() } label: { Text(L("Ricomincia")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 16).frame(minHeight: 44).background(Theme.form, in: .capsule) }.buttonStyle(.plain) }; Spacer(); CloseKey { dismiss() }.accessibilityLabel(Text(L("Chiudi"))) }.padding(16) }
        .sensoryFeedback(.success, trigger: page == .play) { _, v in v }
    }
    private func keep() { if !CommandLine.arguments.contains("-shot") { job.save() } }
    private func restart() { withAnimation(.sala) { job = Lavoro(job.plan); page = .choose; Lavoro.clear() } }
    private func step() {
        withAnimation(.sala) {
            let swapping = job.done != nil; job.next(); hint = nil; picked = nil
            if swapping, job.extra.isEmpty { job.renew(); page = .play } else if job.built, job.done == nil { job.done = .now; page = .play; Notebook.shared.edit { $0.feats.insert("officina.monta") } }
            keep()
        }
    }
    private var title: String {
        switch page { case .choose: job.plan.name + " · " + watt; case .dress: L("Come lo vuoi?"); case .work: pass.map(job.plan.title) ?? L("Montato"); case .play: tired ? L("Una valvola è stanca") : L("Suona") }
    }
    private var watt: String { "\(Int(job.plan.watt(job.dress.tube))) W" }
    private var say: String {
        switch page {
        case .choose: return job.plan.say
        case .dress: return shelf == 0 ? job.dress.tube.say + " " + L("Con queste fa \(Int(job.plan.watt(job.dress.tube))) W.") : L("Cambia solo l'aspetto, non il suono.")
        case .work: return pass.map(job.plan.say) ?? ""
        case .play: return placed ? store.project.ampSay : tired ? L("Dopo mesi di ascolto una finale rende meno delle altre. Cambiala e tarala.") : L("L'hai fatto tu, \(watt). In quelli veri ci sono centinaia di volt, anche da spenti: li apre solo un tecnico.")
        }
    }
    @ViewBuilder private var foot: some View {
        switch page {
        case .choose:
            HStack(spacing: 8) { ForEach(Progetto.allCases) { p in chip(p.name, p == job.plan) { job = Lavoro(p) } } }
            BigButton(title: L("Costruisci questo"), icon: "wrench.and.screwdriver") { withAnimation(.sala) { page = .dress } }
        case .dress:
            Picker("", selection: $shelf) { ForEach(Array([L("Valvole"), L("Telaio"), L("Fianchi"), L("Manopola")].enumerated()), id: \.offset) { Text($1).tag($0) } }.pickerStyle(.segmented).labelsHidden()
            HStack(spacing: 10) {
                switch shelf {
                case 0: ForEach(job.plan.tubes) { t in chip(t.name, t == job.dress.tube) { job.dress.tube = t } }
                case 1: ForEach(Abito.metals.indices, id: \.self) { k in dot(Abito.metals[k], k == job.dress.metal) { job.dress.metal = k } }
                case 2: ForEach(Abito.woods.indices, id: \.self) { k in dot(Abito.woods[k], k == job.dress.wood) { job.dress.wood = k } }
                default: ForEach(Abito.knobs.indices, id: \.self) { k in dot(Abito.knobs[k], k == job.dress.knob) { job.dress.knob = k } }
                }
            }.frame(maxWidth: .infinity, minHeight: 48)
            BigButton(title: L("Comincia"), icon: "arrow.right") { withAnimation(.sala) { page = .work }; keep() }
        case .work:
            if pass == .cerca, let k = picked { BigButton(title: L("Stacca questo"), icon: "scissors") { if job.right(k) { hint = L("Questo è giusto. Il guasto è in un altro.") } else { withAnimation(.sala) { job.cut(k); picked = nil; hint = nil }; Rumori.shared.click(); keep() } } }
            else if UIAccessibility.isVoiceOverRunning { BigButton(title: L("Fatto")) { push += 1 } }
            else if job.step == 0, hint == nil { Text(L("Montaggio simulato. Alta tensione anche da spento.")).font(.footnote).foregroundStyle(Theme.soft) }
        case .play:
            if tired { BigButton(title: L("Cambia la valvola"), icon: "arrow.triangle.2.circlepath") { withAnimation(.sala) { job.swap(); page = .work }; keep() } }
            else if !placed, !store.visiting, store.project.amp.model != job.model { BigButton(title: L("Mettilo nella tua sala"), icon: "house") { put() } }
            else { BigButton(title: L("Finito"), icon: "checkmark") { dismiss() } }
            if !placed { Button { restart() } label: { Text(L("Costruiscine un altro")).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 44) }.buttonStyle(.plain) }
        }
    }
    /// Entra nella stanza al posto dell'ampli di adesso. I finali senza un pre non suonano: se manca, arriva insieme.
    private func put() { store.edit { p in p.pick(job.model); if job.plan == .mono, !p.hasVolume { p.settle(.pre) } }; store.mark("ampli"); withAnimation(.sala) { placed = true } }
    private func chip(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button { withAnimation(.sala) { f() } } label: { Text(t).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(on ? Theme.onInk : Theme.ink).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 44).background(on ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Theme.cell), in: .capsule) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []) }
    private func dot(_ c: (name: String, hex: UInt32), _ on: Bool, _ f: @escaping () -> Void) -> some View { Button { withAnimation(.sala) { f() } } label: { Circle().fill(Color(UIColor(hex: c.hex))).frame(width: 34, height: 34).overlay { Circle().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 1) }.padding(4).overlay { if on { Circle().strokeBorder(Theme.ink, lineWidth: 2) } }.frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(Press()).accessibilityLabel(Text(c.name)).accessibilityAddTraits(on ? .isSelected : []) }
    /// Un tratto per capitolo, che si riempie passo per passo. In riparazione dice cosa stai facendo.
    private var bar: some View {
        let l = job.plan.parts, all = job.plan.steps.count, step = job.step
        return VStack(alignment: .leading, spacing: 8) {
            if job.extra.isEmpty { HStack(spacing: 5) { ForEach(l.indices, id: \.self) { k in let a = l[k].from, b = k + 1 < l.count ? l[k + 1].from : all, f = min(1, max(0, Double(step - a) / Double(max(1, b - a)))); GeometryReader { g in Capsule().fill(Theme.ink.opacity(0.13)).overlay(alignment: .leading) { Capsule().fill(Theme.ink).frame(width: g.size.width * f) } }.frame(height: 4) } } }
            Text(job.done != nil ? L("Manutenzione") : job.fixing ? L("Riparazione") : l.last { step >= $0.from }?.name ?? "").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.soft)
        }.accessibilityElement().accessibilityLabel(Text(L("Passo \(min(step + 1, all)) di \(all)")))
    }
}
