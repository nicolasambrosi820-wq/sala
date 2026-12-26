import ARKit
import AVKit
import SceneKit
import SwiftUI

// Il video da mandare e il rack a grandezza vera. Il video si disegna fotogramma per fotogramma, quindi viene fluido anche se il telefono ci mette un po'.

@MainActor @Observable final class Clip {
    static let shared = Clip()
    private(set) var done = 0.0
    private(set) var busy = false
    private(set) var url: URL?
    private(set) var failed = false
    @ObservationIgnored private var job: Task<Void, Never>?
    static let size = CGSize(width: 1080, height: 1920), fps = 30, seconds = 10.0
    func start(_ s: Store) { guard !busy else { return }; busy = true; done = 0; url = nil; failed = false; job = Task { let u = await run(s); url = u; failed = u == nil && !Task.isCancelled; busy = false } }
    func stop() { job?.cancel() }

    private func run(_ s: Store) async -> URL? {
        guard let room = s.stage?(), let dev = MTLCreateSystemDefaultDevice() else { return nil }; let p = s.project, to = URL.temporaryDirectory.appending(path: "Sala.mp4"); try? FileManager.default.removeItem(at: to)
        guard let w = try? AVAssetWriter(outputURL: to, fileType: .mp4) else { return nil }; let W = Int(Clip.size.width), H = Int(Clip.size.height)
        let i = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H, AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 12_000_000]]); i.expectsMediaDataInRealTime = false
        let a = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: i, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H])
        guard w.canAdd(i) else { return nil }; w.add(i); guard w.startWriting() else { return nil }; w.startSession(atSourceTime: .zero)
        let hall = Hall(room, dev), deck = Close(p, dev), cut = deck == nil ? Clip.seconds : 5.2, n = Int(Clip.seconds) * Clip.fps; defer { hall.end() }
        let title = p.speaker.label, disc = Notebook.shared.book.records.first { $0.id == Notebook.shared.book.on }?.name ?? ""
        for k in 0..<n {
            if Task.isCancelled { w.cancelWriting(); return nil }; let t = Double(k) / Double(Clip.fps); let shot = t < cut ? hall.shot(t, t / cut) : deck!.shot(t, (t - cut) / (Clip.seconds - cut))
            // Tra una scena e l'altra, e alla fine, una dissolvenza breve dal nero.
            let edge = min(t < cut ? t : t - cut, t < cut && deck != nil ? cut - t : Clip.seconds - t), dark = max(0, 1 - edge / 0.28)
            guard let pool = a.pixelBufferPool, let b = Clip.paint(shot, pool, t < cut ? title : disc, dark) else { w.cancelWriting(); return nil }
            var tries = 0; while !i.isReadyForMoreMediaData, tries < 2000 { tries += 1; try? await Task.sleep(for: .milliseconds(4)) }
            guard i.isReadyForMoreMediaData, a.append(b, withPresentationTime: CMTime(value: CMTimeValue(k), timescale: CMTimeScale(Clip.fps))) else { w.cancelWriting(); return nil }
            done = Double(k + 1) / Double(n); await Task.yield(); if k % 6 == 5 { try? await Task.sleep(for: .milliseconds(8)) }
        }
        i.markAsFinished(); await w.finishWriting(); return w.status == .completed ? to : nil
    }
    private static func paint(_ i: UIImage, _ pool: CVPixelBufferPool, _ text: String, _ dark: Double) -> CVPixelBuffer? {
        var o: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, pool, &o); guard let b = o, let c = i.cgImage else { return nil }; CVPixelBufferLockBaseAddress(b, []); defer { CVPixelBufferUnlockBaseAddress(b, []) }
        let W = CVPixelBufferGetWidth(b), H = CVPixelBufferGetHeight(b); guard let g = CGContext(data: CVPixelBufferGetBaseAddress(b), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(b), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let all = CGRect(x: 0, y: 0, width: W, height: H); g.interpolationQuality = .none; g.draw(c, in: all); g.translateBy(x: 0, y: CGFloat(H)); g.scaleBy(x: 1, y: -1); UIGraphicsPushContext(g); defer { UIGraphicsPopContext() }
        let night = Surf.night, ink: UIColor = night ? .white : .black, m = NSMutableParagraphStyle(); m.alignment = .center; m.lineBreakMode = .byTruncatingTail
        if !text.isEmpty { (text as NSString).draw(in: CGRect(x: 60, y: H - 250, width: W - 120, height: 70), withAttributes: [.font: UIFont.systemFont(ofSize: 50, weight: .bold), .foregroundColor: ink, .paragraphStyle: m]) }
        ("Sala" as NSString).draw(in: CGRect(x: 60, y: H - 175, width: W - 120, height: 50), withAttributes: [.font: UIFont.systemFont(ofSize: 34, weight: .semibold), .foregroundColor: ink.withAlphaComponent(0.5), .paragraphStyle: m])
        if dark > 0 { UIColor.black.withAlphaComponent(dark).setFill(); g.fill(all) }; return b
    }
    static func ease(_ t: Double) -> Double { let x = max(0, min(1, t)); return x * x * (3 - 2 * x) }

    /// La sala che gira piano: è la stessa vista dell'app, ripresa in verticale.
    @MainActor private final class Hall {
        let v: StageView, r: SCNRenderer, cam = SCNNode(), az: Double, inset: Double, side: Double
        init(_ v: StageView, _ d: any MTLDevice) { self.v = v; r = SCNRenderer(device: d, options: nil); r.scene = v.scene; az = v.az; inset = v.sunk; side = v.flank; cam.camera = SCNCamera(); v.scene?.rootNode.addChildNode(cam); r.pointOfView = cam; v.setInset(0, side: 0, animated: false) }
        func shot(_ t: Double, _ k: Double) -> UIImage {
            v.az = az - 0.34 + 0.68 * Clip.ease(k); v.place(); let e = v.rig, a = Double(v.bounds.width) / max(1, Double(v.bounds.height)), want = Double(Clip.size.width / Clip.size.height)
            SCNTransaction.begin(); SCNTransaction.disableActions = true; cam.transform = e.transform; if let c = e.camera, let o = cam.camera { o.projectionDirection = .vertical; o.zNear = c.zNear; o.zFar = c.zFar; o.categoryBitMask = c.categoryBitMask; o.wantsHDR = c.wantsHDR; let half = tan(Double(c.fieldOfView) * .pi / 360) * max(1, a / want); o.fieldOfView = CGFloat(atan(half) * 360 / .pi) }; SCNTransaction.commit(); SCNTransaction.flush()
            return r.snapshot(atTime: t, with: Clip.size, antialiasingMode: .multisampling4X)
        }
        func end() { cam.removeFromParentNode(); v.az = az; v.setInset(inset, side: side, animated: false); v.place() }
    }
    /// Il giradischi da vicino: il disco si posa, il braccio arriva e la puntina scende.
    @MainActor private final class Close {
        let v = RackView(), r: SCNRenderer, cam = SCNNode(), disc: SCNNode, arm: SCNNode, plate: [SCNNode], home: SCNVector3, rest: Float, mid: SCNVector3
        init?(_ p: Project, _ d: any MTLDevice) {
            guard let f = p.room.furniture.first(where: { $0.racks.contains(.giradischi) }) else { return nil }; v.frame = CGRect(x: 0, y: 0, width: 360, height: 640); v.night(Surf.night)
            v.show(f, p, back: false, wire: nil, slot: nil, vinyl: Notebook.shared.vinyl ?? Vinyl(id: UUID(), hue: 0x7A4E31, cover: nil))
            guard let a = v.world.childNode(withName: "disco", recursively: true), let b = v.world.childNode(withName: "braccio", recursively: true) else { return nil }
            disc = a; arm = b; home = a.position; rest = b.position.y; mid = a.worldPosition; var l: [SCNNode] = []; v.world.enumerateChildNodes { n, _ in if n.name == "piatto" { n.removeAllActions(); l.append(n) } }; plate = l; b.removeAllActions()
            r = SCNRenderer(device: d, options: nil); r.scene = v.scene; let c = SCNCamera(); c.projectionDirection = .vertical; c.fieldOfView = 34; c.zNear = 0.1; c.zFar = 20; cam.camera = c; v.scene?.rootNode.addChildNode(cam); r.pointOfView = cam
        }
        func shot(_ t: Double, _ k: Double) -> UIImage {
            let down: Double = Clip.ease(k / 0.34), swing: Double = Clip.ease((k - 0.40) / 0.26), drop: Double = Clip.ease((k - 0.68) / 0.14), up: Double = Clip.ease((k - 0.36) / 0.06), lift: Double = 0.009 * (up - drop), turn: Double = max(0, k - 0.34) * 16.755
            let dy: Double = Double(home.y) + (1 - down) * 0.16, dz: Double = Double(home.z) + (1 - down) * 0.10
            SCNTransaction.begin(); SCNTransaction.disableActions = true
            disc.position = SCNVector3(Double(home.x), dy, dz); for n in plate { n.eulerAngles.y = Float(-turn) }; arm.eulerAngles.y = Float(0.06 + (Objects3D.lead - 0.06) * swing); arm.position.y = rest + Float(lift)
            let q: Double = Clip.ease(k), az: Double = 0.62 - 0.34 * q, el: Double = 0.62 - 0.14 * q, far: Double = 1.55 - 0.42 * q, x: Double = Double(mid.x) + 0.05, y = Double(mid.y), z = Double(mid.z), flat: Double = far * cos(el), cx: Double = x + flat * sin(az), cy: Double = y + far * sin(el), cz: Double = z + flat * cos(az); cam.position = SCNVector3(cx, cy, cz); cam.look(at: SCNVector3(x, y - 0.02, z)); SCNTransaction.commit(); SCNTransaction.flush()
            return r.snapshot(atTime: t, with: Clip.size, antialiasingMode: .multisampling4X)
        }
    }
}
struct ClipPage: View {
    @Environment(Store.self) private var store
    @State private var player: AVPlayer?
    private var clip: Clip { .shared }
    var body: some View {
        Page(title: L("Video da condividere")) {
            if let u = clip.url {
                Section { VideoPlayer(player: player).aspectRatio(9 / 16, contentMode: .fit).frame(maxHeight: 420).clipShape(.rect(cornerRadius: 16)).frame(maxWidth: .infinity) }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                Section { ShareLink(item: u) { Label(L("Condividi"), systemImage: "square.and.arrow.up") }; Button(L("Rifallo"), systemImage: "arrow.clockwise") { player?.pause(); player = nil; clip.start(store) } }
            } else if clip.busy {
                Section { VStack(alignment: .leading, spacing: 10) { Text(L("Lo sto disegnando: \(Int(clip.done * 100))%")).font(.body.weight(.semibold)).monospacedDigit(); ProgressView(value: clip.done).tint(Theme.blue); Text(L("Resta su questa pagina.")).font(.footnote).foregroundStyle(Theme.soft) }.padding(.vertical, 4) }
            } else {
                Section { MainButton(title: L("Crea il video"), icon: "film") { clip.start(store) } } footer: { Text(clip.failed ? L("Non è venuto: riprova.") : L("Dieci secondi in verticale: la tua sala che gira e, se hai un giradischi, il disco che si posa. Senza musica: aggiungila dove lo pubblichi.")).font(.footnote).foregroundStyle(clip.failed ? Theme.ember : Theme.soft) }
            }
        }
        .onChange(of: clip.url, initial: true) { _, u in player = u.map { AVPlayer(url: $0) }; player?.play() }.onDisappear { player?.pause(); clip.stop() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; if CommandLine.arguments.contains("video_fatto") { DispatchQueue.main.asyncAfter(deadline: .now() + 2) { clip.start(store) } } }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

// MARK: Il rack a casa tua
struct RackAR: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var ready = false
    @State private var placed = false
    static var can: Bool { ARWorldTrackingConfiguration.isSupported }
    var body: some View {
        ZStack(alignment: .bottom) {
            if let f = store.project.rack { Stand(f: f, p: store.project, ready: $ready, placed: $placed).ignoresSafeArea() }
            VStack(alignment: .leading, spacing: 4) {
                Text(!ready ? L("Inquadra il pavimento") : placed ? L("È a grandezza vera") : L("Tocca dove metterlo")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                Text(!ready ? L("Muovi piano il telefono finché non lo riconosco.") : placed ? L("Trascinalo per spostarlo, giralo con due dita, poi giraci intorno.") : L("Un punto libero del pavimento, vicino al muro.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            }.padding(20).frame(maxWidth: 560, alignment: .leading).glassEffect(.regular, in: .rect(cornerRadius: Theme.round)).padding(16)
        }
        .overlay(alignment: .topTrailing) { Button { dismiss() } label: { Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain).padding(16).accessibilityLabel(Text(L("Chiudi"))) }
        .sensoryFeedback(.impact(weight: .medium), trigger: placed)
    }
}
private struct Stand: UIViewRepresentable {
    var f: Furniture, p: Project
    @Binding var ready: Bool
    @Binding var placed: Bool
    func makeCoordinator() -> Boss { Boss(self) }
    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView(), b = context.coordinator; v.delegate = b; v.automaticallyUpdatesLighting = true; v.antialiasingMode = .multisampling4X; let c = ARWorldTrackingConfiguration(); c.planeDetection = [.horizontal]; c.environmentTexturing = .automatic; v.session.run(c); b.view = v
        v.addGestureRecognizer(UITapGestureRecognizer(target: b, action: #selector(Boss.tap))); let m = UIPanGestureRecognizer(target: b, action: #selector(Boss.move)); m.maximumNumberOfTouches = 1; v.addGestureRecognizer(m); v.addGestureRecognizer(UIRotationGestureRecognizer(target: b, action: #selector(Boss.turn))); return v
    }
    func updateUIView(_ v: ARSCNView, context: Context) { context.coordinator.me = self }
    static func dismantleUIView(_ v: ARSCNView, coordinator: Boss) { v.session.pause() }
    final class Boss: NSObject, ARSCNViewDelegate {
        var me: Stand; weak var view: ARSCNView?; private var seen = false, rack: SCNNode?
        init(_ s: Stand) { me = s }
        func renderer(_ renderer: any SCNSceneRenderer, didAdd node: SCNNode, for anchor: ARAnchor) { guard let p = anchor as? ARPlaneAnchor, p.alignment == .horizontal else { return }; DispatchQueue.main.async { if !self.seen { self.seen = true; self.me.ready = true } } }
        private func floor(_ q: CGPoint) -> SIMD3<Float>? { guard let v = view, let r = v.raycastQuery(from: q, allowing: .existingPlaneInfinite, alignment: .horizontal), let h = v.session.raycast(r).min(by: { $0.worldTransform.columns.3.y < $1.worldTransform.columns.3.y }) else { return nil }; let c = h.worldTransform.columns.3; return SIMD3(c.x, c.y, c.z) }
        /// Il mobile con tutto dentro e la sua ombra per terra.
        @MainActor private func build() -> SCNNode {
            let v = RackView(), o = SCNNode(); v.frame = CGRect(x: 0, y: 0, width: 360, height: 640); v.night(false); v.show(me.f, me.p, back: false, wire: nil, slot: nil, vinyl: Notebook.shared.vinyl); for n in v.world.childNodes { n.removeFromParentNode(); o.addChildNode(n) }
            let g = SCNPlane(width: 4, height: 4), m = SCNMaterial(); m.lightingModel = .shadowOnly; g.materials = [m]; let s = SCNNode(geometry: g); s.eulerAngles.x = -.pi / 2; s.castsShadow = false; o.addChildNode(s)
            let l = SCNLight(); l.type = .directional; l.intensity = 500; l.castsShadow = true; l.shadowMode = .deferred; l.shadowRadius = 10; l.shadowSampleCount = 16; l.shadowMapSize = CGSize(width: 2048, height: 2048); l.shadowColor = UIColor(white: 0, alpha: 0.45); l.orthographicScale = 1.6; l.zFar = 8; let k = SCNNode(); k.light = l; k.position = SCNVector3(-1, 3, 1.4); k.look(at: SCNVector3(0, 0.3, 0)); o.addChildNode(k); return o
        }
        @MainActor @objc func tap(_ g: UITapGestureRecognizer) {
            guard rack == nil, let v = view, let w = floor(g.location(in: v)) else { return }; let n = build(); n.simdPosition = w; if let e = v.pointOfView?.simdWorldPosition { n.eulerAngles.y = atan2(e.x - w.x, e.z - w.z) }; v.scene.rootNode.addChildNode(n); rack = n; me.placed = true
        }
        @MainActor @objc func move(_ g: UIPanGestureRecognizer) { guard let v = view, let n = rack, let w = floor(g.location(in: v)) else { return }; n.simdPosition = w }
        @MainActor @objc func turn(_ g: UIRotationGestureRecognizer) { rack?.eulerAngles.y -= Float(g.rotation); g.rotation = 0 }
    }
}
