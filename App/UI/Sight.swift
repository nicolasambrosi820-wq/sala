import SceneKit
import SwiftUI

/// Come guardare il suono nella stanza.
enum SightMode: String, CaseIterable, Identifiable {
    case colpo, nota, alti, rimbalzi
    var id: String { rawValue }
    var name: String { switch self { case .colpo: L("Onda"); case .nota: L("Bassi"); case .alti: L("Voci"); case .rimbalzi: L("Rimbalzi") } }
    var info: String {
        switch self {
        case .colpo: L("L'anello bianco sei tu. La pelle di vetro è il suono che si allarga e gira intorno ai mobili, poi tornano i tre rimbalzi più forti. Mostra dove arriva, non quanto è forte. È rallentato circa 200 volte.") + " " + L("Il suono parte dagli altoparlanti della cassa. Se non ne conosciamo il punto esatto, lo stimiamo.")
        case .nota: L("Questa nota in tutta la stanza. Rosso pieno: rimbomba. Blu vuoto, solo il contorno: sparisce. Dove non c'è niente è giusta.")
        case .alti: L("Più sali, più il suono si stringe davanti alla cassa. Quando passa al tweeter si riapre un po'. Forma tipica per queste misure, non quella esatta del tuo modello.")
        case .rimbalzi: L("La linea più spessa arriva diretta a te. Le altre toccano qualcosa prima: quelle rosse e arancioni sporcano voci e strumenti, quelle grigie non disturbano, quelle verdi tratteggiate le hai già calmate.")
        }
    }
}
struct Sight { var mode: SightMode; var stamp: Int; var tone: Double; var bubble: Bubble?; var tones: Tones?; var echoes: [Echo]
    /// I volumi dei bassi e la nota per cui sono stati calcolati.
    var boom: Field3?; var gone: Field3?; var cloudTone = 0.0 }

