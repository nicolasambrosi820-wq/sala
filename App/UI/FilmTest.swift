import AVFoundation
import CoreMotion
import SceneKit
import SwiftUI

/// Una scena in corso: quando è partita e su quali casse.
struct Show: Equatable { var scene: FilmScene; var rig: Rig; var start: Double; static func == (a: Show, b: Show) -> Bool { a.start == b.start && a.scene == b.scene } }

/// Fa suonare le scene: in cuffia mette ogni tua cassa al suo posto, sull'impianto manda i canali veri.
@Observable final class FilmPlayer {
    enum Out: String, CaseIterable, Identifiable { case cuffie, impianto; var id: String { rawValue }; var name: String { self == .cuffie ? L("In cuffia") : L("Sull'impianto") } }
    var out = Out.cuffie
    private(set) var show: Show?
    private(set) var busy = false
    private(set) var failed: String?
    /// Canali che escono davvero dal telefono.
    private(set) var lanes = 2
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var nodes: [AVAudioPlayerNode] = []
    @ObservationIgnored private var job = 0
    @ObservationIgnored private var watch: [NSObjectProtocol] = []
    init() {
        let c = NotificationCenter.default
        watch.append(c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in self?.stop() })
        watch.append(c.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in
            let why = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt; if why == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { self?.stop() }
        })
    }
    deinit { watch.forEach { NotificationCenter.default.removeObserver($0) } }

    func play(_ s: FilmScene, _ p: Project) {
        stop(); failed = nil; busy = true; job += 1; let j = job, rig = Rig(p), mode = out, fs = 44100.0
        do { let a = AVAudioSession.sharedInstance(); try a.setCategory(.playback, mode: .default, options: []); try a.setActive(true); let most = a.maximumOutputNumberOfChannels, want = mode == .cuffie ? 2 : most >= 8 ? 8 : most >= 6 ? 6 : 2; if want > 2 { try? a.setPreferredOutputNumberOfChannels(want) }; lanes = want } catch { fail(); return }
        let wide = lanes
        DispatchQueue.global(qos: .userInitiated).async {
            let v = Foley.make(s, fs), tracks = mode == .cuffie ? FilmPlayer.voices(s, rig, v, fs) : FilmPlayer.bed(s, rig, v, fs, wide)
            DispatchQueue.main.async { guard j == self.job else { return }; self.busy = false; self.launch(s, rig, tracks, mode, fs) }
        }
    }
    private func fail() { stop(); failed = L("Non riesco ad aprire l'audio. Chiudi le altre app che lo usano e riprova.") }
    func stop() { job += 1; busy = false; let was = engine != nil; nodes.forEach { $0.stop() }; engine?.stop(); nodes = []; engine = nil; show = nil; if was { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }

    /// Una traccia per cassa, col volume che cambia mentre la scena si muove. L'ultima è il sub, se c'è.
    private static func voices(_ s: FilmScene, _ rig: Rig, _ v: (main: [Float], low: [Float]), _ fs: Double) -> [[Float]] {
        let n = v.main.count, step = 256; var o = [[Float]](repeating: [Float](repeating: 0, count: n), count: rig.voices.count); func at(_ i: Int) -> [Double] { let a = s.aim(Double(i) / fs); return rig.gains(a.deg, a.up) }
        var g = at(0), i = 0
        while i < n { let q = at(min(n - 1, i + step)), m = min(step, n - i); for k in o.indices where g[k] > 1e-4 || q[k] > 1e-4 { let a = Float(g[k]), d = Float(q[k] - g[k]) / Float(step); for j in 0..<m { o[k][i + j] = v.main[i + j] * (a + d * Float(j)) } }; g = q; i += step }
        if !rig.subs.isEmpty { o.append(v.low) }; return o
    }
    /// Canali in ordine: sinistra, destra, centrale, LFE, laterali, dietro. Le casse in alto finiscono su quella più vicina sotto.
    private static func bed(_ s: FilmScene, _ rig: Rig, _ v: (main: [Float], low: [Float]), _ fs: Double, _ wide: Int) -> [[Float]] {
        let all = voices(s, rig, v, fs), n = v.main.count; var o = [[Float]](repeating: [Float](repeating: 0, count: n), count: wide)
        func put(_ t: [Float], _ k: Int, _ g: Double) { let a = Float(g); guard a > 0.001 else { return }; for i in 0..<n { o[k][i] += t[i] * a } }
        for (k, q) in rig.voices.enumerated() {
            if wide == 2 { let x = max(-1, min(1, q.deg / 30)), t = (x + 1) * .pi / 4; put(all[k], 0, cos(t)); put(all[k], 1, sin(t)); continue }
            let left = q.deg < 0; switch q.channel { case nil, .tfl, .tfr: put(all[k], left ? 0 : 1, 1); case .c: put(all[k], 2, 1); case .bl, .br, .trl, .trr: put(all[k], wide == 8 ? (left ? 6 : 7) : (left ? 4 : 5), 1); default: put(all[k], left ? 4 : 5, 1) }
        }
        if !rig.subs.isEmpty, let l = all.last { if wide == 2 { put(l, 0, 0.6); put(l, 1, 0.6) } else { put(l, 3, 0.8) } }
        var pk: Float = 0.01; for t in o { for x in t { pk = max(pk, abs(x)) } }; if pk > 0.9 { let g = 0.9 / pk; for k in o.indices { for i in 0..<n { o[k][i] *= g } } }; return o
    }
    private static func buffer(_ t: [[Float]], _ f: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard let n = t.first?.count, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(n)), let d = b.floatChannelData else { return nil }; b.frameLength = AVAudioFrameCount(n)
        for (k, v) in t.enumerated() { v.withUnsafeBufferPointer { if let a = $0.baseAddress { d[k].update(from: a, count: n) } } }; return b
    }
    private func launch(_ s: FilmScene, _ rig: Rig, _ t: [[Float]], _ mode: Out, _ fs: Double) {
        let e = AVAudioEngine(); engine = e; guard let mono = AVAudioFormat(standardFormatWithSampleRate: fs, channels: 1), let two = AVAudioFormat(standardFormatWithSampleRate: fs, channels: 2) else { fail(); return }; var ready: [(AVAudioPlayerNode, AVAudioPCMBuffer)] = []
        if mode == .cuffie {
            let room = AVAudioEnvironmentNode(); e.attach(room); e.connect(room, to: e.mainMixerNode, format: two); room.outputType = .headphones; room.distanceAttenuationParameters.referenceDistance = 100
            for (k, v) in t.enumerated() {
                guard let b = FilmPlayer.buffer([v], mono) else { continue }; let n = AVAudioPlayerNode(); e.attach(n)
                if k < rig.voices.count { e.connect(n, to: room, format: mono); n.renderingAlgorithm = .HRTFHQ; let d = rig.voices[k].at - rig.ear, f = rig.front; n.position = AVAudio3DPoint(x: Float(-f.y * d.x + f.x * d.y), y: Float(d.z), z: Float(-(f.x * d.x + f.y * d.y))); n.volume = 0.8 } else { e.connect(n, to: e.mainMixerNode, format: mono); n.volume = 0.7 }
                ready.append((n, b))
            }
        } else {
            let many = t.count > 2 ? AVAudioChannelLayout(layoutTag: t.count == 8 ? kAudioChannelLayoutTag_MPEG_7_1_C : kAudioChannelLayoutTag_MPEG_5_1_A).map { AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: fs, interleaved: false, channelLayout: $0) } : nil, f = many ?? two
            guard let b = FilmPlayer.buffer(t, f) else { fail(); return }; let n = AVAudioPlayerNode(); e.attach(n); if many != nil { e.connect(e.mainMixerNode, to: e.outputNode, format: f) }; e.connect(n, to: e.mainMixerNode, format: f); ready.append((n, b))
        }
        do { try e.start() } catch { fail(); return }
        nodes = ready.map(\.0); let wait = 0.25, t0 = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: wait)), j = job
        for (n, b) in ready { n.scheduleBuffer(b, at: nil) ; n.play(at: t0) }
        show = Show(scene: s, rig: rig, start: CACurrentMediaTime() + wait)
        DispatchQueue.main.asyncAfter(deadline: .now() + wait + s.seconds + 0.2) { [weak self] in guard let self, self.job == j else { return }; self.stop() }
    }
}

