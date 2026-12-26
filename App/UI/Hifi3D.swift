import SceneKit
import SwiftUI

// Gli altri apparecchi del rack. Forme tipiche del loro genere, disegnate qui: nessuna marca e nessun logo.

extension Objects3D {
    static func hifi(_ q: Gear, _ tone: Int? = nil) -> SCNNode {
        if q == .compact || q == .nastri { return spines(q) }; if Gear.Group.belle.all.contains(q) || q == .server || q == .lavadischi { return trinket(q) }
        let g = SCNNode(), s = Gloss.current, z = q.size, w = z.w, h = z.h, d = z.d, foot = min(0.012, h * 0.14), H = h - foot, F = d / 2
        let dark = s.skin(0x17181B, 0.42), silver = s.skin((tone ?? q.tone) == 2 ? 0xCDB98C : 0xC3C2BD, 0.34, metal: 0.6), rubber = s.skin(0x0D0E0F, 0.8), steel = s.skin(0xC9CACC, 0.24, metal: 0.9), glass = s.skin(0x07080A, 0.06), black = s.skin(0x222327, 0.36, metal: 0.4)
        let pale = (tone ?? q.tone) > 0, face = pale ? silver : black, knob = pale ? steel : s.skin(0x33353A, 0.28, metal: 0.7), cy = foot + H / 2
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        func dial(_ x: Double, _ y: Double, _ r: Double, _ deep: Double = 0.016, _ m: SCNMaterial? = nil) {
            at(Mesh.turn([(r * 1.05, 0), (r, 0.002), (r * 0.97, deep - 0.002), (r * 0.9, deep), (0.0001, deep)], m ?? knob), x, y, F + 0.003); at(.box(0.0014, r * 0.5, 0.0012, 0.0003, pale ? dark : steel, 0, 0, 0), x, y + r * 0.6, F + 0.003 + deep)
        }
        func key(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ m: SCNMaterial? = nil) { at(.box(a, b, 0.006, 0.0014, m ?? knob, 0, 0, 0), x, y, F + 0.005) }
        func pane(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ m: SCNMaterial, _ out: Double = 0.0042) { let p = SCNPlane(width: a, height: b); p.cornerRadius = 0.002; p.materials = [m]; let n = SCNNode(p, x, y, F + out); n.castsShadow = false; g.addChildNode(n) }
        func lamp(_ x: Double, _ y: Double, _ hex: UInt32, _ r: Double = 0.0018) { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); pane(x, y, r * 2, r * 2, m, 0.0046) }
        for x in [-1.0, 1] { for k in [-1.0, 1] { at(.rod(min(0.018, w * 0.07), foot, rubber, 0, 0, 0), x * (w / 2 - min(0.05, w * 0.16)), foot / 2, k * (d / 2 - min(0.05, d * 0.18))) } }
        at(Mesh.shell(w * (w > 0.3 ? 0.985 : 1), H - 0.002, d - 0.008, 0.004, [], dark, dark), 0, foot, -0.004); at(Mesh.shell(w, H, 0.010, 0.003, [], face, face), 0, foot, F - 0.007)
        switch q {
        case .pre:
            dial(w * 0.33, cy, H * 0.33, 0.022); dial(-w * 0.34, cy, H * 0.2); for i in 0..<5 { key(-w * 0.19 + Double(i) * 0.026, cy, 0.014, 0.008) }; for i in 0..<2 { dial(w * (0.09 + Double(i) * 0.085), cy, H * 0.13, 0.012) }; lamp(-w * 0.45, cy, 0x7FD0FF)
        case .finale:
            for k in [-1.0, 1] { pane(k * w * 0.2, cy + H * 0.06, w * 0.32, H * 0.5, needles(1, blue: true)); at(Mesh.shell(w * 0.34, 0.003, 0.004, 0.001, [], steel, steel), k * w * 0.2, cy + H * 0.33, F + 0.002) }; key(0, foot + H * 0.14, 0.022, 0.012); lamp(0, foot + H * 0.28, 0x7FD0FF)
            for i in 0..<9 { at(.box(w * 0.86, 0.003, 0.006, 0.001, rubber, 0, 0, 0), 0, h - 0.001, -d * 0.36 + Double(i) * d * 0.08) }
        case .phono: dial(w * 0.24, cy, H * 0.26, 0.010); lamp(-w * 0.34, cy, 0x8CF0A4); key(-w * 0.08, cy, 0.012, 0.006)
        case .dac: dial(w * 0.34, cy, H * 0.34, 0.016); pane(-w * 0.1, cy, w * 0.38, H * 0.46, label("96 kHz", 0xBFE3FF)); key(-w * 0.4, cy, 0.011, 0.011)
        case .streamer: pane(-w * 0.06, cy, w * 0.4, H * 0.66, playing()); dial(w * 0.38, cy, H * 0.32, 0.016); key(-w * 0.42, cy, 0.013, 0.013); for i in 0..<3 { key(w * (0.18 + Double(i) * 0.042), cy, 0.010, 0.010) }
        case .tuner: pane(-w * 0.08, cy + H * 0.1, w * 0.62, H * 0.5, scale()); dial(w * 0.37, cy, H * 0.36, 0.022); for i in 0..<6 { key(-w * 0.34 + Double(i) * 0.03, foot + H * 0.15, 0.018, 0.007) }
        case .cuffie: dial(w * 0.24, cy, H * 0.36, 0.018); for i in 0..<2 { at(Mesh.turn([(0.0062, 0), (0.0058, 0.002), (0.0035, 0.002), (0.0033, 0.0004), (0.0001, 0.0004)], steel), -w * (0.32 - Double(i) * 0.16), cy, F + 0.003) }; lamp(-w * 0.02, cy, 0xFFB45A)
        case .corrente: pane(0, cy, w * 0.2, H * 0.42, label("230 V", 0xFF6A4A)); for i in 0..<8 { lamp(-w * 0.42 + Double(i) * 0.012, cy, 0x7FE08A, 0.0015) }; key(w * 0.4, cy, 0.018, 0.026)
        case .spettro: pane(0, cy, w * 0.86, H * 0.72, bars()); lamp(w * 0.465, cy, 0x7FD0FF)
        case .vu: for k in [-1.0, 1] { pane(k * w * 0.225, cy, w * 0.4, H * 0.7, needles(1, blue: false)) }; dial(0, cy, H * 0.12, 0.010)
        case .eq:
            // Due file da dieci cursori, messi a onda come li lascia chi ci gioca.
            let all = SCNNode(); for side in [-1.0, 1] { for i in 0..<10 { let x = side * w * 0.215 + (Double(i) - 4.5) * 0.0165, v = sin(Double(i) * 0.7 + side) * 0.24; all.addChildNode(.box(0.0026, H * 0.66, 0.001, 0.0003, glass, x, cy, F + 0.0036)); all.addChildNode(.box(0.0095, 0.0055, 0.008, 0.001, steel, x, cy + v * H, F + 0.007)) } }
            g.addChildNode(all.flattenedClone()); key(0, cy, 0.014, 0.010); lamp(0, cy + H * 0.24, 0xFFB45A)
        case .cassette:
            let x = -w * 0.2, y = cy + H * 0.06; pane(x, y, 0.128, H * 0.7, plain(0x0A0B0D)); at(.box(0.100, 0.063, 0.003, 0.002, s.skin(0xD8D2C4, 0.5), 0, 0, 0), x, y, F + 0.0052); at(.box(0.088, 0.030, 0.0012, 0.001, s.skin(0xC8553D, 0.55), 0, 0, 0), x, y + 0.010, F + 0.0068); at(.box(0.050, 0.014, 0.0012, 0.004, s.skin(0x2A2623, 0.3), 0, 0, 0), x, y + 0.002, F + 0.0074)
            for k in [-1.0, 1] { at(turning(0.0085, 0.002, s.skin(0xF2EFE8, 0.4), s.skin(0x3A3632, 0.5), 5), x + k * 0.021, y + 0.002, F + 0.0082) }
            // La cassetta è un pezzo solo: entra ed esce intera.
            let tape = SCNNode(); tape.name = "cassetta"; for n in g.childNodes.suffix(5) { tape.addChildNode(n) }; g.addChildNode(tape)
            pane(w * 0.16, cy + H * 0.2, w * 0.36, H * 0.24, bars(rows: 2)); for i in 0..<7 { key(w * (0.02 + Double(i) * 0.049), cy - H * 0.06, 0.017, 0.011, dark) }; for i in 0..<3 { dial(w * (0.08 + Double(i) * 0.11), foot + H * 0.17, H * 0.085, 0.010) }; key(-w * 0.43, foot + H * 0.2, 0.014, 0.020)
        case .bobine:
            let y = foot + H * 0.67, r = 0.0885; at(Mesh.shell(w * 0.94, H * 0.96, 0.003, 0.006, [], black, black), 0, foot + H * 0.02, F + 0.001)
            for k in [-1.0, 1] { at(.box(0.012, 0.012, 0.012, 0.004, steel, 0, 0, 0), k * 0.1, y, F + 0.008); at(turning(r, 0.0035, steel, s.skin(0x3B2A20, 0.45), 3), k * 0.1, y, F + 0.012) }
            at(Mesh.shell(0.13, 0.062, 0.022, 0.006, [], silver, silver), 0, foot + H * 0.27, F + 0.010); for k in [-1.0, 1] { at({ let n = SCNNode.rod(0.007, 0.018, steel, 0, 0, 0); n.eulerAngles.x = .pi / 2; return n }(), k * 0.098, foot + H * 0.33, F + 0.010); let t = SCNNode.box(0.0008, 0.105, 0.006, 0.0002, s.skin(0x3B2A20, 0.45), k * 0.140, foot + H * 0.48, F + 0.011); t.eulerAngles.z = Float(-k * 0.72); g.addChildNode(t) }
            for k in [-1.0, 1] { pane(k * w * 0.31, foot + H * 0.12, w * 0.2, H * 0.13, needles(1, blue: false), 0.0062) }; for i in 0..<6 { key((Double(i) - 2.5) * 0.024, foot + H * 0.11, 0.018, 0.014, silver) }
        case .minidisc: pane(-w * 0.22, cy + H * 0.12, 0.078, 0.007, plain(0x050607)); pane(w * 0.12, cy + H * 0.08, w * 0.3, H * 0.42, label("06:42", 0x8CF0C4)); dial(w * 0.4, cy, H * 0.24, 0.014); for i in 0..<5 { key(-w * 0.34 + Double(i) * 0.026, foot + H * 0.2, 0.016, 0.009) }; lamp(-w * 0.44, cy + H * 0.2, 0xFF6A4A)
        case .video: pane(-w * 0.16, cy + H * 0.08, 0.135, 0.012, plain(0x050607)); pane(w * 0.18, cy, w * 0.2, H * 0.42, label("1:14:08", 0xBFE3FF)); for i in 0..<3 { key(w * (0.33 + Double(i) * 0.045), cy, 0.012, 0.008) }; lamp(-w * 0.45, cy, 0x7FD0FF)
        default: break
        }
        return g
    }
    /// Le cose che non sono apparecchi: stanno lì perché sono belle, o quasi.
    private static func trinket(_ q: Gear) -> SCNNode {
        let g = SCNNode(), s = Gloss.current, z = q.size, w = z.w, h = z.h, d = z.d, dark = s.skin(0x1A1B1E, 0.4), steel = s.skin(0xC9CACC, 0.24, metal: 0.9), wood = Dress.wood("7A4E31").map { s.skin(0xFFFFFF, 0.4, map: $0, zoom: 1.6) } ?? s.skin(0x7A4E31, 0.4)
        func at(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double) { n.position = SCNVector3(x, y, z); g.addChildNode(n) }
        func round(_ p: [(Double, Double)], _ m: SCNMaterial, _ x: Double, _ y: Double, _ z: Double) { at(SCNNode(Mesh.lathe(p, m, sides: 48)), x, y, z) }
        func glowing(_ hex: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); return m }
        switch q {
        case .server:
            at(Mesh.shell(w, h, d, 0.008, [], dark, dark), 0, 0, 0); for i in 0..<2 { at(Mesh.shell(w * 0.4, h * 0.74, 0.004, 0.003, [], s.skin(0x2B2D31, 0.35), s.skin(0x2B2D31, 0.35)), (Double(i) - 0.5) * w * 0.43, h * 0.2, d / 2 + 0.001); at(.box(0.004, 0.004, 0.002, 0.0008, glowing(0x7FE08A), 0, 0, 0), (Double(i) - 0.5) * w * 0.43, h * 0.11, d / 2 + 0.001) }
        case .lavadischi:
            at(Mesh.shell(w, h * 0.72, d, 0.008, [], dark, dark), 0, 0.006, 0); let y = 0.006 + h * 0.72; round([(0.0001, 0), (0.1505, 0), (0.151, 0.001), (0.1505, 0.002), (0.0001, 0.002)], s.skin(0x0E0E10, 0.22), -0.02, y + 0.012, 0.01); round([(0.0001, 0), (0.05, 0), (0.05, 0.0006), (0.0001, 0.0006)], s.skin(0xB3532A, 0.6), -0.02, y + 0.0142, 0.01); round([(0.0001, 0), (0.018, 0), (0.016, 0.020), (0.0001, 0.022)], steel, -0.02, y + 0.0145, 0.01)
            at(.rod(0.007, 0.045, steel, 0, 0, 0), w * 0.4, y + 0.022, -d * 0.34); let a = SCNNode.box(0.016, 0.010, 0.19, 0.004, steel, 0, 0, 0); a.eulerAngles.y = -0.75; at(a, w * 0.24, y + 0.042, -d * 0.16); for i in 0..<3 { at(.box(0.022, 0.012, 0.006, 0.002, steel, 0, 0, 0), w * (0.2 + Double(i) * 0.08), h * 0.36, d / 2 + 0.003) }
        case .supporto:
            round([(0.0001, 0), (0.056, 0), (0.058, 0.002), (0.058, 0.014), (0.056, 0.016), (0.0001, 0.016)], wood, 0, 0, 0); at(.rod(0.007, h - 0.03, steel, 0, 0, 0), 0, h / 2, 0); let arc = (0...20).map { i -> SIMD3<Double> in let a = Double.pi * Double(i) / 20; return SIMD3(cos(a) * 0.073, h - 0.085 + sin(a) * 0.082, 0) }; at(SCNNode(Mesh.tube(arc, 0.0065, dark, sides: 12)), 0, 0, 0); at(.box(0.05, 0.010, 0.026, 0.005, wood, 0, 0, 0), 0, h - 0.014, 0)
            for k in [-1.0, 1] { let c = SCNNode(Mesh.lathe([(0.0001, 0), (0.030, 0), (0.037, 0.004), (0.038, 0.016), (0.030, 0.024), (0.0001, 0.026)], s.skin(0x24262A, 0.5), sides: 48)), e = SCNNode(Mesh.lathe([(0.018, 0), (0.034, -0.002), (0.036, -0.010), (0.028, -0.016), (0.018, -0.014)], s.skin(0x5A3A28, 0.7), sides: 48)); for n in [c, e] { n.eulerAngles.z = Float(-k * .pi / 2); at(n, k * 0.062, h - 0.115, 0) } }
        case .orologio:
            at(Mesh.shell(w, 0.034, d, 0.005, [], wood, wood), 0, 0, 0); let t = Calendar.current.dateComponents([.hour, .minute], from: .now), n = String(format: "%02d%02d", t.hour ?? 20, t.minute ?? 30).map(String.init), clear = s.skin(0xFFF2E6, 0.04); clear.transparency = 0.16
            for i in 0..<4 { let x = (Double(i) - 1.5) * 0.042 + (i < 2 ? -0.006 : 0.006); let m = screen("cifra" + n[i], 96, 160) { _ in write(n[i], 48, 80, 128, 0xFF8A3C, .light, middle: true) }; m.blendMode = .add; m.writesToDepthBuffer = false; m.isDoubleSided = true; let p = SCNPlane(width: 0.026, height: 0.043); p.materials = [m]; let q = SCNNode(p, x, 0.064, 0); q.castsShadow = false; g.addChildNode(q)
                round([(0.016, 0), (0.0165, 0.004), (0.0165, 0.040), (0.012, 0.050), (0.003, 0.056), (0.0001, 0.057)], clear, x, 0.034, 0); round([(0.0001, 0), (0.0175, 0), (0.0175, 0.004), (0.0001, 0.004)], dark, x, 0.033, 0) }
        case .lume:
            round([(0.0001, 0), (0.046, 0), (0.048, 0.002), (0.046, 0.010), (0.012, 0.016), (0.009, 0.034), (0.0001, 0.034)], steel, 0, 0, 0); let on = Surf.night, m = on ? glowing(0xFFE2B8) : s.skin(0xF4EFE6, 0.35); round([(0.0001, 0), (0.034, 0.004), (0.058, 0.028), (0.066, 0.062), (0.058, 0.096), (0.034, 0.120), (0.0001, 0.126)], m, 0, 0.032, 0); if on { g.addChildNode(glow(0, 0.1, 0.30)) }
        case .piantina:
            round([(0.0001, 0), (0.036, 0), (0.046, 0.060), (0.043, 0.062), (0.040, 0.052), (0.0001, 0.052)], s.skin(0xC98A62, 0.75), 0, 0, 0); round([(0.0001, 0), (0.040, 0), (0.0001, 0.003)], s.skin(0x3A2A20, 0.95), 0, 0.051, 0); let leaf = [s.skin(0x4F7F52, 0.55), s.skin(0x6A9A62, 0.55)]
            // Cresce coi giorni di ascolto: un germoglio, poi più foglie, alla fine anche i fiori.
            let grown = Notebook.shared.book.sprout(), many = [5, 9, 15, 20][grown], big = [0.5, 0.72, 0.9, 1.0][grown]; if grown == 3 { for i in 0..<5 { let a = Double(i) * 1.257 + 0.4, r = 0.026; at({ let b = SCNSphere(radius: 0.008); b.segmentCount = 16; b.materials = [s.skin(i % 2 == 0 ? 0xE58FA0 : 0xF2C6CF, 0.6)]; return SCNNode(geometry: b) }(), cos(a) * r, 0.158 - Double(i % 2) * 0.014, sin(a) * r) } }
            for i in 0..<many { let a = Double(i) * 2.399, tilt = 0.18 + Double(i % 5) * 0.17, long = (0.105 - Double(i % 4) * 0.012) * big, n = SCNNode.box(0.013, long, 0.003, 0.0014, leaf[i % 2], 0, long / 2, 0), o = SCNNode(); o.addChildNode(n); o.eulerAngles = SCNVector3(0, a, 0); n.eulerAngles.x = Float(tilt); n.position = SCNVector3(0, cos(tilt) * long / 2, sin(tilt) * long / 2 + 0.006); at(o, 0, 0.05, 0) }
        case .mostra:
            at(.box(0.20, 0.014, d, 0.004, wood, 0, 0, 0), 0, 0.007, 0); at(.box(0.20, 0.016, 0.010, 0.003, wood, 0, 0, 0), 0, 0.020, d / 2 - 0.018)
            let lean = SCNNode(), m = s.skin(0xFFFFFF, 0.5), edge = s.skin(0xE9E4DA, 0.7), b = Notebook.shared.book; m.diffuse.contents = sleeve(b.records.first { $0.id == b.on } ?? b.daily()); m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
            lean.addChildNode(.box(0.312, 0.312, 0.004, 0.0006, edge, 0, 0.156, 0)); let p = SCNPlane(width: 0.311, height: 0.311); p.materials = [m]; let n = SCNNode(p, 0, 0.156, 0.0026); n.castsShadow = false; lean.addChildNode(n); lean.addChildNode(.box(0.018, 0.22, 0.012, 0.003, wood, 0, 0.12, -0.012))
            lean.eulerAngles.x = -0.17; at(lean, 0, 0.0155, d / 2 - 0.030)
        default: break
        }
        return g
    }
    /// Una ruota che di sera gira: il nastro della cassetta e le bobine. Guarda in avanti.
    private static func turning(_ r: Double, _ t: Double, _ m: SCNMaterial, _ hole: SCNMaterial, _ n: Int) -> SCNNode {
        let o = SCNNode(), k = SCNNode(); k.name = "bobina"; o.eulerAngles.x = .pi / 2; k.addChildNode(SCNNode(Mesh.lathe([(0.0001, 0), (r - 0.0006, 0), (r, 0.0006), (r, t - 0.0006), (r - 0.0006, t), (0.0001, t)], m, sides: 64)))
        for i in 0..<n { let a = Double(i) / Double(n) * 2 * .pi, c = SCNPlane(width: r * 0.56, height: r * 0.56); c.cornerRadius = r * 0.28; c.cornerSegmentCount = 12; c.materials = [hole]; let p = SCNNode(c, cos(a) * r * 0.58, t + 0.0003, sin(a) * r * 0.58); p.eulerAngles.x = -.pi / 2; p.castsShadow = false; k.addChildNode(p) }
        o.addChildNode(k); return o
    }
    /// Una fila di CD o di cassette, coi dorsi di tutti i colori.
    private static func spines(_ q: Gear) -> SCNNode {
        let all = SCNNode(), s = Gloss.current, tape = q == .nastri, z = q.size, step = tape ? 0.0172 : 0.0106, thick = tape ? 0.0162 : 0.0099, n = Int(z.w / step) - 1, inks: [UInt32] = [0xE8E5DC, 0x22344C, 0xB3532A, 0x1C1D20, 0x2F7F86, 0xD9B45B, 0x7A2E3A, 0x8FA08A], m = inks.map { s.skin($0, tape ? 0.32 : 0.2) }
        var seed: UInt64 = tape ? 41 : 17; func roll() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 40) / Double(1 << 24) }
        for i in 0..<n { let x = -z.w / 2 + step * (Double(i) + 1), a = roll(), back = roll() * 0.006; if a < 0.04 { continue }; all.addChildNode(.box(thick, z.h * (tape ? 1 : 0.99), z.d - 0.008, 0.0008, m[Int(roll() * 7.99)], x, z.h / 2, -back)); all.addChildNode(.box(thick * 0.55, z.h * (0.3 + roll() * 0.35), 0.0006, 0.0002, m[a > 0.5 ? 0 : 3], x, z.h * (0.42 + roll() * 0.12), z.d / 2 - 0.0038 - back)) }
        return all.flattenedClone()
    }

    // MARK: Schermi
    private static let white: UIImage = { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; return UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4), format: f).image { x in UIColor.white.setFill(); x.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) } }()
    private static func plain(_ hex: UInt32) -> SCNMaterial { Gloss.current.skin(hex, 0.08) }
    private static func lit(_ code: String) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = white; m.shaderModifiers = [.surface: heard + code]; live.add(m); push(m, nil); return m }
    /// La polvere sul disco: puntini e qualche pelucco.
    static let dirt: UIImage = { let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false; let S = 1024.0; var s: UInt64 = 7; func r() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 40) / Double(1 << 24) }
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { x in let g = x.cgContext
            for _ in 0..<1500 { UIColor(white: 0.9, alpha: 0.25 + r() * 0.5).setFill(); let z = 1.5 + r() * 4; g.fillEllipse(in: CGRect(x: r() * S, y: r() * S, width: z, height: z)) }
            for _ in 0..<60 { UIColor(white: 0.85, alpha: 0.5).setStroke(); g.setLineWidth(1.6); let a = CGPoint(x: r() * S, y: r() * S); g.move(to: a); g.addQuadCurve(to: CGPoint(x: a.x + r() * 60 - 30, y: a.y + r() * 60 - 30), control: CGPoint(x: a.x + r() * 60 - 30, y: a.y + r() * 60 - 30)); g.strokePath() } } }()
    /// Gli schermi che possono seguire la musica vera, e gli ultimi valori sentiti.
    private static let live = NSHashTable<SCNMaterial>.weakObjects()
    static func feed(_ e: Ear?) { for m in live.allObjects { push(m, e) } }
    private static func push(_ m: SCNMaterial, _ e: Ear?) {
        m.setValue(NSNumber(value: Float(e == nil ? 0 : 1)), forKey: "ascolta"); m.setValue(NSNumber(value: Float(e?.level ?? 0)), forKey: "volume"); let b = e?.bands ?? [Double](repeating: 0, count: Ear.count)
        for (i, k) in ["fa", "fb", "fc", "fd", "fe", "ff"].enumerated() { m.setValue(NSValue(scnVector4: SCNVector4(Float(b[i * 4]), Float(b[i * 4 + 1]), Float(b[i * 4 + 2]), Float(b[i * 4 + 3]))), forKey: k) }
    }
    private static let heard = "#pragma arguments\nfloat ascolta;\nfloat volume;\nfloat4 fa;\nfloat4 fb;\nfloat4 fc;\nfloat4 fd;\nfloat4 fe;\nfloat4 ff;\n#pragma body\n"
    /// Barre che salgono e scendono, i bassi di più. Si muovono solo mentre la scena gira: da ferma non consuma.
    private static func bars(rows: Int = 0) -> SCNMaterial {
        rows > 0 ? lit("""
        float2 gU = _surface.diffuseTexcoord; float gT = scn_frame.time; float gR = floor(gU.y * 2.0);
        float gH = 0.42 + 0.22 * sin(gT * 3.1 + gR) + 0.14 * sin(gT * 7.7 + gR * 2.0); gH = ascolta > 0.5 ? volume : gH;
        float gI = step(0.22, fract(gU.x * 18.0)) * step(0.24, fract(gU.y * 2.0));
        float3 gC = gU.x > 0.78 ? float3(1.0, 0.25, 0.15) : float3(0.45, 0.95, 0.75);
        _surface.diffuse = float4(float3(0.02) + gC * gI * (floor(gU.x * 18.0) / 18.0 < gH ? 0.95 : 0.07), 1.0);
        """) : lit("""
        float2 gU = _surface.diffuseTexcoord; float gT = scn_frame.time; float gN = 24.0; float gB = floor(gU.x * gN); float gY = 1.0 - gU.y;
        float gH = 0.16 + (0.62 - 0.36 * gB / gN) * (0.5 + 0.5 * sin(gT * (2.3 + 2.6 * fract(gB * 0.37)) + gB * 1.9)) + 0.09 * sin(gT * 8.1 + gB * 2.7);
        float4 gV = gB < 4.0 ? fa : gB < 8.0 ? fb : gB < 12.0 ? fc : gB < 16.0 ? fd : gB < 20.0 ? fe : ff; float gZ = gB - 4.0 * floor(gB / 4.0); float gW = gZ < 0.5 ? gV.x : gZ < 1.5 ? gV.y : gZ < 2.5 ? gV.z : gV.w; gH = ascolta > 0.5 ? gW * 0.97 : gH;
        float gR = floor(gY * 18.0) / 18.0; float gI = step(0.2, fract(gU.x * gN)) * step(0.28, fract(gY * 18.0));
        float3 gC = gR > 0.77 ? float3(1.0, 0.27, 0.16) : (gR > 0.55 ? float3(1.0, 0.78, 0.25) : float3(0.30, 0.90, 0.78));
        _surface.diffuse = float4(float3(0.015) + gC * gI * (gR < gH ? 0.95 : 0.06), 1.0);
        """)
    }
    /// Il quadrante con la lancetta, illuminato da dietro.
    private static func needles(_ n: Int, blue: Bool) -> SCNMaterial {
        lit("""
        float2 gU = _surface.diffuseTexcoord; float gT = scn_frame.time; float2 gP = float2((gU.x - 0.5) * 2.0, 1.12 - gU.y);
        float gA = -0.42 + 0.34 * sin(gT * 2.7) * sin(gT * 1.1 + 0.6) + 0.12 * sin(gT * 6.3); gA = ascolta > 0.5 ? -0.74 + 1.3 * volume : gA; float2 gD = float2(sin(gA), cos(gA));
        float gL = length(gP); float gS = abs(gP.x * gD.y - gP.y * gD.x); float gQ = atan2(gP.x, gP.y);
        float3 gF = \(blue ? "float3(0.10, 0.42, 0.85)" : "float3(1.0, 0.80, 0.47)") * (0.72 + 0.38 * (1.0 - gU.y)); float3 gK = \(blue ? "float3(0.90, 0.97, 1.0)" : "float3(0.13, 0.09, 0.05)");
        float gArc = step(abs(gL - 0.86), 0.012) + step(abs(gL - 0.90), 0.05) * step(abs(fract(gQ * 6.0 + 0.5) - 0.5), 0.07); gArc *= step(abs(gQ), 0.78);
        float3 gC = mix(gF, gQ > 0.36 ? float3(0.80, 0.12, 0.08) : gK, min(1.0, gArc)); gC = mix(gC, gK, (1.0 - smoothstep(0.008, 0.02, gS)) * step(gL, 0.94));
        _surface.diffuse = float4(gC, 1.0);
        """)
    }
    private static var drawn: [String: UIImage] = [:]
    private static func screen(_ k: String, _ w: Double, _ h: Double, _ f: @escaping (CGContext) -> Void) -> SCNMaterial {
        let i = drawn[k] ?? { let q = UIGraphicsImageRendererFormat.plain(); q.scale = 1; q.opaque = true; let i = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: q).image { x in UIColor(hex: 0x07090C).setFill(); x.fill(CGRect(x: 0, y: 0, width: w, height: h)); f(x.cgContext) }; drawn[k] = i; return i }()
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = i; m.diffuse.mipFilter = .linear; return m
    }
    private static func write(_ t: String, _ x: Double, _ y: Double, _ size: Double, _ hex: UInt32, _ w: UIFont.Weight = .medium, middle: Bool = false) { let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: w), .foregroundColor: UIColor(hex: hex)], z = (t as NSString).size(withAttributes: a); (t as NSString).draw(at: CGPoint(x: middle ? x - z.width / 2 : x, y: y - z.height / 2), withAttributes: a) }
    private static func label(_ t: String, _ hex: UInt32) -> SCNMaterial { screen(t, 320, 96) { _ in write(t, 160, 48, 58, hex, middle: true) } }
    private static func playing() -> SCNMaterial {
        screen("rete", 640, 200) { c in UIColor(hex: 0x2F7F86).setFill(); c.fill(CGRect(x: 20, y: 20, width: 160, height: 160)); UIColor(white: 1, alpha: 0.35).setFill(); for i in 0..<4 { c.fill(CGRect(x: 20, y: 44 + i * 34, width: 160, height: 10 + i * 3)) }; write("Onde lunghe", 210, 64, 46, 0xFFFFFF, .semibold); write("Marea", 210, 112, 34, 0x9FA6AE); UIColor(hex: 0x3A3F46).setFill(); c.fill(CGRect(x: 210, y: 156, width: 400, height: 8)); UIColor(hex: 0x7FD0FF).setFill(); c.fill(CGRect(x: 210, y: 156, width: 150, height: 8)) }
    }
    /// La scala della radio, con l'indice.
    private static func scale() -> SCNMaterial {
        screen("scala", 1024, 200) { c in for i in 0...40 { UIColor(hex: 0x8CF0C4).setFill(); c.fill(CGRect(x: 60 + Double(i) * 22.6, y: 104, width: 3, height: i % 8 == 0 ? 40 : 22)) }; for (i, t) in ["88", "92", "96", "100", "104", "108"].enumerated() { write(t, 61 + Double(i) * 180.8, 66, 42, 0x8CF0C4, .semibold, middle: true) }; write("MHz", 960, 170, 26, 0x8CF0C4, middle: true); UIColor(hex: 0xFF6A3D).setFill(); c.fill(CGRect(x: 610, y: 26, width: 6, height: 140)) }
    }
}
