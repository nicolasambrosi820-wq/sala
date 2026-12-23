import SceneKit
import SwiftUI

/// Come guardare il suono nella stanza.
enum SightMode: String, CaseIterable, Identifiable {
    case colpo, nota, alti, rimbalzi
    var id: String { rawValue }
    var name: String { switch self { case .colpo: "Onda"; case .nota: "Bassi"; case .alti: "Voci e alti"; case .rimbalzi: "Rimbalzi" } }
    var info: String {
        switch self {
        case .colpo: "Un colpo parte dalle due casse, arriva a te e rimbalza sui muri. Rosso dove l'aria è spinta, blu dove è tirata. Rallentato circa 130 volte."
        case .nota: "Una nota tenuta. Dove il telo si muove molto quella nota rimbomba, dove resta fermo sparisce: spostati lì e te ne accorgi."
        case .alti: "I medi escono larghi, gli alti si stringono in un fascio. Se il fascio non ti prende, gira le casse verso di te. Forma tipica per queste misure, non quella esatta del tuo modello."
        case .rimbalzi: "Il blu arriva diretto. Gli altri toccano un muro prima di te: più sono rossi, più disturbano. È dove mettere un pannello, una libreria o un tappeto."
        }
    }
}
struct Sight { var mode: SightMode; var stamp: Int; var tone: Double; var pulse: Pulse?; var tones: Tones?; var echoes: [Echo] }

