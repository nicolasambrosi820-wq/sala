import SceneKit
import SwiftUI

/// Come guardare il suono nella stanza.
enum SightMode: String, CaseIterable, Identifiable {
    case colpo, nota, alti, rimbalzi
    var id: String { rawValue }
    var name: String { switch self { case .colpo: L("Onda"); case .nota: L("Bassi"); case .alti: L("Voci"); case .rimbalzi: L("Rimbalzi") } }
    var info: String {
        switch self {
        case .colpo: L("Un colpo parte dalle casse, ti raggiunge e poi torna indietro dai muri. Tutto quello che vedi dopo il primo passaggio è la stanza che suona insieme alla musica. Per sapere cosa fare guarda Bassi e Rimbalzi.")
        case .nota: L("Quanto è forte quella nota in ogni punto, all'altezza delle orecchie. Dove è rosso rimbomba, dove è blu sparisce.")
        case .alti: L("Più sali, più il suono si stringe davanti alla cassa. Forma tipica per queste misure, non quella esatta del tuo modello.")
        case .rimbalzi: L("La linea spessa arriva diretta a te. Le altre toccano qualcosa prima: più sono rosse, più sporcano voci e strumenti. In verde quelle che hai già calmato.")
        }
    }
}
struct Sight { var mode: SightMode; var stamp: Int; var tone: Double; var pulse: Pulse?; var tones: Tones?; var echoes: [Echo] }