/// Muovendo l'iPad o l'iPhone ti guardi intorno. Conta solo quanto lo giri da quando inizi.
final class Gyro {
    private let m = CMMotionManager(); private var zero: (Double, Double)?
    func start(_ f: @escaping (Double, Double) -> Void) {
        guard m.isDeviceMotionAvailable else { return }; zero = nil; m.deviceMotionUpdateInterval = 1 / 60
        m.startDeviceMotionUpdates(to: .main) { [weak self] d, _ in
            guard let self, let q = d?.attitude.quaternion else { return }
            // Dove guarda il retro del telefono, rispetto al pavimento.
            let x = -2 * (q.x * q.z + q.w * q.y), y = -2 * (q.y * q.z - q.w * q.x), z = -(1 - 2 * (q.x * q.x + q.y * q.y)), flat = hypot(x, y); guard flat > 0.12 else { return }
            let h = atan2(x, y), p = atan2(z, flat); if self.zero == nil { self.zero = (h, p) }; var t = h - self.zero!.0; while t > .pi { t -= 2 * .pi }; while t < -.pi { t += 2 * .pi }; f(-t, p - self.zero!.1)
        }
    }
    func stop() { m.stopDeviceMotionUpdates(); zero = nil }
}

enum Film3D {
    static func helicopter() -> SCNNode {
        let g = SCNNode(), all = SCNNode(), paint = Surf.coat(Surf.pbr(0x3B4A5E, 0.4), 0.8, 0.1), glass = Surf.coat(Surf.pbr(0x9FC3DE, 0.08), 1, 0.03), k = Surf.pbr(0x202327, 0.5, metal: 0.4)
        func egg(_ r: Double, _ m: SCNMaterial, _ y: Double, _ z: Double, _ s: SCNVector3) { let o = SCNSphere(radius: r); o.segmentCount = 32; o.materials = [m]; let n = SCNNode(o, 0, y, z); n.scale = s; all.addChildNode(n) }
        egg(0.1, paint, 0, 0, SCNVector3(0.8, 0.85, 1.35)); egg(0.078, glass, 0.008, 0.07, SCNVector3(0.88, 0.85, 1))
        let tail = SCNNode.rod(0.012, 0.3, paint, 0, 0.02, -0.24, bottom: 0.032); tail.eulerAngles.x = -.pi / 2; all.add(tail, .box(0.008, 0.1, 0.06, 0.004, paint, 0, 0.055, -0.39), .rod(0.008, 0.06, k, 0, 0.105, 0))
        for s in [-1.0, 1.0] {
            let x: Double = s * 0.07, path: [SIMD3<Double>] = [SIMD3<Double>(x, -0.115, -0.12), SIMD3<Double>(x, -0.118, 0.06), SIMD3<Double>(x, -0.095, 0.13)]; all.addChildNode(SCNNode(Mesh.tube(Mesh.smooth(path), 0.006, k)))
            for z in [0.03, -0.05] { all.addChildNode(SCNNode.rod(0.005, 0.05, k, s * 0.06, -0.095, z)) }
        }
        let rotor = SCNNode(); rotor.position.y = 0.137; for a in 0..<2 { let b = SCNNode.box(0.56, 0.005, 0.024, 0.002, k, 0, 0, 0); b.eulerAngles.y = Float(Double(a) * .pi / 2); rotor.addChildNode(b) }
        let blur = SCNMaterial(); blur.lightingModel = .constant; blur.diffuse.contents = UIColor(hex: 0x5A6470); blur.transparency = 0.14; blur.isDoubleSided = true; blur.writesToDepthBuffer = false; rotor.addChildNode(SCNNode(Mesh.lathe([(0.28, 0), (0.001, 0)], blur)))
        rotor.runAction(.repeatForever(.customAction(duration: 0.36) { n, t in n.eulerAngles.y = Float(Double(t) / 0.36 * 2 * .pi) })); all.addChildNode(rotor); all.enumerateChildNodes { n, _ in n.castsShadow = false }; all.scale = SCNVector3(1.5, 1.5, 1.5); g.addChildNode(all); return g
    }
    private static func reach(_ r: Rig) -> Double { var near: Double = 9; for v in r.voices { near = min(near, hypot(v.at.x - r.ear.x, v.at.y - r.ear.y)) }; return max(0.8, min(2.2, near * 0.8)) }
    private static func light(_ hex: UInt32) -> SCNMaterial { let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = UIColor(hex: hex); m.isDoubleSided = true; m.writesToDepthBuffer = false; return m }
    /// La scena si muove con lo stesso orologio dell'audio. Le casse che suonano si accendono quanto suonano.
    static func scene(_ w: Show, _ p: Project) -> SCNNode {
        let root = SCNNode(), rig = w.rig, s = w.scene, far: Double = reach(rig); func up(_ v: SIMD3<Double>) -> SCNVector3 { SCNVector3(v.x, v.z, v.y) }
        func ring(_ at: SCNVector3, _ r: Double, _ hex: UInt32) -> SCNNode { let q = SCNSphere(radius: r); q.segmentCount = 32; q.materials = [light(hex)]; let n = SCNNode(geometry: q); n.position = at; n.opacity = 0; n.castsShadow = false; n.renderingOrder = 35; root.addChildNode(n); return n }
        let lamps = rig.voices.map { ring(up($0.at), 0.17, 0x2F8CFF) }
        let deep = rig.subs.compactMap { i -> SCNNode? in guard let q = p.position(i) else { return nil }; return ring(SCNVector3(q.x, p.base(i) + p.subLook.h / 2000, q.y), max(p.subLook.w, p.subLook.d) / 1000 * 0.75, 0xFF8A2B) }
        let actor: SCNNode; if s == .elicottero { actor = helicopter() } else { actor = SCNNode(); for (r, hex) in [(1.0, UInt32(0xFFB347)), (0.7, 0xFFE2A8), (0.35, 0xFFFFFF)] { let q = SCNSphere(radius: r); q.segmentCount = 40; q.materials = [light(hex)]; let n = SCNNode(geometry: q); n.castsShadow = false; n.opacity = 0.35; n.renderingOrder = 36; actor.addChildNode(n) } }
        root.addChildNode(actor); let play = Player(show: w, far: far, lamps: lamps, deep: deep, actor: actor)
        root.runAction(.repeatForever(.customAction(duration: 60) { _, _ in play.step() })); return root
    }
    private static func size(_ n: SCNNode, _ k: Double) { n.scale = SCNVector3(k, k, k) }
    /// Un fotogramma della scena.
    private final class Player {
        let show: Show, far: Double, lamps: [SCNNode], deep: [SCNNode], actor: SCNNode; private var last: SIMD3<Double>?
        init(show: Show, far: Double, lamps: [SCNNode], deep: [SCNNode], actor: SCNNode) { self.show = show; self.far = far; self.lamps = lamps; self.deep = deep; self.actor = actor }
        func step() {
            let s = show.scene, t: Double = CACurrentMediaTime() - show.start
            guard t >= 0, t <= s.seconds else { actor.isHidden = true; for n in lamps + deep { n.opacity = 0 }; return }
            let a = s.aim(t), g: [Double] = show.rig.gains(a.deg, a.up), at: SIMD3<Double> = show.rig.heard(g, far: far), blast: Double = max(0, t - 0.25), boom = s == .esplosione
            let hit: Double = !boom ? 1 : blast > 0 ? exp(-blast * 1.5) : 0
            actor.isHidden = false; actor.position = SCNVector3(at.x, at.z, at.y)
            for (n, v) in zip(lamps, g) { let q: Double = v * hit; n.opacity = CGFloat(q * 0.55); Film3D.size(n, 0.9 + 0.5 * q) }
            let beat: Double = boom ? 0.35 * hit * abs(sin(blast * 26)) : 0.04 * abs(sin(t * 34)), glow: Double = boom ? 0.5 * hit : 0.12
            for n in deep { n.opacity = CGFloat(glow); Film3D.size(n, 1 + beat) }
            if boom { Film3D.size(actor, 0.02 + 1.7 * (1 - exp(-blast * 3))); let o: Double = blast > 0 ? exp(-blast * 2.4) : 0; actor.opacity = CGFloat(o) } else { steer(at) }
        }
        /// Il muso va dove vola, girando con calma.
        private func steer(_ at: SIMD3<Double>) {
            defer { last = at }; guard let l = last else { return }; let dx: Double = at.x - l.x, dy: Double = at.y - l.y; guard hypot(dx, dy) > 0.0015 else { return }
            let now = Double(actor.eulerAngles.y); var turn: Double = atan2(dx, dy) - now; while turn > Double.pi { turn -= 2 * Double.pi }; while turn < -Double.pi { turn += 2 * Double.pi }
            actor.eulerAngles = SCNVector3(0.16, now + turn * 0.12, 0)
        }
    }
}

