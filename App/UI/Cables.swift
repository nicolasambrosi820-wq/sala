import SceneKit
import SwiftUI

// I cavi: guaina intrecciata, spinotti di metallo, i due fili delle casse attorcigliati. Nessuna marca: sono i tipi che si trovano in negozio.

extension Cord {
    /// Guaina, filo che spunta nell'intreccio, metallo degli spinotti.
    var look: (skin: UInt32, thread: UInt32, metal: UInt32) {
        switch self { case .nero: (0x1D1E21, 0x3C3E43, 0xC9CACC); case .argento: (0xA7ABB0, 0xE4E6E8, 0xD8DADC); case .blu: (0x1F3560, 0x5E7FB8, 0xC9CACC); case .rame: (0xB4693C, 0xE0A070, 0xD9B45B); case .bianco: (0xDFDCD4, 0xFAF8F2, 0xD9B45B); case .serie: (0x1B1C1E, 0x1B1C1E, 0xD9B45B) }
    }
    /// Un pezzetto di guaina che si ripete: fili chiari e scuri che passano uno sopra l'altro.
    private static var kept: [Cord: UIImage] = [:]
    var weave: UIImage {
        if let i = Cord.kept[self] { return i }; let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let N = 256.0, c = look
        func tone(_ h: UInt32, _ k: Double) -> UIColor { UIColor(hex: Objects3D.shade(h, k)) }
        let i = UIGraphicsImageRenderer(size: CGSize(width: N, height: N), format: f).image { x in
            let g = x.cgContext; tone(c.skin, 0.55).setFill(); g.fill(CGRect(x: 0, y: 0, width: N, height: N))
            if self == .rame {
                // Trefoli di rame sotto la guaina trasparente: tante righe di traverso.
                for k in -16..<32 { let a = Double(k) * 16; tone(k % 3 == 0 ? c.thread : c.skin, k % 2 == 0 ? 1.05 : 0.86).setStroke(); g.setLineWidth(12.5); g.move(to: CGPoint(x: a, y: -4)); g.addLine(to: CGPoint(x: a + N + 8, y: N + 4)); g.strokePath() }
                return
            }
            let n = 8, s = N / Double(n)
            for j in 0..<n { for i in 0..<n {
                let up = (i + j) % 2 == 0, x0 = Double(i) * s, y0 = Double(j) * s; g.saveGState(); g.translateBy(x: x0 + s / 2, y: y0 + s / 2); g.rotate(by: up ? .pi / 4 : -.pi / 4)
                let bright = (i + 2 * j) % 4 == 0; for t in 0..<4 { let v = (Double(t) - 1.5) * s * 0.19, edge = t == 0 || t == 3; tone(bright ? c.thread : c.skin, edge ? 0.82 : 1.12).setFill(); g.addPath(CGPath(roundedRect: CGRect(x: -s * 0.66, y: v - s * 0.085, width: s * 1.32, height: s * 0.17), cornerWidth: s * 0.08, cornerHeight: s * 0.08, transform: nil)); g.fillPath() }
                g.restoreGState()
            } }
        }
        Cord.kept[self] = i; return i
    }
}
extension Mesh {
    /// Lo stesso percorso con i punti tutti alla stessa distanza: così l'intreccio non si allunga nelle curve.
    static func even(_ p: [SIMD3<Double>], _ step: Double) -> [SIMD3<Double>] {
        guard var last = p.first else { return p }; var o = [last], left = step
        for q in p.dropFirst() { var d = q - last, l = (d * d).sum().squareRoot(); while l >= left, l > 1e-9 { last += d * (left / l); o.append(last); d = q - last; l = (d * d).sum().squareRoot(); left = step }; left -= l; last = q }
        if let e = p.last, let z = o.last { let d = e - z; if o.count == 1 || (d * d).sum().squareRoot() > step * 0.3 { o.append(e) } else { o[o.count - 1] = e } }; return o
    }
    /// Un filo che gira intorno al percorso: due di questi fanno il cavo attorcigliato.
    static func twist(_ p: [SIMD3<Double>], _ r: Double, _ pitch: Double, _ phase: Double, step: Double) -> [SIMD3<Double>] {
        var up = SIMD3<Double>(0, 1, 0), o: [SIMD3<Double>] = []
        for (j, c) in p.enumerated() {
            let a = p[max(0, j - 1)], b = p[min(p.count - 1, j + 1)]; var t = b - a; t /= max(1e-9, (t * t).sum().squareRoot()); if abs((t * up).sum()) > 0.95 { up = abs(t.x) < 0.8 ? SIMD3(1, 0, 0) : SIMD3(0, 0, 1) }
            var s = cross(t, up); s /= max(1e-9, (s * s).sum().squareRoot()); let u = cross(s, t); up = u; let k: Double = phase + Double(j) * step / pitch * 2 * .pi
            let clearance = Double(min(j, p.count - 1 - j)) * step
            let blend = min(1.0,clearance / max(0.004,r * 3))
            let radius = r * blend * blend * (3 - 2 * blend)
            o.append(c + s * (cos(k) * radius) + u * (sin(k) * radius))
        }
        return o
    }
}
extension Objects3D {
    /// Un cavo dietro al rack, da una presa all'altra o giù fino a terra.
    static func wire(_ k: Wire, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ cord: Cord, at ea: [SIMD2<Double>]? = nil, to eb: [SIMD2<Double>]? = nil, on: Bool, faint: Bool, floor: Bool, only: Spinotto.Part? = nil, lane: Int = 0, rearLimit: Double = .infinity) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, c = cord.look, step = 0.005, fat = on ? 1.12 : 1.0, plain = cord == .serie
        let metal = s.skin(c.metal, 0.2, metal: 0.95), rubber = s.skin(0x131416, 0.62), red = s.skin(0xC22A22, 0.35), white = s.skin(0xF0EEE8, 0.35), black = s.skin(0x0C0C0D, 0.4)
        func jacket(_ around: Double) -> SCNMaterial {
            if plain { return s.skin(c.skin, 0.42) }; let m = s.skin(0xFFFFFF, cord == .rame ? 0.12 : 0.7, map: cord.weave, cloth: cord == .rame ? 0 : 0.4); m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.contentsTransform = SCNMatrix4MakeScale(Float(around), 0.33, 1); return m
        }
        func run(_ p: [SIMD3<Double>], _ r: Double, _ m: SCNMaterial) { let n = SCNNode(Mesh.tube(p, r, m, sides: 14)); g.addChildNode(n); if let e = p.last { let q = SCNSphere(radius: r * 0.98); q.segmentCount = 14; q.materials = [rubber]; g.addChildNode(SCNNode(q, e.x, e.y, e.z)) } }
        /// Un pezzo tornito che parte da `e` e va indietro, via dal pannello.
        func part(_ p: [(Double, Double)], _ m: SCNMaterial, _ e: SIMD3<Double>, _ along: SIMD3<Double> = SIMD3(0, 0, -1)) { let n = Mesh.turn(p, m); n.position = SCNVector3(e.x, e.y, e.z); n.look(at: SCNVector3(e.x - along.x, e.y - along.y, e.z - along.z)); g.addChildNode(n) }
        func rca(_ e: SIMD3<Double>, _ ring: SCNMaterial) {
            part([(0.0001, 0), (0.0056, 0), (0.0060, 0.0008), (0.0060, 0.0072), (0.0053, 0.0078), (0.0053, 0.0092), (0.0062, 0.0098), (0.0062, 0.0215), (0.0052, 0.0240), (0.0001, 0.0240)], plain ? rubber : metal, e); part([(0.0060, 0.0112), (0.0065, 0.0114), (0.0065, 0.0142), (0.0060, 0.0144)], ring, e)
            part([(0.0044, 0.0235), (0.0043, 0.0260), (0.0036, 0.0275), (0.0040, 0.0290), (0.0032, 0.0305), (0.0035, 0.0320), (0.0027, 0.0350), (0.0001, 0.0350)], rubber, e)
        }
        func banana(_ e: SIMD3<Double>, _ ring: SCNMaterial) { part([(0.0018, -0.0064), (0.002, -0.0058), (0.002, 0)], metal, e); part([(0.0001, 0), (0.0046, 0), (0.0050, 0.0008), (0.0050, 0.0240), (0.0040, 0.0270), (0.0001, 0.0270)], metal, e); part([(0.0049, 0.0060), (0.0054, 0.0062), (0.0054, 0.0125), (0.0049, 0.0127)], ring, e) }
        let back = SIMD3<Double>(0, 0, -1)
        /// Dove stanno i due spinotti rispetto al centro della presa: dipende dal pannello.
        func offs(_ e: [SIMD2<Double>]?, _ d: [SIMD3<Double>]) -> [SIMD3<Double>] { guard let e, e.count == d.count else { return d }; return e.map { SIMD3($0.x, $0.y, 0) } }
        /// La strada del cavo fra due punti: esce dritto, poi cade per il suo peso.
        func road(_ p: SIMD3<Double>, _ q: SIMD3<Double>) -> [SIMD3<Double>] {
            // Ogni cavo ha la sua profondità e la sua altezza: passano uno accanto all'altro, non uno dentro l'altro.
            let pts: [SIMD3<Double>], deep = 0.030 + Double(lane) * 0.0105, half: Double = only == .rosso || only == .meno ? 0.006 : 0
            if floor {
                // Scende dritto vicino al mobile, si appoggia e corre per terra.
                let z = min(p.z, rearLimit) - deep, x = p.x + (q.x - p.x) * 0.05, y = 0.007, r = min(0.10, max(0.02, p.y * 0.35)), s = q.x < p.x ? -1.0 : 1.0, run = max(0.03, min(0.09, abs(q.x - p.x) * 0.3))
                pts = p.y > 0.09 ? [p, p + SIMD3(0, -0.004, -0.018), SIMD3(p.x, p.y - 0.035, z), SIMD3(x, p.y * 0.5, z), SIMD3(x, y + r, z), SIMD3(x + s * run * 0.35, y + r * 0.2, z), SIMD3(x + s * run, y, z), q] : [p, p + SIMD3(0, -0.004, -0.018), SIMD3(x + s * run * 0.5, max(y, p.y * 0.4), z), SIMD3(x + s * run, y, z), q]
            } else {
                // Scende subito sotto il pannello, corre dritto e risale in verticale: non passa in diagonale davanti alle altre prese.
                let top = p.y > q.y ? p : q, low = p.y > q.y ? q : p, z = min(p.z, q.z, rearLimit) - deep - half, s = top.x < low.x ? -1.0 : 1.0, dx = abs(top.x - low.x), base = max(0.014, low.y - 0.062 - Double(lane % 6) * 0.007), bend = min(0.035, dx * 0.4), out = SIMD3<Double>(0, -0.004, -0.018)
                let first: SIMD3<Double> = low + out, final: SIMD3<Double> = top + out; var a: [SIMD3<Double>] = [low, first]
                if dx < 0.02 { a.append(SIMD3<Double>((low.x + top.x) / 2, max(0.012, low.y - 0.025), z)) } else {
                    let y1: Double = low.y - (low.y - base) * 0.55, y2: Double = base + min(0.04, (top.y - base) * 0.4), y3: Double = top.y - min(0.03, (top.y - base) * 0.3)
                    a.append(SIMD3<Double>(low.x, y1, z)); a.append(SIMD3<Double>(low.x + s * bend, base, z)); a.append(SIMD3<Double>(top.x - s * bend, base, z)); a.append(SIMD3<Double>(top.x, y2, z)); a.append(SIMD3<Double>(top.x, y3, z + 0.006))
                }
                a.append(final); a.append(top)
                pts = p.y > q.y ? a.reversed() : a
            }
            var route = Mesh.even(Mesh.smooth(pts, 16), step)
            guard route.count > 1 else { return [p, q] }
            for i in 1..<(route.count - 1) {
                route[i].y = max(0.006, route[i].y)
                let dx = min(abs(route[i].x - p.x), abs(route[i].x - q.x))
                if !floor && dx > 0.012 { route[i].z = min(route[i].z, rearLimit) }
            }
            route[0] = p
            route[route.count - 1] = q
            return route
        }
        /// I due capi corti che si uniscono in un cavo solo.
        func legs(_ e: SIMD3<Double>, _ offs: [SIMD3<Double>], _ tail: Double, _ r: Double, _ mats: [SCNMaterial]) -> SIMD3<Double> {
            let j = e + back * 0.088; for (i, o) in offs.enumerated() { let p = e + o + back * tail; g.addChildNode(SCNNode(Mesh.tube(Mesh.even(Mesh.smooth([p, p + back * 0.012, j - back * 0.014 + o * 0.22, j], 12), step), r, mats[min(i, mats.count - 1)], sides: 12))) }; return j
        }
        func collar(_ e: SIMD3<Double>, _ r: Double, _ along: SIMD3<Double>) { part([(0.0001, -0.010), (r * 0.72, -0.010), (r, -0.007), (r, 0.007), (r * 0.72, 0.010), (0.0001, 0.010)], plain ? rubber : metal, e, along) }
        // Uno spinotto per volta, col suo filo: è quello che tieni in mano quando attacchi tu.
        if let only, k.kind == .segnale || k.kind == .sub || k.kind == .casse {
            let ring = only == .rosso || only == .piu ? red : only == .meno ? black : k.kind == .sub ? metal : white, tail = k.kind == .casse ? 0.042 : 0.033, z = back * tail
            for (e, yes) in [(a, true), (b, !floor)] where yes { if k.kind == .casse { banana(e, ring); part([(0.0036, 0), (0.0036, 0.016), (0.0028, 0.018)], ring, e + back * 0.026) } else { rca(e, ring) } }
            run(road(a + z, floor ? b : b + z), k.kind == .casse ? 0.0027 : 0.0025, jacket(2)); return g
        }
        switch k.kind {
        case .segnale:
            if let one = k.single {
                // Un canale solo: uno spinotto per capo.
                let c = one == .rosso ? red : white, A = a + offs(ea, [SIMD3(0, 0, 0)])[0], B = b + offs(eb, [SIMD3(0, 0, 0)])[0]; rca(A, c); run(road(A + back * 0.033, floor ? b : B + back * 0.033), 0.0034 * fat, jacket(3)); if !floor { rca(B, c) }; break
            }
            let up = SIMD3<Double>(0, 0.009, 0), r = 0.0036 * fat, m = jacket(3), thin = jacket(2), oa = offs(ea, [up, -up]), ob = offs(eb, [up, -up]); for (i, c) in [white, red].enumerated() { rca(a + oa[i], c); if !floor { rca(b + ob[i], c) } }
            let p = legs(a, oa, 0.034, 0.0023, [thin]), q = floor ? b : legs(b, ob, 0.034, 0.0023, [thin]); collar(p, 0.0058, back); if !floor { collar(q, 0.0058, back) }; run(road(p, q), r, m)
        case .sub:
            let start = a + offs(ea, [.zero])[0], end = b + offs(eb, [.zero])[0]
            rca(start, metal)
            run(road(start + back * 0.033, floor ? b : end + back * 0.033), 0.0036 * fat, jacket(3))
            if !floor { rca(end, metal) }
        case .casse:
            let side = SIMD3<Double>(0.011, 0, 0), r = 0.0027 * fat, one = jacket(2), two = cord == .serie || cord == .rame ? (cord == .serie ? s.skin(0xA8322A, 0.42) : jacket(2)) : one, oa = offs(ea, [side, -side]); for (o, c) in [(oa[0], red), (oa[1], black)] { banana(a + o, c); let e = a + o + back * 0.026; part([(0.0036, 0), (0.0036, 0.016), (0.0028, 0.018)], c, e) }
            let p = legs(a, oa, 0.026, r, [two, one]); collar(p, 0.0070, back); let way = road(p, b); run(Mesh.twist(way, r, 0.05, 0, step: step), r, two); run(Mesh.twist(way, r, 0.05, .pi, step: step), r, one)
        case .digitale:
            // Cavo ottico: spina quadrata di plastica e guaina sottile.
            for (e, yes) in [(a, true), (b, !floor)] where yes { g.addChildNode(.box(0.0098, 0.0094, 0.0160, 0.0010, rubber, e.x, e.y, e.z - 0.0080)); g.addChildNode(.box(0.0082, 0.0078, 0.0040, 0.0006, s.skin(0x3A3C41, 0.3), e.x, e.y, e.z - 0.0005)); part([(0.0001, 0.016), (0.0040, 0.016), (0.0036, 0.022), (0.0026, 0.030), (0.0001, 0.030)], rubber, e) }; run(road(a + back * 0.030, floor ? b : b + back * 0.030), 0.0020 * fat, rubber)
        case .massa:
            // La forcella d'oro sotto la vite, e un filo solo.
            let gold = s.skin(0xD9B45B, 0.25, metal: 0.9), green = s.skin(0x3E8E5A, 0.5); for (e, yes) in [(a, true), (b, !floor)] where yes { for x in [-1.0, 1] { g.addChildNode(.box(0.0020, 0.0110, 0.0009, 0.0002, gold, e.x + x * 0.0034, e.y, e.z - 0.004)) }; g.addChildNode(.box(0.0088, 0.0032, 0.0009, 0.0002, gold, e.x, e.y - 0.0065, e.z - 0.004)); part([(0.0001, 0), (0.0024, 0), (0.0024, 0.011), (0.0001, 0.011)], green, e + SIMD3(0, -0.0068, -0.0035)) }
            let d = SIMD3<Double>(0, -0.0068, -0.013); run(road(a + d, floor ? b : b + d), 0.0013 * fat, green)
        case .corrente:
            let r = 0.0052 * fat; for (e, yes) in [(a, true), (b, !floor)] where yes { let n = Mesh.shell(0.027, 0.019, 0.030, 0.004, [], rubber, rubber); n.position = SCNVector3(e.x, e.y - 0.0095, e.z - 0.016); g.addChildNode(n); part([(0.0001, 0.030), (0.0088, 0.030), (0.0084, 0.036), (0.0066, 0.038), (0.0074, 0.041), (0.0058, 0.044), (0.0062, 0.048), (0.0001, 0.049)], rubber, e) }
            run(road(a + back * 0.048, floor ? b : b + back * 0.048), r, jacket(4))
        }
        g.name = "cavo " + k.id; if faint { g.opacity = 0.22 }; return g
    }
}
/// La fila dei cavi tra cui scegliere, nella scheda sul retro.
struct CordRow: View {
    let wire: Wire
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, now = p.cord(wire), all = p.wires.filter { $0.kind != .massa }
        if wire.kind != .massa {
            VStack(alignment: .leading, spacing: 2) {
                HStack { Text(L("Cavo")).foregroundStyle(Theme.soft); Text(now.name).foregroundStyle(Theme.ink).fontWeight(.semibold); Spacer(minLength: 8); if all.contains(where: { p.cord($0) != now }) { Button(L("Usa per tutti")) { set { $0.cords = ["*": now] } }.foregroundStyle(Theme.blue).fontWeight(.semibold) } }.font(.subheadline).lineLimit(1).minimumScaleFactor(0.8).frame(minHeight: 34)
                HStack(spacing: 0) { ForEach(Cord.allCases) { c in
                    Button { set { $0.cords = ($0.cords ?? [:]).merging([wire.id: c]) { $1 } } } label: { Circle().fill(ImagePaint(image: Image(uiImage: c.weave), scale: 0.12)).stroke(c == now ? Theme.blue : Color.primary.opacity(0.15), lineWidth: c == now ? 3 : 1).frame(width: 32, height: 32).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(c.name)).accessibilityAddTraits(c == now ? .isSelected : [])
                } }
            }.sensoryFeedback(.selection, trigger: now)
        }
    }
    private func set(_ f: (inout Project) -> Void) { withAnimation(.sala) { store.style(f) } }
}