enum Sight3D {
    /// Come acqua: quasi trasparente dove l'aria è ferma, blu nelle onde, chiara sulle creste. In verticale la luce: i fianchi verso la lampada brillano, gli altri scuriscono.
    private static let ramp: UIImage = {
        let W = 256, H = 32; var px = [UInt8](repeating: 0, count: W * H * 4); let blue = SIMD3<Double>(0.1, 0.46, 0.96), deep = SIMD3<Double>(0.07, 0.24, 0.62), white = SIMD3<Double>(1, 1, 1)
        for j in 0..<H { let lit = (Double(j) + 0.5) / Double(H) * 2 - 1; for i in 0..<W {
            let v = Double(i) / 127.5 - 1, m: Double = abs(v), lift: Double = 0.5 * pow(m, 1.6), body: SIMD3<Double> = v > 0 ? blue + (white - blue) * lift : blue + (deep - blue) * m, c: SIMD3<Double> = lit > 0 ? body + (white - body) * (0.6 * lit) : body * (1 + 0.4 * lit), thick: Double = 0.05 + 0.82 * pow(m, 0.75) + 0.22 * abs(lit), a: Double = min(0.94, thick), o = (j * W + i) * 4
            for (k, q) in [c.x, c.y, c.z].enumerated() { px[o + k] = UInt8(max(0, min(255, q * 255))) }; px[o + 3] = UInt8(a * 255)
        } }
        return Surf.bitmap(px, W, H).map { UIImage(cgImage: $0) } ?? UIImage()
    }()
    // La seconda UV di Mesh.floor coincide con i limiti interni, anche nelle piante concave.
    static func map(_ m: NoteMap, _ to: Pt?, _ project: Project) -> SCNNode {
        let n = SCNNode(), mat = film()
        guard let image = m.image(project.room) else { return n }
        mat.diffuse.contents = image
        mat.diffuse.mappingChannel = 1
        mat.diffuse.wrapS = .clamp
        mat.diffuse.wrapT = .clamp
        let g = SCNNode(geometry:Mesh.floor(project.room.poly, y:m.slice.z, mat, scale:1))
        g.renderingOrder = 30; g.castsShadow = false; n.addChildNode(g)
        // Il centro è un campione esatto, anche se il minimo è più stretto di un pixel.
        if let db = m.at(project.ear), db.isFinite {
            let pin = SCNMaterial()
            pin.lightingModel = .constant
            let state = NoteMap.state(db)
            pin.diffuse.contents = state == .good ? UIColor.white : state == .gone ? UIColor.systemBlue : UIColor.systemRed
            let dot = SCNNode(Mesh.lathe([(0.068,0),(0.001,0)],pin),project.ear.x,m.slice.z + 0.005,project.ear.y)
            dot.castsShadow = false; dot.renderingOrder = 39; n.addChildNode(dot)
        }
        // Dove spostarsi: un cerchio bianco che pulsa.
        if let to { let k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = UIColor(hex: 0xFFFFFF); k.isDoubleSided = true; k.writesToDepthBuffer = false; let q = SCNNode(Mesh.lathe([(0.17, 0), (0.12, 0)], k), to.x, m.slice.z + 0.1, to.y); q.renderingOrder = 40; q.castsShadow = false; q.runAction(.repeatForever(.customAction(duration: 1.4) { node, t in let s = Float(1 + 0.18 * sin(Double(t) / 1.4 * 2 * .pi)); node.scale = SCNVector3(s, 1, s) })); n.addChildNode(q) }
        return n
    }
    private static func film() -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = ramp; m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }

    /// Telo che ondeggia all'altezza delle orecchie.
    private final class Sheet {
        let s: Slice, k = 2, mat = film(), W: Int, H: Int; private var pick: [(Int32, Int32, Int32, Int32, Float, Float)] = [], spot: [SIMD2<Float>] = [], near: [SIMD4<Int32>] = []; let element: SCNGeometryElement
        private var maskUV: SCNGeometrySource?
        init(_ s: Slice, room:Room?) {
            self.s = s; W = (s.nx - 1) * k + 1; H = (s.ny - 1) * k + 1; var id = [Int32](repeating: -1, count: W * H)
            for j in 0..<H { for i in 0..<W {
                let a = min(s.nx - 2, i / k), b = min(s.ny - 2, j / k), u = Float(i - a * k) / Float(k), v = Float(j - b * k) / Float(k), q = [s.map[b * s.nx + a], s.map[b * s.nx + a + 1], s.map[(b + 1) * s.nx + a], s.map[(b + 1) * s.nx + a + 1]]
                guard let any = q.first(where: { $0 >= 0 }), q.filter({ $0 >= 0 }).count >= 3 else { continue }; let z = q.map { $0 >= 0 ? $0 : any }
                id[j * W + i] = Int32(pick.count); pick.append((z[0], z[1], z[2], z[3], u, v)); spot.append(SIMD2(Float(s.x0 + (Double(i) / Double(k) + 0.5) * s.sx), Float(s.y0 + (Double(j) / Double(k) + 0.5) * s.sy)))
            } }
            var idx: [Int32] = []; for j in 0..<(H - 1) { for i in 0..<(W - 1) { let a = id[j * W + i], b = id[j * W + i + 1], c = id[(j + 1) * W + i], d = id[(j + 1) * W + i + 1]; if a >= 0, b >= 0, c >= 0, d >= 0 { idx += [a, c, b, b, c, d] } } }
            element = SCNGeometryElement(indices: idx, primitiveType: .triangles)
            if let room {
                // Una sola maschera per tutta l'animazione. Il canale 0 resta libero per luce e pressione.
                let dx = max(0.001,s.sx * Double(s.nx)), dy = max(0.001,s.sy * Double(s.ny))
                func uv(_ x:Double,_ y:Double) -> CGPoint { CGPoint(x:(x-s.x0)/dx,y:(y-s.y0)/dy) }
                maskUV = SCNGeometrySource(textureCoordinates:spot.map { uv(Double($0.x),Double($0.y)) })
                let format = UIGraphicsImageRendererFormat.plain()
                format.scale = 1; format.opaque = false
                mat.transparent.mappingChannel = 1
                mat.transparencyMode = .aOne
                mat.transparency = 0.56
                mat.transparent.contents = UIGraphicsImageRenderer(size:CGSize(width:1024,height:1024),format:format).image { _ in
                    let path = UIBezierPath()
                    for (i,p) in room.poly.enumerated() {
                        let v = uv(p.x,p.y), q = CGPoint(x:v.x*1024,y:v.y*1024)
                        if i == 0 { path.move(to:q) } else { path.addLine(to:q) }
                    }
                    path.close(); UIColor.white.setFill(); path.fill()
                }
            }
            // I quattro vicini di ogni cella danno la pendenza, e quindi la luce. Contro un muro il vicino è la cella stessa.
            near = [SIMD4<Int32>](repeating: SIMD4(0, 0, 0, 0), count: s.count)
            for b in 0..<s.ny { for a in 0..<s.nx { let m = s.map[b * s.nx + a]; guard m >= 0 else { continue }; func at(_ x: Int, _ y: Int) -> Int32 { guard x >= 0, y >= 0, x < s.nx, y < s.ny else { return m }; let q = s.map[y * s.nx + x]; return q >= 0 ? q : m }; near[Int(m)] = SIMD4(at(a - 1, b), at(a + 1, b), at(a, b - 1), at(a, b + 1)) } }
        }
        /// `value` dà la pressione di una cella, da -1 a 1.
        func geometry(_ lift: Float, _ value: (Int) -> Float) -> SCNGeometry {
            var c = [Float](repeating: 0, count: s.count), l = c; for i in 0..<s.count { c[i] = max(-1, min(1, value(i))) }; for i in 0..<s.count { let q = near[i]; l[i] = (c[Int(q.y)] - c[Int(q.x)]) * 0.8 + (c[Int(q.w)] - c[Int(q.z)]) * 0.6 }
            var p: [SCNVector3] = [], uv: [CGPoint] = []; p.reserveCapacity(pick.count); uv.reserveCapacity(pick.count); let y = Float(s.z)
            for (n, q) in pick.enumerated() { let c0: Float = c[Int(q.0)], c1: Float = c[Int(q.1)], c2: Float = c[Int(q.2)], c3: Float = c[Int(q.3)], top: Float = c0 + (c1 - c0) * q.4, low: Float = c2 + (c3 - c2) * q.4, v: Float = top + (low - top) * q.5; p.append(SCNVector3(spot[n].x, y + v * lift, spot[n].y)); let l0: Float = l[Int(q.0)], l1: Float = l[Int(q.1)], l2: Float = l[Int(q.2)], l3: Float = l[Int(q.3)], lt: Float = l0 + (l1 - l0) * q.4, lb: Float = l2 + (l3 - l2) * q.4, lit: Float = max(-1, min(1, (lt + (lb - lt) * q.5) * 0.7)); uv.append(CGPoint(x: Double(v) * 0.496 + 0.5, y: Double(lit) * 0.47 + 0.5)) }
            let g = SCNGeometry(sources: [SCNGeometrySource(vertices: p), SCNGeometrySource(textureCoordinates: uv)] + [maskUV].compactMap { $0 }, elements: [element]); g.materials = [mat]; return g
        }
    }
    static func wave(_ w: Pulse, room:Room? = nil) -> SCNNode {
        let n = SCNNode(), sh = Sheet(w.slice,room:room), all = w.peak.max() ?? 1, c = w.slice.count, long = 6.0
        // Il volume segue l'onda che si spegne: i rimbalzi restano visibili anche alla fine.
        n.runAction(.repeatForever(.customAction(duration: long) { node, t in
            // Tra un istante calcolato e il prossimo si sfuma: il movimento è continuo anche a sessanta fotogrammi.
            let x = Double(t) / long * Double(max(1, w.frames - 1)), f = min(max(0, w.frames - 2), Int(x)), g = min(w.frames - 1, f + 1), k = Float(min(1, max(0, x - Double(f)))), top = w.peak[f] + (w.peak[g] - w.peak[f]) * k
            let gain: Float = 1 / max(1e-12, max(top * 0.55, all * 0.012)), o = f * c, e = g * c; node.geometry = sh.geometry(room == nil ? 0.22 : 0.115) { let a = w.data[o + $0]; return (a + (w.data[e + $0] - a) * k) * gain }
        }))
        n.renderingOrder = 30; n.castsShadow = false; return n
    }
    /// Archi sottili che corrono via dalla cassa, su un velo appena visibile: le fasce larghe, dove due casse si incrociano, facevano solo macchie. il disegno si ripete, così il movimento non ha mai uno stacco.
    private static let bands: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 4, height: 512), format: f).image { x in
            for i in 0..<512 { let q: Double = 0.5 + 0.5 * cos(Double(i) / 128 * 2 * Double.pi), a: Double = 0.07 + 0.88 * pow(q, 14); UIColor(hex: 0x2E74F2).withAlphaComponent(CGFloat(a)).setFill(); x.fill(CGRect(x: 0, y: i, width: 4, height: 1)) }
        }
    }()
    /// Vicino alla cassa pieno, lontano sfuma. Da sinistra a destra cresce con quanto suono va da quella parte.
    private static let fade: UIImage = {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 32, height: 64), format: f).image { x in
            for i in 0..<64 { for j in 0..<32 { let v: Double = Double(i) / 63, u: Double = Double(j) / 31, a: Double = min(1, v * 10) * pow(1 - v, 0.6) * (0.1 + 0.9 * u); UIColor.white.withAlphaComponent(CGFloat(a)).setFill(); x.fill(CGRect(x: j, y: i, width: 1, height: 1)) } }
        }
    }()
    /// Un ventaglio per cassa, all'altezza da cui esce il suono: è lungo dove ne va tanto e si ferma ai muri.
    static func beams(_ p: Project, _ hz: Double) -> SCNNode {
        let all = SCNNode(), cone = Beam.cone(p), U = 96, V = 14, m = SCNMaterial()
        m.lightingModel = .constant; m.isDoubleSided = true; m.writesToDepthBuffer = false; m.diffuse.contents = bands; m.diffuse.wrapT = .repeat; m.diffuse.wrapS = .clamp; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; m.transparent.contents = fade; m.transparent.wrapT = .clamp; m.transparent.wrapS = .clamp; m.transparencyMode = .aOne
        for n in p.speakers.indices {
            let s = p.speakers[n], dx: Double = p.ear.x - s.x, dy: Double = p.ear.y - s.y, tall: Double = p.speaker.h / 1000, y: Double = p.base(.speaker(n)) + tall * (hz < 2500 ? 0.5 : 0.82), far: Double = min(3.4, max(1.8, hypot(dx, dy) * 1.15)), toward: Double = Beam.toward(p, n)
            var pts: [SCNVector3] = [], uv: [CGPoint] = [], idx: [Int32] = []
            for i in 0...U {
                let a: Double = Double(i) / Double(U) * 2 * Double.pi - Double.pi, d: Double = Beam.spread(hz, abs(a), cone), loud: Double = max(0, min(1, 1 + 20 * log10(max(1e-4, d)) / 18)), ux: Double = sin(toward + a), uy: Double = cos(toward + a)
                let long: Double = min(far * (0.12 + 0.88 * loud), max(0.02, p.ray(s, (ux, uy)) - 0.02))
                for j in 0...V { let r: Double = long * Double(j) / Double(V); pts.append(SCNVector3(s.x + ux * r, y, s.y + uy * r)); uv.append(CGPoint(x: loud, y: r / far)) }
            }
            for i in 0..<Int32(U) { for j in 0..<Int32(V) { let a = i * Int32(V + 1) + j, b = a + 1, c = a + Int32(V + 1), d = c + 1; idx += [a, c, b, b, c, d] } }
            let g = SCNGeometry(sources: [SCNGeometrySource(vertices: pts), SCNGeometrySource(textureCoordinates: uv)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)]); g.materials = [m]
            let q = SCNNode(geometry: g); q.castsShadow = false; q.renderingOrder = 30; all.addChildNode(q)
        }
        all.runAction(.repeatForever(.customAction(duration: 1.1) { _, t in m.diffuse.contentsTransform = SCNMatrix4MakeTranslation(0, Float(-0.25 * Double(t) / 1.1), 0) }))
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
        for n in p.speakers.indices { line([SIMD3(p.speakers[n].x, p.base(.speaker(n)) + p.speaker.h / 1000 * 0.8, p.speakers[n].y), ear], 0x6B6862, 0.95, 0.014) }
        for q in e.prefix(8) { let hex: UInt32 = q.calm ? 0x34C759 : q.db > -8 ? 0xF0432F : q.db > -13 ? 0xF59A23 : 0x9AA3AD; line([up(q.from), up(q.hit), ear], hex, q.db > -13 ? 0.75 : 0.4, 0.006) }
        return all
    }
}