enum Sight3D {
    /// Da blu a rosso passando per il trasparente: dove l'aria è ferma si vede la stanza.
    private static let ramp: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 4), format: f).image { x in
            for i in 0..<256 { let v = Double(i) / 127.5 - 1, a: Double = 0.1 + 0.82 * pow(abs(v), 0.7), hex: UInt32 = v < 0 ? 0x1E6FE0 : 0xF0432F; UIColor(hex: hex, CGFloat(a)).setFill(); x.fill(CGRect(x: Double(i), y: 0, width: 1, height: 4)) }
        }
    }()
    private static func film() -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = ramp; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }

    /// Telo che ondeggia all'altezza delle orecchie.
    private final class Sheet {
        let s: Slice, k = 2, mat = film(), W: Int, H: Int; private var pick: [(Int32, Int32, Int32, Int32, Float, Float)] = [], spot: [SIMD2<Float>] = []; let element: SCNGeometryElement
        init(_ s: Slice) {
            self.s = s; W = (s.nx - 1) * k + 1; H = (s.ny - 1) * k + 1; var id = [Int32](repeating: -1, count: W * H)
            for j in 0..<H { for i in 0..<W {
                let a = min(s.nx - 2, i / k), b = min(s.ny - 2, j / k), u = Float(i - a * k) / Float(k), v = Float(j - b * k) / Float(k), q = [s.map[b * s.nx + a], s.map[b * s.nx + a + 1], s.map[(b + 1) * s.nx + a], s.map[(b + 1) * s.nx + a + 1]]
                guard let any = q.first(where: { $0 >= 0 }), q.filter({ $0 >= 0 }).count >= 3 else { continue }; let z = q.map { $0 >= 0 ? $0 : any }
                id[j * W + i] = Int32(pick.count); pick.append((z[0], z[1], z[2], z[3], u, v)); spot.append(SIMD2(Float(s.x0 + (Double(i) / Double(k) + 0.5) * s.sx), Float(s.y0 + (Double(j) / Double(k) + 0.5) * s.sy)))
            } }
            var idx: [Int32] = []; for j in 0..<(H - 1) { for i in 0..<(W - 1) { let a = id[j * W + i], b = id[j * W + i + 1], c = id[(j + 1) * W + i], d = id[(j + 1) * W + i + 1]; if a >= 0, b >= 0, c >= 0, d >= 0 { idx += [a, c, b, b, c, d] } } }
            element = SCNGeometryElement(indices: idx, primitiveType: .triangles)
        }
        /// `value` dà la pressione di una cella, da -1 a 1.
        func geometry(_ lift: Float, _ value: (Int) -> Float) -> SCNGeometry {
            var c = [Float](repeating: 0, count: s.count); for i in 0..<s.count { c[i] = max(-1, min(1, value(i))) }
            var p: [SCNVector3] = [], uv: [CGPoint] = []; p.reserveCapacity(pick.count); uv.reserveCapacity(pick.count); let y = Float(s.z)
            for (n, q) in pick.enumerated() { let c0: Float = c[Int(q.0)], c1: Float = c[Int(q.1)], c2: Float = c[Int(q.2)], c3: Float = c[Int(q.3)], top: Float = c0 + (c1 - c0) * q.4, low: Float = c2 + (c3 - c2) * q.4, v: Float = top + (low - top) * q.5; p.append(SCNVector3(spot[n].x, y + v * lift, spot[n].y)); uv.append(CGPoint(x: Double(v) * 0.496 + 0.5, y: 0.5)) }
            let g = SCNGeometry(sources: [SCNGeometrySource(vertices: p), SCNGeometrySource(textureCoordinates: uv)], elements: [element]); g.materials = [mat]; return g
        }
    }
    static func wave(_ w: Pulse) -> SCNNode {
        let n = SCNNode(), sh = Sheet(w.slice), all = w.peak.max() ?? 1, c = w.slice.count, long = 6.0; var last = -1
        // Il volume segue l'onda che si spegne: i rimbalzi restano visibili anche alla fine.
        n.runAction(.repeatForever(.customAction(duration: long) { node, t in
            let f = min(w.frames - 1, Int(Double(t) / long * Double(w.frames))); guard f != last else { return }; last = f
            let gain: Float = 1 / max(w.peak[f] * 0.55, all * 0.012), o = f * c; node.geometry = sh.geometry(0.22) { w.data[o + $0] * gain }
        }))
        n.renderingOrder = 30; n.castsShadow = false; return n
    }
    static func tone(_ w: Tones, _ hz: Double) -> SCNNode {
        let n = SCNNode(), sh = Sheet(w.slice), k = Sim.freqs.indices.min { abs(log(Sim.freqs[$0] / hz)) < abs(log(Sim.freqs[$1] / hz)) } ?? 0, c = w.slice.count, long = 1.8; var last = -1
        let re = (0..<c).map { w.re[$0 * Sim.nf + k] }, im = (0..<c).map { w.im[$0 * Sim.nf + k] }, mags = zip(re, im).map { hypot($0, $1) }.sorted(), top = max(1e-6, mags[min(c - 1, c * 95 / 100)])
        n.runAction(.repeatForever(.customAction(duration: long) { node, t in
            let f = Int(Double(t) / long * 54); guard f != last else { return }; last = f; let a = Double(f) / 54 * 2 * .pi, cs = Float(cos(a)) / top, sn = Float(sin(a)) / top
            node.geometry = sh.geometry(0.32) { re[$0] * cs - im[$0] * sn }
        }))
        n.renderingOrder = 30; n.castsShadow = false; return n
    }
    /// Quanto esce in una direzione rispetto a davanti: cono o cupola che si restringe salendo, più la cassa che scherma dietro.
    static func spread(_ hz: Double, _ off: Double, _ cone: Double) -> Double {
        let a = hz < 2500 ? cone : 0.0127, x = 2 * Double.pi * hz / 343 * a * abs(sin(off)); var d = 1.0
        if x > 0.01 { var s = 0.0; for i in 0..<48 { let t = (Double(i) + 0.5) / 48 * .pi; s += cos(t - x * sin(t)) }; d = abs(2 * s / 48 / x) }
        let back = max(0, min(1, log2(hz / 200) / 2)); return d * (1 - back + back * (0.5 + 0.5 * cos(off)))
    }
    /// Gusci che escono dalle casse e si allargano: il colore dice quanto suono va da quella parte.
    static func beams(_ p: Project, _ hz: Double) -> SCNNode {
        let all = SCNNode(), cone = min(0.1, (p.speaker.cones.map(\.mm).max() ?? 165) / 2000 * 0.8), U = 40, V = 18
        for n in p.speakers.indices {
            let s = p.speakers[n], dx: Double = p.ear.x - s.x, dy: Double = p.ear.y - s.y, tall: Double = p.speaker.h / 1000, y: Double = p.base(.speaker(n)) + tall * (hz < 2500 ? 0.5 : 0.82), far: Double = min(2.6, max(1.2, hypot(dx, dy)))
            var toward: Double = atan2(dx, dy); if let f = p.support(.speaker(n)) { toward = -Double(f.turns) * Double.pi / 2 }
            var pts: [SCNVector3] = [], uv: [CGPoint] = [], idx: [Int32] = []
            for j in 0...V { let e = (Double(j) / Double(V) - 0.5) * .pi; for i in 0...U { let a = Double(i) / Double(U) * 2 * .pi - .pi, x = cos(e) * sin(a), z = cos(e) * cos(a), off = acos(max(-1, min(1, z))), d = spread(hz, off, cone); pts.append(SCNVector3(x, sin(e), z)); uv.append(CGPoint(x: 0.5 + 0.49 * max(0, min(1, 1 + 20 * log10(max(1e-4, d)) / 18)), y: 0.5)) } }
            for j in 0..<Int32(V) { for i in 0..<Int32(U) { let a = j * Int32(U + 1) + i, b = a + 1, c = a + Int32(U + 1), d = c + 1; idx += [a, c, b, b, c, d] } }
            let g = SCNGeometry(sources: [SCNGeometrySource(vertices: pts), SCNGeometrySource(textureCoordinates: uv)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)]); g.materials = [film()]
            for k in 0..<4 {
                let m = SCNNode(g, s.x, y, s.y); m.eulerAngles.y = Float(toward); m.castsShadow = false; m.renderingOrder = 30; let shift = Double(k) / 4, long = 3.2
                m.runAction(.repeatForever(.customAction(duration: long) { node, t in let q = (Double(t) / long + shift).truncatingRemainder(dividingBy: 1), r = Float(0.08 + (far - 0.08) * q); node.scale = SCNVector3(r, r, r); node.opacity = CGFloat(min(1, q * 8) * pow(1 - q, 1.3) * 0.7) })); all.addChildNode(m)
            }
        }
        return all
    }
    static func rays(_ e: [Echo], _ p: Project) -> SCNNode {
        let all = SCNNode(), ear = SIMD3<Double>(p.ear.x, p.earZ, p.ear.y); func up(_ v: SIMD3<Double>) -> SIMD3<Double> { SIMD3(v.x, v.z, v.y) }
        func line(_ path: [SIMD3<Double>], _ hex: UInt32, _ a: Double, _ r: Double) {
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); m.transparency = CGFloat(a); for (u, v) in zip(path, path.dropFirst()) { let n = SCNNode(Mesh.tube([u, v], r, m, sides: 8)); n.castsShadow = false; all.addChildNode(n) }
            // Una pallina corre lungo il percorso: chi fa più strada arriva dopo.
            let ball = SCNMaterial(); ball.lightingModel = .constant; ball.diffuse.contents = UIColor(hex: hex); let o = SCNNode(Mesh.lathe([(0.0001, 0.035), (0.025, 0.025), (0.035, 0), (0.025, -0.025), (0.0001, -0.035)], ball, sides: 16)); o.castsShadow = false
            let legs = zip(path, path.dropFirst()).map { a, b -> Double in let d = b - a; return (d * d).sum().squareRoot() }, total = legs.reduce(0, +), speed = 1.7, wait = 6.0
            o.runAction(.repeatForever(.customAction(duration: wait) { node, t in var q = Double(t) * speed; node.isHidden = q > total; for (i, l) in legs.enumerated() { if q <= l { let v = path[i] + (path[i + 1] - path[i]) * (q / max(1e-6, l)); node.position = SCNVector3(v.x, v.y, v.z); return }; q -= l } })); all.addChildNode(o)
        }
        for n in p.speakers.indices { line([SIMD3(p.speakers[n].x, p.base(.speaker(n)) + p.speaker.h / 1000 * 0.8, p.speakers[n].y), ear], 0x0A84FF, 0.9, 0.009) }
        for q in e.prefix(10) { let hex: UInt32 = q.db > -8 ? 0xF0432F : q.db > -13 ? 0xF59A23 : 0x9AA3AD; line([up(q.from), up(q.hit), ear], hex, q.db > -13 ? 0.75 : 0.4, 0.006) }
        return all
    }
}