/// Test film: scegli la scena, ti siedi e ascolti.
struct FilmTestPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var film = store.film; let rig = Rig(store.project), now = film.show?.scene
        Page(title: L("Test film")) {
            Section { ForEach(FilmScene.allCases) { s in row(s, now == s) } } footer: { Text(L("Scene fatte apposta per Sala. Le casse che suonano si accendono.")).font(.system(size: 14)).foregroundStyle(Theme.soft) }
            Section { Picker(L("Ascolto"), selection: $film.out) { ForEach(FilmPlayer.Out.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear) } footer: { Text(way).font(.system(size: 14)).foregroundStyle(Theme.soft) }
            Section { Toggle(L("Vista dal divano"), isOn: Binding(get: { store.seat }, set: { store.sit($0) })) }
            if let m = rig.missing(.elicottero) { Section { Label(m, systemImage: "arrow.trianglehead.2.clockwise.rotate.90").foregroundStyle(Theme.soft) } }
            if let m = rig.missing(.esplosione) { Section { Label(m, systemImage: "hifispeaker").foregroundStyle(Theme.soft) } }
            if let f = film.failed { Section { Text(f).foregroundStyle(Color.orange) } }
        }
        .onChange(of: film.out) { _, _ in film.stop() }.onDisappear { film.stop() }
    }
    private var way: String { store.film.out == .cuffie ? L("Con cuffie qualsiasi senti le tue casse dove stanno nella stanza. Mostra solo quello che il tuo impianto fa davvero.") : store.film.lanes > 2 ? L("Escono \(store.film.lanes) canali.") : L("Collega il telefono all'ampli. Col cavo stereo o AirPlay escono 2 canali: per laterali e dietro serve l'uscita HDMI verso il sintoampli.") }
    private func row(_ s: FilmScene, _ on: Bool) -> some View {
        Button { if on { store.film.stop() } else { store.sit(true); store.film.play(s, store.project) } } label: {
            HStack { IconRow(title: s.name, detail: s.info, icon: s.icon, color: s == .elicottero ? .indigo : .orange); Spacer(); if store.film.busy && !on { ProgressView() } else { Image(systemName: on ? "stop.circle.fill" : "play.circle.fill").font(.title).foregroundStyle(Theme.ink) } }.contentShape(.rect)
        }.buttonStyle(.plain).disabled(store.film.busy)
    }
}
