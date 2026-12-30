import SceneKit
import UIKit

/// Casse, mobili e crossover in 3D.
enum Objects3D {
    private static func arc(_ n: Int, _ f: (Double) -> (Double, Double)) -> [(Double, Double)] { (0...n).map { f(Double($0) / Double(n)) } }
    /// Fibra intrecciata: due fili che passano uno sopra l'altro.
    static func weave(_ hex: UInt32) -> UIImage? {
        if let i = woven[hex] { return i }; let N = 64, c = [Double(hex >> 16 & 255), Double(hex >> 8 & 255), Double(hex & 255)]; var px = [UInt8](repeating: 255, count: N * N * 4)
        for y in 0..<N { for x in 0..<N { let a = (x / 16 + y / 16) % 2 == 1, u = Double((a ? x : y) % 16) / 16, v = Double((a ? y : x) % 16) / 16, k: Double = (a ? 1.16 : 0.84) * (0.62 + 0.42 * sin(u * .pi)) * (0.86 + 0.16 * sin(v * .pi * 5)); for j in 0..<3 { px[(y * N + x) * 4 + j] = UInt8(min(255, c[j] * k)) } } }
        guard let g = Surf.bitmap(px, N, N) else { return nil }; let i = UIImage(cgImage: g); woven[hex] = i; return i
    }
    private static var woven: [UInt32: UIImage] = [:]
    private static var mirrors: [Bool: UIImage] = [:]
    /// Quello che si vede in uno specchio: parete chiara in alto, pavimento caldo in basso, tutto sfocato, e due strisce di luce.
    static func silver(_ night: Bool) -> UIImage? {
        if let i = mirrors[night] { return i }; let N = 128, k: Double = night ? 0.30 : 1; var px = [UInt8](repeating: 255, count: N * N * 4)
        let up: [Double] = [214, 217, 216], mid: [Double] = [232, 230, 225], low: [Double] = [196, 178, 156]
        for y in 0..<N { for x in 0..<N {
            let v = Double(y) / Double(N - 1), u = Double(x) / Double(N - 1), t: Double = min(1, max(0, (v - 0.58) / 0.42)), e: Double = t * t * (3 - 2 * t), q: Double = u + v * 0.75
            let a: Double = exp(-pow((q - 0.62) / 0.085, 2)), c: Double = exp(-pow((q - 0.86) / 0.030, 2)), shine: Double = 1 + 0.085 * a + 0.055 * c, side: Double = 0.94 + 0.06 * u
            for j in 0..<3 { let top: Double = up[j] + (mid[j] - up[j]) * min(1, v / 0.58), z: Double = (top + (low[j] - top) * e) * shine * side * k; px[(y * N + x) * 4 + j] = UInt8(max(0, min(255, z))) }
        } }
        guard let g = Surf.bitmap(px, N, N) else { return nil }; let i = UIImage(cgImage: g); mirrors[night] = i; return i
    }
    /// Un altoparlante. Il piano zero è il frontale: anello a filo, cono che scende dentro.
    static func driver(_ dia: Double, _ kind: Cone.Kind?, _ b: Brand, plate wide: Double? = nil, mouth: (w: Double, h: Double)? = nil) -> SCNNode {
        let R = dia / 2, g = SCNNode(), s = Gloss.current, plate = s.skin(0x1B1C1F, 0.52), silver = s.skin(0xA9ACB1, 0.46, metal: 0.72); func add(_ p: [(Double, Double)], _ m: SCNMaterial, _ flat: Double = 0) { g.addChildNode(Mesh.turn(p, m, flat: flat)) }
        switch kind ?? (dia < 0.04 ? .dome : nil) {
        case .dome:
            // Piastra, viti e cupola con la luce calcolata; quelle grandi hanno una piastra più stretta.
            let F = wide.map { $0 / 2 } ?? R * (dia > 0.04 ? 1.8 : 2.06), wideOne = F > R * 2.7, edge = wideOne ? 4.0 : 2.06, k = max(0.4, (F / R - 1.1) / (edge - 1.1)), lit = Cono.dome(b, soft: !b.silver, wide: wideOne), flat = 1 / ((wideOne ? 8.2 : 4.2) * R); func turn(_ p: [(Double, Double)], _ squeeze: Bool) { g.addChildNode(Mesh.turn(p.map { (squeeze ? R * (1.1 + ($0.0 - 1.1) * k) : R * $0.0, R * $0.1) }, lit, flat: flat, shift: 0.5, stretch: squeeze ? k : 1, pivot: R * 1.1)) }
            turn(wideOne ? [(1.1, -0.1), (1.5, 0.0), (2.1, 0.1), (3.0, 0.1), (3.9, 0.1), (4.0, 0.06), (4.0, -0.02)] : [(1.1, -0.1), (1.3, -0.02), (1.62, 0.085), (2.0, 0.08), (2.06, 0.05), (2.06, -0.02)], true)
            turn(arc(10) { (0.98 + 0.14 * $0, -0.1 + 0.1 * sin($0 * .pi)) }, false); turn(arc(18) { (sin($0 * .pi / 2) + 0.0005, -0.09 + 0.5 * cos($0 * .pi / 2)) }, false); return g
        case .guide: // conca larga: la luce è già dentro, il colore è quello del mobile o della piastra
            let G = (wide ?? dia * 5) / 2, P = G * 0.42, lit = Cono.dish(b), flat = 1 / (2.04 * G); func turn(_ p: [(Double, Double)]) { g.addChildNode(Mesh.turn(p, lit, flat: flat, shift: 0.5)) }
            turn(arc(22) { t in let r = R * 1.25 + (G * 0.95 - R * 1.25) * t; return (r, 0.0014 - P * pow(1 - t, 1.15)) } + [(G * 0.985, 0.0022), (G, 0.0012), (G, -0.002)])
            let soft = Cono.dome(b, soft: !b.silver, wide: false), k = 1 / (4.2 * R), cup = Mesh.turn(arc(18) { (R * sin($0 * .pi / 2) + 0.00001, R * 0.5 * cos($0 * .pi / 2)) }, soft, flat: k, shift: 0.5), lip = Mesh.turn(arc(6) { (R * (1.0 + 0.27 * $0), R * 0.12 * sin($0 * .pi)) }, s.skin(0x141415, 0.7, shine: 0.03)); for n in [cup, lip] { n.position.z = Float(0.0018 - P); g.addChildNode(n) }; return g
        case .horn: // tromba quadrata che si stringe verso la gola
            let k = mouth.map { (a: $0.w / 2, b: $0.h / 2, deep: min(0.2, $0.w * 0.24)) } ?? horn(dia), gola = min(R * 1.05, k.b * 0.42); var m = Mesh(); let N = 48, steps = 10, hole = Mesh.Hole(x: 0, y: 0, a: k.a, b: k.b, square: true), end = Mesh.Hole(x: 0, y: 0, a: gola, b: gola)
            for j in 0...steps { let t = Double(j) / Double(steps), e = pow(t, 0.62), z = -k.deep * t; for i in 0...N { let a = Double(i) / Double(N) * 2 * .pi, r = hole.edge(a) * (1 - e) + end.edge(a) * e, q = 0.55 + 0.3 * t, l = (1 + q * q).squareRoot(); m.p.append(SCNVector3(r * cos(a), r * sin(a), z)); m.n.append(SCNVector3(-cos(a) / l, -sin(a) / l, q / l)); m.uv.append(CGPoint(x: Double(i) / Double(N), y: t)) } }
            for j in 0..<steps { for i in 0..<N { let a = Int32(j * (N + 1) + i), c = a + Int32(N + 1); m.idx += [a, a + 1, c + 1, a, c + 1, c] } }
            g.addChildNode(SCNNode(m.geometry(s.skin(0x17181A, 0.3)))); if mouth != nil { let f = Mesh.shell(k.a * 2 + 0.012, k.b * 2 + 0.012, 0.004, 0.0018, [Mesh.Hole(x: 0, y: k.b + 0.006, a: k.a, b: k.b, square: true)], s.skin(0x1A1B1D, 0.36), s.skin(0x1A1B1D, 0.36), open: true); f.position = SCNVector3(0, -k.b - 0.006, 0.001); g.addChildNode(f) }; let dome = Mesh.turn(arc(12) { (gola * sin($0 * .pi / 2) + 0.0001, R * 0.5 * cos($0 * .pi / 2)) }, b.copper ? s.skin(0xC98A55, 0.2, metal: 1) : silver); dome.position.z = Float(-k.deep - 0.001); g.addChildNode(dome); return g
        case .ribbon:
            let h = max(0.044, dia * 1.45), w = h * 0.62, p = Mesh.shell(w * 1.5, h * 1.22, 0.005, 0.0022, [], plate, plate), gold = s.skin(b.ribbon, 0.3, metal: 1); p.position = SCNVector3(0, -h * 0.61, 0.001)
            if b.disc, let G = wide.map({ $0 / 2 }) { g.addChildNode(Mesh.turn([(0.00001, 0.0014), (G * 0.86, 0.002), (G * 0.93, 0.0045), (G, 0.003), (G, -0.001)], plate)) } else { g.addChildNode(p) }
            for i in 0..<9 { let r = SCNNode(SCNCapsule(capRadius: w * 0.042, height: h * 0.86), (Double(i) - 4) * w * 0.092, 0, 0.0034); r.geometry?.materials = [gold]; g.addChildNode(r) }; return g
        case .panel: return g
        default: break
        }
        let D = R * 0.34, coax = kind == .coax, lit = Cono.skin(b, big: dia > 0.2, screws: b.bolts), flat = 1 / (2.3 * R); func turn(_ p: [(Double, Double)]) { g.addChildNode(Mesh.turn(p, lit, flat: flat, shift: 0.5)) }
        // Stesso profilo usato per calcolare la luce: anello, bordo in gomma, cono e cupolino.
        turn([(R * 1.0, -R * 0.02), (R * 1.0, R * 0.012), (R * 1.03, R * 0.028), (R * 1.112, R * 0.028), (R * 1.13, R * 0.014), (R * 1.13, -R * 0.01)])
        turn(arc(20) { (R * (1.0 - 0.2 * (1 - $0)), R * (-0.012 + 0.085 * pow(max(0, sin($0 * .pi)), 0.85))) }.sorted { $0.0 < $1.0 })
        turn(arc(24) { t in let q = 1 - t; return (R * (0.80 - 0.51 * q), R * -0.015 - D * pow(q, 0.86)) })
        if coax { add([(R * 0.2, -D * 1.02), (R * 0.27, -D * 0.93), (R * 0.31, -D * 0.96)], plate); add(arc(12) { (R * 0.2 * sin($0 * .pi / 2) + 0.0001, -D * 1.02 + R * 0.1 * cos($0 * .pi / 2)) }, silver) }
        else if b.bullet { add(arc(14) { (R * 0.24 * pow($0, 0.7) + 0.0001, -D + R * 0.42 * (1 - pow($0, 1.7))) }, b.bright ? silver : s.skin(0x141517, 0.45)); add([(R * 0.2, -D), (R * 0.3, -D)], s.skin(0x101011, 0.72, shine: 0.035)) }
        else { turn(arc(16) { (R * 0.31 * sin($0 * .pi / 2) + 0.00001, R * (-0.34 + 0.17 * cos($0 * .pi / 2))) }) }
        return g
    }
    private static func horn(_ dia: Double) -> (a: Double, b: Double, deep: Double) { let big = dia > 0.03, w = big ? min(0.3, dia * 4.6) : min(0.13, dia * 4.4); return (w / 2, (big ? w * 0.42 : w * 0.8) / 2, big ? 0.07 : 0.034) }
    /// Vernice del mobile della cassa.
    static func paint(_ f: Finish) -> SCNMaterial { switch f { case .nero: Gloss.current.skin(0x0D0E10, 0.17); case .bianco: Gloss.current.skin(0xEFEFEC, 0.2); case .legno: Gloss.current.skin(0xFFFFFF, 0.36, map: Surf.plank) } }
    static func speaker(_ m: SpeakerModel, _ f: Finish, sub: Bool, port: Double = 0) -> SCNNode {
        if port == 0, let n = Cotta.node(m, f) { return n }
        let g = SCNNode(), w = m.w / 1000, whole = m.h / 1000, d = m.d / 1000, q = Dress(m), h = q.top ? whole - 0.055 : whole, b = Brand.of(m).dressed(q, f), z = d / 2, soft = q.shape == .smusso ? min(w, h) * 0.11 : q.shape == .uovo ? min(w, h) * 0.16 : max(0.005, min(b.round, min(w, h) * 0.12)), body = q.skin(f), s = Gloss.current
        if q.rounded { return pod(m, f, q) }; if q.shape == .prua { return prow(m, f, q, b) }
        let bow = q.shape == .curvo ? 0.42 : 0, lean = q.shape == .inclinato ? 0.09 : 0, slim = q.shape == .rastremato ? 0.27 : 0, tilt = Float(-atan(lean)), wood = q.cheeks ? 0.022 : 0, cw = w - wood * 2, bevel = q.shape == .tagliato ? w * 0.075 : 0, span = w * (q.shape == .tagliato ? 0.85 : q.shape == .uovo ? 0.86 : 1)
        if q.top { // il tweeter ha il suo guscio, sopra il mobile
            let pod = SCNNode(), shell = s.skin(0x9A9DA2, 0.3, metal: 0.9), tip = Mesh.turn([(0.0001, -0.095), (0.009, -0.085), (0.019, -0.045), (0.0245, 0.005), (0.025, 0.043), (0.0245, 0.055), (0.0215, 0.061), (0.0135, 0.059)], shell), dome = driver(0.026, .dome, Brand(silver: true)); dome.position.z = 0.055; pod.addChildNode(tip); pod.addChildNode(dome); pod.position = SCNVector3(0, h + 0.028, z - 0.11); g.addChildNode(pod); let foot = Mesh.shell(0.012, 0.012, 0.05, 0.003, [], shell, shell); foot.position = SCNVector3(0, h - 0.002, z - 0.1); g.addChildNode(foot)
        }
        if m.cones.contains(where: { $0.kind == .panel }) { // pannello planare: telaio sottile e tela
            let t = max(0.03, min(d, 0.05)); g.addChildNode(Mesh.shell(w, h, t, 0.008, [], body, body)); let c = Mesh.shell(w * 0.86, h * 0.9, 0.006, 0.002, [], s.skin(f == .bianco ? 0xD9DADC : 0x2C2E31, 0.95), s.skin(f == .bianco ? 0xD9DADC : 0x2C2E31, 0.95)); c.position = SCNVector3(0, h * 0.07, t / 2); let p = Mesh.shell(w * 1.05, 0.03, 0.36, 0.01, [], s.skin(0x17181A, 0.3), s.skin(0x17181A, 0.3)); g.add(c, p); return g
        }
        var holes: [Mesh.Hole] = []
        var first = true
        for c in m.cones {
            let D = min(c.mm / 1000, min(min(cw, span), h) * 0.95 / 1.13), big = c.mm > 40 && c.kind != .dome && c.kind != .guide, n = driver(D, c.kind, big && !first ? b.second : b, plate: c.plate.map { min($0 / 1000, min(cw, span) * 0.94) }, mouth: c.kind == .horn ? q.tromba.map { (c.mm > 40 || !m.cones.contains { $0.kind == .horn && $0.mm > 40 }) ? ($0.w * min(w, h), $0.h * min(w, h)) : ($0.w * min(w, h) * 0.55, $0.h * min(w, h) * 0.5) } : nil), x = (c.x ?? 0.5) * w - w / 2, y = c.y * whole; if big { first = false }; n.position = SCNVector3(x, y, z * (1 - slim * c.y) - lean * y); n.eulerAngles.x = slim > 0 ? Float(-atan(slim * d / 2 / h)) : tilt; if q.grille == nil { g.addChildNode(n) }; let kind = c.kind ?? (D < 0.04 ? .dome : nil)
            switch kind { case .horn: let k = q.tromba.map { u -> (a: Double, b: Double, deep: Double) in let s = min(w, h) * ((c.mm > 40 || !m.cones.contains { $0.kind == .horn && $0.mm > 40 }) ? 1 : 0.53); return (u.w * s / 2, u.h * s / 2, 0) } ?? horn(D); holes.append(Mesh.Hole(x: x, y: y, a: k.a, b: k.b, square: true)); case .ribbon, .panel: break; case .guide: let r = min((c.plate ?? D * 5000) / 2000, min(cw, span) * 0.47) * 0.985; holes.append(Mesh.Hole(x: x, y: y, a: r, b: r)); case .dome: let r = min(c.plate.map { $0 / 2000 * 0.95 } ?? 9, D / 2 * 1.7); holes.append(Mesh.Hole(x: x, y: y, a: r, b: r)); default: holes.append(Mesh.Hole(x: x, y: y, a: D * 0.545, b: D * 0.545)) }
        }
        if port > 0 {
            let r = port / 2, x = w / 2 - r - 0.035, y = r + 0.04, p = Mesh.turn([(r, -0.12), (r, -0.02), (r * 1.06, -0.006), (r * 1.2, 0.0012), (r * 1.26, 0.0008)], s.skin(0x141517, 0.45)), k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(white: 0.02, alpha: 1)
            let end = Mesh.turn([(0.0001, -0.119), (r, -0.119)], k); if !holes.contains(where: { $0.y - $0.b < y + r * 1.25 && w <= h * 1.25 }) { holes.append(Mesh.Hole(x: x, y: y, a: r * 1.2, b: r * 1.2)) }; p.position = SCNVector3(x, y, z); end.position = SCNVector3(x, y, z); g.add(p, end)
        }
        // Sbocco reflex davanti, dove il modello vero ce l'ha.
        if let v = q.vent, q.grille == nil, port == 0 {
            let low = m.cones.map { $0.y * whole - ($0.kind == .guide || $0.kind == .dome ? ($0.plate ?? $0.mm * 2) / 2000 : $0.mm / 1000 * 0.6) }.min() ?? 0, dark = SCNMaterial(); dark.lightingModel = .constant; dark.isDoubleSided = true; dark.diffuse.contents = UIColor(white: 0.025, alpha: 1); func fits(_ y: Double, _ b: Double) -> Bool { !holes.contains { $0.y - $0.b < y + b } && w <= h * 1.25 }
            if v == "fessura" { let H = max(0.012, min(0.024, low * 0.26)), W = min(cw * 0.62, 0.2), y = max(H / 2 + 0.012, low * 0.42); if fits(y, H / 2) { holes.append(Mesh.Hole(x: 0, y: y, a: W / 2, b: H / 2, square: true)); g.addChildNode(.box(W * 1.05, H * 1.4, 0.002, 0.0005, dark, 0, y, z - 0.03)) } }
            else {
                let n = v == "tre" ? 3 : v == "due" ? 2 : 1, R0 = min(sub ? 0.062 : 0.04, cw * (n == 1 ? 0.155 : n == 2 ? 0.15 : 0.12), low * 0.36), y0 = max(R0 * 1.3 + 0.008, low * 0.5), R1 = q.port.map { $0.d * w / 2.15 } ?? R0, y1 = q.port.map { $0.y * whole } ?? y0
                // Il reflex non sparisce mai: se tocca il woofer scende, e se non basta si stringe un po'.
                let floor = holes.filter { abs($0.x) < $0.a + R1 }.map { $0.y - $0.b }.min() ?? whole, tight = !fits(y1, R1 * 1.3) && n == 1, R = tight ? min(R1, max(0, (floor - 0.012) / 2.62)) : R1, y = tight ? max(R * 1.3 + 0.008, floor - R * 1.3 - 0.002) : y1
                if R > 0.009, fits(y, R * 1.3) { for x in n == 1 ? [0.0] : n == 2 ? [-cw * 0.24, cw * 0.24] : [-cw * 0.3, 0, cw * 0.3] {
                    let p = Mesh.turn([(R * 0.96, -0.09), (R, -R * 0.5), (R * 1.12, -0.001), (R * 1.27, 0.0014), (R * 1.3, -0.0005)], s.skin(sub && q.ring != nil ? 0x8E9195 : 0x18191B, 0.5)), e = Mesh.turn([(0.0001, -0.085), (R, -0.085)], dark); for k in [p, e] { k.position = SCNVector3(x, y, z); g.addChildNode(k) }; if n == 1 { holes.append(Mesh.Hole(x: x, y: y, a: R * 1.2, b: R * 1.2)) }
                } }
            }
        }
        // Fori reflex nei punti veri: larghezza e altezza in frazioni del frontale, diametro in frazioni della larghezza.
        for o in q.fori where q.grille == nil { let R = o.d * w / 2, x = (o.x - 0.5) * w, y = o.y * whole, k = SCNMaterial(); k.lightingModel = .constant; k.isDoubleSided = true; k.diffuse.contents = UIColor(white: 0.02, alpha: 1); guard !holes.contains(where: { hypot($0.x - x, $0.y - y) < max($0.a, $0.b) + R * 1.02 }) else { continue }
            // Il frontale si taglia a strisce: due fori alla stessa altezza no, allora il secondo si disegna appoggiato.
            if holes.contains(where: { abs($0.y - y) < $0.b + R }) || q.fori.contains(where: { $0.x != o.x && abs($0.y - o.y) * whole < R * 2 }) { let a = Mesh.turn([(R * 0.8, 0.0009), (R * 0.88, 0.0016), (R * 0.97, 0.0018), (R * 1.03, 0)], s.skin(0x232426, 0.45)), b = Mesh.turn([(0.0001, 0.0008), (R * 0.81, 0.0008)], k); for n in [a, b] { n.position = SCNVector3(x, y, z); g.addChildNode(n) }; continue }
            let p = Mesh.turn([(R * 0.8, -0.09), (R * 0.8, -R * 0.4), (R * 0.87, -R * 0.14), (R * 0.95, 0.0004), (R, 0.0012), (R * 1.03, -0.0004)], s.skin(0x17181A, 0.5)), e = Mesh.turn([(0.0001, -0.085), (R * 0.81, -0.085)], k); for n in [p, e] { n.position = SCNVector3(x, y, z); g.addChildNode(n) }; holes.append(Mesh.Hole(x: x, y: y, a: R * 0.97, b: R * 0.97)) }
        if q.viti > 0 { let k = s.skin(0x0E0F10, 0.45), e = max(0.012, w * 0.062), rows = q.viti > 4 ? [e, whole / 2, h - e] : [e, h - e]; for x in [-w / 2 + e, w / 2 - e] { for y in rows where !holes.contains(where: { hypot($0.x - x, $0.y - y) < max($0.a, $0.b) * 1.12 + 0.005 }) { let n = Mesh.turn([(0.0001, -0.0006), (0.0022, -0.0006), (0.003, 0.0014), (0.0046, 0.0012), (0.005, -0.0004)], k); n.position = SCNVector3(x, y, z); g.addChildNode(n) } } }
        // Retina bombata davanti al tweeter o a tutto il cono.
        if q.net || q.mesh, q.grille == nil { for c in m.cones { let small = c.kind == .dome || c.kind == nil && c.mm < 40; guard small ? q.net : q.mesh else { continue }; let r = small ? c.mm / 2000 * 1.7 : c.mm / 2000 * 1.02, n = Mesh.turn((0...10).map { let t = Double($0) / 10 * .pi / 2; return (r * sin(t) + 0.0001, 0.003 + r * (small ? 0.34 : 0.12) * cos(t)) }, Dress.stuff("forata", small ? f : .nero), flat: 1.3, shift: 0.5); n.position = SCNVector3((c.x ?? 0.5) * w - w / 2, c.y * whole, z); g.addChildNode(n) } }
        // Pannello lucido incassato dietro gli altoparlanti.
        if let p = q.piastra { let H = h * (1 - p.y) - 0.012, W = w - 0.014, y0 = h * p.y, hs = holes.filter { $0.y - $0.b > y0 }.map { Mesh.Hole(x: $0.x, y: $0.y - y0, a: $0.a, b: $0.b, square: $0.square) }, k = s.skin(UInt32(p.hex, radix: 16) ?? 0x0C0D0E, 0.12), n = Mesh.shell(W, H, 0.003, 0.0014, hs, k, k, open: true); n.position = SCNVector3(0, y0, z + 0.0002); g.addChildNode(n) }
        if q.base > 0 { let k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(white: 0.03, alpha: 1); let n = Mesh.shell(w * 0.86, q.base, 0.02, 0.006, [], k, k); n.position = SCNVector3(0, 0.012, z - 0.0085); let lip = Mesh.shell(w * 0.9, 0.006, 0.012, 0.0025, [], body, body); lip.position = SCNVector3(0, q.base + 0.012, z); g.add(n, lip) }
        let face = q.face(f) ?? (f == .nero || sub || b.whole ? body : s.skin(0x121316, 0.42))
        if q.cheeks { // fianchi di legno e in mezzo il mobile foderato
            g.addChildNode(Mesh.shell(cw, h - 0.008, d - 0.012, 0.006, holes, face, face, taper: slim))
            for x in [-1.0, 1] { let t = Mesh.shell(wood, h, d, 0.007, [], body, body, taper: slim); t.position.x = Float(x * (w - wood) / 2); g.addChildNode(t) }
        } else if let k = q.grille { // la griglia copre i coni
            g.addChildNode(Mesh.shell(w, h, d, max(soft, 0.006), [], body, body)); let cloth = Dress.stuff(k, f), t = Mesh.shell(w - 0.012, h - 0.014, 0.014, 0.006, [], cloth, cloth); t.position = SCNVector3(0, 0.007, z + 0.004); g.addChildNode(t)
        } else if q.cornice > 0 { // telaio di legno e frontale rientrato
            let t = q.cornice, deep = 0.012, inner = SCNNode(); g.addChildNode(Mesh.shell(w, h, d - deep, 0.003, holes, body, face)); for n in g.childNodes.dropLast() { n.position.z -= Float(deep / 2) }; g.childNodes.last!.position.z = Float(-deep / 2)
            for n in g.childNodes.dropLast() { n.position.z -= Float(deep / 2) }; for x in [-1.0, 1] { let n = Mesh.shell(t, h, deep, 0.0015, [], body, body); n.position = SCNVector3(x * (w - t) / 2, 0, z - deep / 2); inner.addChildNode(n) }; for y in [0, h - t] { let n = Mesh.shell(w - 2 * t, t, deep, 0.0015, [], body, body); n.position = SCNVector3(0, y, z - deep / 2); inner.addChildNode(n) }; g.addChildNode(inner)
        } else { g.addChildNode(Mesh.shell(w, h, d, sub ? max(soft, 0.01) : soft, holes, body, face, bow: bow, lean: lean, bevel: bevel)) }
        // Le torri poggiano su uno zoccolo.
        if m.form == "f" { let k = s.skin(0x111214, 0.3); g.addChildNode(Mesh.shell(w + 0.05, 0.018, d + 0.04, 0.006, [], k, k)) }
        return g
    }
    /// Cassa da parete, da soffitto o centrale.
    static func extra(_ e: Extra, _ f: Finish, _ u: Surround, rests: Bool = false) -> SCNNode {
        let g = SCNNode()
        if e.ch.top {
            g.add(.rod(0.115, 0.018, Surf.pbr(0xFBFBFA, 0.5), 0, e.z - 0.009, 0)); g.add(.rod(0.1, 0.004, Surf.pbr(0xE3E5E8, 0.8), 0, e.z - 0.02, 0))
            let line = SCNMaterial(); line.lightingModel = .constant; line.diffuse.contents = UIColor(hex: 0xD9531E); line.transparency = 0.35; let r = SCNNode.rod(0.004, e.z, line, 0, e.z / 2, 0), q = SCNNode(Mesh.lathe([(0.1, 0), (0.115, 0)], line), 0, 0.022, 0); r.castsShadow = false; q.castsShadow = false; g.add(r, q); g.enumerateChildNodes { n, _ in n.castsShadow = false }; return g
        }
        if e.ch != .c, let q = u.model { // modello scelto, col suo piedistallo se serve
            let n = speaker(q, f, sub: false), low = e.z - q.h / 2000; n.position.y = Float(max(0, low)); g.addChildNode(n); if low > 0.12, !rests, u.mount == .piedistallo { g.addChildNode(stand(low, q)) }; return g
        }
        // Il centrale è basso e largo, coi coni ai lati: non una cassa normale messa in mezzo.
        let c = e.ch == .c, q = c ? u.centre ?? SpeakerModel(brand: "", name: "", h: 170, w: 460, d: 240, f3: 65, cones: Catalog.lay(["130", "t25", "130"], 170, 460, "c"), form: "c") : SpeakerModel(brand: "", name: "", h: 280, w: 170, d: 160, f3: 70, cones: Catalog.lay(["t25", "130"], 280, 170, "s"), form: "s")
        let n = speaker(q, f, sub: false), low = e.z - q.h / 2000; n.position.y = Float(max(0, low)); g.addChildNode(n)
        if low > 0.12, !rests, c ? abs(e.z - 0.6) < 0.001 : u.mount == .piedistallo { g.addChildNode(stand(low, q)) }
        return g
    }
    /// Lana del tappeto: trama vera, e le ombre dei mobili ci cadono sopra.
    static func wool(_ own: UInt32?) -> SCNMaterial {
        let m = Surf.pbr(own ?? 0xE9DFD1, 0.97); m.isDoubleSided = true; guard own == nil, let i = Dress.image("intreccio") else { return m }
        m.diffuse.contents = i; m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 16; m.diffuse.contentsTransform = SCNMatrix4MakeScale(1.2, 1.2, 1); m.multiply.contents = UIColor(hex: 0xD0CECD); return m
    }
    static func stand(_ z: Double, _ m: SpeakerModel) -> SCNNode {
        let g = SCNNode(), k = Gloss.current.skin(0x161616, 0.42), broad = m.w > 350, w = broad ? m.w / 1000 * 0.62 : max(0.13, m.w / 1000 - 0.03), d = m.d / 1000 * (broad ? 0.6 : 0.72), top = Mesh.shell(w, 0.01, d, 0.003, [], k, k), pole = Mesh.shell(min(0.075, w * 0.5), z - 0.02, 0.055, 0.004, [], k, k), foot = Mesh.shell(broad ? m.w / 1000 * 0.86 : max(0.2, w + 0.05), 0.014, max(broad ? m.d / 1000 : 0.24, d + 0.05), 0.004, [], k, k)
        top.position.y = Float(z - 0.01); pole.position.y = 0.013; g.add(top, pole, foot)
        // Sotto una cassa larga un palo solo pare in bilico: ne servono due.
        if broad { let twin = pole.clone(); pole.position.x = Float(-w * 0.36); twin.position.x = Float(w * 0.36); g.addChildNode(twin) }; return g
    }
    /// Banco da regia: piano inclinato pieno di canali, manopole e cursori, strumenti in alto e poggiamani davanti.
    static func console(_ w: Double, _ d: Double, _ h: Double, _ hex: UInt32) -> SCNNode {
        let g = SCNNode(), body = Surf.pbr(hex, 0.55), oak = Surf.finish(.legno), dark = Surf.pbr(0x17181B, 0.6), cap = Surf.pbr(0xD9DADC, 0.4), lit = SCNMaterial(); lit.lightingModel = .constant; lit.diffuse.contents = UIColor(hex: 0xF3E3B0)
        let front = h - 0.14, top = SCNNode(), tilt = 0.2, deep = d - 0.16
        g.add(.box(w - 0.12, 0.2, d - 0.14, 0.02, body, 0, front - 0.1, -0.02), .box(w, 0.05, 0.15, 0.024, oak, 0, front + 0.01, d / 2 - 0.075)); for x in [-1.0, 1] { g.add(.box(0.06, h - 0.04, d - 0.06, 0.012, oak, x * (w / 2 - 0.03), (h - 0.04) / 2, -0.01)) }
        g.addChildNode(.box(w - 0.4, front - 0.24, 0.05, 0.01, body, 0, (front - 0.24) / 2, -d / 2 + 0.2))
        // Piano inclinato verso chi lavora: a ogni canale il suo cursore e quattro manopole.
        top.position = SCNVector3(0, front + 0.05, -0.08); top.eulerAngles.x = Float(tilt); top.addChildNode(.box(w - 0.13, 0.035, deep, 0.006, dark, 0, 0, 0))
        let n = max(12, Int((w - 0.3) / 0.075)), step = (w - 0.3) / Double(n), knob = SCNCylinder(radius: 0.009, height: 0.016), slot = SCNBox(width: 0.005, height: 0.002, length: 0.13, chamferRadius: 0), fader = SCNBox(width: 0.016, height: 0.014, length: 0.03, chamferRadius: 0.003), tones: [UInt32] = [0xC8442F, 0x3E77B6, 0x4C9A6A, 0xD9DADC]
        knob.radialSegmentCount = 12; fader.materials = [cap]; slot.materials = [Surf.pbr(0x050506, 0.9)]; let heads = tones.map { c -> SCNCylinder in let k = knob.copy() as! SCNCylinder; k.materials = [Surf.pbr(c, 0.5)]; return k }
        let all = SCNNode()
        for i in 0..<n {
            let x = -(w - 0.3) / 2 + (Double(i) + 0.5) * step; all.add(SCNNode(slot, x, 0.0185, deep / 2 - 0.11), SCNNode(fader, x, 0.025, deep / 2 - 0.08 - 0.07 * abs(sin(Double(i) * 1.7))))
            for j in 0..<4 { all.addChildNode(SCNNode(heads[j], x, 0.025, deep / 2 - 0.24 - Double(j) * (deep - 0.3) / 4.5)) }
        }
        let flat = all.flattenedClone(); flat.castsShadow = false; top.addChildNode(flat); g.addChildNode(top)
        // Strumenti a lancetta in fila, sul bordo lontano.
        let y = front + 0.05 + sin(tilt) * deep / 2 + 0.07, z = -d / 2 + 0.07; g.addChildNode(.box(w - 0.13, 0.15, 0.09, 0.012, body, 0, y, z)); let m = max(6, n / 2)
        for i in 0..<m { let v = SCNNode.box(0.055, 0.045, 0.004, 0.002, lit, -(w - 0.36) / 2 + (Double(i) + 0.5) * (w - 0.36) / Double(m), y + 0.02, z + 0.047); v.castsShadow = false; g.addChildNode(v) }
        return g
    }
    static func furniture(_ f: Furniture, busy: Set<Int> = []) -> SCNNode {
        if f.kind == .rack, f.frame != .classico { return cabinet(f) }; if f.round != true, let n = Stock.node(f) { return n }
        let g = SCNNode(), k = f.kind, w = f.w, d = f.d, h = f.h, own = f.color.map { Surf.coat(Surf.pbr($0, 0.5), 0.25, 0.3) }, wood = own ?? Surf.finish(.legno), white = k == .armadio ? own ?? Surf.pbr(0xFAFAF8, 0.4) : Surf.pbr(0xFAFAF8, 0.4)
        func legs(_ a: Double, _ b: Double, _ H: Double, _ r: Double) { for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(r, H, wood, x * (w / 2 - a), H / 2, z * (d / 2 - b), bottom: r * 0.7)) } } }
        // Gli strumenti toccano terra in pochi punti: senza un velo d'ombra sembrano sospesi.
        if [.batteria, .coda, .tastiera, .chitarra].contains(k) { let sh = blob(w * 0.8, d * 0.8, 0.14, 0.24); sh.position.y = 0.004; g.addChildNode(sh) }
        /// Legno vero con la luce della stanza, come libreria e mobile TV.
        func oak(_ zoom: Double = 1) -> SCNMaterial { f.color.map { Gloss.current.skin($0, 0.45) } ?? Dress.wood("B98A5B").map { Gloss.current.skin(0xFFFFFF, 0.45, map: $0, zoom: zoom) } ?? Gloss.current.skin(0xB98A5B, 0.45) }
        switch k {
        case .letto, .lettoDoppio:
            let wood = Surf.finish(.legno)
            g.add(.box(w, 0.16, d, 0.03, wood, 0, 0.2, 0), .box(w - 0.04, 0.22, d - 0.06, 0.08, Surf.cloth(0xF7F6F3), 0, 0.38, 0.01), .box(w + 0.03, 0.13, d * 0.66, 0.05, Surf.cloth(f.color ?? 0xB5C4D4), 0, 0.465, d * 0.155), .box(w + 0.07, 0.15, 0.26, 0.05, Surf.cloth(0xF1F3F6), 0, 0.472, -d * 0.15), .box(w, 0.85, 0.07, 0.034, wood, 0, 0.5, -d / 2 + 0.035))
            let n = k == .letto ? 1 : 2
            for i in 0..<n { let p = SCNNode.box(w / Double(n) - 0.16, 0.14, 0.42, 0.069, Surf.cloth(0xFFFFFF), n == 1 ? 0 : (Double(i) - 0.5) * w / 2, 0.55, -d / 2 + 0.34); p.eulerAngles.x = 0.22; g.addChildNode(p) }
            legs(0.1, 0.12, 0.14, 0.025)
        case .scrivania: g.addChildNode(.box(w, 0.035, d, 0.012, wood, 0, h - 0.018, 0)); legs(0.06, 0.06, h - 0.035, 0.02); g.addChildNode(.box(0.42, 0.1, d - 0.16, 0.01, white, w / 2 - 0.3, h - 0.09, 0))
        case .armadio:
            g.addChildNode(.box(w, h, d, 0.012, white, 0, h / 2, 0))
            for i in [-0.5, 0.5] { g.add(.box(w / 2 - 0.008, h - 0.08, 0.018, 0.006, white, i * w / 2, h / 2 + 0.02, d / 2 + 0.009), .box(0.012, 0.3, 0.018, 0.006, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), i * 0.07, h / 2, d / 2 + 0.027)) }
        case .divano:
            let c = Surf.cloth(f.color ?? 0xAEB7C0), pad = Surf.cloth(f.color.map { shade($0, 1.12) } ?? 0xC4CBD2), arm = 0.21, back = 0.23
            g.add(.box(w - 0.02, 0.2, d - 0.02, 0.05, c, 0, 0.2, 0), .box(w - 0.03, h - 0.06, back, 0.1, c, 0, 0.1 + (h - 0.06) / 2, -d / 2 + back / 2)); for x in [-1.0, 1] { g.addChildNode(.box(arm, 0.5, d, 0.095, c, x * (w / 2 - arm / 2), 0.35, 0)) }
            let n = w > 2.3 ? 3 : 2, W = (w - arm * 2) / Double(n)
            for i in 0..<n { let x = (Double(i) - Double(n - 1) / 2) * W; g.addChildNode(.box(W - 0.008, 0.18, d - back + 0.05, 0.078, pad, x, 0.38, back / 2 + 0.005)); let b = SCNNode.box(W - 0.04, 0.42, 0.21, 0.1, pad, x, 0.64, -d / 2 + back + 0.07); b.eulerAngles.x = -0.17; g.addChildNode(b) }
            let k = SCNNode.box(0.42, 0.38, 0.15, 0.072, Surf.cloth(0x8FA9C4), -w / 2 + arm + 0.24, 0.64, -d / 2 + back + 0.24); k.eulerAngles = SCNVector3(-0.34, 0.22, 0); g.addChildNode(k); legs(0.12, 0.1, 0.11, 0.018)
        case .libreria:
            shelves(f, busy, g)
        case .mobileTV, .rack:
            let t = min(0.14, h * 0.3), n = max(2, Int((w / 0.6).rounded())), W = w / Double(n), iron = Surf.pbr(0x232528, 0.4, metal: 0.5); g.addChildNode(.box(w, h - t, d - 0.02, 0.014, wood, 0, t + (h - t) / 2, -0.01))
            for i in 0..<n { g.addChildNode(.box(W - 0.014, h - t - 0.03, 0.018, 0.007, white, (Double(i) - Double(n - 1) / 2) * W, t + (h - t) / 2, d / 2 - 0.012)) }
            for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.013, t, iron, x * (w / 2 - 0.14), t / 2, z * (d / 2 - 0.07))) } }
        case .comodino:
            g.add(.box(w, h - 0.1, d, 0.012, wood, 0, 0.1 + (h - 0.1) / 2, 0)); for i in [0.0, 1] { let H = (h - 0.13) / 2; g.add(.box(w - 0.03, H - 0.008, 0.014, 0.005, white, 0, 0.115 + H * (i + 0.5), d / 2 + 0.005), .box(0.1, 0.012, 0.016, 0.005, Surf.pbr(0xB0B3B8, 0.25, metal: 0.9), 0, 0.115 + H * (i + 0.5), d / 2 + 0.018)) }; legs(0.06, 0.06, 0.1, 0.014)
        case .tavolo where f.round == true: // piano sottile col bordo tondo, piede a calice
            let wood = oak(), foot = f.color == nil ? Gloss.current.skin(0x26241F, 0.5) : wood, top = SCNNode(Mesh.lathe([(0.0001, 0), (0.455, 0), (0.488, 0.010), (0.4985, 0.021), (0.5, 0.026), (0.497, 0.0305), (0.49, 0.033)], wood), 0, h - 0.033, 0); top.scale = SCNVector3(w, 1, d)
            let face = SCNNode(Mesh.floor((0..<72).map { let a = 2 * Double.pi * Double($0) / 72; return Pt(x: cos(a) * w * 0.4915, y: sin(a) * d * 0.4915) }, y: h + 0.0002, wood, scale: 1)), base = min(w, d) * 0.29, tall = h - 0.033
            let stem: [(Double, Double)] = (0...26).map { i -> (Double, Double) in let t = Double(i) / 26, low = pow(1 - t, 5.0), high = pow(t, 7.0); return (0.030 + (base - 0.030) * low + 0.075 * high, 0.012 + (tall - 0.012) * t) }
            g.add(top, face, SCNNode(Mesh.lathe([(0.0001, 0), (base * 0.985, 0), (base, 0.006)] + stem, foot)))
        case .tavolo where f.raked == true: g.addChildNode(console(w, d, h, f.color ?? 0x2C2F35))
        case .tavolo: g.addChildNode(.box(w, 0.04, d, 0.014, wood, 0, h - 0.02, 0)); legs(0.09, 0.09, h - 0.04, 0.028)
        case .poltrona:
            let c = Surf.cloth(f.color ?? 0xB9A58E), pad = Surf.cloth(f.color.map { shade($0, 1.1) } ?? 0xC9B8A4); g.add(.box(w - 0.02, 0.2, d - 0.02, 0.06, c, 0, 0.23, 0), .box(w - 0.3, 0.17, d - 0.2, 0.075, pad, 0, 0.4, 0.07), .box(0.16, 0.44, d, 0.076, c, w / 2 - 0.08, 0.35, 0), .box(0.16, 0.44, d, 0.076, c, -w / 2 + 0.08, 0.35, 0)); let b = SCNNode.box(w - 0.05, h - 0.18, 0.21, 0.1, c, 0, h / 2 + 0.09, -d / 2 + 0.12); b.eulerAngles.x = -0.1; g.addChildNode(b); legs(0.12, 0.12, 0.13, 0.016)
        case .tv: let k = Gloss.current.skin(0x0C0D0F, 0.3), scr = Gloss.current.skin(0x020203, 0.03, shine: 0.045), c = Mesh.shell(w, h, d * 0.6, 0.006, [], k, scr); g.addChildNode(c)
            // Lo schermo spento specchia piano la stanza: più chiaro in basso, dove riflette pavimento e mobile.
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = haze; m.transparency = 0.8; m.writesToDepthBuffer = false; if Surf.night { m.multiply.contents = UIColor(hex: 0x707070) }; let p = SCNPlane(width: w - 0.016, height: h - 0.02); p.materials = [m]; let n = SCNNode(p, 0, h / 2 + 0.002, d * 0.3 + 0.0012); n.castsShadow = false; g.addChildNode(n)
        case .pianta:
            let r = min(w, d) / 2; g.addChildNode(SCNNode(Mesh.lathe([(0.001, 0), (r * 0.62, 0), (r * 0.8, 0.28), (r * 0.74, 0.28), (r * 0.7, 0.24), (0.001, 0.24)], Surf.pbr(f.color ?? 0xF1EEE8, 0.6)))); let leaf = Surf.pbr(0x4E8054, 0.55); leaf.isDoubleSided = true; var q = Surf.RNG()
            for i in 0..<16 { let a = Double(i) * 2.4, L = (h - 0.3) * (0.55 + q.next() * 0.45), out = r * (0.5 + q.next() * 0.9), p: [SIMD3<Double>] = [SIMD3(0, 0.24, 0), SIMD3(cos(a) * out * 0.35, 0.24 + L * 0.6, sin(a) * out * 0.35), SIMD3(cos(a) * out, 0.24 + L, sin(a) * out)]; g.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(p), 0.006, leaf, sides: 6))); let s = SCNSphere(radius: 1); s.segmentCount = 20; s.materials = [leaf]; let n = SCNNode(s, cos(a) * out, 0.24 + L, sin(a) * out); n.scale = SCNVector3(0.045, 0.012, 0.13); n.eulerAngles = SCNVector3(Float(0.5), Float(.pi / 2 - a), 0); g.addChildNode(n) }
        case .termosifone: // elementi uno accanto all'altro, collettori e valvola
            let m = Gloss.current.skin(f.color ?? 0xF6F6F4, 0.35), n = max(3, Int((w / 0.06).rounded())), W = w / Double(n), steel = Gloss.current.skin(0xB4B7BB, 0.25, metal: 0.9)
            for i in 0..<n { g.addChildNode(.box(W - 0.012, h, d * 0.8, 0.018, m, (Double(i) - Double(n - 1) / 2) * W, h / 2, 0.005)) }
            for y in [0.07, h - 0.07] { let r = SCNNode.rod(0.016, w - 0.03, m, 0, y, 0); r.eulerAngles.z = .pi / 2; g.addChildNode(r) }
            g.add(.rod(0.018, 0.05, m, w / 2 + 0.035, 0.09, 0), .rod(0.008, 0.1 + max(0, f.z), steel, w / 2 + 0.035, 0.05 - max(0, f.z) / 2, 0))
        case .specchio:
            // Il vetro mostra una stanza chiara e sfocata con due riflessi in diagonale: quello dell'ambiente finto era metà grigio e metà marrone.
            let rim = own ?? Surf.pbr(0x23211F, 0.4, metal: 0.3), glass = SCNMaterial(); glass.lightingModel = .constant; glass.diffuse.contents = silver(Surf.night)
            if f.round == true {
                let r = SCNNode(Mesh.lathe([(0.0001, 0), (0.5, 0), (0.5, 0.86), (0.494, 1), (0.484, 1), (0.480, 0.8)], rim)); r.eulerAngles.x = .pi / 2; r.scale = SCNVector3(w, d, h); r.position = SCNVector3(0, h / 2, -d / 2); g.addChildNode(r)
                let c = SCNPlane(width: w * 0.966, height: h * 0.966); c.cornerRadius = min(w, h) * 0.483; c.cornerSegmentCount = 40; c.materials = [glass]; let n = SCNNode(c, 0, h / 2, d * 0.3 + 0.001); n.castsShadow = false; g.addChildNode(n)
            } else { g.add(.box(w, h, d, 0.004, rim, 0, h / 2, 0)); let p = SCNPlane(width: w - 0.04, height: h - 0.04); p.materials = [glass]; let n = SCNNode(p, 0, h / 2, d / 2 + 0.0015); n.castsShadow = false; g.addChildNode(n) }
        case .mensola: // spigoli tondi e due reggimensola sottili
            let m = oak(), iron = Gloss.current.skin(0x26241F, 0.45); g.addChildNode(.box(w, h, d, min(0.006, h * 0.3), m, 0, h / 2, 0)); for x in [-0.34, 0.34] { g.add(.box(0.018, 0.10, 0.004, 0.001, iron, x * w, -0.05, -d / 2 + 0.002), .box(0.018, 0.004, d * 0.8, 0.001, iron, x * w, -0.002, -d * 0.1)) }
        case .camino:
            let wall = Gloss.current.skin(f.color ?? 0xDEDAD2, 0.8), dark = Gloss.current.skin(0x141210, 0.9), mantel = Dress.wood("B98A5B").map { Gloss.current.skin(0xFFFFFF, 0.45, map: $0) } ?? wood, H = h - 0.045, a = min(w * 0.62, w - 0.3), b = min(0.62, H * 0.62), on = Surf.night, side = (w * 0.94 - a) / 2
            let D = d * 0.86, z0 = -(d - D) / 2, brick = Gloss.current.skin(0x4A3A30, 0.95), slab = Gloss.current.skin(0x3A3937, 0.55)
            for x in [-1.0, 1] {
                g.add(.box(side, H, D, 0.004, wall, x * (a + side) / 2, H / 2, z0), .box(side * 0.62, H - 0.26, 0.022, 0.006, wall, x * (a + side) / 2, 0.13 + (H - 0.26) / 2, z0 + D / 2 + 0.009))
                g.add(.box(side + 0.024, 0.11, 0.034, 0.006, wall, x * (a + side) / 2, 0.055, z0 + D / 2 + 0.012), .box(side + 0.018, 0.030, 0.030, 0.008, wall, x * (a + side) / 2, H - 0.10, z0 + D / 2 + 0.010))
                g.addChildNode(.box(0.012, b, D * 0.9, 0.001, brick, x * (a / 2 - 0.006), 0.08 + b / 2, z0))
            }
            g.add(.box(a, H - b - 0.08, D, 0.003, wall, 0, b + 0.08 + (H - b - 0.08) / 2, z0), .box(a, 0.08, D, 0.003, wall, 0, 0.04, z0), .box(a, 0.006, D, 0.001, dark, 0, 0.083, z0))
            // cornice a gradini sotto il ripiano, lastra per terra, corsi di mattoni sul fondo
            g.add(.box(w * 0.955, 0.028, d * 0.93, 0.008, wall, 0, H - 0.014, 0), .box(w * 0.925, 0.026, d * 0.89, 0.008, wall, 0, H - 0.040, -d * 0.01), .box(w, 0.045, d, 0.008, mantel, 0, h - 0.0225, 0), .box(w * 0.98, 0.016, d * 1.02, 0.005, slab, 0, 0.008, d * 0.06), .box(a, b, 0.02, 0.001, dark, 0, 0.08 + b / 2, -d / 2 + 0.02))
            let rows = max(4, Int(b / 0.075)), high = b / Double(rows), many = max(3, Int(a / 0.2)), wide = a / Double(many)
            for j in 0..<rows { for i in 0...many { let x0 = max(-a / 2, -a / 2 + (Double(i) - (j % 2 == 0 ? 0 : 0.5)) * wide), x1 = min(a / 2, x0 + wide - (x0 == -a / 2 && j % 2 == 1 ? wide / 2 : 0)); if x1 - x0 > 0.03 { g.addChildNode(.box(x1 - x0 - 0.007, high - 0.007, 0.012, 0.002, brick, (x0 + x1) / 2, 0.08 + (Double(j) + 0.5) * high, -d / 2 + 0.034)) } } }
            for (i, q) in [(-0.11, 0.0, 0.25), (0.09, 0.03, -0.3), (0.0, 0.085, 0.1)].enumerated() { let l = SCNNode.rod(0.035, a * 0.62, Gloss.current.skin(i == 2 ? 0x6B4A32 : 0x4A3324, 0.9), q.0 * a, 0.125 + q.1, -d * 0.08); l.eulerAngles = SCNVector3(0, q.2, Double.pi / 2); g.addChildNode(l) }
            if on {
                for (z, x, e, turn) in [(-0.14, -0.02, 1.0, 0.0), (-0.02, 0.05, 0.72, 0.5)] { // due veli di fiamma tra i ceppi
                    let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.blendMode = .add; m.writesToDepthBuffer = false; m.diffuse.contents = flames
                    let big = min(a * 0.95, b * 1.05) * e, q = SCNPlane(width: big, height: big); q.widthSegmentCount = 6; q.heightSegmentCount = 14; m.shaderModifiers = [.geometry: blaze(big, turn)]; q.materials = [m]; let n = SCNNode(q, x * a, 0.1 + big * 0.42, z * d); n.eulerAngles.y = Float(turn); n.castsShadow = false; n.renderingOrder = 3; g.addChildNode(n)
                }
                let l = glow(0, 0.35, 2.0); l.position.z = Float(d / 2 + 0.1); g.addChildNode(l)
            }
        case .piantana:
            let on = Surf.night, cloth = Surf.pbr(f.color ?? 0xF1EBE0, 0.8, lamp: false), iron = Gloss.current.skin(0x1E1D1C, 0.35), r = w / 2; cloth.isDoubleSided = true; if on { cloth.emission.contents = UIColor(hex: 0xB98C58) }
            let shade = SCNNode(Mesh.lathe([(r, 0), (r * 0.74, 0.26)], cloth), 0, h - 0.26, 0); shade.castsShadow = false; g.add(.rod(0.13, 0.018, iron, 0, 0.009, 0), .rod(0.0095, h - 0.12, iron, 0, (h - 0.12) / 2, 0), shade); if on { g.addChildNode(glow(0, h - 0.12, 4.2)) }
        case .applique:
            let on = Surf.night, cloth = Surf.pbr(f.color ?? 0xDCD3C2, 0.8, lamp: false), iron = Gloss.current.skin(0xB79A62, 0.3, metal: 0.9); cloth.isDoubleSided = true; if on { cloth.emission.contents = UIColor(hex: 0xC79A62) }
            g.add(.box(w * 0.5, h * 0.5, 0.012, 0.004, iron, 0, h / 2, -d / 2 + 0.006), .box(0.012, 0.012, d * 0.5, 0.003, iron, 0, h / 2, -d * 0.2), SCNNode(Mesh.lathe([(w * 0.42, 0), (w * 0.5, h)], cloth), 0, 0, d * 0.05)); if on { let l = glow(0, h + 0.05, 1.5); l.position.z = Float(d + 0.05); g.addChildNode(l) }
            g.enumerateChildNodes { n, _ in n.castsShadow = false }
        case .batteria: // cassa, rullante, due tom, timpano, piatti e sgabello: forma tipica
            let shell = Gloss.current.skin(f.color ?? 0x7A1F22, 0.22), skin = Gloss.current.skin(0xF2F0EA, 0.6), chrome = Gloss.current.skin(0xC4C7CB, 0.25, metal: 0.9), brass = Gloss.current.skin(0xC9A24B, 0.3, metal: 0.9), k = min(w / 1.7, d / 1.5), dark = Gloss.current.skin(0x1D1E20, 0.6)
            func drum(_ r: Double, _ H: Double, _ x: Double, _ y: Double, _ z: Double, _ tip: Double = 0) {
                let n = SCNNode(); n.add(.rod(r, H, shell, 0, 0, 0), .rod(r * 0.985, H + 0.006, skin, 0, 0, 0), .rod(r * 1.025, 0.02, chrome, 0, H / 2 - 0.016, 0), .rod(r * 1.025, 0.02, chrome, 0, -H / 2 + 0.016, 0)); n.position = SCNVector3(x * k, y * k, z * k); n.scale = SCNVector3(k, k, k); n.eulerAngles.x = Float(tip); g.addChildNode(n)
            }
            func plate(_ r: Double, _ x: Double, _ y: Double, _ z: Double, _ tip: Double) { let c = SCNNode.rod(r * k * 0.12, 0.012, brass, x * k, y * k, z * k, bottom: r * k); c.eulerAngles.x = Float(tip); g.add(c, .rod(0.009, y * k, chrome, x * k, y * k / 2, z * k)); for a in 0..<3 { let q = Double(a) * 2.094, l = SCNNode.box(0.012, 0.012, 0.26 * k, 0.004, chrome, x * k + sin(q) * 0.12 * k, 0.05, z * k + cos(q) * 0.12 * k); l.eulerAngles.y = Float(q); l.eulerAngles.x = 0.2; g.addChildNode(l) } }
            drum(0.28, 0.42, 0, 0.29, 0.22, .pi / 2); drum(0.13, 0.2, -0.17, 0.74, 0.14, 0.3); drum(0.15, 0.22, 0.17, 0.74, 0.14, 0.3); drum(0.2, 0.38, 0.5, 0.42, -0.1); drum(0.178, 0.14, -0.38, 0.6, -0.12)
            for (x, z) in [(0.36, -0.1), (0.62, -0.02), (0.55, -0.26), (-0.38, 0.0), (-0.28, -0.22), (-0.5, -0.2)] { g.addChildNode(.rod(0.008, (x > 0 ? 0.28 : 0.54) * k, chrome, x * k, (x > 0 ? 0.14 : 0.27) * k, z * k)) }
            plate(0.18, -0.66, 0.86, 0.02, 0.05); plate(0.21, -0.5, 1.2, 0.34, 0.22); plate(0.25, 0.56, 1.1, 0.34, 0.22)
            g.add(.rod(0.16 * k, 0.07, dark, 0, 0.5 * k, -0.52 * k), .rod(0.02, 0.46 * k, chrome, 0, 0.23 * k, -0.52 * k))
        case .elettronica:
            let dark = Gloss.current.skin(f.color ?? 0x1B1C1E, 0.45), rubber = Gloss.current.skin(0x2B2C2F, 0.8), top = h * 0.72
            for x in [-1.0, 1] { g.add(.rod(0.018, h * 0.9, dark, x * (w / 2 - 0.05), h * 0.45, 0.05), .box(0.035, 0.03, d * 0.6, 0.01, dark, x * (w / 2 - 0.05), 0.015, 0.05)) }
            for y in [h * 0.35, top] { let r = SCNNode.rod(0.017, w - 0.1, dark, 0, y, 0.05); r.eulerAngles.z = .pi / 2; g.addChildNode(r) }
            for (x, y, z, r) in [(-0.36, 0.58, -0.12, 0.13), (-0.13, 0.76, 0.12, 0.11), (0.13, 0.76, 0.12, 0.11), (0.36, 0.56, -0.12, 0.13), (-0.42, 0.98, 0.1, 0.14), (0.42, 0.98, 0.1, 0.15)] { let p = SCNNode.rod(r, 0.03, rubber, x * w, y * h, z * d); p.eulerAngles.x = 0.25; g.addChildNode(p) }
            let kick = SCNNode.rod(0.11, 0.05, rubber, 0, 0.2, 0.12 * d); kick.eulerAngles.x = .pi / 2; g.add(kick, .box(0.06, 0.24, 0.05, 0.01, dark, 0, 0.12, 0.12 * d + 0.05), .rod(0.15, 0.07, dark, 0, 0.5, -d / 2 + 0.16), .rod(0.02, 0.46, dark, 0, 0.23, -d / 2 + 0.16))
        case .pianoforte: // la tastiera guarda la stanza
            let body = Gloss.current.skin(f.color ?? 0x141416, 0.16), ivory = Gloss.current.skin(0xF4F2EC, 0.35), ebony = Gloss.current.skin(0x101011, 0.4), gold = Gloss.current.skin(0xC2A25A, 0.3, metal: 0.9), deep = d * 0.56, back = -d / 2 + deep / 2, bed = min(0.62, h * 0.55), z0 = -d / 2 + deep, out = d - deep
            g.add(.box(w, h - 0.03, deep, 0.008, body, 0, (h - 0.03) / 2, back), .box(w + 0.02, 0.03, deep + 0.03, 0.008, body, 0, h - 0.015, back), .box(w, 0.08, out, 0.008, body, 0, bed, z0 + out / 2), .box(w * 0.94, 0.02, out * 0.62, 0.002, ivory, 0, bed + 0.05, z0 + out * 0.5), .box(w * 0.7, 0.2, 0.014, 0.004, body, 0, bed + 0.26, z0 + 0.03))
            let n = 52, step = w * 0.94 / Double(n); for i in 0..<n where [0, 2, 3, 5, 6].contains(i % 7) { g.addChildNode(.box(step * 0.55, 0.014, out * 0.38, 0.002, ebony, -w * 0.47 + step * Double(i + 1), bed + 0.066, z0 + out * 0.38)) }
            for x in [-1.0, 1] { g.addChildNode(.box(0.05, bed, 0.05, 0.008, body, x * (w / 2 - 0.05), bed / 2, d / 2 - 0.05)) }; for x in [-0.09, 0, 0.09] { g.addChildNode(.box(0.03, 0.012, 0.09, 0.005, gold, x, 0.05, z0 + 0.04)) }
        case .coda: // cassa ad ala: dritta a sinistra, curva a destra
            let body = Gloss.current.skin(f.color ?? 0x141416, 0.14), ivory = Gloss.current.skin(0xF4F2EC, 0.35), ebony = Gloss.current.skin(0x101011, 0.4), side = 0.3, y0 = h - side, N = 44
            for i in 0..<N { let t = (Double(i) + 0.5) / Double(N), z = d / 2 - 0.24 - t * (d - 0.24), e = t < 0.35 ? 1.0 : 1 - 0.62 * pow((t - 0.35) / 0.65, 1.5), W = w * e; g.addChildNode(.box(W, side, (d - 0.24) / Double(N) + 0.004, 0.002, body, -w / 2 + W / 2, y0 + side / 2, z)) }
            g.add(.box(w, 0.1, 0.24, 0.008, body, 0, y0 + 0.05, d / 2 - 0.12), .box(w * 0.88, 0.02, 0.15, 0.002, ivory, 0, y0 + 0.11, d / 2 - 0.1)); for x in [-1.0, 1] { g.addChildNode(.box(w * 0.055, 0.17, 0.24, 0.008, body, x * w * 0.47, y0 + 0.085, d / 2 - 0.12)) }
            let n = 52, step = w * 0.88 / Double(n); for i in 0..<n where [0, 2, 3, 5, 6].contains(i % 7) { g.addChildNode(.box(step * 0.55, 0.014, 0.09, 0.002, ebony, -w * 0.44 + step * Double(i + 1), y0 + 0.126, d / 2 - 0.13)) }
            for (x, z) in [(-w / 2 + 0.12, d / 2 - 0.3), (w / 2 - 0.12, d / 2 - 0.3), (-w * 0.3, -d / 2 + 0.22)] { g.addChildNode(.rod(0.045, y0, body, x, y0 / 2, z, bottom: 0.03)) }
        case .tastiera:
            let body = Gloss.current.skin(f.color ?? 0x18191B, 0.4), ivory = Gloss.current.skin(0xF4F2EC, 0.35), ebony = Gloss.current.skin(0x101011, 0.4), y = h - 0.05
            g.add(.box(w, 0.09, d, 0.012, body, 0, y, 0), .box(w * 0.93, 0.016, d * 0.48, 0.002, ivory, 0, y + 0.05, d * 0.22)); let n = 52, step = w * 0.93 / Double(n); for i in 0..<n where [0, 2, 3, 5, 6].contains(i % 7) { g.addChildNode(.box(step * 0.55, 0.014, d * 0.28, 0.002, ebony, -w * 0.465 + step * Double(i + 1), y + 0.062, d * 0.13)) }
            for z in [-1.0, 1] { let a = SCNNode.box(hypot(w * 0.62, y), 0.03, 0.03, 0.006, body, 0, y / 2, z * d * 0.3); a.eulerAngles.z = Float(z * atan2(y, w * 0.62)); g.addChildNode(a) }
        case .chitarra: // sul suo supporto, un poco inclinata
            let top = f.color.map { Gloss.current.skin($0, 0.25) } ?? oak(), rim = Gloss.current.skin(0x5A3620, 0.35), dark = Gloss.current.skin(0x17130F, 0.5), iron = Gloss.current.skin(0x232528, 0.4), n = SCNNode(), k = h / 1.1
            func disc(_ r: Double, _ t: Double, _ m: SCNMaterial, _ y: Double, _ z: Double) { let c = SCNNode.rod(r, t, m, 0, y, z); c.eulerAngles.x = .pi / 2; n.addChildNode(c) }
            disc(0.195, 0.09, rim, 0.24, 0); disc(0.145, 0.09, rim, 0.46, 0); n.addChildNode(.box(0.235, 0.16, 0.09, 0.03, rim, 0, 0.36, 0)); disc(0.19, 0.004, top, 0.24, 0.046); disc(0.14, 0.004, top, 0.46, 0.046); n.addChildNode(.box(0.228, 0.16, 0.004, 0.002, top, 0, 0.36, 0.046)); disc(0.05, 0.003, dark, 0.42, 0.05)
            n.add(.box(0.052, 0.46, 0.024, 0.008, dark, 0, 0.74, 0.05), .box(0.075, 0.14, 0.02, 0.008, rim, 0, 1.02, 0.045), .box(0.15, 0.02, 0.012, 0.003, dark, 0, 0.2, 0.052)); n.scale = SCNVector3(k, k, k); n.position.z = Float(d * 0.12); n.eulerAngles.x = -0.14; g.addChildNode(n)
            for x in [-1.0, 1] { let l = SCNNode.box(0.016, 0.42 * k, 0.016, 0.005, iron, x * 0.1 * k, 0.2 * k, -0.02); l.eulerAngles.z = Float(x * 0.25); g.add(l, .box(0.016, 0.016, 0.16, 0.005, iron, x * 0.07 * k, 0.06 * k, 0.08)) }
        case .combo:
            let vinyl = Gloss.current.skin(f.color ?? 0x1A1A1C, 0.75), cloth = Surf.cloth(0x4A443B), metal = Gloss.current.skin(0xB9A67A, 0.35, metal: 0.8), knob = Gloss.current.skin(0xE9E3D2, 0.4)
            g.add(.box(w, h, d, 0.014, vinyl, 0, h / 2, 0), .box(w - 0.06, h * 0.68, 0.012, 0.004, cloth, 0, h * 0.4, d / 2), .box(w - 0.06, h * 0.13, 0.008, 0.003, metal, 0, h * 0.86, d / 2 + 0.001), .box(0.2, 0.016, 0.035, 0.007, vinyl, 0, h + 0.012, 0))
            for i in 0..<6 { let b = SCNNode.rod(0.011, 0.014, knob, (Double(i) - 2.5) * w * 0.12, h * 0.86, d / 2 + 0.01); b.eulerAngles.x = .pi / 2; g.addChildNode(b) }
        case .scala: // gradini di legno su due cosciali, con la ringhiera verso la stanza
            let n = max(4, Int((h / 0.19).rounded())), up = h / Double(n), run = w / Double(n), iron = Gloss.current.skin(0x202124, 0.4), step = oak(), tilt = Float(atan2(h - up, w - run)), long = hypot(w - run, h - up)
            for i in 0..<n { g.addChildNode(.box(run + 0.03, 0.04, d - 0.06, 0.006, step, -w / 2 + run * (Double(i) + 0.5), up * Double(i + 1) - 0.02, 0)) }
            for z in [-1.0, 1] { let b = SCNNode.box(long + 0.1, 0.16, 0.03, 0.004, iron, 0, (h + up) / 2 - 0.13, z * (d / 2 - 0.015)); b.eulerAngles.z = tilt; g.addChildNode(b) }
            let rail = SCNNode.box(long, 0.035, 0.045, 0.01, step, 0, (h + up) / 2 + 0.9, d / 2 - 0.015); rail.eulerAngles.z = tilt; g.addChildNode(rail)
            for i in stride(from: 0, to: n, by: 2) { let y = up * Double(i + 1); g.addChildNode(.rod(0.008, 0.9, iron, -w / 2 + run * (Double(i) + 0.5), y + 0.45, d / 2 - 0.015)) }
        case .tappeto where f.round == true:
            let own = f.color, N = 56, n = SCNNode(), rim = SCNNode.rod(0.5, 0.022, Surf.cloth(own.map { shade($0, 0.74) } ?? 0xC2BAAC), 0, 0.0125, 0); n.geometry = Mesh.floor((0..<N).map { let a = 2 * Double.pi * Double($0) / Double(N); return Pt(x: cos(a) * w / 2, y: sin(a) * d / 2) }, y: 0.025, wool(own), scale: 1); rim.scale = SCNVector3(w, 1, d); g.add(n, rim)
        case .tappeto: // bordo più scuro e pelo in rilievo
            let own = f.color, body = Objects3D.wool(own), n = SCNNode(), plan = Mesh.floor([Pt(x: -w / 2, y: -d / 2), Pt(x: w / 2, y: -d / 2), Pt(x: w / 2, y: d / 2), Pt(x: -w / 2, y: d / 2)], y: 0.025, body, scale: 1)
            n.geometry = plan; let sh = blob(w - 0.03, d - 0.03, 0.05, 0.5); sh.position.y = 0.004; g.add(sh, n, .box(w, 0.022, d, 0.008, Surf.cloth(own.map { shade($0, 0.74) } ?? 0xC2BAAC), 0, 0.0125, 0))
        case .quadro:
            g.add(.box(w, h, d * 0.7, 0.006, own ?? Surf.coat(Surf.pbr(0x2B2724, 0.5), 0.3, 0.3), 0, h / 2, -d * 0.1)); let m = Surf.pbr(0xFFFFFF, 0.7); m.diffuse.contents = poster(f); m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
            let p = SCNPlane(width: w - 0.05, height: h - 0.05); p.materials = [Surf.coat(m, 0.5, 0.05)]; let n = SCNNode(p, 0, h / 2, d * 0.25 + 0.003); n.castsShadow = false; g.addChildNode(n)
        case .sedia: g.add(.box(w - 0.02, 0.07, d - 0.06, 0.03, Surf.cloth(f.color ?? 0x9A948B), 0, 0.45, 0.02), .box(w - 0.03, 0.24, 0.025, 0.01, Surf.finish(.legno), 0, h - 0.12, -d / 2 + 0.03)); legs(0.04, 0.05, 0.42, 0.016)
        case .pouf: g.addChildNode(.box(w, h - 0.12, d, 0.06, Surf.cloth(f.color ?? 0xB9A58E), 0, h / 2 + 0.06, 0)); legs(0.09, 0.09, 0.12, 0.013)
        case .stufa: g.add(.rod(min(w, d) / 2, 1.15, Surf.pbr(f.color ?? 0xE9E8E4, 0.3), 0, 0.575, 0), .rod(0.075, max(0.02, h - 1.15), Surf.pbr(0x2B2C2E, 0.5), 0, 1.15 + (h - 1.15) / 2, -0.08))
        case .lampada: // filo, rosone e paralume; di sera si accende
            let hex = f.color ?? 0xF4EFE6, on = Surf.night, tall = min(0.3, h * 0.55), r = w / 2, cloth = Surf.pbr(hex, 0.8, lamp: false), black = Surf.pbr(0x26272A, 0.4, metal: 0.4); cloth.isDoubleSided = true; if on { cloth.emission.contents = UIColor(hex: 0xB98C58) }
            g.add(.rod(0.05, 0.025, black, 0, h - 0.0125, 0), .rod(0.0035, max(0.02, h - tall), black, 0, tall + (h - tall) / 2, 0), SCNNode(Mesh.lathe([(r, 0), (r * 0.72, tall)], cloth)))
            let b = SCNSphere(radius: 0.045), bulb = SCNMaterial(); b.segmentCount = 24; bulb.lightingModel = .constant; bulb.diffuse.contents = UIColor(hex: on ? 0xFFF1D6 : 0xF7F7F5); b.materials = [bulb]; g.addChildNode(SCNNode(b, 0, tall * 0.45, 0)); if on { g.addChildNode(glow(0.0, tall * 0.1, 6.0)) }
            g.enumerateChildNodes { n, _ in n.castsShadow = false }
        }
        return g
    }
    /// Ombra che sfuma: scura da un lato, niente dall'altro.
    private static let dusk = fade([UIColor.black.withAlphaComponent(0.42), UIColor.black.withAlphaComponent(0.16), UIColor.black.withAlphaComponent(0)], [0, 0.35, 1], opaque: false)
    /// Libreria o mensola: fianchi e ripiani spessi, lo schienale in ombra sotto ogni ripiano, libri con dorsi veri.
    private static func shelves(_ f: Furniture, _ busy: Set<Int>, _ g: SCNNode) {
        let s = Gloss.current, w = f.w, d = f.d, h = f.h, t = min(0.028, h * 0.12), night = Surf.night, own = f.color
        let skin = own.map { s.skin($0, 0.5) } ?? Dress.wood("B98A5B").map { s.skin(0xFFFFFF, 0.5, map: $0) } ?? s.skin(0xB98A5B, 0.5), back = own.map { s.skin(shade($0, 0.86), 0.6) } ?? Dress.wood("A67A4E").map { s.skin(0xFFFFFF, 0.6, map: $0) } ?? s.skin(0xA67A4E, 0.6)
        func board(_ a: Double, _ b: Double, _ c: Double, _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double) { let n = Mesh.shell(a, b, c, 0.0025, [], m, m); n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        for x in [-1.0, 1] { board(t, h, d, skin, x * (w / 2 - t / 2), 0, 0) }; board(w - 2 * t, t, d, skin, 0, h - t, 0); board(w - 2 * t, h - 0.01, 0.01, back, 0, 0.004, -d / 2 + 0.008)
        let dark = SCNMaterial(); dark.lightingModel = .constant; dark.isDoubleSided = true; dark.diffuse.contents = dusk; dark.blendMode = .alpha; dark.writesToDepthBuffer = false; dark.transparency = night ? 0.7 : 1
        func shadow(_ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3, _ e: SCNVector3, _ n: SCNVector3) { var m = Mesh(); m.quad(a, b, c, e, n, [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]); let q = SCNNode(m.geometry(dark)); q.renderingOrder = 2; q.castsShadow = false; g.addChildNode(q) }
        let ink = Dress.image("libri").map { s.skin(0xFFFFFF, 0.8, map: $0, shine: 0.02) } ?? s.skin(0xB9B2A5, 0.8), x0 = -w / 2 + t, x1 = w / 2 - t, zb = -d / 2 + 0.014, zf = d / 2 - 0.004; var r = Surf.RNG(), all = Mesh()
        for (i, bay) in f.bays.enumerated() {
            let y = bay.y - f.z, top = min(h - t, y + bay.free), fall = min(top - y, 0.3); if y - t > -0.001 { board(w - 2 * t, t, d - 0.004, skin, 0, max(0, y - t), 0) }
            shadow(SCNVector3(x0, top, zb), SCNVector3(x1, top, zb), SCNVector3(x1, top - fall, zb), SCNVector3(x0, top - fall, zb), SCNVector3(0, 0, 1)); shadow(SCNVector3(x0, y + 0.0015, zb), SCNVector3(x1, y + 0.0015, zb), SCNVector3(x1, y + 0.0015, zf), SCNVector3(x0, y + 0.0015, zf), SCNVector3(0, 1, 0))
            for (x, n) in [(x0 + 0.001, 1.0), (x1 - 0.001, -1)] { shadow(SCNVector3(x, y, zb), SCNVector3(x, top, zb), SCNVector3(x, top, zf), SCNVector3(x, y, zf), SCNVector3(n, 0, 0)) }
            if busy.contains(i) || top - y < 0.12 { continue }
            var x = x0 + 0.012; let end = x1 - 0.06 - r.next() * min(0.45, (x1 - x0) * 0.35); let tall = top - y - 0.025, deep = min(0.17, d - 0.04)
            while x < end {
                let T = 0.014 + r.next() * r.next() * 0.04, H = min(tall, 0.19 + r.next() * 0.1), D = deep * (0.82 + r.next() * 0.18), k = Double(min(15, Int(r.next() * 16))) / 16, u0 = k + 0.002, u1 = k + 0.0605, a = x, b = min(x1 - 0.01, x + T), z1 = min(zf - 0.01, zb + 0.02 + D), z0 = zb + 0.004
                func v(_ x: Double, _ yy: Double, _ z: Double) -> SCNVector3 { SCNVector3(x, y + yy, z) }; func c(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
                all.quad(v(a, 0.002, z1), v(b, 0.002, z1), v(b, H, z1), v(a, H, z1), SCNVector3(0, 0, 1), [c(u0, 0.935), c(u1, 0.935), c(u1, 0.004), c(u0, 0.004)])
                for (q, n) in [(a, -1.0), (b, 1)] { all.quad(v(q, 0.002, z0), v(q, 0.002, z1), v(q, H, z1), v(q, H, z0), SCNVector3(n, 0, 0), [c(u0 + 0.02, 0.6), c(u0 + 0.024, 0.6), c(u0 + 0.024, 0.45), c(u0 + 0.02, 0.45)]) }
                all.quad(v(a + 0.0015, H - 0.004, z0), v(b - 0.0015, H - 0.004, z0), v(b - 0.0015, H - 0.004, z1 - 0.002), v(a + 0.0015, H - 0.004, z1 - 0.002), SCNVector3(0, 1, 0), [c(u0, 0.95), c(u0, 0.99), c(u1, 0.99), c(u1, 0.95)]); x = b + 0.0012
            }
        }
        if !all.p.isEmpty { g.addChildNode(SCNNode(all.geometry(ink))) }
    }
    /// Una lampada accesa: la luce la calcolano i materiali della stanza, vedi Gloss.
    /// La fiamma si allunga e ondeggia verso la punta, i piedi restano sui ceppi.
    private static func blaze(_ size: Double, _ shift: Double) -> String {
        let s = String(format: "%.4f", size), k = String(format: "%.2f", shift * 7)
        return """
        float gTime = scn_frame.time * 1.0 + \(k);
        float gUp = clamp(_geometry.position.y / \(s) + 0.5, 0.0, 1.0);
        _geometry.position.x += \(s) * gUp * gUp * (0.075 * sin(gTime * 5.3 + gUp * 5.0) + 0.04 * sin(gTime * 11.7 + gUp * 9.0));
        _geometry.position.y += \(s) * gUp * (0.07 * sin(gTime * 7.1) + 0.05 * sin(gTime * 12.9 + _geometry.position.x * 30.0));
        """
    }
    final class Lume: SCNNode { var power = 0.0 }
    /// Dove fanno luce i pezzi modellati apposta: x di lato, y dal piede del pezzo, z in avanti, w quanta.
    static let bulbs: [String: [SIMD4<Double>]] = [
        "sc_pendente_jazz": [SIMD4(0, 0.05, 0, 2.6)], "sc_bottiglie": [SIMD4(0, 0.65, 0.45, 3.4)], "sc_parete_cine": [SIMD4(-1.3, 1.6, 0.4, 2.8), SIMD4(1.3, 1.6, 0.4, 2.8)], "sc_vetrina_valvole": [SIMD4(0, 1.3, 0.45, 3.0)],
        "sc_neon80": [SIMD4(0, 0.6, 0.45, 3.4)], "sc_tv80": [SIMD4(0, 0.8, 0.6, 1.8)], "sc_tv90": [SIMD4(0, 0.9, 0.7, 3.2)], "sc_lanterna": [SIMD4(0, 0.3, 0, 4)], "sc_sputnik": [SIMD4(0, 0.2, 0, 4)], "sc_lampadine": [SIMD4(0, 0.3, 0, 4)], "sc_arco": [SIMD4(0, 1.6, 0, 4)], "sc_fungo": [SIMD4(0, 0.4, 0, 1.6)]
    ]
    static func glow(_ x: Double, _ y: Double, _ power: Double) -> SCNNode { let n = Lume(); n.power = power; n.position = SCNVector3(x, y, 0); return n }
    static func shade(_ hex: UInt32, _ k: Double) -> UInt32 { func c(_ s: UInt32) -> UInt32 { UInt32(Double((hex >> s) & 255) * k) << s }; return c(16) | c(8) | c(0) }
    /// Disegno astratto inventato qui: forme semplici, diverso per ogni quadro.
    static func art(_ f: Furniture) -> UIImage {
        let q = f.id.uuid, seed = Int(q.0) + Int(q.1) * 7, W = 512.0, H = max(160, W * f.h / max(0.2, f.w)), sets: [[UInt32]] = [[0xF3EBDD, 0xD98E5F, 0x2F4858, 0xE8C07D], [0xEFF1EC, 0x8AA68B, 0x33594B, 0xE6B89C], [0xF4EDE8, 0xC8553D, 0x588B8B, 0xF2D0A4], [0xECEFF4, 0x5B7DB1, 0x1F2F4A, 0xE9C46A]], c = sets[seed % sets.count].map { UIColor(hex: $0) }
        let r = UIGraphicsImageRendererFormat.plain(); r.scale = 1; r.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: r).image { x in
            c[0].setFill(); x.fill(CGRect(x: 0, y: 0, width: W, height: H)); let g = x.cgContext, m = min(W, H); func disc(_ a: Double, _ b: Double, _ d: Double, _ k: Int) { c[k].setFill(); g.fillEllipse(in: CGRect(x: a - d / 2, y: b - d / 2, width: d, height: d)) }
            switch (seed / 4) % 3 {
            case 0: disc(W * 0.64, H * 0.36, m * 0.42, 1); for (i, y) in [0.6, 0.74].enumerated() { let p = UIBezierPath(); p.move(to: CGPoint(x: 0, y: H * (y + 0.06))); p.addCurve(to: CGPoint(x: W, y: H * y), controlPoint1: CGPoint(x: W * 0.35, y: H * (y - 0.16)), controlPoint2: CGPoint(x: W * 0.65, y: H * (y + 0.18))); p.addLine(to: CGPoint(x: W, y: H)); p.addLine(to: CGPoint(x: 0, y: H)); p.close(); c[i == 0 ? 3 : 2].setFill(); p.fill() }
            case 1: for i in 0..<4 { let d = m * (0.86 - 0.2 * Double(i)); c[[2, 1, 3, 0][i]].setFill(); UIBezierPath(roundedRect: CGRect(x: W / 2 - d / 2, y: H * 0.94 - d, width: d, height: d * 1.6), cornerRadius: d / 2).fill() }; c[0].setFill(); x.fill(CGRect(x: 0, y: H * 0.9, width: W, height: H * 0.1))
            default: for i in 0..<3 { c[i + 1].setFill(); UIBezierPath(roundedRect: CGRect(x: W * (0.14 + 0.25 * Double(i)), y: H * [0.2, 0.36, 0.12][i], width: W * 0.2, height: H * [0.62, 0.46, 0.7][i]), cornerRadius: W * 0.1).fill() }
            }
        }
    }
    private static let pleat: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 64), format: .plain()).image { c in for i in 0..<64 { let t = Double(i) / 63, k = 1 - 0.34 * pow(t, 1.2); UIColor(red: k, green: k * 0.985, blue: k * 0.96, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: i, width: 4, height: 1)) } }
    /// Tenda a onde con il suo bastone. Aperta si raccoglie ai lati.
    static func curtain(_ o: Opening, _ c: Curtain, floor: Double = 0.03) -> SCNNode {
        let g = SCNNode(), wide = o.w + 0.52, top = o.z + o.h + 0.16, z = 0.17, heavy = c == .pesante, m = Surf.pbr(heavy ? 0x7E766A : 0xC9C1B4, 0.97); m.isDoubleSided = true; if !heavy, let i = Dress.image("lino") { m.diffuse.contents = i; m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.diffuse.intensity = 0.95; m.multiply.contents = UIColor(hex: 0xCDD1D2) }
        let iron = Gloss.current.skin(0x1C1B1A, 0.4), rod = SCNNode.rod(0.012, wide + 0.12, iron, 0, top + 0.02, z); rod.eulerAngles.z = .pi / 2; g.addChildNode(rod)
        for x in [-1.0, 1] { // pomello e staffa
            let ball = SCNNode(Mesh.lathe([(0.0001, -0.024), (0.015, -0.019), (0.023, -0.004), (0.023, 0.006), (0.014, 0.02), (0.0001, 0.024)], iron, sides: 24), x * (wide / 2 + 0.075), top + 0.02, z); ball.eulerAngles.z = .pi / 2; let arm = SCNNode.rod(0.007, z - 0.02, iron, x * (wide / 2 + 0.03), top + 0.02, z / 2 + 0.01); arm.eulerAngles.x = .pi / 2; g.add(ball, arm)
        }
        // Stoffa vera: in alto è arricciata fitta sul bastone, scendendo le pieghe si aprono e cadono un po' storte.
        let rows: [(k: Double, amp: Double, curl: Double, open: Double)] = [(0, 1.3, 0.08, 1.16), (0.12, 1.22, 0.05, 1.12), (0.45, 1.05, 0.05, 1.03), (0.78, 0.82, 0.16, 0.95), (0.92, 0.6, 0.3, 0.92), (0.985, 0.36, 0.55, 0.9), (1, 0.3, 0.6, 0.9)]
        for s in [-1.0, 1] {
            // Il telo cotto: pieghe morbide e lino che lascia passare la luce verso la finestra.
            if let n = Stock.piece("tenda", o.cloth ?? (heavy ? 0x8C8478 : nil)) {
                let span = o.closed ? wide / 2 : min(0.5, wide * 0.27); let k = n.geometry?.materials.first; k?.isDoubleSided = true;
                n.scale = SCNVector3(-s * span / 0.46, top - floor + 0.02, 1); n.position = SCNVector3(s * (wide / 2 - span / 2), floor, z); g.addChildNode(n); continue
            }
            let span = o.closed ? wide / 2 : min(0.5, wide * 0.27), folds = o.closed ? max(5, (span / 0.075).rounded()) : 8, amp = 0.026, n = Int(folds) * 18, R = rows.count; var v = Mesh()
            func at(_ t: Double, _ q: (k: Double, amp: Double, curl: Double, open: Double)) -> (x: Double, z: Double, deep: Double) {
                let a = (t + 0.018 * sin(t * 9 + s)) * folds * 2 * .pi, own = 1 + 0.5 * sin(a * 0.41 + s * 1.7) + 0.22 * sin(a * 0.17 + 2.1), drift = 0.034 * sin(a * 0.29 + 1.3 * s) * (1 - q.k), wave = sin(a + (0.35 + 0.85 * (1 - q.k)) * sin(a * 0.33 + s)), small = q.curl * sin(a * 3.1 + s)
                let edge = o.closed ? 1.0 : q.open; return (s * (wide / 2 - span * edge * t) + drift, z + amp * q.amp * (wave * own + small), 0.46 - 0.4 * wave - 0.12 * small - 0.22 * max(0, t - 0.55) / 0.45)
            }
            for i in 0...n { let t = Double(i) / Double(n), e = 0.4 / Double(n); for q in rows {
                let p = at(t, q), a = at(max(0, t - e), q), b = at(min(1, t + e), q), dx = b.x - a.x, dz = b.z - a.z, l = max(1e-9, hypot(dx, dz)), y = floor + (top - floor) * q.k
                v.p.append(SCNVector3(p.x, y, p.z)); v.n.append(SCNVector3(-dz / l * (dx < 0 ? -1 : 1), 0, abs(dx) / l)); v.uv.append(CGPoint(x: t * span * 3.4, y: y * 1.5)); v.light.append(CGPoint(x: 0.5, y: min(0.98, max(0.02, p.deep))))
            } }
            for i in 0..<n { for r in 0..<(R - 1) { let a = Int32(i * R + r), b = a + Int32(R); v.idx += [a, b, b + 1, a, b + 1, a + 1] } }
            // Dentro la piega la luce non arriva.
            m.multiply.contents = pleat; m.multiply.mappingChannel = 1; g.addChildNode(SCNNode(v.geometry(m)))
        }
        return g
    }
    /// La stoffa dei pannelli: si vede la trama solo da vicino.
    private static var wrap: SCNMaterial { Gloss.current.skin(0xEFE9DE, 0.96, shine: 0.02, cloth: 0.45) }
    /// Pannello che assorbe, come quelli veri: lana tutta rivestita di stoffa, senza cornice. Se è alto è fatto di due pezzi. Quello accordato ha davanti una membrana di legno.
    static func panel(_ w: Double, _ h: Double, _ d: Double, parts: Int = 1, wood: Bool = false) -> SCNNode {
        let g = SCNNode(), cloth = wrap, H: Double = (h - Double(parts - 1) * 0.006) / Double(parts)
        for i in 0..<parts {
            let y: Double = Double(i) * (H + 0.006), a = Mesh.shell(w, H, d, 0.009, [], cloth, cloth); a.position.y = Float(y); g.addChildNode(a)
            if wood { let oak = Gloss.current.skin(0xFFFFFF, 0.42, map: Surf.plank), b = Mesh.shell(w - 0.05, H - 0.05, 0.012, 0.003, [], oak, oak); b.position = SCNVector3(0, y + 0.025, d / 2 + 0.002); g.addChildNode(b) }
        }
        return g
    }
    /// Trappola d'angolo: prisma di lana rivestito di stoffa, a pezzi impilati alti circa un metro e venti, col tappo di legno incassato. `c` è l'angolo, `u` e `v` arrivano lungo i due muri.
    static func wedge(_ c: Pt, _ u: Pt, _ v: Pt, _ h: Double) -> SCNNode {
        let g = SCNNode(), cloth = wrap, n = max(1, Int((h / 1.25).rounded())), H: Double = h / Double(n), lip = 0.014, e = 0.009, z = [CGPoint.zero, .zero, .zero, .zero]
        func unit(_ a: Pt, _ b: Pt) -> (x: Double, y: Double) { let l: Double = max(1e-6, hypot(b.x - a.x, b.y - a.y)); return ((b.x - a.x) / l, (b.y - a.y) / l) }
        let a = unit(c, u), b = unit(c, v), u1 = Pt(x: u.x + b.x * lip, y: u.y + b.y * lip), v1 = Pt(x: v.x + a.x * lip, y: v.y + a.y * lip), ring: [Pt] = [c, u, u1, v1, v]
        let mid = Pt(x: (c.x + u.x + v.x) / 3, y: (c.y + u.y + v.y) / 3)
        func P(_ p: Pt, _ y: Double, _ k: Double = 1) -> SCNVector3 { SCNVector3(mid.x + (p.x - mid.x) * k, y, mid.y + (p.y - mid.y) * k) }
        var m = Mesh(), cap = Mesh(); let up = SCNVector3(0, 1, 0)
        for i in 0..<n {
            let y0: Double = Double(i) * H + 0.002, y1: Double = Double(i + 1) * H - 0.002, k = 0.975
            for j in ring.indices {
                let p = ring[j], q = ring[(j + 1) % ring.count], d = unit(p, q); var nx: Double = d.y, ny: Double = -d.x
                if nx * (p.x - mid.x) + ny * (p.y - mid.y) < 0 { nx = -nx; ny = -ny }
                let side = SCNVector3(nx, 0, ny), high = SCNVector3(nx * 0.7, 0.7, ny * 0.7), low = SCNVector3(nx * 0.7, -0.7, ny * 0.7)
                m.quad(P(p, y0 + e), P(q, y0 + e), P(q, y1 - e), P(p, y1 - e), side, z); m.quad(P(p, y1 - e), P(q, y1 - e), P(q, y1, k), P(p, y1, k), high, z); m.quad(P(p, y0, k), P(q, y0, k), P(q, y0 + e), P(p, y0 + e), low, z)
            }
            if i == n - 1 { m.quad(P(c, y1, k), P(u, y1, k), P(u1, y1, k), P(c, y1, k), up, z); m.quad(P(c, y1, k), P(u1, y1, k), P(v1, y1, k), P(v, y1, k), up, z) }
        }
        let t: Double = h - 0.001, s = 0.8, w: Double = hypot(u.x - c.x, u.y - c.y); cap.quad(P(c, t, s), P(u, t, s), P(v, t, s), P(c, t, s), up, [CGPoint(x: 0, y: 0), CGPoint(x: w, y: 0), CGPoint(x: 0, y: w), CGPoint(x: 0, y: 0)])
        g.add(SCNNode(m.geometry(cloth)), SCNNode(cap.geometry(Gloss.current.skin(0xFFFFFF, 0.5, map: Surf.plank)))); return g
    }
    /// Bass trap a colonna: cilindro tutto di stoffa, a pezzi impilati, con un tappo sottile di legno in cima.
    static func column(_ w: Double, _ h: Double) -> SCNNode {
        let g = SCNNode(), r: Double = w / 2, cloth = wrap, n = max(1, Int((h / 1.25).rounded())), H: Double = h / Double(n)
        for i in 0..<n { let a: Double = Double(i) * H + 0.002, b: Double = Double(i + 1) * H - 0.002; g.addChildNode(SCNNode(Mesh.lathe([(r - 0.012, a), (r - 0.004, a + 0.003), (r, a + 0.011), (r, b - 0.011), (r - 0.004, b - 0.003), (r - 0.012, b), (r - 0.03, b)], cloth))) }
        g.addChildNode(SCNNode(Mesh.lathe([(r - 0.028, h - 0.002), (r - 0.03, h - 0.004), (0.0001, h - 0.004)], Gloss.current.skin(0xFFFFFF, 0.5, map: Surf.plank)))); return g
    }
    /// Il pannello com'è fatto davvero: tela, doghe sul feltro o pozzetti di profondità diversa.
    static func pad(_ a: AcousticPanel) -> SCNNode {
        let k = a.size, s = Gloss.current; switch a.kind {
        case .doghe:
            let g = SCNNode(), felt = s.skin(0x1B1B1C, 0.95, shine: 0.02), oak = s.skin(0xFFFFFF, 0.5, map: Surf.plank), n = max(4, Int((k.w / 0.040).rounded())), step = k.w / Double(n); g.addChildNode(.box(k.w, k.h, k.d * 0.35, 0.001, felt, 0, k.h / 2, -k.d * 0.325))
            for i in 0..<n { g.addChildNode(.box(step * 0.68, k.h, k.d * 0.62, 0.0015, oak, -k.w / 2 + (Double(i) + 0.5) * step, k.h / 2, k.d * 0.16)) }; return g
        case .diffusore: // residui quadratici di 7: 0 1 4 2 2 4 1
            let g = SCNNode(), oak = s.skin(0xFFFFFF, 0.5, map: Surf.plank), deep = [0.0, 1, 4, 2, 2, 4, 1], n = max(1, Int((k.w / 0.6).rounded())) * 7, step = k.w / Double(n), room = k.d - 0.03; g.addChildNode(.box(k.w, k.h, 0.012, 0.001, oak, 0, k.h / 2, -k.d / 2 + 0.006))
            for i in 0...n { g.addChildNode(.box(0.006, k.h, k.d - 0.012, 0.001, oak, -k.w / 2 + Double(i) * step * (k.w - 0.006) / k.w + 0.003, k.h / 2, 0.006)) }
            for i in 0..<n { let t: Double = room * (1 - deep[i % 7] / 4) + 0.012; g.addChildNode(.box(step - 0.007, k.h - 0.012, t, 0.001, oak, -k.w / 2 + (Double(i) + 0.5) * step, k.h / 2, -k.d / 2 + 0.012 + t / 2)) }
            for y in [0.006, k.h - 0.006] { g.addChildNode(.box(k.w, 0.012, k.d, 0.001, oak, 0, y, 0)) }; return g
        default: return panel(k.w, k.h, k.d, parts: k.h > 1.9 ? 2 : 1, wood: a.kind == .accordato)
        }
    }
    static func cloud(_ c: Cloud, _ high: Double) -> SCNNode {
        let s = Cloud.size, g = SCNNode(), y = high - s.gap - s.h / 2, wire = Surf.pbr(0x9A9EA6, 0.4, metal: 0.6); g.addChildNode(.box(s.w, s.h, s.d, 0.012, Surf.cloth(0xE4DDD1), 0, y, 0)); for a in [-1.0, 1] { for b in [-1.0, 1] { g.addChildNode(.rod(0.003, s.gap, wire, a * (s.w / 2 - 0.08), high - s.gap / 2, b * (s.d / 2 - 0.08))) } }
        g.position = SCNVector3(c.x, 0, c.y); if c.turned { g.eulerAngles.y = .pi / 2 }; return g
    }
    /// Listelli con una tinta per faccia: davanti chiara, di lato in ombra. Zero è il filo interno del muro.
    private struct Joinery {
        var face = Mesh(), flank = Mesh(), top = Mesh(), under = Mesh()
        mutating func bar(_ x0: Double, _ x1: Double, _ y0: Double, _ y1: Double, _ z0: Double, _ z1: Double) {
            let z = [CGPoint.zero, .zero, .zero, .zero]; func v(_ x: Double, _ y: Double, _ q: Double) -> SCNVector3 { SCNVector3(x, y, q) }
            face.quad(v(x0, y0, z1), v(x1, y0, z1), v(x1, y1, z1), v(x0, y1, z1), SCNVector3(0, 0, 1), z); face.quad(v(x0, y0, z0), v(x1, y0, z0), v(x1, y1, z0), v(x0, y1, z0), SCNVector3(0, 0, -1), z)
            for (x, s) in [(x0, -1.0), (x1, 1)] { flank.quad(v(x, y0, z0), v(x, y0, z1), v(x, y1, z1), v(x, y1, z0), SCNVector3(s, 0, 0), z) }
            top.quad(v(x0, y1, z0), v(x1, y1, z0), v(x1, y1, z1), v(x0, y1, z1), SCNVector3(0, 1, 0), z); under.quad(v(x0, y0, z0), v(x1, y0, z0), v(x1, y0, z1), v(x0, y0, z1), SCNVector3(0, -1, 0), z)
        }
        /// Telaio: quattro lati larghi `t`.
        mutating func ring(_ x0: Double, _ x1: Double, _ y0: Double, _ y1: Double, _ t: Double, _ z0: Double, _ z1: Double, foot: Double? = nil) { let b = foot ?? t; bar(x0, x0 + t, y0, y1, z0, z1); bar(x1 - t, x1, y0, y1, z0, z1); bar(x0 + t, x1 - t, y1 - t, y1, z0, z1); if b > 0 { bar(x0 + t, x1 - t, y0, y0 + b, z0, z1) } }
        func node(_ k: Double = 1, sill: Bool = false) -> SCNNode {
            let g = SCNNode(); func m(_ h: UInt32, _ dark: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = UIColor(hex: Objects3D.shade(Surf.night ? dark : h, k)); return m }
            for (a, b) in [(face, m(sill ? 0xDDD8D1 : 0xF3F0EA, 0x57534D)), (flank, m(0xD9D3C9, 0x46423D)), (top, m(sill ? 0xFFFEFC : 0xFBF9F5, 0x625E57)), (under, m(0xC9C2B7, 0x3C3935))] where !a.p.isEmpty { g.addChildNode(SCNNode(a.geometry(b))) }; return g
        }
    }
    /// Sfumatura verticale, dall'alto in basso.
    private static func fade(_ c: [UIColor], _ at: [CGFloat], opaque: Bool) -> UIImage {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = opaque
        return UIGraphicsImageRenderer(size: CGSize(width: 8, height: 64), format: f).image { x in x.cgContext.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: c.map(\.cgColor) as CFArray, locations: at)!, start: .zero, end: CGPoint(x: 0, y: 64), options: []) }
    }
    /// Fiamme: ogni lingua è una pila di gocce sempre più piccole e chiare, sommate tra loro.
    private static let flames: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let S = 256.0
        let tongues: [(x: Double, h: Double, w: Double, lean: Double)] = [(128, 150, 34, 0), (92, 100, 26, -10), (164, 112, 27, 9), (62, 58, 19, -6), (196, 66, 19, 7), (112, 122, 22, 6), (146, 86, 20, -5)]
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { c in
            let g = c.cgContext; g.setFillColor(red: 0, green: 0, blue: 0, alpha: 1); g.fill(CGRect(x: 0, y: 0, width: S, height: S)); g.setBlendMode(.plusLighter)
            for t in tongues { for i in 0..<16 {
                let u = Double(i) / 16, k = 1 - u, H = t.h * (0.25 + 0.75 * k), W = t.w * k, y = 236.0, x = t.x, tip = CGPoint(x: x + t.lean * k, y: y - H), b = UIBezierPath()
                func p(_ dx: Double, _ dy: Double) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
                b.move(to: tip); b.addCurve(to: p(W * 0.8, -H * 0.12), controlPoint1: p(W * 0.35 + t.lean * 0.3, -H * 0.62), controlPoint2: p(W * 1.05, -H * 0.42))
                b.addCurve(to: p(-W * 0.8, -H * 0.12), controlPoint1: p(W * 0.5, 4), controlPoint2: p(-W * 0.5, 4))
                b.addCurve(to: tip, controlPoint1: p(-W * 1.05, -H * 0.42), controlPoint2: p(-W * 0.35 + t.lean * 0.3, -H * 0.55)); b.close()
                g.setFillColor(red: 1, green: 0.22 + 0.62 * u, blue: 0.03 + 0.5 * u * u, alpha: 0.075); g.addPath(b.cgPath); g.fillPath()
            } }
        }
    }()
    /// Il riflesso della finestra sullo schermo spento: una fascia larga, di traverso, che sfuma ai lati.
    private static let haze: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let c = [0x1B1B1C, 0x262625, 0x45423D, 0x3A3733, 0x242322, 0x181819].map { UIColor(hex: UInt32($0)).cgColor } as CFArray
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 144), format: f).image { x in x.cgContext.drawLinearGradient(CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: c, locations: [0, 0.3, 0.56, 0.66, 0.84, 1])!, start: CGPoint(x: 30, y: -20), end: CGPoint(x: 226, y: 164), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
    }()
    private static let under = fade([UIColor.black.withAlphaComponent(0.2), UIColor.black.withAlphaComponent(0.06), UIColor.black.withAlphaComponent(0)], [0, 0.4, 1], opaque: false)
    /// Telaio di finestra: quattro lati tagliati a 45 gradi, più chiari verso il vetro, con lo smusso che prende la luce da fuori.
    private struct Casing {
        var side = Mesh(), top = Mesh(), foot = Mesh(), up = Mesh(), down = Mesh(), lit = Mesh(), over = Mesh(), below = Mesh(), flank = Mesh(), gap = Mesh(), seal = Mesh()
        typealias Box = (x0: Double, x1: Double, y0: Double, y1: Double)
        private static func strip(_ m: inout Mesh, _ a: (Double, Double, Double), _ b: (Double, Double, Double), _ c: (Double, Double, Double), _ d: (Double, Double, Double), _ n: SCNVector3) {
            m.quad(SCNVector3(a.0, a.1, a.2), SCNVector3(b.0, b.1, b.2), SCNVector3(c.0, c.1, c.2), SCNVector3(d.0, d.1, d.2), n, [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)])
        }
        private static func four(_ A: Box, _ B: Box, _ z0: Double, _ z1: Double, _ low: inout Mesh, _ high: inout Mesh, _ sides: inout Mesh) {
            let n = SCNVector3(0, 0, 1); strip(&low, (A.x0, A.y0, z0), (A.x1, A.y0, z0), (B.x1, B.y0, z1), (B.x0, B.y0, z1), n); strip(&high, (A.x0, A.y1, z0), (A.x1, A.y1, z0), (B.x1, B.y1, z1), (B.x0, B.y1, z1), n)
            strip(&sides, (A.x0, A.y0, z0), (A.x0, A.y1, z0), (B.x0, B.y1, z1), (B.x0, B.y0, z1), n); strip(&sides, (A.x1, A.y0, z0), (A.x1, A.y1, z0), (B.x1, B.y1, z1), (B.x1, B.y0, z1), n)
        }
        /// Largo `t`, da `z` a `back`, smusso largo `bw` e profondo `bd`. Torna il vetro in vista.
        mutating func ring(_ x0: Double, _ x1: Double, _ y0: Double, _ y1: Double, _ t: Double, _ z: Double, _ back: Double, _ bw: Double, _ bd: Double, foot b: Double? = nil) -> Box {
            let O: Box = (x0, x1, y0, y1), I: Box = (x0 + t, x1 - t, y0 + (b ?? t), y1 - t), G: Box = (I.x0 + bw, I.x1 - bw, I.y0 + bw, I.y1 - bw)
            Self.four(O, I, z, z, &foot, &top, &side); Self.four(I, G, z, z - bd, &up, &down, &lit); Self.four(O, O, z, back, &below, &over, &flank); return G
        }
        /// Filo scuro: la fessura tra anta e telaio, o la guarnizione attorno al vetro.
        mutating func line(_ x0: Double, _ x1: Double, _ y0: Double, _ y1: Double, _ t: Double, _ z: Double, gap g: Bool) {
            let O: Box = (x0, x1, y0, y1), I: Box = (x0 + t, x1 - t, y0 + t, y1 - t); var a = Mesh(), b = Mesh(), c = Mesh(); Self.four(O, I, z, z, &a, &b, &c)
            for k in [a, b, c] { for i in stride(from: 0, to: k.p.count, by: 4) { let q = [CGPoint.zero, .zero, .zero, .zero]; if g { gap.quad(k.p[i], k.p[i + 1], k.p[i + 2], k.p[i + 3], SCNVector3(0, 0, 1), q) } else { seal.quad(k.p[i], k.p[i + 1], k.p[i + 2], k.p[i + 3], SCNVector3(0, 0, 1), q) } } }
        }
        func node() -> SCNNode {
            let g = SCNNode(), dark = Surf.night; func c(_ h: UInt32) -> UIColor { UIColor(hex: Objects3D.shade(h, dark ? 0.36 : 1)) }
            func put(_ m: Mesh, _ what: Any) { guard !m.p.isEmpty else { return }; let k = SCNMaterial(); k.lightingModel = .constant; k.isDoubleSided = true; k.diffuse.contents = what; let n = SCNNode(m.geometry(k)); n.castsShadow = false; g.addChildNode(n) }
            put(side, Objects3D.fade([c(0xBAB5AE), c(0xC6C1BA), c(0xD9D5CF)], [0, 0.6, 1], opaque: true)); put(top, Objects3D.fade([c(0xB3AEA6), c(0xCDC8C1)], [0, 1], opaque: true)); put(foot, Objects3D.fade([c(0xC1BCB5), c(0xDDD9D3)], [0, 1], opaque: true))
            put(up, c(0xFEFDFB)); put(down, c(0xE3DFDA)); put(lit, c(0xF6F4F1)); put(over, c(0xEDEAE5)); put(below, c(0xA9A39B)); put(flank, c(0xB4AEA6)); put(gap, c(0x98928A)); put(seal, c(0xBDB9B3)); return g
        }
    }
    /// Porta o finestra dentro il suo buco: spalle nello spessore del muro, telaio arretrato, ante vere.
    static func opening(_ o: Opening, _ th: Double) -> SCNNode {
        let g = SCNNode(), a = -o.w / 2, b = o.w / 2, y0 = o.z < 0.02 ? 0 : o.z, y1 = o.z + o.h, z = [CGPoint.zero, .zero, .zero, .zero], steel = Gloss.current.skin(0xC4C6C9, 0.28, metal: 0.9); func flat(_ h: UInt32, _ d: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.isDoubleSided = true; m.diffuse.contents = UIColor(hex: Surf.night ? d : h); return m }
        func v(_ x: Double, _ y: Double, _ q: Double) -> SCNVector3 { SCNVector3(x, y, q) }
        func plane(_ x0: Double, _ x1: Double, _ q0: Double, _ q1: Double, _ q: Double, _ m: SCNMaterial) -> SCNNode { var k = Mesh(); k.quad(v(x0, q0, q), v(x1, q0, q), v(x1, q1, q), v(x0, q1, q), SCNVector3(0, 0, 1), [CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)]); return SCNNode(k.geometry(m)) }
        // Spalle, architrave e soglia.
        var l = Mesh(), r = Mesh(), up = Mesh(), low = Mesh(); l.quad(v(a, y0, 0), v(a, y0, -th), v(a, y1, -th), v(a, y1, 0), SCNVector3(1, 0, 0), z); r.quad(v(b, y0, 0), v(b, y0, -th), v(b, y1, -th), v(b, y1, 0), SCNVector3(-1, 0, 0), z); up.quad(v(a, y1, 0), v(b, y1, 0), v(b, y1, -th), v(a, y1, -th), SCNVector3(0, -1, 0), z); low.quad(v(a, y0, 0), v(b, y0, 0), v(b, y0, -th), v(a, y0, -th), SCNVector3(0, 1, 0), z)
        for (m, k) in [(l, flat(0xE9E4DB, 0x4B4741)), (r, flat(0xE1DBD1, 0x45413C)), (up, flat(0xD6CFC4, 0x3C3935)), (low, o.kind != .finestra ? flat(0xB89A74, 0x4B4032) : flat(0xFAF8F4, 0x5E5A53))] { g.addChildNode(SCNNode(m.geometry(k))) }
        if o.kind == .varco { // passaggio senza anta: solo la cornice e la stanza di là, in penombra
            let hall = SCNMaterial(); hall.lightingModel = .constant; hall.isDoubleSided = true; hall.diffuse.contents = fade([UIColor(hex: Surf.night ? 0x2A2724 : 0xDAD4CA), UIColor(hex: Surf.night ? 0x211F1C : 0xC2B9AC)], [0, 1], opaque: true); g.addChildNode(plane(a, b, y0, y1, -th + 0.004, hall)); var trim = Joinery(); trim.ring(a - 0.07, b + 0.07, y0, y1 + 0.07, 0.07, 0, 0.014, foot: 0); g.addChildNode(trim.node()); return g
        }
        if o.kind == .porta {
            let hall = SCNMaterial(); hall.lightingModel = .constant; hall.isDoubleSided = true; hall.diffuse.contents = UIColor(hex: Surf.night ? 0x25221F : 0xCFC7BB); g.addChildNode(plane(a, b, y0, y1, -th + 0.004, hall)); if o.quiet == true { return g }
            var trim = Joinery(); trim.ring(a - 0.07, b + 0.07, y0, y1 + 0.07, 0.07, 0, 0.014, foot: 0); trim.ring(a, b, y0, y1, 0.02, -th + 0.02, 0.004, foot: 0); g.addChildNode(trim.node())
            // Anta con due specchiature incassate, cerniere a sinistra.
            var d = Joinery(); let W = o.w - 0.046, H = o.h - 0.026, e = min(0.12, W * 0.16), mid = H * 0.42; d.bar(0, W, 0, H, -0.04, -0.008); d.ring(0, W, 0, H, e, -0.012, 0, foot: e * 1.5); d.bar(e, W - e, mid - e / 2, mid + e / 2, -0.012, 0)
            for (p, q) in [(e * 1.5, mid - e / 2), (mid + e / 2, H - e)] where q - p > 0.12 { d.bar(e + 0.035, W - e - 0.035, p + 0.035, q - 0.035, -0.012, -0.003) }
            let n = d.node(0.985), h = SCNNode(); h.add(.rod(0.024, 0.008, steel, 0, 0, 0.004), .rod(0.009, 0.045, steel, 0, 0, 0.024), .box(0.125, 0.017, 0.013, 0.006, steel, -0.052, 0, 0.046)); h.childNodes[0].eulerAngles.x = .pi / 2; h.childNodes[1].eulerAngles.x = .pi / 2; h.position = v(W - 0.06, 1.0, 0); if H > 1.3 { n.addChildNode(h) }
            n.position = v(a + 0.023, y0 + 0.006, -0.008 - (o.deep ?? 0)); if o.open { n.eulerAngles.y = -1.25 }; g.addChildNode(n); return g
        }
        // In controluce: il telaio resta grigio, accesi sono solo il vetro e gli smussi che lo toccano.
        let sky = SCNMaterial(); sky.lightingModel = .constant; sky.isDoubleSided = true; sky.diffuse.contents = Dress.image("fuori") ?? UIColor(hex: 0xFCFCFA); sky.diffuse.mipFilter = .linear
        if Surf.night { sky.multiply.contents = UIColor(hex: 0x33425A) } else { sky.diffuse.intensity = 1.25 }; let tall = o.h / max(0.3, o.w); if tall > 1 { sky.diffuse.contentsTransform = SCNMatrix4Mult(SCNMatrix4MakeScale(Float(1 / tall), 1, 1), SCNMatrix4MakeTranslation(Float(0.5 - 0.5 / tall), 0, 0)) }
        let out = plane(a, b, y0, y1, -th + 0.006, sky); out.name = "fuori"; g.addChildNode(out)
        let two = o.w > 0.85, back = o.deep ?? 0, T = 0.045, low0 = y0 < 0.15; var f = Casing(); let G0 = f.ring(a, b, y0, y1, T, -0.05 - back, -th + 0.014, 0.006, 0.02); _ = G0
        let X0 = a + T - 0.008, X1 = b - T + 0.008, V0 = y0 + T - 0.008, V1 = y1 - T + 0.008; if !o.open { f.line(X0 - 0.004, X1 + 0.004, V0 - 0.004, V1 + 0.004, 0.004, -0.0495 - back, gap: true) }; g.addChildNode(f.node())
        let white = Gloss.current.skin(0xE9E6E1, 0.35), count = two ? 2 : 1, w = (X1 - X0) / Double(count), H = V1 - V0, foot = low0 ? 0.13 : 0.052
        for i in 0..<count {
            // Il perno è sul lato esterno: aprendosi l'anta gira dentro la stanza.
            let left = i == 0, side = SCNNode(), px = left ? X0 : X1, x0 = X0 + Double(i) * w + 0.0015 - px, x1 = X0 + Double(i + 1) * w - 0.0015 - px; var c = Casing()
            let q = c.ring(x0, x1, 0, H, 0.052, 0.016, -0.03, 0.014, 0.016, foot: foot); c.line(q.x0, q.x1, q.y0, q.y1, 0.004, -0.0005, gap: false); side.addChildNode(c.node())
            let h = SCNNode(), hx = (two && !left) ? x0 + 0.026 : x1 - 0.026; h.add(.box(0.026, 0.07, 0.01, 0.003, white, 0, 0, 0.021), .box(0.014, 0.014, 0.034, 0.004, white, 0, 0, 0.04), .box(0.016, 0.123, 0.013, 0.005, white, 0, -0.0535, 0.058)); h.position = v(hx, min(H * 0.48, 1.05), 0); side.addChildNode(h)
            side.position = v(px, V0, -0.052 - back); if o.open { side.eulerAngles.y = left ? -1.2 : 1.2 }; g.addChildNode(side)
        }
        if y0 > 0.15 { // davanzale, con la sua ombra sul muro
            var k = Joinery(); k.bar(a - 0.05, b + 0.05, y0 - 0.032, y0, -0.05, 0.05); g.addChildNode(k.node(sill: true))
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = under; m.writesToDepthBuffer = false; m.blendMode = .alpha; let d = min(0.16, y0 - 0.04); let n = plane(a - 0.06, b + 0.06, y0 - 0.032 - d, y0 - 0.032, 0.003, m); n.castsShadow = false; g.addChildNode(n)
        }
        if o.quiet != true, let c = o.curtain { let n = curtain(o, c); n.position.z = -0.035; g.addChildNode(n) }; return g
    }
    /// Ombra della stanza, con la sua forma vera.
    static func shade(_ poly: [Pt], _ soft: Double, _ dark: Double) -> SCNNode {
        let xs = poly.map(\.x), ys = poly.map(\.y), x0 = xs.min()! - soft, x1 = xs.max()! + soft, y0 = ys.min()! - soft, y1 = ys.max()! + soft, N = 128; var r = Room(); r.poly = poly; var px = [UInt8](repeating: 0, count: N * N * 4)
        for j in 0..<N { for i in 0..<N {
            let x: Double = x0 + (x1 - x0) * (Double(i) + 0.5) / Double(N), y: Double = y0 + (y1 - y0) * (Double(j) + 0.5) / Double(N); var d = 0.0
            if !r.contains(x, y) { d = 9; for k in poly.indices { d = min(d, Sim.segment(x, y, poly[k], poly[r.next(k)])) } }
            let t: Double = max(0, 1 - d / soft); px[(j * N + i) * 4 + 3] = UInt8(255 * dark * t * t * (3 - 2 * t))
        } }
        let g = SCNPlane(width: x1 - x0, height: y1 - y0), m = SCNMaterial(); m.lightingModel = .constant; m.writesToDepthBuffer = false; g.materials = [m]
        if let p = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: N, height: N, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: N * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) { m.diffuse.contents = c }
        let n = SCNNode(g); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; return n
    }
    /// Ombra morbida di contatto: un'immagine sola, stirata sotto ogni oggetto.
    static func blob(_ w: Double, _ d: Double, _ soft: Double, _ dark: Double) -> SCNNode {
        let N = 96, W = w + soft * 2, D = d + soft * 2; var px = [UInt8](repeating: 0, count: N * N * 4)
        for j in 0..<N { for i in 0..<N {
            let x: Double = abs((Double(i) + 0.5) / Double(N) - 0.5) * W - w / 2 + soft * 0.4, y: Double = abs((Double(j) + 0.5) / Double(N) - 0.5) * D - d / 2 + soft * 0.4
            let e: Double = hypot(max(0, x), max(0, y)) / (soft * 1.4), t: Double = max(0, 1 - e); px[(j * N + i) * 4 + 3] = UInt8(255 * dark * t * t * (3 - 2 * t))
        } }
        let g = SCNPlane(width: W, height: D), m = SCNMaterial(); m.lightingModel = .constant; m.writesToDepthBuffer = false; g.materials = [m]
        if let p = CGDataProvider(data: Data(px) as CFData), let c = CGImage(width: N, height: N, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: N * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) { m.diffuse.contents = c }
        let n = SCNNode(g, 0, 0.014, 0); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; return n
    }
    /// Chi ascolta: una persona seduta, senza volto, girata verso le casse. Il primo nodo è la testa, all'altezza delle orecchie.
    static func ear(_ z: Double) -> SCNNode {
        let g = SCNNode(), ink = SCNMaterial(), hot = SCNMaterial(); for (m, c) in [(ink, UInt32(0x151515)), (hot, 0xD9531E)] { m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: c) }
        let ring = SCNTorus(ringRadius: 0.13, pipeRadius: 0.012); ring.materials = [ink]; let n = SCNNode(geometry: ring); n.position.y = Float(z); let ball = SCNSphere(radius: 0.045); ball.materials = [hot]; let b = SCNNode(geometry: ball); b.position.y = Float(z)
        g.addChildNode(n); g.addChildNode(b); g.enumerateChildNodes { k, _ in k.castsShadow = false }
        // Più facile da prendere col dito di quanto si veda.
        let clear = SCNMaterial(); clear.transparency = 0.001; clear.lightingModel = .constant; let grip = SCNSphere(radius: 0.26); grip.materials = [clear]; let h = SCNNode(geometry: grip); h.position.y = Float(z); h.castsShadow = false; g.addChildNode(h)
        return g
    }

    // MARK: crossover, unità 1 = 10 cm
    static func coil(_ v: Double) -> (SCNNode, Double) {
        let R = max(0.2, min(0.29, 0.235 * cbrt(v))), h = R * 0.95, wire = R * 0.066, turns = Int((h - 0.03) / (wire * 2)), g = SCNNode(), cu = Surf.pbr(0xD07A3C, 0.24, metal: 0.95), pl = Surf.pbr(0xF5F5F2, 0.45)
        g.add(.rod(R * 1.06, 0.016, pl, 0, 0.012, 0), .rod(R * 1.06, 0.016, pl, 0, h + 0.02, 0), .rod(R - wire * 1.6, h - 0.01, cu, 0, h / 2 + 0.015, 0), .rod(R * 0.34, 0.02, Surf.pbr(0x26282B, 0.7), 0, h + 0.022, 0))
        let path: [SIMD3<Double>] = (0...(turns * 44)).map { i in let a = Double(i) / 44 * 2 * .pi, r = R - wire; return SIMD3(cos(a) * r, 0.025 + wire + Double(i) / 44 * wire * 1.98, sin(a) * r) }
        g.addChildNode(SCNNode(Mesh.tube(path, wire, cu))); return (g, R)
    }
    static func capacitor(_ text: String, _ v: Double) -> (SCNNode, Double, Double) {
        let r = max(0.075, min(0.135, 0.092 * cbrt(v / 4))), L = r * 3.2, f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: f).image { c in
            UIColor(hex: 0x1D55A0).setFill(); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 512)); UIColor(hex: 0xE8EDF3).setFill(); c.fill(CGRect(x: 0, y: 26, width: 1024, height: 12)); c.fill(CGRect(x: 0, y: 474, width: 1024, height: 12))
            let s = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 84, weight: .bold), .foregroundColor: UIColor.white]), z = s.size(), g = c.cgContext
            for i in 0..<4 { g.saveGState(); g.translateBy(x: 128 + Double(i) * 256, y: 256); g.rotate(by: .pi / 2); s.draw(at: CGPoint(x: -z.width / 2, y: -z.height / 2)); g.restoreGState() }
        }
        let m = Surf.pbr(0xFFFFFF, 0.28); m.diffuse.contents = img; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.clearCoat.contents = 0.8 as NSNumber
        let a = SCNNode(); a.addChildNode(SCNNode(Mesh.lathe([(r, -L * 0.465), (r, L * 0.465)], m)))
        a.addChildNode(SCNNode(Mesh.lathe([(0.001, -L / 2), (r * 0.86, -L / 2), (r * 0.985, -L / 2 + r * 0.14), (r * 0.985, L / 2 - r * 0.14), (r * 0.86, L / 2), (0.001, L / 2)], Surf.pbr(0xECE9DF, 0.55))))
        a.eulerAngles.z = .pi / 2; a.position.y = Float(r + 0.015); let g = SCNNode(); g.addChildNode(a); return (g, L / 2 + 0.09, r)
    }
    static let boardDepth = 2.5
    static func boardWidth(_ p: Passive) -> Double { 1.5 + 0.72 * Double(max(2, Audio.parts(p, high: false).count)) }
    static func crossover(_ p: Passive) -> SCNNode {
        let G = SCNNode(), W = boardWidth(p), D = boardDepth, S = 500.0, top = 0.055, inX = -W / 2 + 0.24, outX = W / 2 - 0.24
        var tracks: [(Double, Double, Double)] = [], pads: [(Double, Double)] = [], labels: [(String, Double, Double, Double, Bool)] = []
        let tin = Surf.pbr(0xDDE0E3, 0.2, metal: 0.98), brass = Surf.pbr(0xDDB45C, 0.24, metal: 0.95), copper = Surf.pbr(0xD07A3C, 0.24, metal: 0.95)
        func pad(_ x: Double, _ z: Double) { pads.append((x, z)); let s = SCNSphere(radius: 0.036); s.materials = [tin]; G.addChildNode(SCNNode(s, x, 0.058, z)) }
        func lead(_ q: [(Double, Double, Double)], _ m: SCNMaterial, _ r: Double) { G.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(q.map { SIMD3($0.0, $0.1, $0.2) }), r, m, sides: 10))) }
        func terminal(_ x: Double, _ z: Double) { G.add(.box(0.22, 0.16, 0.2, 0.02, Surf.pbr(0x1F2226, 0.4), x, top + 0.08, z), .rod(0.056, 0.06, brass, x, top + 0.165, z), .box(0.085, 0.014, 0.014, 0.002, Surf.pbr(0x5F4A1D, 0.6), x, top + 0.196, z)) }
        for (high, row, name) in [(false, -0.6, "WOOFER"), (true, 0.6, "TWEETER")] {
            let ps = Audio.parts(p, high: high), sg = row - 0.27, gn = row + 0.4; var from = inX; let span = W - 1.3, dx = span / Double(ps.count)
            tracks.append((inX, outX, gn)); labels += [(name, outX - 0.14, row + 0.57, 44, true), ("+", outX - 0.24, sg, 50, false), ("−", outX - 0.24, gn, 50, false), ("+", inX + 0.24, sg, 50, false), ("−", inX + 0.24, gn, 50, false)]
            for x in [inX, outX] { terminal(x, sg); terminal(x, gn) }
            for (i, q) in ps.enumerated() {
                let x = ps.count == 1 ? 0 : -span / 2 + dx * (Double(i) + 0.5), z = q.series ? sg : (sg + gn) / 2 + 0.05; let n: SCNNode, r: Double, edge: Double
                if q.coil {
                    (n, r) = coil(q.value); edge = r + 0.09
                    if q.series { lead([(x - edge, 0.05, z), (x - r - 0.03, 0.1, z), (x - r * 0.9, 0.12, z)], copper, 0.018); lead([(x + r * 0.9, 0.12, z), (x + r + 0.03, 0.1, z), (x + edge, 0.05, z)], copper, 0.018) }
                    else { lead([(x, 0.12, z - r * 0.9), (x, 0.1, z - r - 0.02), (x, 0.05, sg)], copper, 0.018); lead([(x, 0.12, z + r * 0.9), (x, 0.1, z + r + 0.02), (x, 0.05, gn)], copper, 0.018) }
                } else {
                    let c = capacitor(q.text, q.value); n = c.0; r = c.1; edge = r + 0.06; let y = c.2 + 0.015 + top
                    if q.series { lead([(x - r + 0.02, y, z), (x - r - 0.03, y, z), (x - edge, 0.05, z)], tin, 0.012); lead([(x + r - 0.02, y, z), (x + r + 0.03, y, z), (x + edge, 0.05, z)], tin, 0.012) }
                    else { n.eulerAngles.y = -.pi / 2; lead([(x, y, z - r + 0.02), (x, y, min(z - r - 0.02, sg + 0.02)), (x, 0.05, sg)], tin, 0.012); lead([(x, y, z + r - 0.02), (x, y, max(z + r + 0.02, gn - 0.02)), (x, 0.05, gn)], tin, 0.012) }
                }
                if q.series { tracks.append((from, x - edge, sg)); from = x + edge; pad(x - edge, sg); pad(x + edge, sg) } else { pad(x, sg); pad(x, gn) }
                n.position = SCNVector3(x, top, z); n.name = q.tag; G.addChildNode(n)
                labels.append(("\(q.tag)  \(q.text)", x, q.series ? sg + (q.coil ? r + 0.15 : 0.27) : gn + 0.17, 44, false))
            }
            tracks.append((from, outX, sg))
        }
        labels.append((L("INGRESSO"), inX + 0.06, 0, 38, true))
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        let img = UIGraphicsImageRenderer(size: CGSize(width: W * S, height: D * S), format: f).image { c in
            let g = c.cgContext; func X(_ v: Double) -> Double { (v + W / 2) * S }; func Z(_ v: Double) -> Double { (v + D / 2) * S }
            UIColor(hex: 0x15392C).setFill(); c.fill(CGRect(x: 0, y: 0, width: W * S, height: D * S)); UIColor(hex: 0x2C7256).setStroke(); g.setLineWidth(64); g.setLineCap(.round)
            for t in tracks { g.move(to: CGPoint(x: X(t.0), y: Z(t.2))); g.addLine(to: CGPoint(x: X(t.1), y: Z(t.2))); g.strokePath() }
            UIColor(hex: 0xDDE0E3).setFill(); for q in pads { g.fillEllipse(in: CGRect(x: X(q.0) - 25, y: Z(q.1) - 25, width: 50, height: 50)) }
            for l in labels { let s = NSAttributedString(string: l.0, attributes: [.font: UIFont.systemFont(ofSize: l.3, weight: l.4 ? .heavy : .semibold), .foregroundColor: UIColor(white: 0.97, alpha: 1)]), z = s.size(); s.draw(at: CGPoint(x: X(l.1) - z.width / 2, y: Z(l.2) - z.height / 2)) }
        }
        let face = Surf.pbr(0xFFFFFF, 0.78); face.diffuse.contents = img; face.diffuse.mipFilter = .linear; face.diffuse.maxAnisotropy = 16
        let pl = SCNPlane(width: W - 0.05, height: D - 0.05); pl.materials = [face]; let fn = SCNNode(pl, 0, 0.0562, 0); fn.eulerAngles.x = -.pi / 2; fn.castsShadow = false
        G.add(.box(W, 0.055, D, 0.02, Surf.pbr(0x15392C, 0.5), 0, 0.0275, 0), fn)
        for a in [-1.0, 1] { for b in [-1.0, 1] { G.add(.rod(0.045, 0.02, tin, a * (W / 2 - 0.1), 0.07, b * (D / 2 - 0.1)), .rod(0.05, 0.1, brass, a * (W / 2 - 0.1), -0.05, b * (D / 2 - 0.1))) } }
        G.position.y = 0.01; return G
    }
}

