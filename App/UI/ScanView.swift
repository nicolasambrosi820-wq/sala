import ARKit
import SwiftUI
#if canImport(RoomPlan) && !targetEnvironment(simulator)
import RoomPlan
#endif

/// La stanza camminando: serve un telefono col sensore LiDAR. Gli altri usano le foto o il metro.
struct ScanView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var found: (plan: Recipe.Plan, exact: Bool)?
    @State private var ending = false
    @State private var problem: String?
    static var can: Bool {
        #if canImport(RoomPlan) && !targetEnvironment(simulator)
        RoomCaptureSession.isSupported
        #else
        false
        #endif
    }
    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.back.ignoresSafeArea()
            if let f = found { result(f) } else {
                #if canImport(RoomPlan) && !targetEnvironment(simulator)
                Capture(stop: ending) { r in if let s = r, let p = s.plan() { withAnimation { found = p } } else { problem = L("Non ho visto abbastanza muri. Riprova girando piano tutta la stanza."); ending = false } }.ignoresSafeArea()
                #endif
                VStack(spacing: 12) {
                    if let p = problem { Text(p).font(.subheadline.weight(.medium)).multilineTextAlignment(.center) }
                    BigButton(title: problem == nil ? L("Ho finito") : L("Riprova"), busy: ending && problem == nil) { if problem == nil { ending = true } else { problem = nil } }
                }.padding(16).glassEffect(.regular, in: .rect(cornerRadius: Theme.round)).padding(16)
            }
        }
        .overlay(alignment: .topTrailing) { Button { dismiss() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain).padding(16).accessibilityLabel(Text(L("Chiudi"))) }
    }
    private func result(_ f: (plan: Recipe.Plan, exact: Bool)) -> some View {
        let z = f.plan.size, r = f.plan.room
        return VStack(alignment: .leading, spacing: 14) {
            Spacer(); Text("\(Units.long(z.w)) × \(Units.long(z.d))").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.ink); Text(L("Soffitto a \(Units.long(z.h)), \(r.openings.count) fra porte e finestre, \(r.furniture.count) mobili.")).foregroundStyle(Theme.soft)
            if !f.exact { Label(L("Non ho visto tutti gli angoli: ho messo il rettangolo che li contiene. Controlla la forma in Stanza."), systemImage: "exclamationmark.triangle").font(.subheadline).foregroundStyle(Theme.near) }
            Spacer(); BigButton(title: L("Usa questa stanza"), icon: "checkmark") { store.edit { $0.adopt(f.plan) }; store.mark("stanza"); if store.project.ask == 0 { store.ask(1) }; dismiss() }
            BigButton(title: L("Rifai la scansione"), main: false) { withAnimation { found = nil }; ending = false }
        }.padding(24).frame(maxWidth: 560)
    }
}
#if canImport(RoomPlan) && !targetEnvironment(simulator)
private struct Capture: UIViewRepresentable {
    var stop: Bool
    let done: (Scan?) -> Void
    func makeCoordinator() -> Boss { Boss(done) }
    func makeUIView(context: Context) -> RoomCaptureView { let v = RoomCaptureView(frame: .zero); v.delegate = context.coordinator; v.captureSession.run(configuration: RoomCaptureSession.Configuration()); context.coordinator.on = true; return v }
    func updateUIView(_ v: RoomCaptureView, context: Context) { let b = context.coordinator; if stop, b.on { b.on = false; v.captureSession.stop() } else if !stop, !b.on { b.on = true; v.captureSession.run(configuration: RoomCaptureSession.Configuration()) } }
    static func dismantleUIView(_ v: RoomCaptureView, coordinator: Boss) { coordinator.on = false; v.captureSession.stop() }
    @objc(SalaCaptureBoss) final class Boss: NSObject, RoomCaptureViewDelegate {
        var on = false; let done: (Scan?) -> Void
        init(_ d: @escaping (Scan?) -> Void) { done = d; super.init() }
        required init?(coder: NSCoder) { done = { _ in }; super.init() }
        func encode(with coder: NSCoder) {}
        func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool { true }
        func captureView(didPresent processedResult: CapturedRoom, error: Error?) { let s = Scan(processedResult); DispatchQueue.main.async { self.done(s.walls.count > 1 ? s : nil) } }
    }
}
extension Scan {
    init(_ r: CapturedRoom) {
        func at(_ m: simd_float4x4) -> Pt { Pt(x: Double(m.columns.3.x), y: Double(m.columns.3.z)) }
        let low = r.walls.map { Double($0.transform.columns.3.y - $0.dimensions.y / 2) }.min() ?? 0
        func up(_ m: simd_float4x4, _ h: Float) -> Double { max(0, Double(m.columns.3.y - h / 2) - low) }
        self.init(walls: r.walls.map { w in let c = at(w.transform), h = Double(w.dimensions.x) / 2, d = (Double(w.transform.columns.0.x), Double(w.transform.columns.0.z)); return Wall(a: Pt(x: c.x - d.0 * h, y: c.y - d.1 * h), b: Pt(x: c.x + d.0 * h, y: c.y + d.1 * h), h: Double(w.dimensions.y)) })
        func hole(_ s: CapturedRoom.Surface, _ k: Opening.Kind) -> Hole { var open = false; if case .door(let o) = s.category { open = o }; return Hole(kind: k, at: at(s.transform), w: Double(s.dimensions.x), h: Double(s.dimensions.y), z: up(s.transform, s.dimensions.y), open: open) }
        holes = r.doors.map { hole($0, .porta) } + r.windows.map { hole($0, .finestra) } + r.openings.map { hole($0, .varco) }
        things = r.objects.compactMap { o in
            let w = Double(o.dimensions.x), h = Double(o.dimensions.y), d = Double(o.dimensions.z), k: FurnitureKind
            switch o.category { case .sofa: k = w < 1.15 ? .poltrona : .divano; case .chair: k = w > 0.72 ? .poltrona : .sedia; case .bed: k = w > 1.25 ? .lettoDoppio : .letto; case .table: k = .tavolo; case .television: k = .tv; case .fireplace: k = .camino; case .stairs: k = .scala; case .storage, .refrigerator, .washerDryer: k = h < 0.8 ? .mobileTV : h > 1.3 && d < 0.42 ? .libreria : .armadio; default: return nil }
            let z = o.transform.columns.2; return Thing(kind: k, at: at(o.transform), w: w, d: d, h: h, z: up(o.transform, o.dimensions.y), angle: atan2(Double(z.z), Double(z.x)))
        }
    }
}
#endif