struct SoundPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var st = store; let m = store.sightMode
        Page(title: L("Vedi il suono")) {
            Section { Picker(L("Vista"), selection: $st.sightMode) { ForEach(SightMode.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear) }
            if store.sightBusy { Section { HStack(spacing: 10) { ProgressView(); Text(L("Calcolo il suono")) } } }
            switch m {
            case .colpo: Section { Text(L("Il colpo parte dalle casse, ti raggiunge e torna indietro dai muri.")); Asked(m.info) }
            case .nota: note
            case .alti: beam
            case .rimbalzi: echoes
            }
        }
        .onAppear { store.see(true) }.onDisappear { store.see(false) }
        .onChange(of: store.sightMode) { _, _ in store.see(true) }
    }
    // Bassi
    @ViewBuilder private var note: some View {
        @Bindable var st = store
        if let t = store.sight?.tones { let n = NoteMap(t, store.tone, from: store.project.ear)
            if let v = n.at(store.project.ear), v.isFinite {
                let s = NoteMap.state(v), go = store.project.fixSeat(n), hz = IT119.frequency(Int(store.tone.rounded()))
            Section { verdict(s == .good ? "checkmark.circle.fill" : "exclamationmark.circle.fill", s == .good ? .green : s == .boom ? .red : .blue, s == .good ? L("Dove sei, \(hz) si sentono bene") : s == .boom ? L("Dove sei, \(hz) rimbombano") : L("Dove sei, \(hz) spariscono"), go?.say ?? (s == .good ? L("Non serve spostarsi per questa nota.") : L("Nei dintorni non migliora: serve un sub o spostare le casse."))) }
            } else { Section { Text("Punto di ascolto fuori dalla mappa. Controlla la seduta.") } }
        }
        Section { SliderRow(label: L("Nota"), text: "\(num(store.tone, 0)) Hz", value: $st.tone, range: 20...200, step: 1); worst; legend; Asked(SightMode.nota.info) }
    }
    private var legend: some View { HStack(spacing: 9) { dot(.blue, L("Sparisce")); dot(Color(uiColor: Theme.pair(0xE9EDF2, 0xF3F5F8)), L("Giusto")); dot(.red, L("Rimbomba")) }.font(.footnote.weight(.medium)) }
    private func dot(_ c: Color, _ t: String) -> some View { HStack(spacing: 6) { Circle().fill(c).stroke(Theme.edge, lineWidth: 0.5).frame(width: 10, height: 10); Text(t) } }
    @ViewBuilder private var worst: some View {
        if let c = store.curve { let s = Sound(c.sum); if s.peak != nil || s.dip != nil { HStack(spacing: 10) { if let q = s.peak { Button(L("Rimbombo, \(num(q.f, 0)) Hz")) { store.tone = q.f.rounded() } }; if let q = s.dip { Button(L("Buco, \(num(q.f, 0)) Hz")) { store.tone = q.f.rounded() } } }.buttonStyle(.bordered).font(.subheadline) } }
    }
    // Voci e alti
    @ViewBuilder private var beam: some View {
        let a = Beam.aim(store.project, store.high), lost: Double = -20 * log10(max(0.01, a.level)), good = lost < 3
        let tip: String = good ? L("Le casse puntano bene per questa frequenza.") : L("Le casse guardano \(num(a.degrees, 0))° di lato rispetto a te. Girale verso di te di circa \(num(max(5, a.degrees * 0.7 / 5).rounded() * 5, 0))°.")
        Section { verdict(good ? "checkmark.circle.fill" : "exclamationmark.circle.fill", good ? .green : .orange, good ? L("Ti arriva quasi tutto") : L("Ne perdi \(num(lost, 0)) dB"), tip) }
        Section { slider; Asked(SightMode.alti.info) }
    }
    private var slider: some View {
        let f = store.high, name: String = f < 500 ? L("Voce maschile") : f < 1200 ? L("Voce, chitarra") : f < 3500 ? L("Presenza, violini") : f < 8000 ? L("Piatti, S della voce") : L("Aria, brillantezza")
        return VStack(alignment: .leading, spacing: 8) {
            HStack { Text(name); Spacer(); Text("\(num(f, 0)) Hz").monospacedDigit().fontWeight(.medium).foregroundStyle(Theme.ink) }
            Slider(value: Binding(get: { log2(store.high / 200) }, set: { v in let q = 200 * pow(2, (v * 6).rounded() / 6), r = q < 1000 ? (q / 10).rounded() * 10 : (q / 100).rounded() * 100; if r != store.high { store.high = r } }), in: 0...6.3) { Text(L("Frequenza")) }
        }.padding(.vertical, 2)
    }
    // Rimbalzi: uno per posto, il più forte
    @ViewBuilder private var echoes: some View {
        let all = store.sight?.echoes ?? [], p = store.project, list = all.reduce(into: [Echo]()) { o, e in if !o.contains(where: { p.placeName($0) == p.placeName(e) }) { o.append(e) } }, bad = all.reduce(into: [Echo]()) { o, e in if e.dirty, !o.contains(where: { p.placeName($0) == p.placeName(e) }) { o.append(e) } }
        Section { verdict(bad.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill", bad.isEmpty ? .green : .orange, bad.isEmpty ? L("Nessun rimbalzo disturba") : bad.count == 1 ? L("Un rimbalzo da sistemare") : L("\(bad.count) rimbalzi da sistemare"), bad.first.map { L("Comincia da qui: ") + p.placeName($0).lowercased() + "." } ?? L("Voci e strumenti restano puliti.")); Asked(SightMode.rimbalzi.info) }
        ForEach(list.prefix(5)) { e in Section { echo(e) } }
    }
    @ViewBuilder private func echo(_ e: Echo) -> some View {
        let p = store.project, c = p.cure(e), ok = e.fine, floor = !ok && !e.dirty, tone: Color = ok ? Theme.good : floor ? Theme.soft : e.db > -8 ? Theme.bad : Theme.near
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text(p.placeName(e)).fontWeight(.semibold); Spacer(); Text(ok ? L("A posto") : floor ? L("Normale") : e.db > -8 ? L("Forte") : L("Si sente")).font(.subheadline.weight(.semibold)).foregroundStyle(tone) }
            if !ok { Text(c.say) }
            Text(num(e.db, 0) + " dB, " + num(e.ms) + L(" ms dopo il suono diretto")).font(.footnote).foregroundStyle(Theme.soft)
        }.padding(.vertical, 2)
        if e.calm, e.place == L("Pavimento") { Text(L("Il tappeto fa già il suo lavoro.")).font(.subheadline).foregroundStyle(Theme.soft) }
        if !ok, p.pane(e) != nil { Button(L("Metti una tenda pesante"), systemImage: "curtains.closed") { withAnimation { store.edit { $0.drape(e) } } } }
        if !ok, c.pad { Button(L("Metti un pannello qui"), systemImage: "plus.square.fill") { withAnimation { store.edit { $0.pad(e) } } } }
    }
    private func verdict(_ icon: String, _ c: Color, _ t: String, _ d: String) -> some View {
        HStack(alignment: .top, spacing: 13) { Image(systemName: icon).font(.title3).foregroundStyle(c); VStack(alignment: .leading, spacing: 3) { Text(t).font(.headline); Text(d).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }.padding(.vertical, 4)
    }
}
/// La spiegazione lunga sta chiusa: chi la vuole tocca il punto di domanda.
struct Asked: View {
    var text: String
    @State private var open = false
    init(_ t: String) { text = t }
    var body: some View {
        Button { withAnimation(.sala) { open.toggle() } } label: {
            VStack(alignment: .leading, spacing: 6) { HStack(spacing: 7) { Image(systemName: open ? "xmark.circle" : "questionmark.circle"); Text(L("Cosa sto guardando")) }.font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink); if open { Text(text).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }.frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        }.buttonStyle(.plain)
    }
}
/// Il controllo completo, dentro la pagina del voto: una riga per cosa, prima quelle che pesano di più. Il perché si apre toccando.
struct ExamList: View {
    @Environment(Store.self) private var store
    /// Porta alla mossa consigliata.
    let toMove: () -> Void
    @State private var decay: [(hz: Double, s: Double)] = []
    @State private var busy = true
    @State private var open: String?
    @State private var all = false
    var body: some View {
        let rest = store.fixes != nil && !store.fixing && store.best == nil && !store.refused, list = Exam.items(store.project, store.solution, decay, move: store.best?.project, rest: rest), bad = list.filter { !$0.ok }, good = list.filter(\.ok)
        VStack(alignment: .leading, spacing: 0) {
            if !busy && decay.count < 3 {
                Text("Decadimento inaffidabile nelle bande mancanti. Coda insufficiente o non lineare.").foregroundStyle(.orange)
            }
            HStack { Text(L("Controllo completo")).font(.title2.bold()).foregroundStyle(Theme.ink); Spacer(); if busy { ProgressView() } }.padding(.bottom, 6)
            VStack(spacing: 0) {
                ForEach(bad) { row($0, last: $0.id == bad.last?.id && good.isEmpty) }
                if !good.isEmpty {
                    Button { withAnimation(.sala) { all.toggle() } } label: { HStack(spacing: 12) { mark(.good); Text(L("A posto: \(good.count)")).font(.body.weight(.medium)); Spacer(); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).rotationEffect(.degrees(all ? 180 : 0)) }.foregroundStyle(Theme.ink).frame(minHeight: 52).contentShape(.rect) }.buttonStyle(.plain)
                    if all { ForEach(good) { row($0, last: $0.id == good.last?.id) } }
                }
            }.padding(.horizontal, 16).background(RoundedRectangle(cornerRadius: 18).fill(Theme.cell))
        }
        .onAppear { let p = store.project; busy = true; DispatchQueue.global(qos: .userInitiated).async { let d = Wave.decay(p); DispatchQueue.main.async { decay = d; busy = false } } }
    }
    static func tone(_ l: Exam.Level) -> Color { switch l { case .good: Theme.good; case .near: Theme.near; case .bad: Theme.bad } }
    private func mark(_ l: Exam.Level) -> some View { Image(systemName: l == .good ? "checkmark.circle.fill" : l == .near ? "circle.lefthalf.filled" : "exclamationmark.circle.fill").font(.title3).foregroundStyle(ExamList.tone(l)).frame(width: 26).accessibilityLabel(Text(l.name)) }
    private func row(_ i: Exam.Item, last: Bool) -> some View {
        let on = open == i.id
        return VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.sala) { open = on ? nil : i.id } } label: {
                HStack(spacing: 12) { mark(i.level); Text(i.title).font(.body.weight(.medium)).multilineTextAlignment(.leading); Spacer(minLength: 8); Text(i.value).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).rotationEffect(.degrees(on ? 180 : 0)) }.foregroundStyle(Theme.ink).frame(minHeight: 52).contentShape(.rect)
            }.buttonStyle(.plain)
            if on { VStack(alignment: .leading, spacing: 8) { Text(i.tip).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true); if i.byMove { Button(L("Vai alla mossa"), action: toMove).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ember).buttonStyle(.plain).frame(minHeight: 36) } }.padding(.leading, 38).padding(.bottom, 12) }
        }.overlay(alignment: .bottom) { if !last { Theme.line.frame(height: 1).padding(.leading, 38) } }
    }
}