/// Come si presentano le casse di una marca: colori dei coni, bordi, cupole. Niente loghi e niente copie esatte.
struct Brand {
    var cone: UInt32 = 0x3A3C41, metal = false, bright = false, bullet = false, sameCap = false, softDome = false, silver = false, plate: UInt32 = 0x1D1E20, ring: UInt32? = nil, capTone: UInt32? = nil, woven: Bool? = nil, disc = false, thick = false, ribs = false, halo = false, lower: UInt32? = nil, bolts = true, whole = false, round = 0.006, ribbon: UInt32 = 0xB9BDC4, copper = false
    var horn: SCNMaterial { Surf.pbr(copper ? 0xB87333 : 0xBFC3CA, 0.25, metal: 0.9) }
    /// I colori veri del modello, quando il catalogo li conosce.
    func dressed(_ q: Dress, _ f: Finish) -> Brand {
        var b = self; func hex(_ s: String) -> UInt32? { UInt32(s, radix: 16) }; func tint(_ n: String) -> UInt32 { switch n { case "argento": 0xB4B6B9; case "oro": 0xB08A4A; case "bianco": 0xE4E2DD; case "legno": 0xC9A171; default: 0x1D1E20 } }
        if let r = q.ring { b.ring = tint(r) }; b.disc = q.plate == "tondo"; b.halo = q.plate == "anello"; b.thick = q.wideRing; b.ribs = q.ribs; if let p = q.plate { b.plate = p == "corpo" ? (f == .bianco ? 0xE4E2DD : q.front == "grigio" ? 0x4A4D51 : 0x232426) : tint(p) }
        if let k = q.cone?.split(separator: ":"), let c = k.first.flatMap({ hex(String($0)) }) { b.cone = c; let t = k.count > 1 ? k[1] : ""; b.metal = t == "metal"; b.woven = t == "trama" || t == "fibre"; if b.metal { b.sameCap = true } }
        if let l = q.lower.flatMap(hex) { b.lower = l }; if let c = q.cap.flatMap(hex) { b.capTone = c; b.sameCap = false }; return b
    }
    /// Nelle tre vie i woofer sotto sono spesso diversi dal medio.
    var second: Brand { guard let l = lower else { return self }; var b = self; b.cone = l; b.metal = false; b.woven = false; b.sameCap = true; return b }
    static func of(_ m: SpeakerModel) -> Brand {
        let n = m.name
        switch m.brand {
        case "B&W": let new = n.contains("S3") && !n.contains("DM") || n.hasPrefix("60") || n.hasPrefix("70") || n.hasPrefix("80"); return Brand(cone: m.form == "u" ? 0x2C2D31 : new ? 0xB9BCC1 : 0xD6B03A, bullet: m.form != "u", bolts: false, round: n.hasPrefix("80") ? 0.02 : 0.004)
        case "KEF": return Brand(cone: n.contains("Q") ? 0xB4B8BE : n.hasPrefix("LS50") ? 0xC98A5E : 0x9DA2A9, metal: true, sameCap: true, whole: true, round: n.hasPrefix("LS") || n.hasPrefix("KC") ? 0.02 : 0.004)
        case "Klipsch": return Brand(cone: 0x94603C, metal: true, sameCap: true)
        case "Yamaha": return Brand(cone: 0xF2F2EF, bright: false, sameCap: true, round: 0.005)
        case "JBL": return Brand(cone: n.hasPrefix("43") || n.hasPrefix("L") ? 0xE9E7DF : 0x34363B, bright: n.hasPrefix("43") || n.hasPrefix("L"))
        case "Focal": return Brand(cone: n.contains("Aria") || n.contains("Alpha") || n.contains("Shape") || n.contains("Kanta") ? 0xA98F68 : 0x4A4D53, sameCap: true)
        case "Dali": return Brand(cone: 0x6B3F2C, bright: false, softDome: true)
        case "Dynaudio": return Brand(cone: 0x26272B, sameCap: true, softDome: true, bolts: false, round: 0.012)
        case "Monitor Audio": return Brand(cone: 0xC9CCD1, metal: true, sameCap: true, ribbon: 0xC9A24B)
        case "Elac": return Brand(cone: n.contains("BS") ? 0xBFC3C9 : 0x2B2C30, metal: n.contains("BS"), sameCap: true, softDome: true)
        case "Wharfedale": return Brand(cone: 0x33353A, softDome: true)
        case "Q Acoustics": return Brand(cone: 0x5A5D63, bright: true, softDome: true, whole: true, round: 0.018)
        case "Genelec": return Brand(cone: 0x2A2C30, sameCap: true, whole: true, round: 0.028)
        case "Neumann": return Brand(cone: 0x2F3135, sameCap: true, softDome: true, whole: true, round: 0.018)
        case "Adam Audio": return Brand(cone: 0x3B3D42, sameCap: true, ribbon: 0xCDA349)
        case "HEDD", "Eve Audio": return Brand(cone: 0x9A9DA2, sameCap: true, ribbon: 0xD0A84E)
        case "KRK": return Brand(cone: 0xE2C221, softDome: true, whole: true, round: 0.02)
        case "Kali Audio", "Mackie", "Behringer", "M-Audio", "Alesis": return Brand(cone: 0x27282C, softDome: true)
        case "PreSonus": return Brand(cone: 0x2F6FB0, softDome: true)
        case "SVS", "REL", "HSU", "Rythmik", "Velodyne", "JL Audio": return Brand(cone: m.brand == "REL" ? 0xA9ADB4 : 0x232428, metal: m.brand == "REL", sameCap: true, round: 0.014)
        case "Polk", "Jamo", "Infinity": return Brand(cone: m.brand == "Infinity" ? 0xC4C8CE : 0x4C4F55, metal: m.brand == "Infinity", bright: true)
        case "Sonus faber": return Brand(cone: 0x2A2826, softDome: true, bolts: false, round: 0.012)
        case "Spendor", "Harbeth", "Graham", "Rogers", "Falcon": return Brand(cone: 0x1E1F22, softDome: true, whole: true, round: 0.003)
        case "Triangle": return Brand(cone: 0xF0EFEA, bullet: true)
        case "Canton", "Revel": return Brand(cone: 0xD3D6DA, metal: true, bright: true)
        case "Tannoy", "Fyne Audio": return Brand(cone: 0x8C7A66, bright: true)
        case "Indiana Line", "Magnat", "Heco": return Brand(cone: m.brand == "Heco" ? 0xB9B0A0 : 0x3B3D42, softDome: true)
        case "Bose", "Sonos", "Apple", "Devialet": return Brand(cone: 0x2E3034, sameCap: true, whole: true, round: 0.03)
        case "Edifier", "Audioengine", "Avantone", "Auratone": return Brand(cone: m.brand == "Audioengine" ? 0xC79A3E : 0x2C2D31, softDome: true)
        case "": return Brand(cone: 0x46494F)
        default: let h = m.brand.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 997 }; return Brand(cone: [0x3A3C41, 0x55585E, 0x2B2C30, 0x7D7468, 0xB9BDC4][h % 5], metal: h % 5 == 4, bright: h % 3 == 0, sameCap: h % 2 == 0, softDome: h % 4 < 3)
        }
    }
}

