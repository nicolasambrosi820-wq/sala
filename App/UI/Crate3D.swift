import SceneKit
import SwiftUI

// Lo scaffale dei dischi in 3D: i dorsi in fila, si sfogliano di lato e quello scelto si tira fuori col dito.

final class CrateView: SCNView {
    /// VoiceOver non deve entrare nei pezzi 3D: mentre la scena cambia li legge a metà e l'app si chiude. Le voci stanno nei pulsanti.
    override var accessibilityElementsHidden: Bool { get { true } set {} }
    override var accessibilityElements: [Any]? { get { [] } set {} }
    override func accessibilityElementCount() -> Int { 0 }
    var onAt: (Int) -> Void = { _ in }, onOut: (Bool) -> Void = { _ in }
    private var list: [Record] = [], nodes: [UUID: SCNNode] = [:], media = Media.vinile, built = false
    private let cam = SCNNode(), row = SCNNode(), sun = SCNNode(), wood = SCNNode()
    /// Dove sei nella fila, dove vuoi arrivare, e quanto è uscito il disco: 0 dentro, 1 davanti a te.
    private var at = 0.0, goal = 0.0, pull = 0.0, pullGoal = 0.0, link: CADisplayLink?, last = 0.0, grab = 0.0, sideways: Bool?
    private var dims: (w: Double, h: Double, t: Double) { switch media { case .vinile: (0.315, 0.315, 0.011); case .cd: (0.142, 0.125, 0.0104); case .cassetta: (0.07, 0.109, 0.0165) } }
    init() {
        super.init(frame: .zero, options: nil); let s = SCNScene(); scene = s; antialiasingMode = .multisampling4X; rendersContinuously = false; isPlaying = false; autoenablesDefaultLighting = false; isOpaque = true
        s.lightingEnvironment.contents = Surf.studio; s.lightingEnvironment.intensity = 0.9; let c = SCNCamera(); c.projectionDirection = .vertical; c.zNear = 0.05; c.zFar = 12; cam.camera = c; s.rootNode.addChildNode(cam); pointOfView = cam; s.rootNode.addChildNode(row); s.rootNode.addChildNode(wood)
        let l = SCNLight(); l.type = .directional; l.intensity = 620; l.castsShadow = true; l.shadowRadius = 6; l.shadowSampleCount = 12; l.shadowMapSize = CGSize(width: 1024, height: 1024); l.shadowColor = UIColor(white: 0, alpha: 0.35); l.orthographicScale = 0.6; l.zFar = 4; sun.light = l; sun.position = SCNVector3(-0.5, 1.5, 1.4); sun.look(at: SCNVector3(0, 0.1, 0)); s.rootNode.addChildNode(sun)
        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(pan))); addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tap)))
    }
    required init?(coder: NSCoder) { fatalError() }
    func show(_ l: [Record], _ m: Media, at k: Int, night: Bool) {
        let paper = Theme.stage(night); backgroundColor = paper; scene?.background.contents = paper; Gloss.current = .studio
        if m != media || !built { media = m; built = true; at = Double(k); goal = at; pull = 0; pullGoal = 0; for n in nodes.values { n.removeFromParentNode() }; nodes = [:]; shelf() }
        if l != list { list = l; goal = max(0, min(Double(max(0, l.count - 1)), goal)); at = max(0, min(Double(max(0, l.count - 1)), at)) }
        lay()
    }
    func move(to k: Int) { goal = Double(max(0, min(list.count - 1, k))); pullGoal = 0; start() }
    func put(out: Bool) { pullGoal = out ? 1 : 0; start() }
    override func layoutSubviews() { super.layoutSubviews(); aim(); setNeedsDisplay() }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { link?.invalidate(); link = nil } }
    /// Lo scaffale: due assi e il fondo. È più largo di quanto si vede.
    private func shelf() {
        wood.childNodes.forEach { $0.removeFromParentNode() }; let s = Gloss.studio, d = dims, m = Dress.wood("7A4E31").map { s.skin(0xFFFFFF, 0.4, map: $0, zoom: 1.2) } ?? s.skin(0x7A4E31, 0.4), W = 4.0, deep = d.w + 0.05, top = d.h * 1.16 + 0.02
        wood.addChildNode(.box(W, 0.025, deep, 0.003, m, 0, -0.0125, -d.w / 2)); wood.addChildNode(.box(W, 0.025, deep, 0.003, m, 0, top + 0.0125, -d.w / 2)); wood.addChildNode(.box(W, top + 0.05, 0.012, 0.001, s.skin(0x4B3020, 0.6), 0, top / 2, -d.w - 0.026))
    }
    /// Il telefono in piedi vede poco di lato: si sta alla distanza che fa entrare il disco scelto intero.
    private func aim() {
        let d = dims, high = max(1, Double(bounds.height)), asp: Double = max(0.2, Double(bounds.width) / high)
        let tall: Double = d.h * 1.75, wide: Double = max(d.w, d.h) * 1.62, need: Double = max(tall, wide / asp), half: Double = tan(15 * Double.pi / 180), far: Double = need / 2 / half + 0.12, eye: Double = d.h * 0.62 + far * 0.1
        cam.camera?.fieldOfView = 30; cam.position = SCNVector3(0, eye, far); cam.look(at: SCNVector3(0, d.h * 0.52, 0))
    }
    private func make(_ r: Record) -> SCNNode {
        let d = dims, s = Gloss.studio, b = SCNBox(width: d.t * 0.93, height: d.h, length: d.w, chamferRadius: 0.0006); func skin(_ i: UIImage) -> SCNMaterial { let m = s.skin(0xFFFFFF, 0.45); m.diffuse.contents = i; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8; return m }
        let body = s.skin(r.hue, 0.5), page = s.skin(0xE9E4DA, 0.7); b.materials = [skin(CrateView.spine(r, d.h / d.t)), skin(Objects3D.front(r)), body, body, page, page]; let n = SCNNode(geometry: b); n.name = r.id.uuidString; return n
    }
    /// Il dorso: titolo e artista scritti lungo il disco, sul colore della copertina.
    private static func spine(_ r: Record, _ long: Double) -> UIImage {
        let H = 1024.0, W = max(36, H / long), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: f).image { x in
            let g = x.cgContext, red = Double(r.hue >> 16 & 255), green = Double(r.hue >> 8 & 255), blue = Double(r.hue & 255), lum: Double = red * 0.3 + green * 0.59 + blue * 0.11, light = lum > 150; UIColor(hex: r.hue).setFill(); g.fill(CGRect(x: 0, y: 0, width: W, height: H)); g.translateBy(x: W, y: 0); g.rotate(by: .pi / 2)
            let ink: UIColor = light ? .black : .white, size = W * 0.62, y = (W - size * 1.2) / 2, bold: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: .bold), .foregroundColor: ink], thin: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: .regular), .foregroundColor: ink.withAlphaComponent(0.75)]
            let t = r.name as NSString, room = H - 80; t.draw(in: CGRect(x: 40, y: y, width: room, height: size * 1.25), withAttributes: bold); let used = Double(t.size(withAttributes: bold).width); if used < room - 120, !r.artist.isEmpty { (r.artist as NSString).draw(in: CGRect(x: 40 + used + 30, y: y, width: room - used - 30, height: size * 1.25), withAttributes: thin) }
        }
    }
    /// Si montano solo i dischi vicini: la fila può essere lunga quanto vuoi.
    private func lay() {
        let d = dims, near = 34, mid = Int(at.rounded()); var keep = Set<UUID>(); SCNTransaction.begin(); SCNTransaction.disableActions = true; defer { SCNTransaction.commit(); setNeedsDisplay() }
        for k in max(0, mid - near)..<max(0, min(list.count, mid + near + 1)) where k >= 0 {
            let r = list[k]; keep.insert(r.id); let n: SCNNode; if let old = nodes[r.id] { n = old } else { n = make(r); nodes[r.id] = n; row.addChildNode(n) }
            let off: Double = Double(k) - at, here: Double = max(0, 1 - abs(off)), mine: Double = k == Int(goal.rounded()) ? pull : 0
            // I vicini si scostano un po': il disco scelto si vede e si prende bene.
            let near1: Double = max(-1, min(1, off)), x: Double = (off + near1 * 0.55) * d.t, e: Double = mine * mine * (3 - 2 * mine), turn: Double = max(0, (e - 0.72) / 0.28)
            let px: Double = x * (1 - e), py: Double = d.h / 2 + 0.0005 + e * 0.012, pz: Double = -d.w / 2 + here * 0.018 + e * d.w * 1.35
            n.position = SCNVector3(px, py, pz); n.eulerAngles = SCNVector3(0, -turn * .pi / 2, 0)
        }
        for (i, n) in nodes where !keep.contains(i) { n.removeFromParentNode(); nodes[i] = nil }
    }
    private func start() {
        guard link == nil else { return }; if UIAccessibility.isReduceMotionEnabled { at = goal; pull = pullGoal; lay(); onAt(Int(goal)); onOut(pullGoal > 0.5); return }
        let l = CADisplayLink(target: self, selector: #selector(tick)); l.add(to: .main, forMode: .common); link = l; last = 0
    }
    @objc private func tick(_ l: CADisplayLink) {
        let dt = last > 0 ? min(0.05, l.timestamp - last) : 1 / 60; last = l.timestamp; let k = 1 - exp(-dt * 11), j = 1 - exp(-dt * 7); at += (goal - at) * k; pull += (pullGoal - pull) * j; lay()
        if abs(goal - at) < 0.002, abs(pullGoal - pull) < 0.002 { at = goal; pull = pullGoal; lay(); link?.invalidate(); link = nil }
    }
    private func pick(_ v: Double) { let g = max(0, min(Double(max(0, list.count - 1)), v)); if Int(g.rounded()) != Int(goal.rounded()) { onAt(Int(g.rounded())); UISelectionFeedbackGenerator().selectionChanged() }; goal = g }
    @objc private func pan(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: self), v = g.velocity(in: self), unit = max(40, Double(bounds.width)) / 16
        switch g.state {
        case .began: sideways = nil; grab = goal
        case .changed:
            if sideways == nil, hypot(t.x, t.y) > 8 { sideways = pullGoal < 0.5 && abs(t.x) > abs(t.y); if sideways == false { goal = goal.rounded(); grab = pullGoal } }
            if sideways == true { pick(grab - Double(t.x) / unit); start() } else if sideways == false { pullGoal = max(0, min(1, grab + Double(t.y) / max(1, Double(bounds.height) * 0.34))); start() }
        case .ended, .cancelled:
            if sideways == true { pick((goal - Double(v.x) / unit * 0.22).rounded()); start() }
            else if sideways == false { let out = pullGoal + Double(v.y) / 2400 > 0.5; pullGoal = out ? 1 : 0; onOut(out); if out { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }; start() }
        default: break
        }
    }
    @objc private func tap(_ g: UITapGestureRecognizer) {
        if pullGoal > 0.5 { return }; let h = hitTest(g.location(in: self), options: nil).lazy.compactMap { h in self.list.firstIndex { $0.id.uuidString == h.node.name } }.first; if let h { pick(Double(h)); start() }
    }
}
struct CrateStage: UIViewRepresentable {
    var list: [Record], media: Media
    @Binding var at: Int
    @Binding var out: Bool
    @Environment(\.colorScheme) private var scheme
    final class Memo { var at = 0, out = false }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> CrateView { let v = CrateView(), m = context.coordinator; m.at = at; v.onAt = { k in m.at = k; DispatchQueue.main.async { at = k } }; v.onOut = { o in m.out = o; DispatchQueue.main.async { withAnimation(.sala) { out = o } } }; v.show(list, media, at: at, night: scheme == .dark); return v }
    func updateUIView(_ v: CrateView, context: Context) {
        let m = context.coordinator; v.show(list, media, at: at, night: scheme == .dark); if m.at != at { m.at = at; v.move(to: at) }; if m.out != out { m.out = out; v.put(out: out) }
    }
}
/// Tutto lo schermo per lo scaffale: si sfoglia, si tira fuori un disco, si mette su.
struct CrateRoom: View {
    let media: Media, start: Int
    let play: (Record) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var at = 0
    @State private var out = false
    @State private var ready = false
    private var list: [Record] { Notebook.shared.book.pick(media, "", .nuovi).reversed() }
    var body: some View {
        let l = list, r = l.indices.contains(at) ? l[at] : nil
        ZStack(alignment: .bottom) {
            if ready { CrateStage(list: l, media: media, at: $at, out: $out).ignoresSafeArea().accessibilityElement().accessibilityLabel(Text(media.name)).accessibilityValue(Text(r.map { $0.name + ", " + $0.artist } ?? "")).accessibilityAdjustableAction { d in at = max(0, min(l.count - 1, at + (d == .increment ? 1 : -1))) } }
            if let r {
                VStack(spacing: 14) {
                    VStack(spacing: 3) { Text(r.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(2); if !r.artist.isEmpty { Text(r.artist).font(.body).foregroundStyle(Theme.soft).lineLimit(1) } }.multilineTextAlignment(.center)
                    if out { HStack(spacing: 10) { BigButton(title: media == .vinile ? L("Metti sul piatto") : media == .cd ? L("Metti nel lettore") : L("Metti nella piastra"), icon: media.icon) { dismiss(); play(r) }; RoundKey(icon: "arrow.uturn.up", name: L("Rimettilo a posto")) { withAnimation(.sala) { out = false } } } }
                    else { Text(L("Scorri di lato, poi tiralo giù per prenderlo.")).font(.subheadline).foregroundStyle(Theme.soft); Button(L("Tira fuori")) { withAnimation(.sala) { out = true } }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 36).opacity(UIAccessibility.isVoiceOverRunning ? 1 : 0).accessibilityHidden(!UIAccessibility.isVoiceOverRunning).frame(height: UIAccessibility.isVoiceOverRunning ? 36 : 0) }
                }.padding(.horizontal, 22).padding(.bottom, 26).frame(maxWidth: 560).animation(.sala, value: out)
            }
        }
        .background(Theme.back.ignoresSafeArea()).overlay(alignment: .topTrailing) { CloseKey { dismiss() }.padding(16).accessibilityLabel(Text(L("Chiudi"))) }
        .onAppear { at = start; ready = true; if CommandLine.arguments.contains("scaffale_fuori") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { out = true } } }
    }
}
extension Objects3D {
    /// La copertina con la sua forma: quella della cassetta è stretta e alta.
    static func front(_ r: Record) -> UIImage { let i = sleeve(r); return r.kind.shape < 0.99 ? fill(i, CGSize(width: 512 * r.kind.shape, height: 512)) : i }
}
