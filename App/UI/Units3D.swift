import SceneKit
import SwiftUI

// Apparecchi veri, rifatti guardando più foto da angoli diversi. Misure ufficiali, nessun logo.

extension Objects3D {
    static func unit(_ u: Unit, _ tone: Int) -> SCNNode {
        let w = u.w / 1000, h = u.h / 1000, d = u.d / 1000, silver = tone == 1
        switch u.id {
        case "adi2":
            let b = Bench(w, h, d, foot: 0.008, face: 0x17181A); b.chassis(0x151618, front: b.s.skin(0x17181A, 0.5, metal: 0.3), thick: 0.006, r: 0.0015, vents: 0); b.feet(0.0105, b.s.skin(0x2A2B2E, 0.35, metal: 0.6))
            b.print("adi2") { k in k.text("VOLUME", -0.007, -0.0185, 0.0014, 0xE8E9EA); k.text("PHONES", -0.066, -0.0125, 0.0013, 0xE8E9EA); k.text("IEM", -0.044, -0.0125, 0.0013, 0xE8E9EA); for (i, t) in ["VOL", "I/O", "EQ", "SETUP"].enumerated() { k.text(t, 0.0165, 0.0125 - Double(i) * 0.0092, 0.0011, 0xE8E9EA) }; k.ring(-0.091, 0.003, 0.0058, 0.0009, 0xF4F5F6) }
            b.jack(-0.066, -0.004, 0.0058, b.gold); b.jack(-0.044, -0.0055, 0.0036, b.steel); b.knob(-0.007, 0.003, 0.0135, 0.015, 0x2B2C2F, ring: 0xD6D7D9)
            for i in 0..<4 { b.key(0.0165, 0.0155 - Double(i) * 0.0092, 0.0075, 0.0022, b.s.skin(0x303236, 0.4), out: 0.0016) }
            b.screen(0.055, 0.001, 0.048, 0.030, bars(), rim: 0.002); for y in [0.0105, -0.0085] { b.knob(0.094, y, 0.0066, 0.012, 0x232427, fine: true) }
            return b.g
        case "qutest":
            let b = Bench(w, h, d, foot: 0.002, face: silver ? 0xC9CACC : 0x141517), m = b.s.skin(silver ? 0xC9CACC : 0x18191B, 0.42, metal: 0.55), y0 = b.foot
            // Ricavato dal pieno: due gusci che si toccano su una riga sottile.
            b.at(Mesh.shell(w, b.H * 0.42, d, 0.0014, [], m, m), 0, y0, 0); b.at(Mesh.shell(w - 0.0012, 0.0012, d - 0.0012, 0.0004, [], b.gap, b.gap), 0, y0 + b.H * 0.42 - 0.0004, 0); b.at(Mesh.shell(w, b.H * 0.57, d, 0.0014, [], m, m), 0, y0 + b.H * 0.43, 0); b.feet(0.007, x: 0.42, z: 0.34)
            // L'oblò da cui si vede l'elettronica accesa.
            b.at(SCNNode(Mesh.lathe([(0.0135, -0.0004), (0.0146, 0.0003), (0.0138, 0.0008), (0.0128, 0.0003)], b.steel, sides: 72)), 0, h, -0.004); let blue = SCNNode(Mesh.lathe([(0.0001, 0.0004), (0.0130, 0.0004)].reversed(), b.glow(0x0A3D8C), sides: 72)); b.at(blue, 0, h, -0.004)
            b.at(SCNNode(Mesh.lathe([(0.0001, 0.0005), (0.0062, 0.0005)].reversed(), b.glow(0x3F9BFF), sides: 48)), 0, h, -0.004); let lens = b.s.skin(0xBFD8FF, 0.03); lens.transparency = 0.28; b.at(SCNNode(Mesh.lathe([(0.013, 0.0004), (0.011, 0.0022), (0.0065, 0.0036), (0.0001, 0.0041)], lens, sides: 72)), 0, h, -0.004)
            // I due incavi sullo spigolo davanti, ognuno con la sua sfera luminosa.
            let hollow = b.s.skin(silver ? 0x77797D : 0x0A0B0C, 0.5, metal: 0.4)
            for (x, c) in [(-0.03, UInt32(0xF4F7FF)), (0.03, 0x43E06A)] {
                var q = Mesh(); let R = 0.0125, N = 28, z = SCNVector3(0, 1, 0), f = SCNVector3(0, 0, 1), o = [CGPoint.zero, .zero, .zero, .zero]
                for i in 0..<N { let a = Double(i) / Double(N) * .pi, e = Double(i + 1) / Double(N) * .pi; let p0 = SCNVector3(x, h + 0.0002, b.F + 0.0002), t0 = SCNVector3(x + cos(a) * R, h + 0.0002, b.F + 0.0002 - sin(a) * R), t1 = SCNVector3(x + cos(e) * R, h + 0.0002, b.F + 0.0002 - sin(e) * R); q.quad(p0, t0, t1, p0, z, o); let u0 = SCNVector3(x + cos(a) * R, h + 0.0002 - sin(a) * R, b.F + 0.0002), u1 = SCNVector3(x + cos(e) * R, h + 0.0002 - sin(e) * R, b.F + 0.0002); q.quad(p0, u1, u0, p0, f, o) }
                b.g.addChildNode(SCNNode(q.geometry(hollow))); let ball = SCNSphere(radius: 0.0052); ball.segmentCount = 28; ball.materials = [b.glow(c)]; b.at(SCNNode(geometry: ball), x, h - 0.0028, b.F - 0.0028); let skin = SCNSphere(radius: 0.0056); skin.segmentCount = 28; let gl = b.s.skin(0xFFFFFF, 0.03); gl.transparency = 0.25; skin.materials = [gl]; b.at(SCNNode(geometry: skin), x, h - 0.0028, b.F - 0.0028)
            }
            b.print("qutest") { k in k.text("FILTER", -0.03, -0.0035, 0.0014, b.legend); k.text("INPUT", 0.03, -0.0035, 0.0014, b.legend) }
            return b.g
        case "dm200":
            let grey: UInt32 = 0x8B8D91, b = Bench(w, h, d, foot: 0.006, face: grey), m = b.brush(grey, 0.42, metal: 0.55); b.chassis(0x77797D, front: m, thick: 0.007, r: 0.002, vents: 0); b.feet(0.009); let lit = b.steel
            b.button(-0.086, 0.001, 0.0045, lit); b.button(-0.069, 0.001, 0.0045, lit); b.knob(-0.033, 0.001, 0.0165, 0.014, 0x96989C, ring: 0xBFC1C4, fine: false); b.button(0.011, 0.001, 0.0045, lit); b.jack(0.088, 0.001, 0.0062, b.gold)
            b.print("dm200") { k in let c: UInt32 = 0x232427; k.ring(-0.086, 0.001, 0.0024, 0.0005, c); k.text("Source", -0.069, -0.0095, 0.0013, c); k.text("Filter", 0.011, -0.0095, 0.0013, c); for i in 0..<6 { k.dot(-0.0555, 0.0125 - Double(i) * 0.0047, 0.0006, c); k.dot(-0.0065, 0.0125 - Double(i) * 0.0047, 0.0006, c) }; k.text("Incoming Sample Rate", 0.047, 0.0105, 0.0012, c); for i in 0..<7 { let x = 0.027 + Double(i) * 0.0068; k.dot(x, 0.0055, 0.0006, c); k.text(["44.1", "48", "88.2", "96", "176", "192", "384"][i], x, 0.0015, 0.0009, c); k.dot(x, -0.004, 0.0006, c); k.text(["705", "768", "D64", "D128", "D256", "D512", "MQA"][i], x, -0.008, 0.0009, c) } }
            b.lamp(-0.0555, 0.0125, 0xE9F3FF, 0.0009); b.lamp(0.0474, 0.0055, 0xE9F3FF, 0.0009); b.at(.rod(0.0042, 0.024, b.rubber, 0, 0, 0), -w * 0.2, h + 0.011, -b.F + 0.008)
            return b.g
        case "d90iii":
            let c: UInt32 = silver ? 0xCDCED0 : 0x1B1C1F, b = Bench(w, h, d, foot: 0.007, face: c), m = b.s.skin(c, 0.4, metal: 0.5); b.at(Mesh.shell(w, b.H, d, 0.0055, [], m, m), 0, b.foot, 0); b.feet(0.0115, b.gold)
            // Il coperchio è diviso: alluminio a sinistra, vetro nero a destra che gira anche sul retro.
            let top = b.plane(0.050, d - 0.022, b.glass, 0.001); top.eulerAngles.x = -.pi / 2; b.at(top, w * 0.25, h + 0.0003, -0.009); for x in [-0.19, -0.33] { let l = b.plane(0.0007, d - 0.012, b.gap, 0); l.eulerAngles.x = -.pi / 2; b.at(l, w * x, h + 0.0002, -0.004) }
            b.key(-w * 0.36, -0.002, 0.0075, 0.0062, b.s.skin(c, 0.3, metal: 0.6), out: 0.0012); b.print("d90iii") { k in k.text("PANEL", -w * 0.30, -0.002, 0.0014, b.legend) }
            b.screen(-w * 0.01, 0, 0.058, 0.0205, read("usb", 580, 205) { write("USB · DSD", 130, 66, 46, 0xEAF1F8); write("44.1kHz", 130, 138, 46, 0xEAF1F8); write("-30.0", 390, 104, 104, 0xEAF1F8, .regular); write("dB", 545, 138, 40, 0xEAF1F8) }, rim: 0.003, r: 0.003, edge: false)
            b.knob(w * 0.355, 0, 0.0145, 0.011, silver ? 0xD4D5D7 : 0x242528, fine: true); return b.g
        case "ares12":
            let c: UInt32 = silver ? 0xD3D4D6 : 0x141517, b = Bench(w, h, d, foot: 0.018, face: c), m = b.brush(c, 0.38, metal: 0.5); b.chassis(c, front: m, thick: 0.008, r: 0.003, vents: 0, screws: false)
            for x in [-1.0, 1] { for z in [-1.0, 1] { b.at(SCNNode(Mesh.lathe([(0.0001, 0), (0.0052, 0), (0.0056, 0.001), (0.0105, 0.018), (0.0001, 0.018)], b.s.skin(silver ? 0xBFC0C3 : 0x222326, 0.3, metal: 0.7), sides: 40)), x * w * 0.34, 0, z * d * 0.37) } }
            let cap = b.s.skin(silver ? 0xDADBDD : 0x2A2B2E, 0.22, metal: 0.8); b.button(-w * 0.355, -0.0035, 0.0072, cap, out: 0.007); for i in 0..<7 { b.button(-w * 0.16 + Double(i) * 0.0122, -0.0035, 0.0037, cap, out: 0.006) }
            b.print("ares12") { k in let q = b.legend; k.text("STANDBY", -w * 0.355, -0.0155, 0.0013, q); for i in 0..<7 { k.text(["USB", "COAX", "OPT", "I2S", "OS", "PHASE", "MUTE"][i], -w * 0.16 + Double(i) * 0.0122, -0.0125, 0.0011, q) }; for i in 0..<6 { k.text(["44", "48", "1×", "2×", "4×", "8×"][i], -w * 0.17 + Double(i) * 0.0098, 0.0158, 0.0011, q) }; for i in 0..<6 { k.text(["USB", "COA", "OPT", "I2S", "NOS", "MUTE"][i], w * 0.13 + Double(i) * 0.0098, 0.0158, 0.0011, q) } }
            for (i, on) in [0, 3, 6].enumerated() { b.lamp(i == 2 ? w * 0.13 : -w * 0.17 + Double(on) * 0.0098, 0.0118, 0xFF5A46, 0.0008) }; return b.g
        case "wiimultra":
            let c: UInt32 = silver ? 0xC7C9CC : 0x5E6166, b = Bench(w, h, d, foot: 0.004, face: 0x0C0D0E), m = b.s.skin(c, 0.4, metal: 0.55); b.at(Mesh.shell(w - 0.012, 0.005, d - 0.012, 0.002, [], b.rubber, b.rubber), 0, 0, 0)
            b.at(Mesh.shell(w, b.H, d, 0.011, [], m, m), 0, b.foot, 0); b.on(b.plane(w - 0.009, b.H - 0.013, b.s.skin(0x0B0C0D, 0.16), 0.007), 0, -0.0025, 0.0002)
            b.screen(-w * 0.16, -0.0025, 0.074, 0.0445, playing(), rim: 0.0012, edge: false); b.knob(w * 0.265, -0.0025, 0.0205, 0.012, 0x17181A, ring: 0x8D9095, mark: 0x17181A, fine: false)
            let p = b.plane(0.007, 0.007, screen("suona", 96, 96) { c in UIColor(hex: 0x17181A).setFill(); c.fill(CGRect(x: 0, y: 0, width: 96, height: 96)); UIColor(hex: 0x31D6C4).setStroke(); c.setLineWidth(7); c.setLineJoin(.round); c.move(to: CGPoint(x: 30, y: 18)); c.addLine(to: CGPoint(x: 74, y: 48)); c.addLine(to: CGPoint(x: 30, y: 78)); c.closePath(); c.strokePath() }, 0); b.on(p, w * 0.265, -0.0025, 0.0128)
            b.on(b.plane(0.005, 0.005, b.gap, 0.0025), w * 0.425, -0.022, 0.0004); return b.g
        case "dmpa6":
            let c: UInt32 = 0x4B4D52, b = Bench(w, h, d, foot: 0.007, face: c), m = b.s.skin(c, 0.42, metal: 0.5); b.at(Mesh.shell(w - 0.010, b.H, d - 0.008, 0.002, [], m, m), 0, b.foot, -0.004); b.at(Mesh.shell(w, b.H, 0.012, 0.0025, [], m, m), 0, b.foot, b.F - 0.006); b.feet(0.013)
            // I fianchi sono alette che buttano fuori il calore.
            let fins = SCNNode(), n = 12; for x in [-1.0, 1] { for i in 0..<n { fins.addChildNode(.box(0.0055, 0.0032, d - 0.014, 0.0008, m, x * (w / 2 - 0.0028), b.foot + 0.006 + Double(i) * (b.H - 0.012) / Double(n - 1), -0.0075)) } }; g(b, fins)
            b.on(b.plane(w * 0.56, b.H - 0.004, b.glass, 0.001), w * 0.045, 0, 0.0003); b.on(b.plane(0.132, 0.0735, menu(), 0.001), w * 0.045, 0, 0.0007); b.knob(w * 0.415, 0, 0.0175, 0.015, 0x2A2C30, ring: 0xC9A96A, fine: true)
            b.on(.box(0.014, 0.0075, 0.0008, 0.0003, b.s.skin(0xC9BFA6, 0.25, metal: 0.8), 0, 0, 0), -w * 0.42, 0.002, 0.0003); return b.g
        case "cxn100":
            let c: UInt32 = 0x8E9094, b = Bench(w, h, d, foot: 0.010, face: c), m = b.brush(c, 0.4, metal: 0.55); b.chassis(0x707276, front: m, thick: 0.012, r: 0.005, wide: 0.975, vents: 1); b.feet(0.017)
            b.at(Mesh.shell(w * 0.93, 0.004, d * 0.93, 0.001, [], b.gap, b.gap), 0, b.foot - 0.003, 0); b.on(b.plane(0.122, b.H - 0.004, b.glass, 0.001), 0.030, 0, 0.0003); b.on(b.plane(0.086, 0.052, playing(), 0.0008), 0.030, 0, 0.0007)
            b.print("cxn100") { k in for x in [-0.024, 0.084] { for i in 0..<4 { k.dot(x, 0.021 - Double(i) * 0.014, 0.0011, 0xDADBDD) } } }; b.knob(w * 0.405, 0, 0.0265, 0.017, 0x9A9CA0, ring: 0xE9EAEC, fine: false); b.button(-w * 0.41, -0.018, 0.0045, b.steel); b.lamp(-w * 0.41, -0.027, 0xFFFFFF, 0.0008); return b.g
        case "cd6007":
            let c: UInt32 = silver ? 0xCFC8BC : 0x18191B, b = Bench(w, h, d, foot: 0.014, face: c), m = b.brush(c, 0.4, metal: 0.45), side = b.s.skin(c, 0.45, metal: 0.4); b.chassis(silver ? 0xBDB6AA : 0x151618, front: side, thick: 0.014, r: 0.013, wide: 0.985, vents: 2); b.feet(0.026, b.s.skin(silver ? 0xD8D2C6 : 0x9B9DA1, 0.25, metal: 0.8), x: 0.40, z: 0.37)
            // Il pannello centrale sporge, i due fianchi restano indietro e girano tondi.
            b.at(Mesh.shell(w * 0.735, b.H, 0.010, 0.002, [], m, m), 0, b.foot, b.F + 0.001); let was = b.g.childNodes.count
            b.screen(0, 0.0205, 0.142, 0.013, nil, rim: 0.0012); b.key(0, 0.0205, 0.137, 0.0115, b.s.skin(silver ? 0xC6BFB3 : 0x26282B, 0.3, metal: 0.5), out: 0.0018); b.screen(0, -0.0125, 0.128, 0.030, read("cd", 1280, 300) { write("1", 210, 150, 120, 0x9FE3FF, .regular); write("03:42", 720, 150, 150, 0x9FE3FF, .regular) }, rim: 0.0035)
            let t = b.steel; for x in [-1.0, 1] { for i in 0..<3 { b.button(x * 0.093, 0.0225 - Double(i) * 0.0155, 0.0041, t); b.button(x * 0.110, 0.0225 - Double(i) * 0.0155, 0.0041, t) } }; b.button(-w * 0.33, -0.012, 0.0072, t); b.jack(w * 0.295, -0.0265, 0.0062, b.gold); b.button(w * 0.33, -0.0265, 0.0052, t, out: 0.009); b.screen(-w * 0.27, -0.0265, 0.013, 0.0055, nil, rim: 0.0008)
            for n in b.g.childNodes.dropFirst(was) { n.position.z += 0.006 }; b.lamp(-w * 0.33, 0.004, 0x5AA8FF, 0.0012); b.g.childNodes.suffix(2).forEach { $0.position.z += 0.006 }; return b.g
        case "alvaduo":
            let c: UInt32 = 0x7C7E83, b = Bench(w, h, d, foot: 0.006, face: c), m = b.brush(c, 0.42, metal: 0.5); b.chassis(0x5E6064, front: m, thick: 0.009, r: 0.003, wide: 0.98, vents: 1); b.feet(0.0085)
            b.button(-w * 0.41, 0, 0.0052, b.steel); b.lamp(-w * 0.35, 0, 0xFFFFFF, 0.0009); b.screen(-w * 0.17, 0, 0.020, 0.0105, nil, rim: 0.0008); b.key(-w * 0.17, 0, 0.0180, 0.0088, b.s.skin(0x17181A, 0.35), out: 0.0020); b.jack(w * 0.20, 0, 0.0062, b.steel); b.knob(w * 0.38, 0, 0.0105, 0.013, 0x8E9094, fine: false)
            b.print("alvaduo") { k in k.text("MM", -w * 0.245, 0, 0.0022, 0xF0F1F2); k.text("MC", -w * 0.095, 0, 0.0022, 0xF0F1F2); k.text("VOLUME", w * 0.38, -0.0158, 0.0015, 0xF0F1F2) }; return b.g
        case "phonos3b":
            let c: UInt32 = silver ? 0xC9CACC : 0x17181A, b = Bench(w, h, d, foot: 0.004, face: c), m = b.brush(c, 0.4, metal: 0.5); b.chassis(c, front: m, thick: 0.006, r: 0.002, vents: 0); b.feet(0.0070)
            for i in 0..<5 { let x = -w * 0.34 + Double(i) * w * 0.17; b.button(x, -0.004, 0.0050, b.steel, out: 0.0035); b.lamp(x, 0.0095, i == 1 || i == 3 ? 0x5AA8FF : 0x24262A, 0.0008) }
            b.print("phonos3b") { k in for (i, t) in ["POWER", "MM/MC", "GAIN", "LOAD", "SUBSONIC"].enumerated() { k.text(t, -w * 0.34 + Double(i) * w * 0.17, -0.0155, 0.0016, silver ? 0x2A2B2E : 0xE8E9EA) } }; return b.g
        case "rc1572":
            let c: UInt32 = silver ? 0xC9CACC : 0x1A1B1E, b = Bench(w, h, d, foot: 0.011, face: c), m = b.brush(c, 0.38, metal: 0.55); b.chassis(0x151618, front: m, thick: 0.010, r: 0.004, vents: 2); b.feet(0.020)
            for x in [-1.0, 1] { b.at(Mesh.shell(0.006, b.H, 0.012, 0.002, [], b.steel, b.steel), x * (w / 2 - 0.030), b.foot, b.F + 0.002) }
            b.screen(-0.018, 0.012, 0.118, 0.030, read("rc", 1180, 300) { write("CD", 300, 150, 130, 0xBFE3FF, .medium); write("VOL 42", 820, 150, 130, 0xBFE3FF, .regular) }, rim: 0.002); b.knob(w * 0.315, 0, 0.0300, 0.022, silver ? 0xD6D7D9 : 0x2A2C30, ring: 0xD6D7D9); b.button(-w * 0.385, 0, 0.0090, b.steel); b.lamp(-w * 0.385, 0.0175, 0x5AA8FF, 0.0012); b.jack(-w * 0.385, -0.026, 0.0052, b.gold)
            for r in 0..<2 { for i in 0..<6 { b.button(-0.078 + Double(i) * 0.024, -0.0150 - Double(r) * 0.0140, 0.0040, b.steel) } }; return b.g
        // Questi due sono modellati a parte, pezzo per pezzo, come gli arredi.
        case "ls8", "a100": return Cotta.piece("sc_u_" + u.id) ?? SCNNode()
        default:
            let b = Bench(w, h, d, foot: 0.004, face: 0x141517), m = b.s.skin(0x17181A, 0.62, metal: 0.2); b.at(Mesh.shell(w, b.H - 0.004, d - 0.006, 0.002, [], m, m), 0, b.foot + 0.004, -0.003); b.at(Mesh.shell(w * 0.965, b.H - 0.008, 0.006, 0.001, [], b.glass, b.glass), 0, b.foot + 0.002, b.F - 0.003)
            // Il coperchio fa da visiera, e sotto due pattini lunghi quanto l'apparecchio.
            b.at(Mesh.shell(w, 0.0035, d, 0.0012, [], m, m), 0, h - 0.0035, 0); for x in [-1.0, 1] { b.at(Mesh.shell(0.016, 0.009, d - 0.008, 0.003, [], b.rubber, b.rubber), x * (w / 2 - 0.022), 0, 0) }
            b.button(-w * 0.37, -0.001, 0.0056, b.s.skin(0x24262A, 0.3, metal: 0.6), out: 0.0035); b.lamp(w * 0.02, -0.006, 0xFF3B30, 0.0012); return b.g
        }
    }
    private static func g(_ b: Bench, _ n: SCNNode) { b.g.addChildNode(n.flattenedClone()) }
    /// Uno schermo con scritte sue.
    private static func read(_ k: String, _ w: Double, _ h: Double, _ f: @escaping () -> Void) -> SCNMaterial { screen("vero " + k, w, h) { _ in f() } }
    /// Menu di un lettore con lo schermo grande: icone a colori, disegnate qui.
    private static func menu() -> SCNMaterial {
        screen("menu", 1056, 588) { c in
            for (i, h) in [UInt32(0xFF6A4A), 0x3ED598, 0xFFC542, 0xF4F5F7, 0x5AA8FF, 0x9A7BFF].enumerated() { let x = 78 + Double(i) * 156; UIColor(hex: h).setFill(); c.addPath(CGPath(roundedRect: CGRect(x: x, y: 230, width: 120, height: 120), cornerWidth: 30, cornerHeight: 30, transform: nil)); c.fillPath(); UIColor(hex: 0x07090C).withAlphaComponent(0.75).setFill(); c.fillEllipse(in: CGRect(x: x + 38, y: 268, width: 44, height: 44)); UIColor(white: 1, alpha: 0.5).setFill(); c.fill(CGRect(x: x + 25, y: 374, width: 70, height: 9)) }
            write("20:42", 80, 84, 44, 0xF4F5F7); UIColor(hex: 0x23272E).setFill(); c.addPath(CGPath(roundedRect: CGRect(x: 78, y: 468, width: 900, height: 64), cornerWidth: 32, cornerHeight: 32, transform: nil)); c.fillPath(); UIColor(hex: 0x5AA8FF).setFill(); c.addPath(CGPath(roundedRect: CGRect(x: 78, y: 468, width: 380, height: 64), cornerWidth: 32, cornerHeight: 32, transform: nil)); c.fillPath()
        }
    }
}
