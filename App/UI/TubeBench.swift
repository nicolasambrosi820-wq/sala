import SceneKit
import SwiftUI

// Il banco dell'ampli a valvole. È un ampli inventato, con le parti vere di uno classico.

final class TubeView: StageView {
    var onDone: () -> Void = {}, onPart: (AmpPart) -> Void = { _ in }
    private var now: Banco?, parts: [AmpPart: SCNNode] = [:], carry: (n: SCNNode, home: SCNVector3, away: Bool)?, gripped = false, slip = SIMD2<Double>(0, 0), dust: SCNNode?, wiped = 0.0, last: SIMD2<Double>?, knob: SCNNode?, scrubbed = 0.0, framed = CGSize.zero
    private static let top = 0.075, finals: [Double] = [-0.105, -0.045, 0.045, 0.105]
    func show(_ b: Banco) { guard b != now else { return }; let old = now; now = b; build(b); if old == nil || old?.ready != b.ready { shot(old != nil) } }
    private func shot(_ animated: Bool) { guard bounds.height > 60 else { return }; limits = 0.5...6; maxEl = 1.35; go(az: 0.38, el: 0.5, dist: fit(0.25), target: SIMD3(0, 0.07, 0.03), animated: animated) }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.size != framed { framed = bounds.size; shot(false) } }

    // MARK: Disegno
    private func place(_ p: AmpPart) -> SCNVector3 {
        let t = TubeView.top; switch p { case .alimentazione, .uscite: return SCNVector3(0, t, -0.078); case .condensatori: return SCNVector3(0, t, 0.018); case .volume: return SCNVector3(0.13, 0.052, 0.131); case .segnale: return SCNVector3(0, t, 0.085); case .finali: return SCNVector3(0, t, 0.018) }
    }
    private func tube(_ r: Double, _ h: Double, lit: Bool, burnt: Bool = false) -> SCNNode {
        let g = SCNNode(), s = Gloss.studio, base = s.skin(0x17181A, 0.45), glass = s.skin(0xF3F6F8, 0.03), plate = s.skin(0x4C4F54, 0.45, metal: 0.6), silver = s.skin(burnt ? 0xF4F4F1 : 0x9FA3A8, burnt ? 0.9 : 0.12, metal: burnt ? 0 : 0.9)
        glass.transparency = 0.24; g.addChildNode(SCNNode(Mesh.lathe([(0.0001, 0), (r * 0.92, 0), (r * 0.95, h * 0.17), (0.0001, h * 0.17)], base, sides: 40)))
        g.addChildNode(.box(r * 0.95, h * 0.40, r * 0.62, 0.001, plate, 0, h * 0.43, 0)); for z in [-1.0, 1] { g.addChildNode(.box(r * 1.15, 0.0012, r * 0.9, 0.0004, s.skin(0xE9E6DC, 0.7), 0, h * (0.43 + z * 0.215), 0)) }
        // La macchia in cima: specchio se il vuoto c'è, bianca se è entrata aria.
        g.addChildNode(SCNNode(Mesh.lathe([(r * 0.70, h * 0.875), (r * 0.52, h * 0.935), (0.0001, h * 0.965)], silver, sides: 40)))
        let v = SCNNode(Mesh.lathe([(r * 0.86, h * 0.17), (r, h * 0.28), (r, h * 0.76), (r * 0.80, h * 0.90), (r * 0.45, h * 0.975), (0.0001, h)], glass, sides: 48)); v.renderingOrder = 5; v.castsShadow = false; g.addChildNode(v)
        if lit { // Prima si scalda il filo, poi si vede l'alone.
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: 0xFF9A3C); let f = SCNNode.rod(r * 0.16, h * 0.46, m, 0, h * 0.43, r * 0.36); f.castsShadow = false; f.opacity = 0; g.addChildNode(f); let k = SCNNode.rod(r * 0.10, h * 0.06, m, 0, h * 0.68, 0); k.castsShadow = false; k.opacity = 0; g.addChildNode(k)
            let l = SCNLight(); l.type = .omni; l.color = UIColor(hex: 0xFF9A3C); l.intensity = 0; l.attenuationEndDistance = 0.16; for n in [f, k] { n.runAction(.sequence([.wait(duration: 0.4), .fadeOpacity(to: 0.95, duration: 3)])) }; if r > 0.014 { let n = SCNNode(); n.light = l; n.position = SCNVector3(0, h * 0.45, r * 1.5); g.addChildNode(n); n.runAction(.sequence([.wait(duration: 0.4), .customAction(duration: 3) { q, t in q.light?.intensity = t / 3 * 26 }])) }
        }
        return g
    }
    private func iron(_ w: Double, _ h: Double, _ d: Double) -> SCNNode {
        let g = SCNNode(), s = Gloss.studio, bell = s.skin(0x1C1D20, 0.38, metal: 0.4), core = s.skin(0x5C5F65, 0.5, metal: 0.7), bolt = s.skin(0xC9CBCE, 0.25, metal: 0.9)
        let c = Mesh.shell(w * 0.94, h, d * 0.42, 0.002, [], core, core); g.addChildNode(c); for z in [-1.0, 1] { let n = Mesh.shell(w, h * 0.94, d * 0.30, 0.008, [], bell, bell); n.position = SCNVector3(0, h * 0.02, z * d * 0.35); g.addChildNode(n) }
        for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.003, 0.004, bolt, x * w * 0.42, h * 0.97, z * d * 0.35)) } }; return g
    }
    private func can(_ x: Double, bad: Bool) -> SCNNode {
        let s = Gloss.studio, h = 0.066, r = 0.0135, m = s.skin(bad ? 0x7C6A4C : 0x2A4C78, 0.35), t = s.skin(bad ? 0x9A7A46 : 0xC9CBCE, 0.35, metal: 0.7), g = SCNNode(); g.addChildNode(SCNNode(Mesh.lathe([(0.0001, 0), (r, 0), (r, h), (r * 0.86, h + 0.0015)], m, sides: 40))); g.addChildNode(SCNNode(Mesh.lathe([(r * 0.86, h + 0.0014), (r * 0.6, h + (bad ? 0.0052 : 0.0010)), (0.0001, h + (bad ? 0.0066 : 0.0010))], t, sides: 40))); g.position = SCNVector3(x, 0, 0); return g
    }
    private func make(_ p: AmpPart, lit: Bool) -> SCNNode {
        let g = SCNNode(), s = Gloss.studio; g.name = p.rawValue
        switch p {
        case .alimentazione: g.addChildNode(iron(0.092, 0.080, 0.078))
        case .uscite: for x in [-0.125, 0.125] { let n = iron(0.072, 0.068, 0.068); n.position = SCNVector3(x, 0, 0); g.addChildNode(n) }
        case .condensatori: for x in [-0.158, 0.158] { g.addChildNode(can(x, bad: false)) }
        case .volume: g.addChildNode(Mesh.turn([(0.018, 0), (0.0185, 0.001), (0.0175, 0.017), (0.016, 0.019), (0.0001, 0.019)], s.skin(0xD2D3D5, 0.22, metal: 0.9))); g.addChildNode(.box(0.0016, 0.009, 0.001, 0.0003, s.skin(0x151617, 0.5), 0, 0.011, 0.0190))
        case .segnale: for x in [-0.034, 0.034] { let n = tube(0.011, 0.052, lit: lit); n.position = SCNVector3(x, 0, 0); g.addChildNode(n) }
        case .finali: for x in TubeView.finals { let n = tube(0.0185, 0.092, lit: lit); n.position = SCNVector3(x, 0, 0); g.addChildNode(n) }
        }
        return g
    }
    private func chassis() -> SCNNode {
        let g = SCNNode(), s = Gloss.studio, body = s.skin(0x8E2A22, 0.28, metal: 0.25), plate = s.skin(0xD9D4C6, 0.35, metal: 0.4), black = s.skin(0x101113, 0.6), w = 0.37, d = 0.26, t = TubeView.top
        let b = Mesh.shell(w, t - 0.022, d, 0.008, [], body, body); b.position = SCNVector3(0, 0.022, 0); g.addChildNode(b); let f = Mesh.shell(w * 0.94, 0.036, 0.003, 0.004, [], plate, plate); f.position = SCNVector3(0, 0.032, d / 2 + 0.0005); g.addChildNode(f)
        for x in [-1.0, 1] { for z in [-1.0, 1] { g.addChildNode(.rod(0.013, 0.022, black, x * 0.155, 0.011, z * 0.10)) } }
        var seats: [(Double, Double, Double)] = TubeView.finals.map { ($0, 0.018, 0.0205) }
        seats += [(-0.034, 0.085, 0.013), (0.034, 0.085, 0.013), (-0.158, 0.018, 0.015), (0.158, 0.018, 0.015)]
        for (x, z, r) in seats { g.addChildNode(.rod(r, 0.003, black, x, t + 0.0012, z)) }
        g.addChildNode(.rod(0.004, 0.012, s.skin(0xC9CBCE, 0.25, metal: 0.9), 0.13, 0.052, d / 2 + 0.006)); g.childNodes.last?.eulerAngles.x = .pi / 2; return g
    }
    private func ghost(_ p: AmpPart, _ x: Double? = nil) {
        // Dove va: un anello azzurro per ogni pezzo.
        let l: [(Double, Double)]; switch p { case .alimentazione: l = [(0, 0.058)]; case .uscite: l = [(-0.125, 0.048), (0.125, 0.048)]; case .condensatori: l = [(-0.158, 0.019), (0.158, 0.019)]; case .volume: l = [(0, 0.024)]; case .segnale: l = [(-0.034, 0.017), (0.034, 0.017)]; case .finali: l = TubeView.finals.map { ($0, 0.024) } }
        let c = SCNMaterial(); c.lightingModel = .constant; c.diffuse.contents = UIColor(Theme.blue); let o = place(p)
        for (dx, r) in l where x == nil || x == dx { let g = SCNNode(Mesh.tube(Mesh.outline(r * 2, r * 2, r), 0.0015, c, sides: 8)); g.position = SCNVector3(Double(o.x) + dx, Double(o.y) + (p == .volume ? 0 : 0.004), Double(o.z) + (p == .volume ? 0.002 : 0)); if p == .volume { g.eulerAngles.x = .pi / 2 }; g.castsShadow = false; g.runAction(.repeatForever(.sequence([.fadeOpacity(to: 0.3, duration: 0.7), .fadeOpacity(to: 1, duration: 0.7)]))); world.addChildNode(g) }
    }
    private func build(_ b: Banco) {
        world.childNodes.forEach { $0.removeFromParentNode() }; parts = [:]; carry = nil; gripped = false; dust = nil; last = nil; knob = nil; Gloss.current = .studio; scene?.rootNode.childNode(withName: "terra", recursively: false)?.position.y = -0.001; world.addChildNode(chassis()); let shadow = Objects3D.blob(0.40, 0.29, 0.05, 0.45); shadow.position = SCNVector3(0, -0.0005, 0); shadow.castsShadow = false; world.addChildNode(shadow)
        let focus = b.kind == .smonta && !b.on && AmpPart.path.indices.contains(b.look) ? AmpPart.path[b.look] : nil
        for p in b.placed { let n = make(p, lit: b.on); n.position = place(p); if let focus { if p == focus { n.runAction(.move(by: p == .volume ? SCNVector3(0, 0, 0.05) : SCNVector3(0, 0.05, 0), duration: 0.45)) } else { n.opacity = 0.45 } }; world.addChildNode(n); parts[p] = n }
        if let h = b.held { let n = make(h, lit: false), o = place(h); ghost(h); wait(n, o, SCNVector3(o.x, o.y + (h == .volume ? 0 : 0.03), 0.235)) }
        if let c = b.cure { cure(c, b) }
        aimSun(SIMD3(0, 0.05, 0), 0.32); let live = b.on || b.held != nil || focus != nil || b.cure != nil; isPlaying = live; rendersContinuously = live; setNeedsDisplay()
        if CommandLine.arguments.contains("auto"), b.held != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.land() } }
    }
    private func wait(_ n: SCNNode, _ home: SCNVector3, _ at: SCNVector3) { n.position = at; n.opacity = 0; n.runAction(.fadeIn(duration: 0.3)); world.addChildNode(n); carry = (n, home, false) }
    private func cure(_ c: Cura, _ b: Banco) {
        let t = TubeView.top
        if c == .polvere {
            let m = SCNMaterial(), l = SCNPlane(width: 0.366, height: 0.256); m.lightingModel = .constant; m.diffuse.contents = Objects3D.dirt; m.blendMode = .alpha; m.writesToDepthBuffer = false; l.cornerRadius = 0.008; l.materials = [m]; let n = SCNNode(l, 0, t + 0.0034, 0); n.eulerAngles.x = -.pi / 2; n.castsShadow = false; world.addChildNode(n); dust = n; wiped = 0
        }
        // I pezzi vecchi restano visibili finché non è il loro turno.
        let spare: (AmpPart, Int, Double)? = c == .condensatore ? (.condensatori, 1, 0.158) : c == .valvola ? (.finali, 2, TubeView.finals[2]) : nil, step = Cura.allCases.firstIndex(of: c) ?? 0
        func old(_ p: AmpPart, _ k: Int) -> SCNNode? { guard let g = parts[p], g.childNodes.indices.contains(k) else { return nil }; return g.childNodes[k] }
        func bad(_ p: AmpPart, _ x: Double) -> SCNNode { let n = p == .condensatori ? can(0, bad: true) : tube(0.0185, 0.092, lit: false, burnt: true), o = place(p); n.position = SCNVector3(Double(o.x) + x, Double(o.y), Double(o.z)); return n }
        if step < 1 || c == .condensatore, let n = old(.condensatori, 1) { n.isHidden = true; if c != .condensatore || !b.swapped { let q = bad(.condensatori, 0.158); world.addChildNode(q); if c == .condensatore { carry = (q, q.position, true) } } }
        if step < 3 || c == .valvola, let n = old(.finali, 2) { n.isHidden = true; if c != .valvola || !b.swapped { let q = bad(.finali, TubeView.finals[2]); world.addChildNode(q); if c == .valvola { carry = (q, q.position, true) } } }
        if let s = spare { ghost(s.0, s.2); if b.swapped { let n = s.0 == .condensatori ? can(0, bad: false) : tube(0.0185, 0.092, lit: false), o = place(s.0); wait(n, SCNVector3(Double(o.x) + s.2, Double(o.y), Double(o.z)), SCNVector3(Double(o.x) + s.2 * 0.6, Double(o.y) + 0.02, 0.21)) } }
        if c == .volume { knob = parts[.volume]; scrubbed = 0; ghost(.volume) }
    }

    // MARK: Dita
    /// Il punto sotto il dito a una certa altezza.
    private func floor(_ q: CGPoint, _ y: Double) -> SIMD2<Double>? {
        let a = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 0)), b = unprojectPoint(SCNVector3(Float(q.x), Float(q.y), 1)), d = Double(b.y - a.y); guard abs(d) > 1e-5 else { return nil }; let k = (y - Double(a.y)) / d; guard k > 0, k < 1 else { return nil }; return SIMD2(Double(a.x) + Double(b.x - a.x) * k, Double(a.z) + Double(b.z - a.z) * k)
    }
    private func far(_ q: CGPoint, _ w: SCNVector3) -> Double { let c = projectPoint(w); return hypot(Double(c.x) - Double(q.x), Double(c.y) - Double(q.y)) }
    private func hits(_ q: CGPoint, _ n: SCNNode) -> Bool { hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]).contains { h in var k: SCNNode? = h.node; while let x = k { if x === n { return true }; k = x.parent }; return false } }
    override func grab(_ q: CGPoint) -> Bool {
        if dust != nil, let w = floor(q, TubeView.top), abs(w.x) < 0.21, abs(w.y) < 0.16 { gripped = true; last = nil; return true }
        if let k = knob, far(q, k.worldPosition) < 60 { gripped = true; last = SIMD2(Double(q.x), Double(q.y)); return true }
        guard let c = carry, hits(q, c.n) || far(q, c.n.worldPosition) < 60, let w = floor(q, Double(c.n.position.y)) else { return false }; c.n.removeAllActions(); c.n.opacity = 1; slip = SIMD2(Double(c.n.position.x) - w.x, Double(c.n.position.z) - w.y); gripped = true; UIImpactFeedbackGenerator(style: .light).impactOccurred(); return true
    }
    override func drag(_ q: CGPoint) {
        guard gripped else { return }
        if let u = dust { guard let w = floor(q, TubeView.top) else { return }; if let l = last { wiped += min(0.06, hypot(w.x - l.x, w.y - l.y)) }; last = w; u.opacity = CGFloat(max(0, 1 - wiped / 1.4)); if wiped >= 1.4 { dust = nil; u.removeFromParentNode(); done() }; return }
        if let k = knob, let l = last { let d = Double(q.x) - l.x; last = SIMD2(Double(q.x), Double(q.y)); scrubbed += abs(d); k.eulerAngles.z = Float(max(-2.3, min(2.3, Double(k.eulerAngles.z) - d * 0.02))); if scrubbed > 700 { knob = nil; done() }; return }
        guard let c = carry, let w = floor(q, Double(c.n.position.y)) else { return }; SCNTransaction.begin(); SCNTransaction.disableActions = true; c.n.position.x = Float(w.x + slip.x); c.n.position.z = Float(w.y + slip.y); if c.away { c.n.position.y = c.home.y + 0.03 }; SCNTransaction.commit()
    }
    override func drop() {
        guard gripped else { return }; gripped = false; guard let c = carry else { return }; let r = hypot(Double(c.n.position.x - c.home.x), Double(c.n.position.z - c.home.z))
        if c.away { if r > 0.09 { carry = nil; c.n.runAction(.fadeOut(duration: 0.25)); done(0.3) } else { c.n.runAction(.move(to: c.home, duration: 0.25)) } } else if r < 0.075 { land() }
    }
    override func tap(_ q: CGPoint) {
        if carry != nil, let c = carry, hits(q, c.n) { if c.away { carry = nil; c.n.runAction(.group([.fadeOut(duration: 0.3), .move(by: SCNVector3(0, 0.05, 0), duration: 0.3)])); done(0.35) } else { land() }; return }
        guard now?.kind == .smonta, now?.on == false else { return }; for h in hitTest(q, options: [.searchMode: SCNHitTestSearchMode.all.rawValue]) { var n: SCNNode? = h.node; while let k = n { if let p = k.name.flatMap(AmpPart.init(rawValue:)) { onPart(p); return }; n = k.parent } }
    }
    private func land() { guard let c = carry else { return }; carry = nil; c.n.removeAllActions(); c.n.opacity = 1; let a = SCNAction.move(to: c.home, duration: 0.35); a.timingMode = .easeInEaseOut; c.n.runAction(a); done(0.4) }
    private func done(_ t: Double = 0) { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in UIImpactFeedbackGenerator(style: .rigid).impactOccurred(); self?.onDone() } }
    /// Con VoiceOver non si trascina: il lavoro si fa col pulsante.
    func finish() { if carry != nil, carry?.away == false { land() } else { carry = nil; done() } }
}
struct TubeStage: UIViewRepresentable {
    var banco: Banco, inset: Double
    let done: () -> Void, part: (AmpPart) -> Void
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> TubeView { let v = TubeView(); v.topInset = 60; v.setInset(inset, animated: false); return v }
    func updateUIView(_ v: TubeView, context: Context) { v.onDone = done; v.onPart = part; v.night(scheme == .dark || banco.on); v.show(banco); v.setInset(inset, animated: true) }
}
struct TubeRoom: View {
    let kind: Officina
    @Environment(\.dismiss) private var dismiss
    @State private var b: Banco
    @State private var hint: String?
    @State private var high = 220.0
    init(kind: Officina) { self.kind = kind; var q = Banco(kind); let a = CommandLine.arguments; if a.contains("banco_acceso") { q.placed = AmpPart.allCases; q.on = true } else if a.contains("banco_mezzo") { q.placed = Array(AmpPart.allCases.prefix(4)); q.held = .segnale }; _b = State(initialValue: q) }
    var body: some View {
        ZStack(alignment: .bottom) {
            TubeStage(banco: b, inset: high) { withAnimation(.sala) { b.settle(); hint = nil }; if b.ready { Notebook.shared.edit { $0.feats.insert("officina." + kind.rawValue) } } } part: { p in withAnimation(.sala) { b.look = AmpPart.path.firstIndex(of: p) ?? 0 } }.ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(kind.title))
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) { Text(title).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(hint ?? say).font(.subheadline).foregroundStyle(hint == nil ? Theme.soft : Theme.near) }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                foot
            }.padding(18).glassEffect(.regular, in: .rect(cornerRadius: Theme.round)).padding(.horizontal, 12).padding(.bottom, 10).frame(maxWidth: 560).onGeometryChange(for: Double.self) { Double($0.size.height) } action: { high = $0 + 20 }
        }
        .background(Theme.back.ignoresSafeArea()).overlay(alignment: .topTrailing) { Button { dismiss() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain).padding(16).accessibilityLabel(Text(L("Chiudi"))) }
        .sensoryFeedback(.success, trigger: b.on) { _, on in on }
    }
    private var part: AmpPart { AmpPart.path[min(b.look, AmpPart.path.count - 1)] }
    private var title: String { if b.on { return L("Si scalda") }; switch kind { case .monta: return b.held?.name ?? (b.ready ? L("Montato") : b.placed.isEmpty ? L("Cosa metti per primo?") : L("E adesso?")); case .smonta: return part.name; case .restauro: return b.cure?.title ?? L("Come nuovo") } }
    private var say: String {
        if b.on { return L("I filamenti diventano arancioni e dopo mezzo minuto suona. In quelli veri ci sono centinaia di volt, anche da spenti: li apre solo un tecnico.") }
        switch kind { case .monta: return b.held.map { $0.say + " " + L("Trascinalo al suo posto.") } ?? (b.ready ? L("Ci sono tutti i pezzi. Accendilo.") : L("Prima i pezzi pesanti, per ultimo il vetro.")); case .smonta: return part.say; case .restauro: return b.cure?.say ?? L("Pulito e con i pezzi stanchi cambiati. Accendilo.") }
    }
    @ViewBuilder private var foot: some View {
        if b.on { BigButton(title: L("Finito"), icon: "checkmark") { dismiss() } }
        else if kind == .smonta {
            HStack(spacing: 10) { if b.look > 0 { RoundKey(icon: "chevron.left", name: L("Indietro")) { withAnimation(.sala) { b.look -= 1 } } }; if b.look + 1 < AmpPart.path.count { BigButton(title: L("Segui il segnale"), icon: "arrow.right") { withAnimation(.sala) { b.look += 1 } } } else { BigButton(title: L("Accendilo"), icon: "power") { light() } } }
        } else if b.ready { BigButton(title: L("Accendilo"), icon: "power") { light() } }
        else if kind == .monta, b.held == nil {
            VStack(spacing: 8) { ForEach(b.choices) { p in BigButton(title: p.name, main: false) { withAnimation(.sala) { hint = b.take(p) } } } }
        } else if UIAccessibility.isVoiceOverRunning { BigButton(title: L("Fatto")) { withAnimation(.sala) { b.settle() } } }
    }
    private func light() { withAnimation(.sala) { b.on = true }; Notebook.shared.edit { $0.feats.insert("officina." + kind.rawValue) } }
}