/// Tinte degli altoparlanti sopra la luce calcolata una volta per tutte: `D` quanta ne arriva, `S` quanto luccica.
enum Cono {
    private static var maps: [String: (n: Int, d: [Float], s: [Float])] = [:], kept: [String: UIImage] = [:]
    private static func map(_ name: String) -> (n: Int, d: [Float], s: [Float])? {
        if let m = maps[name] { return m }; guard let u = Bundle.main.url(forResource: name, withExtension: "png"), let c = UIImage(contentsOfFile: u.path(percentEncoded: false))?.cgImage else { return nil }
        let n = c.height, w = c.width; var px = [UInt8](repeating: 0, count: w * n * 4); guard w == n * 2, let g = CGContext(data: &px, width: w, height: n, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: n)); var d = [Float](repeating: 0, count: n * n), s = d
        // Radice quadrata nel file, così le ombre non fanno gradini.
        for y in 0..<n { for x in 0..<n { let a = Float(px[(y * w + x) * 4]) / 255, b = Float(px[(y * w + x + n) * 4]) / 255; d[y * n + x] = a * a; s[y * n + x] = b * b } }
        let m = (n, d, s); maps[name] = m; return m
    }
    private static func tone(_ h: UInt32) -> SIMD3<Float> { func c(_ s: UInt32) -> Float { pow(Float(h >> s & 255) / 255, 2.2) }; return SIMD3(c(16), c(8), c(0)) }
    private static func paint(_ key: String, _ file: String, _ side: Float, _ pick: (_ x: Float, _ y: Float, _ r: Float) -> (c: SIMD3<Float>, s: Float)) -> UIImage? {
        if let i = kept[key] { return i }; guard let m = map(file) else { return nil }; let n = m.n; var px = [UInt8](repeating: 255, count: n * n * 4)
        for j in 0..<n { for i in 0..<n {
            let x = (Float(i) + 0.5) / Float(n) * 2 * side - side, y = (Float(j) + 0.5) / Float(n) * 2 * side - side, q = pick(x, y, (x * x + y * y).squareRoot()), k = j * n + i; var v = q.c * m.d[k] * 1.25; v += SIMD3(repeating: m.s[k] * q.s)
            for c in 0..<3 { px[k * 4 + c] = UInt8(255 * pow(min(1, max(0, v[c])), 1 / 2.2)) }
        } }
        guard let g = Surf.bitmap(px, n, n) else { return nil }; let i = UIImage(cgImage: g); kept[key] = i; return i
    }
    static func skin(_ b: Brand, big: Bool, screws: Bool) -> SCNMaterial {
        let own = tone(b.cone), light = own.x + own.y + own.z, frame = tone(b.ring ?? (b.bright ? 0xB4B8BE : 0x1D1E20)), rubber = tone(0x1A1A1B), cap = b.sameCap ? own : tone(b.capTone ?? 0x1E1F21), weave = b.woven ?? (!b.metal && light > 0.16), T: Float = big ? 0.021 : 0.03, shine: Float = b.metal ? 3.2 : weave ? 0.7 : 1
        let i = paint("w\(b.cone)\(b.metal)\(b.bright)\(b.sameCap)\(screws)\(big)\(b.ring ?? 0)\(b.capTone ?? 0)\(weave)\(b.thick)\(b.ribs)\(b.bullet)", screws ? "luce_w6" : "luce_w0", 1.15) { x, y, r in
            if r > 1.0 { return b.ring != nil && !b.thick && r < 1.08 ? (rubber, 1) : (frame, b.ring != nil ? 2.4 : 1.1) }
            if r > 0.8 { return (b.ribs ? rubber * (0.55 + 1.5 * max(0, cos(atan2(y, x) * 36))) : rubber, 0.9) }
            if r < 0.31 { return b.bullet && r > 0.215 ? (rubber, 0.6) : (cap, b.sameCap ? shine : 1.1) }
            guard weave else { return (own, shine) }
            // Due fili che si incrociano: ognuno ha la sua piega, chiara in cima e scura dove passa sotto.
            let u = x / T, v = y / T, a = (Int(floor(u)) + Int(floor(v))) & 1 == 0, p = a ? u - floor(u) : v - floor(v), w = a ? v - floor(v) : u - floor(u), k: Float = (a ? 1.12 : 0.86) * (0.72 + 0.4 * sin(p * .pi)) * (0.88 + 0.16 * sin(w * .pi)); return (own * k, shine * (0.7 + 0.5 * sin(p * .pi)))
        }
        return Gloss.current.skin(0x1C1D1F, 0.62, map: i, baked: true, shine: 0.022)
    }
    static func dome(_ b: Brand, soft: Bool, wide: Bool) -> SCNMaterial {
        let plate = tone(b.plate), silk = tone(0x232427), metal = tone(0xA3A6AB), light = b.plate != 0x1D1E20
        let i = paint("t\(soft)\(wide)\(b.plate)\(b.halo)", wide ? "luce_t8" : "luce_t4", wide ? 4.1 : 2.1) { _, _, r in b.halo && r > (wide ? 3.8 : 1.96) ? (tone(0xB4B8BE), 2.4) : r > 1.12 ? (plate, light ? 1.6 : 1) : r > 0.98 ? (tone(0x161617), 0.8) : soft ? (silk, 0.9) : (metal, 2.6) }
        return Gloss.current.skin(0x1C1D1F, 0.6, map: i, baked: true, shine: 0.025)
    }
    /// Conca del tweeter, del colore del mobile.
    static func dish(_ b: Brand) -> SCNMaterial {
        let c = tone(b.plate), i = paint("g\(b.plate)", "luce_g1", 1.02) { _, _, _ in (c, 1.1) }; return Gloss.current.skin(b.plate, 0.6, map: i, baked: true, shine: 0.022)
    }
}