/// Il suono come vetro: corpo quasi trasparente, bordo netto. Le forme vengono dal calcolo, i mobili le coprono davvero.
enum Sight3D {
    private static let code = """
    #pragma arguments
    float4 corpo;
    float4 bordo;
    float forza;
    #pragma transparent
    #pragma body
    float3 gN = normalize(_surface.normal);
    float3 gV = normalize(_surface.view);
    float gF = dot(gN, gV);
    if (gF < 0.0) { gN = -gN; gF = -gF; }
    float gR = 1.0 - smoothstep(0.12, 0.36, gF);
    float gS = smoothstep(0.962, 0.975, dot(gN, normalize(float3(0.35, 0.85, 0.40)))) * bordo.a * 0.5;
    float gA = max(mix(corpo.a, bordo.a, gR), gS) * forza;
    float3 gC = mix(mix(corpo.rgb, bordo.rgb, gR), float3(1.0), gS);
    _output.color = float4(gC * gA, gA);
    """
    private static func ink(_ hex: UInt32, _ a: Double) -> NSValue {
        func c(_ k: UInt32) -> Float { let v: Double = Double((hex >> k) & 255) / 255; return Float(v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) }
        return NSValue(scnVector4: SCNVector4(c(16), c(8), c(0), Float(min(1, a))))
    }
    private static func glass(_ body: UInt32, _ a: Double, _ rim: UInt32, _ b: Double) -> SCNMaterial {
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor.white; m.isDoubleSided = true; m.writesToDepthBuffer = false; m.blendMode = .alpha
        m.shaderModifiers = [.fragment: code]; m.setValue(ink(body, a), forKey: "corpo"); m.setValue(ink(rim, b), forKey: "bordo"); m.setValue(NSNumber(value: Float(1)), forKey: "forza"); return m
    }
    private static func blue(_ k: Double = 1) -> SCNMaterial { Surf.night ? glass(0x8CC8FF, 0.13 * k, 0xA9D6FF, 0.95 * k) : glass(0x5AA9FF, 0.15 * k, 0x0A6CFF, 0.92 * k) }
    private static func power(_ m: SCNMaterial, _ v: Double) { m.setValue(NSNumber(value: Float(max(0, min(1, v)))), forKey: "forza") }
    private static func flat(_ hex: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); m.isDoubleSided = true; return m }
    private static var still: Bool { UIAccessibility.isReduceMotionEnabled }
    private static func quiet(_ n: SCNNode, _ order: Int) { n.castsShadow = false; n.renderingOrder = order }

    private static func geometry(_ d: Field3.Desk, _ n: (vertices: Int, indices: Int), _ m: SCNMaterial) -> SCNGeometry? {
        guard n.vertices > 2, n.indices > 2 else { return nil }
        let raw = d.v.withUnsafeBufferPointer { Data(buffer: UnsafeBufferPointer(rebasing: $0[0..<(n.vertices * 6)])) }
        let ids = d.t.withUnsafeBufferPointer { Data(buffer: UnsafeBufferPointer(rebasing: $0[0..<n.indices])) }
        func part(_ s: SCNGeometrySource.Semantic, _ at: Int) -> SCNGeometrySource { SCNGeometrySource(data: raw, semantic: s, vectorCount: n.vertices, usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: at, dataStride: 24) }
        let e = SCNGeometryElement(data: ids, primitiveType: .triangles, primitiveCount: n.indices / 3, bytesPerIndex: 4)
        let g = SCNGeometry(sources: [part(.vertex, 0), part(.normal, 12)], elements: [e]); g.materials = [m]; return g
    }
    private static func hoop(_ r: Double, _ thick: Double, _ m: SCNMaterial) -> SCNNode {
        let path = (0...40).map { i -> SIMD3<Double> in let a: Double = Double(i) / 40 * 2 * .pi; return SIMD3(cos(a) * r, 0, sin(a) * r) }
        return SCNNode(Mesh.tube(path, thick, m, sides: 8))
    }
    /// Tu: un anello bianco bordato di scuro, all'altezza delle orecchie.
    private static func you(_ at: SIMD3<Double>) -> SCNNode {
        let n = SCNNode(), a = hoop(0.15, 0.013, flat(0xFFFFFF)), b = hoop(0.15, 0.019, flat(0x1C2530)); b.position.y = -0.008; quiet(a, 39); quiet(b, 38); n.addChildNode(b); n.addChildNode(a)
        n.position = SCNVector3(at.x, at.y, at.z); return n
    }
    private static func ear(_ p: Project) -> SIMD3<Double> { SIMD3(p.ear.x, p.earZ, p.ear.y) }
    /// I coni che stanno suonando: un disco del loro diametro, sul frontale.
    private static func discs(_ p: Project, _ keep: (Driver3) -> Bool) -> SCNNode {
        let all = SCNNode(), body = blue(2.2), rim = flat(Surf.night ? 0xA9D6FF : 0x0A6CFF)
        for k in p.speakers.indices { for c in p.drivers(k) where keep(c) {
            let n = SCNNode(), face = SCNNode(); face.eulerAngles.x = .pi / 2; let q = SCNNode(Mesh.lathe([(c.r, 0), (0.001, 0)], body)), h = hoop(c.r, 0.004, rim); quiet(q, 31); quiet(h, 32); face.addChildNode(q); face.addChildNode(h); n.addChildNode(face)
            n.eulerAngles.y = Float(p.yaw(k)); n.position = SCNVector3(c.at.x, c.at.z, c.at.y); all.addChildNode(n)
        } }
        return all
    }

    /// L'onda: il fronte esce dai coni, si allarga girando intorno ai mobili, ti raggiunge; poi tornano i rimbalzi, deboli quanto lo sono davvero.
    static func wave(_ b: Bubble, _ p: Project) -> SCNNode {
        let e = ear(p), n = front(b, speed: 1.7, start: 0.35), d = discs(p) { _ in true }, y = you(e); n.addChildNode(d); n.addChildNode(y); guard !still else { return n }
        let whole: Double = 0.35 + b.long / 1.7 + 0.8, hit: Double = 0.35 + b.ear / 1.7
        d.runAction(.repeatForever(.customAction(duration: whole) { q, t in let s = Double(t); q.opacity = CGFloat(max(0, min(1, s < 0.55 ? s / 0.12 : 1 - (s - 0.55) / 0.2))) }))
        y.runAction(.repeatForever(.customAction(duration: whole) { q, t in let s: Double = Double(t) - hit, k: Double = s > 0 && s < 0.7 ? sin(s / 0.7 * .pi) : 0, z = Float(1 + 0.55 * k); q.scale = SCNVector3(z, 1, z) }))
        return n
    }
    static func front(_ b: Bubble, speed: Double, start: Double) -> SCNNode {
        let all = SCNNode(), desk = Field3.Desk(), main = SCNNode(), skin = blue(), small = b.near.step.min() ?? 0.1; quiet(main, 34); all.addChildNode(main)
        let back = b.back.map { r -> (Bubble.Back, SCNNode, SCNMaterial, Double) in let q = SCNNode(); quiet(q, 33); all.addChildNode(q); return (r, q, blue(), pow(10, max(-18, min(0, r.db)) / 20)) }
        func draw(_ x: Double) {
            guard x > small * 0.8, x < b.long else { main.geometry = nil; for q in back { q.1.geometry = nil }; return }
            // Allargandosi perde forza; sul finale tutto svanisce insieme, senza stacchi.
            let far: Double = max(0.5, pow(max(1, x), -0.3)), end: Double = min(1, (b.long - x) / 0.9), k = far * end
            main.geometry = geometry(desk, b.near.skin(Float(x), fine: x < small * 9 ? 2 : 1, desk), skin); power(skin, k)
            for (r, q, m, s) in back { guard x > r.from else { q.geometry = nil; continue }; q.geometry = geometry(desk, r.field.skin(Float(x), desk), m); power(m, k * s * min(1, (x - r.from) / 0.25)) }
        }
        if still { draw(b.ear); return all }
        all.runAction(.repeatForever(.customAction(duration: start + b.long / speed + 0.8) { _, t in draw((Double(t) - start) * speed) })); return all
    }

    /// Una nota in tutta la stanza: pieno e rosso dove rimbomba, vuoto e blu dove sparisce.
    static func bass(_ s: Sight, _ p: Project) -> SCNNode {
        let n = SCNNode(), e = ear(p), desk = Field3.Desk(), dark = Surf.night, old = abs(s.cloudTone - s.tone) > 0.5
        let red = dark ? glass(0xFF6259, 0.30, 0xFF8A80, 0.95) : glass(0xE5352B, 0.26, 0xB3170F, 0.92), blue = dark ? glass(0x8CC8FF, 0.03, 0xA9D6FF, 0.95) : glass(0x5AA9FF, 0.04, 0x0A6CFF, 0.92)
        for (f, m) in [(s.boom, red), (s.gone, blue)] { guard let f, let g = geometry(desk, f.skin(0, fine: 2, desk), m) else { continue }; power(m, old ? 0.3 : 1); let q = SCNNode(geometry: g); quiet(q, m === red ? 33 : 34); n.addChildNode(q) }
        n.addChildNode(you(e)); guard let t = s.tones else { return n }; let m = NoteMap(t, s.tone, from: p.ear)
        if let v = m.at(p.ear), v.isFinite { let k = NoteMap.state(v), q = SCNNode(Mesh.lathe([(0.0001, 0.06), (0.042, 0.042), (0.06, 0), (0.042, -0.042), (0.0001, -0.06)], flat(k == .good ? 0xFFFFFF : k == .gone ? 0x0A6CFF : 0xE5352B), sides: 24)); q.position = SCNVector3(e.x, e.y, e.z); quiet(q, 40); n.addChildNode(q) }
        // Dove spostarsi: un anello che pulsa.
        if let to = p.fixSeat(m)?.to { let q = hoop(0.17, 0.02, flat(dark ? 0xFFFFFF : 0x1C2530)); q.position = SCNVector3(to.x, e.y, to.y); quiet(q, 41); n.addChildNode(q)
            if !still { q.runAction(.repeatForever(.customAction(duration: 1.4) { o, t in let z = Float(1 + 0.18 * sin(Double(t) / 1.4 * 2 * .pi)); o.scale = SCNVector3(z, 1, z) })) } }
        return n
    }

    /// Un palloncino per cassa: lungo dove manda tanto suono. Dentro corrono due fronti con la stessa forma.
    static func beams(_ p: Project, _ hz: Double) -> SCNNode {
        let all = SCNNode(), high = hz >= Beam.split; all.addChildNode(discs(p) { $0.high == high || $0.whole }); all.addChildNode(you(ear(p)))
        for k in p.speakers.indices {
            let b = Beam.balloon(p, k, hz), pts = b.v.map { SCNVector3($0.x, $0.y, $0.z) }, nor = b.normals.map { SCNVector3($0.x, $0.y, $0.z) }
            func shell(_ m: SCNMaterial) -> SCNNode { let g = SCNGeometry(sources: [SCNGeometrySource(vertices: pts), SCNGeometrySource(normals: nor)], elements: [SCNGeometryElement(indices: b.t, primitiveType: .triangles)]); g.materials = [m]; let q = SCNNode(geometry: g); quiet(q, 33); return q }
            let n = SCNNode(); n.position = SCNVector3(b.at.x, b.at.y, b.at.z); all.addChildNode(n); n.addChildNode(shell(blue(0.8))); guard !still else { continue }
            for i in 0..<2 { let m = blue(0.6), q = shell(m), off = Double(i) / 2; n.addChildNode(q)
                q.runAction(.repeatForever(.customAction(duration: 3) { o, t in let f: Double = (Double(t) / 3 + off).truncatingRemainder(dividingBy: 1), z = Float(0.06 + 0.92 * f); o.scale = SCNVector3(z, z, z); power(m, min(1, f / 0.12) * min(1, (1 - f) / 0.15)) })) }
        }
        return all
    }

    /// Le strade del suono: spessa quella diretta, colorate quelle da sistemare, tratteggiate quelle già calmate. Lo stesso giudizio del foglio.
    static func rays(_ e: [Echo], _ p: Project) -> SCNNode {
        let all = SCNNode(), ear = SIMD3<Double>(p.ear.x, p.earZ, p.ear.y), speed = 1.7, dark = Surf.night; func up(_ v: SIMD3<Double>) -> SIMD3<Double> { SIMD3(v.x, v.z, v.y) }; func far(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
        all.addChildNode(you(ear)); let list = Array(e.prefix(8)), most = list.map { far($0.hit - $0.from) + far(up($0.hit) - ear) }.max() ?? 4, wait = most / speed + 1
        func path(_ way: [SIMD3<Double>], _ hex: UInt32, _ r: Double, dashed: Bool = false) {
            let m = flat(hex)
            for (u, v) in zip(way, way.dropFirst()) {
                let l = far(v - u), dash = 0.09, cuts: [(Double, Double)] = dashed ? stride(from: 0.0, to: l, by: dash * 1.8).map { ($0, min(l, $0 + dash)) } : [(0, l)]
                for (a, b) in cuts where b - a > 0.005 { let n = SCNNode(Mesh.tube([u + (v - u) * (a / l), u + (v - u) * (b / l)], r, m, sides: 8)); quiet(n, 30); all.addChildNode(n) }
            }
            guard !still else { return }
            let ball = SCNNode(Mesh.lathe([(0.0001, 0.05), (0.035, 0.035), (0.05, 0), (0.035, -0.035), (0.0001, -0.05)], m, sides: 20)); quiet(ball, 31); all.addChildNode(ball)
            let legs = zip(way, way.dropFirst()).map { far($1 - $0) }, total = legs.reduce(0, +)
            ball.runAction(.repeatForever(.customAction(duration: wait) { n, t in
                var q: Double = Double(t) * speed; n.isHidden = q > total
                for (i, l) in legs.enumerated() { if q <= l { let v = way[i] + (way[i + 1] - way[i]) * (q / max(1e-6, l)); n.position = SCNVector3(v.x, v.y, v.z); return }; q -= l }
            }))
        }
        for k in p.speakers.indices { let t = p.treblePoint(k); path([SIMD3(t.x, t.z, t.y), ear], dark ? 0x7DBBFF : 0x0A6CFF, 0.014) }
        for q in list {
            let hex: UInt32 = q.calm ? (dark ? 0x3DDC74 : 0x1F9D4C) : q.dirty ? (q.db > -8 ? (dark ? 0xFF6259 : 0xE5352B) : (dark ? 0xFFAA33 : 0xE07A00)) : (dark ? 0xAEB6C2 : 0x8792A2)
            path([up(q.from), up(q.hit), ear], hex, q.dirty ? 0.010 : 0.005, dashed: q.calm)
        }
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
            case .colpo: Section { Text(L("Prima il suono arriva a te. Poi tornano i rimbalzi dai muri.")); Asked(m.info) }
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
            Section { verdict(s == .good ? "checkmark.circle.fill" : "exclamationmark.circle.fill", s == .good ? Theme.good : s == .boom ? Theme.bad : Theme.blue, s == .good ? L("Dove sei, \(hz) si sentono bene") : s == .boom ? L("Dove sei, \(hz) rimbombano") : L("Dove sei, \(hz) spariscono"), go?.say ?? (s == .good ? L("Non serve spostarsi per questa nota.") : L("Nei dintorni non migliora: serve un sub o spostare le casse."))) }
            } else { Section { Text(L("Sei fuori dalla mappa: controlla dove sei seduto.")) } }
        }
        Section { VStack(alignment: .leading, spacing: 4) { SliderRow(label: L("Nota"), text: "\(num(store.tone, 0)) Hz", value: $st.tone, range: 20...200, step: 1); if store.nuova { ends } }; worst; legend; Asked(SightMode.nota.info) }
    }
    private var ends: some View { HStack { Text(L("Più grave")); Spacer(); Text(L("Più acuta")) }.font(.footnote).foregroundStyle(Theme.soft).accessibilityHidden(true) }
    private var legend: some View { HStack(spacing: 14) { dot(Theme.bad, L("Rimbomba")); HStack(spacing: 6) { Circle().stroke(Color(uiColor: Theme.pair(0x0A6CFF, 0xA9D6FF)), lineWidth: 2).frame(width: 10, height: 10); Text(L("Sparisce")) } }.font(.footnote.weight(.medium)) }
    private func dot(_ c: Color, _ t: String) -> some View { HStack(spacing: 6) { Circle().fill(c).stroke(Theme.edge, lineWidth: 0.5).frame(width: 10, height: 10); Text(t) } }
    @ViewBuilder private var worst: some View {
        if let c = store.curve { let s = Sound(c.sum); if s.peak != nil || s.dip != nil { HStack(spacing: 10) { if let q = s.peak { Button(L("Rimbombo, \(num(q.f, 0)) Hz")) { store.tone = q.f.rounded() } }; if let q = s.dip { Button(L("Buco, \(num(q.f, 0)) Hz")) { store.tone = q.f.rounded() } } }.buttonStyle(.bordered).font(.subheadline) } }
    }
    // Voci e alti
    @ViewBuilder private var beam: some View {
        let a = Beam.aim(store.project, store.high), lost: Double = -20 * log10(max(0.01, a.level)), good = lost < 3
        let tip: String = good ? L("Le casse puntano bene per questa frequenza.") : L("Le casse guardano \(num(a.degrees, 0))° di lato rispetto a te. Girale verso di te di circa \(num(max(5, a.degrees * 0.7 / 5).rounded() * 5, 0))°.")
        Section { verdict(good ? "checkmark.circle.fill" : "exclamationmark.circle.fill", good ? Theme.good : Theme.near, good ? L("Ti arriva quasi tutto") : L("Ne perdi \(num(lost, 0)) dB"), tip) }
        Section { slider; Asked(SightMode.alti.info) }
    }
    private var slider: some View {
        let f = store.high, name: String = f < 500 ? L("Voce maschile") : f < 1200 ? L("Voce, chitarra") : f < 3500 ? L("Presenza, violini") : f < 8000 ? L("Piatti, S della voce") : L("Aria, brillantezza")
        return VStack(alignment: .leading, spacing: 8) {
            HStack { Text(name); Spacer(); Text("\(num(f, 0)) Hz").monospacedDigit().fontWeight(.medium).foregroundStyle(Theme.ink) }
            Slider(value: Binding(get: { log2(store.high / 200) }, set: { v in let q = 200 * pow(2, (v * 6).rounded() / 6), r = q < 1000 ? (q / 10).rounded() * 10 : (q / 100).rounded() * 100; if r != store.high { store.high = r } }), in: 0...6.3) { Text(L("Frequenza")) }
            if store.nuova { ends }
        }.padding(.vertical, 2)
    }
    // Rimbalzi: uno per posto, il più forte
    @ViewBuilder private var echoes: some View {
        let all = store.sight?.echoes ?? [], p = store.project, list = all.reduce(into: [Echo]()) { o, e in if !o.contains(where: { p.placeName($0) == p.placeName(e) }) { o.append(e) } }, bad = all.reduce(into: [Echo]()) { o, e in if e.dirty, !o.contains(where: { p.placeName($0) == p.placeName(e) }) { o.append(e) } }
        Section { verdict(bad.isEmpty ? "checkmark.circle.fill" : "exclamationmark.circle.fill", bad.isEmpty ? Theme.good : Theme.near, bad.isEmpty ? L("Nessun rimbalzo disturba") : bad.count == 1 ? L("Un rimbalzo da sistemare") : L("\(bad.count) rimbalzi da sistemare"), bad.first.map { L("Comincia da qui: ") + p.placeName($0).lowercased() + "." } ?? L("Voci e strumenti restano puliti.")); Asked(SightMode.rimbalzi.info) }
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
        Group {
            if store.nuova { VStack(alignment: .leading, spacing: 6) { Image(systemName: icon).font(.title2).foregroundStyle(c); Text(t).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true); Text(d).font(.body).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading).listRowInsets(EdgeInsets(top: 2, leading: 4, bottom: 6, trailing: 4)).listRowBackground(Color.clear) }
            else { HStack(alignment: .top, spacing: 13) { Image(systemName: icon).font(.title3).foregroundStyle(c); VStack(alignment: .leading, spacing: 3) { Text(t).font(.body.weight(.semibold)); Text(d).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }.padding(.vertical, 4) }
        }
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
                Text(L("Quanto dura il suono non si calcola bene qui: qualche riga manca.")).font(.footnote).foregroundStyle(Theme.near)
            }
            HStack { Text(L("Controllo completo")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Spacer(); if busy { ProgressView() } }.padding(.bottom, 6)
            VStack(spacing: 0) {
                ForEach(bad) { row($0, last: $0.id == bad.last?.id && good.isEmpty) }
                if !good.isEmpty {
                    Button { withAnimation(.sala) { all.toggle() } } label: { HStack(spacing: 12) { mark(.good); Text(L("A posto: \(good.count)")).font(.body.weight(.medium)); Spacer(); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).rotationEffect(.degrees(all ? 180 : 0)) }.foregroundStyle(Theme.ink).frame(minHeight: 52).contentShape(.rect) }.buttonStyle(.plain)
                    if all { ForEach(good) { row($0, last: $0.id == good.last?.id) } }
                }
            }.padding(.horizontal, 16).background(RoundedRectangle(cornerRadius: Theme.mid).fill(Theme.cell))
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