/// La mossa disegnata sul pavimento di casa: due angoli del muro dietro le casse e i punti compaiono al loro posto.
struct FloorView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var got: [Pt] = []
    @State private var ready = false
    @State private var say: String?
    static var can: Bool { ARWorldTrackingConfiguration.isSupported }
    private var target: Project { store.project.plan.contains { !$0.done } ? store.project : store.best?.project ?? store.project }
    private var wall: (a: Pt, b: Pt)? {
        let p = target, r = p.room, n = Double(p.speakers.count); guard n > 0 else { return nil }; let sx: Double = p.speakers.reduce(0) { $0 + $1.x }, sy: Double = p.speakers.reduce(0) { $0 + $1.y }; let m = Pt(x: sx / n, y: sy / n), v: (Double, Double) = (m.x - p.ear.x, m.y - p.ear.y)
        // Il muro dietro le casse: quello più vicino fra quelli davanti a chi ascolta.
        var best: (a: Pt, b: Pt)?, near = 9e9
        for k in r.poly.indices {
            let a: Pt = r.poly[k], b: Pt = r.poly[r.next(k)], cx: Double = (a.x + b.x) / 2 - m.x, cy: Double = (a.y + b.y) / 2 - m.y; guard cx * v.0 + cy * v.1 > 0, hypot(a.x - b.x, a.y - b.y) > 0.8 else { continue }
            let d: Double = Sim.segment(m.x, m.y, a, b); if d < near { near = d; best = (a, b) }
        }
        return best
    }
    private var marks: [(name: String, at: Pt, blue: Bool)] { let p = target; return p.speakers.enumerated().map { (p.speakers.count == 1 ? L("Cassa") : $0.offset == 0 ? L("Cassa sinistra") : L("Cassa destra"), $0.element, true) } + p.subs.map { ("Sub", Pt(x: $0.x, y: $0.y), true) } + [(L("Tu"), p.ear, false)] }
    var body: some View {
        ZStack(alignment: .bottom) {
            Floor(marks: placed, touched: got, ready: $ready) { p in tap(p) }.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Text(detail).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                if !got.isEmpty { BigButton(title: L("Ricomincia"), main: false) { withAnimation { got = []; say = nil } } }
            }.padding(20).frame(maxWidth: 560, alignment: .leading).glassEffect(.regular, in: .rect(cornerRadius: Theme.round)).padding(16)
        }
        .overlay(alignment: .topTrailing) { Button { dismiss() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain).padding(16).accessibilityLabel(Text(L("Chiudi"))) }
        .sensoryFeedback(.impact(weight: .medium), trigger: got.count)
    }
    private var pose: Pose? { guard got.count == 2, let w = wall else { return nil }; return Pose(w.a, w.b, seen: got[0], got[1]) }
    private var placed: [(name: String, at: Pt, blue: Bool)] { guard let q = pose else { return [] }; return marks.map { ($0.name, q.place($0.at), $0.blue) } }
    private var title: String { !ready ? L("Inquadra il pavimento") : got.isEmpty ? L("Tocca l'angolo a sinistra") : got.count == 1 ? L("Ora quello a destra") : L("Metti le casse sui cerchi blu") }
    private var detail: String {
        if let say { return say }; if !ready { return L("Muovi piano il telefono finché non lo riconosco.") }
        if got.count < 2 { return L("Guarda il muro dietro le casse: tocca il punto a terra dove finisce.") }
        guard let q = pose else { return "" }; return abs(q.drift) > 0.15 ? L("Il muro è \(Units.long(abs(q.drift))) \(q.drift > 0 ? L("più lungo") : L("più corto")) di come l'hai scritto: controlla le misure della stanza.") : L("Può sbagliare di qualche centimetro: per finire usa il metro.")
    }
    private func tap(_ p: Pt) { guard got.count < 2 else { return }; if let a = got.first, hypot(a.x - p.x, a.y - p.y) < 0.8 { say = L("I due angoli sono troppo vicini."); return }; say = nil; withAnimation { got.append(p) } }
}
private struct Floor: UIViewRepresentable {
    var marks: [(name: String, at: Pt, blue: Bool)], touched: [Pt]
    @Binding var ready: Bool
    let tap: (Pt) -> Void
    func makeCoordinator() -> Boss { Boss(self) }
    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView(); v.delegate = context.coordinator; v.automaticallyUpdatesLighting = true; let c = ARWorldTrackingConfiguration(); c.planeDetection = [.horizontal]; v.session.run(c)
        let g = UITapGestureRecognizer(target: context.coordinator, action: #selector(Boss.hit(_:))); v.addGestureRecognizer(g); context.coordinator.view = v; return v
    }
    func updateUIView(_ v: ARSCNView, context: Context) { context.coordinator.me = self; context.coordinator.draw() }
    static func dismantleUIView(_ v: ARSCNView, coordinator: Boss) { v.session.pause() }
    final class Boss: NSObject, ARSCNViewDelegate {
        var me: Floor; weak var view: ARSCNView?; private var level: Float = 0, seen = false, old = "", all = SCNNode()
        init(_ f: Floor) { me = f }
        func renderer(_ renderer: any SCNSceneRenderer, didAdd node: SCNNode, for anchor: ARAnchor) {
            guard let p = anchor as? ARPlaneAnchor, p.alignment == .horizontal else { return }
            DispatchQueue.main.async { if !self.seen { self.seen = true; self.me.ready = true } }
        }
        @objc func hit(_ g: UITapGestureRecognizer) {
            guard let v = view, let q = v.raycastQuery(from: g.location(in: v), allowing: .existingPlaneInfinite, alignment: .horizontal) else { return }
            // Il pavimento è il piano più basso: un tavolino toccato per sbaglio sposterebbe tutto.
            guard let r = v.session.raycast(q).min(by: { $0.worldTransform.columns.3.y < $1.worldTransform.columns.3.y }) else { return }; let c = r.worldTransform.columns.3; level = c.y; me.tap(Pt(x: Double(c.x), y: Double(c.z)))
        }
        func draw() {
            let key = "\(me.marks.map { "\($0.name)\($0.at.x)\($0.at.y)" })\(me.touched.count)"; guard key != old, let v = view else { return }; old = key; all.removeFromParentNode(); all = SCNNode()
            func disc(_ r: CGFloat, _ c: UIColor, _ p: Pt) -> SCNNode { let g = SCNCylinder(radius: r, height: 0.004); g.radialSegmentCount = 64; let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = c; g.materials = [m]; let n = SCNNode(geometry: g); n.simdPosition = SIMD3(Float(p.x), level + 0.004, Float(p.y)); return n }
            for p in me.touched { all.addChildNode(disc(0.035, .white, p)) }
            let blue = UIColor(hex: 0x0A62DE)
            for m in me.marks {
                all.addChildNode(disc(0.17, (m.blue ? blue : .white).withAlphaComponent(0.35), m.at)); let n = disc(0.05, m.blue ? blue : .white, m.at); n.simdPosition.y += 0.002; all.addChildNode(n)
                let g = SCNPlane(width: 0.42, height: 0.105), k = SCNMaterial(); k.lightingModel = .constant; k.diffuse.contents = Self.tag(m.name); k.isDoubleSided = true; g.materials = [k]; let t = SCNNode(geometry: g); t.simdPosition = SIMD3(Float(m.at.x), level + 0.32, Float(m.at.y)); let b = SCNBillboardConstraint(); b.freeAxes = .Y; t.constraints = [b]; all.addChildNode(t)
            }
            v.scene.rootNode.addChildNode(all)
        }
        private static func tag(_ t: String) -> UIImage {
            let s = CGSize(width: 480, height: 120), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = false
            return UIGraphicsImageRenderer(size: s, format: f).image { _ in UIColor.white.withAlphaComponent(0.94).setFill(); UIBezierPath(roundedRect: CGRect(origin: .zero, size: s), cornerRadius: 60).fill(); let p = NSMutableParagraphStyle(); p.alignment = .center; (t as NSString).draw(in: CGRect(x: 20, y: 30, width: 440, height: 70), withAttributes: [.font: UIFont.systemFont(ofSize: 50, weight: .semibold), .foregroundColor: UIColor.black, .paragraphStyle: p]) }
        }
    }
}