struct SoundPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var st = store; let m = store.sightMode, p = store.project
        Page(title: "Vedi il suono") {
            Section {
                Picker("Vista", selection: $st.sightMode) { ForEach(SightMode.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                if m == .nota { SliderRow(label: "Nota", text: "\(num(store.tone, 0)) Hz", value: $st.tone, range: 20...200, step: 1); worst }
                if m == .alti { slider }
                if store.sightBusy { HStack(spacing: 10) { ProgressView(); Text("Calcolo l'onda") } }
            } footer: { Text(m.info) }
            if m == .rimbalzi { Section { ForEach(Array((store.sight?.echoes ?? []).prefix(8))) { e in echo(e) } } header: { Text("Dal più forte") } footer: { Text("Il numero dice quanto è più debole del suono diretto e dopo quanto arriva. Sotto i -10 dB si può lasciare stare.") } }
            if m == .alti || m == .colpo { Section { LabeledContent("Confine tra bassi e alti", value: "\(num(Wave.schroeder(p.room), 0)) Hz") } footer: { Text("Sotto comandano le onde: contano posizione, sub e trappole. Sopra comandano i rimbalzi: contano pannelli, tappeti, tende e come sono girate le casse.") } }
        }
        .onAppear { store.see(true) }.onDisappear { store.see(false) }
        .onChange(of: store.sightMode) { _, _ in store.see(true) }
    }
    @ViewBuilder private var worst: some View {
        if let c = store.curve { let s = Sound(c.sum); HStack(spacing: 10) { if let q = s.peak { Button("Rimbombo, \(num(q.f, 0)) Hz") { store.tone = q.f.rounded() } }; if let q = s.dip { Button("Buco, \(num(q.f, 0)) Hz") { store.tone = q.f.rounded() } } }.buttonStyle(.bordered).font(.subheadline) }
    }
    private var slider: some View {
        let f = store.high, name: String = f < 500 ? "voce maschile" : f < 1200 ? "voce, chitarra" : f < 3500 ? "presenza, violini" : f < 8000 ? "piatti, S della voce" : "aria, brillantezza"
        return VStack(alignment: .leading, spacing: 8) {
            HStack { Text(name.prefix(1).uppercased() + name.dropFirst()); Spacer(); Text("\(num(f, 0)) Hz").monospacedDigit().fontWeight(.medium).foregroundStyle(Color.blue) }
            Slider(value: Binding(get: { log2(store.high / 200) }, set: { v in let q = 200 * pow(2, (v * 6).rounded() / 6), r = q < 1000 ? (q / 10).rounded() * 10 : (q / 100).rounded() * 100; if r != store.high { store.high = r } }), in: 0...6.3) { Text("Frequenza") }
        }.padding(.vertical, 2)
    }
    private func echo(_ e: Echo) -> some View {
        let c: Color = e.db > -8 ? .red : e.db > -13 ? .orange : .secondary, side: String = e.speaker == 0 ? "cassa sinistra" : "cassa destra"
        return HStack { VStack(alignment: .leading, spacing: 2) { Text(e.place); Text(side + ", dopo " + num(e.ms) + " ms").font(.subheadline).foregroundStyle(Color.secondary) }; Spacer(); Text(num(e.db, 0) + " dB").monospacedDigit().fontWeight(.semibold).foregroundStyle(c) }
    }
}
struct ExamPage: View {
    @Environment(Store.self) private var store
    @State private var decay: [(hz: Double, s: Double)] = []
    @State private var busy = true
    var body: some View {
        let list = Exam.items(store.project, store.solution, decay), good = list.filter(\.ok).count
        Page(title: "Esame d'ascolto") {
            Section { HStack(alignment: .firstTextBaseline) { Text("\(good) su \(list.count)").font(.largeTitle.weight(.bold)).monospacedDigit(); Text("a posto").foregroundStyle(Color.secondary); Spacer(); if busy { ProgressView() } } }
            Section { ForEach(list.sorted { !$0.ok && $1.ok }) { i in row(i) } } footer: { Text("Tutto calcolato dal disegno: più è preciso, più vale. Gli intervalli sono quelli usati di solito per l'ascolto in casa.") }
            Section { NavigationLink { SoundPage() } label: { Label("Vedi il suono in 3D", systemImage: "dot.radiowaves.left.and.right") }; NavigationLink { PadsPage() } label: { Label("Pannelli acustici", systemImage: "square.grid.2x2") } }
        }
        .onAppear { let p = store.project; busy = true; DispatchQueue.global(qos: .userInitiated).async { let d = Wave.decay(p); DispatchQueue.main.async { decay = d; busy = false } } }
    }
    private func row(_ i: Exam.Item) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: i.icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 34, height: 34).background(RoundedRectangle(cornerRadius: 9).fill(i.ok ? Color.green : Color.orange))
            VStack(alignment: .leading, spacing: 3) { HStack { Text(i.title).fontWeight(.semibold); Spacer(); Text(i.value).monospacedDigit().foregroundStyle(i.ok ? Color.green : Color.orange) }; Text(i.tip).font(.subheadline).foregroundStyle(Color.secondary).fixedSize(horizontal: false, vertical: true) }
        }.padding(.vertical, 3)
    }
}
