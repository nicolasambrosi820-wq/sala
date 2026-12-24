import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

/// Fa suonare lo stesso brano in più versioni allineate: si passa da una all'altra senza interruzioni.
@Observable final class Listener {
    var title = "Giro di prova"
    private(set) var ready = 0
    private(set) var busy = false
    private(set) var playing = false
    var failed: String?
    var pick = 0 { didSet { mix() } }
    @ObservationIgnored private var source: (l: [Float], r: [Float], fs: Double)?
    @ObservationIgnored private var buffers: [AVAudioPCMBuffer] = []
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var nodes: [AVAudioPlayerNode] = []
    @ObservationIgnored private var job = 0
    @ObservationIgnored private var watch: [NSObjectProtocol] = []
    /// Una telefonata o le cuffie staccate fermano tutto, tasto compreso.
    init() {
        let c = NotificationCenter.default
        watch.append(c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in self?.stop() })
        watch.append(c.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in
            let why = n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt; if why == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { self?.stop() }
        })
    }
    deinit { watch.forEach { NotificationCenter.default.removeObserver($0) } }

    func load(_ u: URL, _ curves: [[Double]]) {
        let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
        do {
            let f = try AVAudioFile(forReading: u), fs = f.processingFormat.sampleRate, want = AVAudioFrameCount(min(Double(f.length), fs * 40)); if Double(f.length) > fs * 90 { f.framePosition = AVAudioFramePosition(fs * 30) }
            guard want > 0, let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: want) else { throw CocoaError(.fileReadCorruptFile) }; try f.read(into: b, frameCount: want)
            guard let d = b.floatChannelData, b.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }; let n = Int(b.frameLength), l = Array(UnsafeBufferPointer(start: d[0], count: n)), r = f.processingFormat.channelCount > 1 ? Array(UnsafeBufferPointer(start: d[1], count: n)) : l
            source = (l, r, fs); title = u.deletingPathExtension().lastPathComponent; failed = nil; prepare(curves)
        } catch { failed = "Non riesco a leggere questo brano. I file protetti di Apple Music non si possono usare: prova un mp3, m4a o wav tuo." }
    }
    /// La prima versione è il brano com'è, le altre passano dalla curva della stanza.
    func prepare(_ curves: [[Double]]) {
        let was = playing; stop(); busy = true; job += 1; let j = job
        DispatchQueue.global(qos: .userInitiated).async {
            let s = self.source ?? { let x = Audio.loop(48000); return (x, x, 48000) }(); var all: [([Float], [Float])] = [(s.l, s.r)]
            for c in curves { all.append(Audio.convolve(s.l, s.r, Audio.impulse(Sim.freqs, c, s.fs))) }
            // Stesso volume per tutte: così si sente la differenza vera, senza distorcere.
            var pk: Float = 0.01; for a in all { for v in a.0 { pk = max(pk, abs(v)) }; for v in a.1 { pk = max(pk, abs(v)) } }; let g = 0.92 / pk
            let f = AVAudioFormat(standardFormatWithSampleRate: s.fs, channels: 2)
            let out = all.compactMap { a -> AVAudioPCMBuffer? in guard let f, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(a.0.count)), let d = b.floatChannelData else { return nil }; b.frameLength = AVAudioFrameCount(a.0.count); for i in a.0.indices { d[0][i] = a.0[i] * g; d[1][i] = a.1[i] * g }; return b }
            DispatchQueue.main.async { guard j == self.job else { return }; self.source = s; self.buffers = out; self.ready = out.count; self.busy = false; self.pick = min(self.pick, max(0, out.count - 1)); if was { self.play() } }
        }
    }
    func toggle() { playing ? stop() : play() }
    func play() {
        guard !buffers.isEmpty, !playing else { return }
        do {
            let s = AVAudioSession.sharedInstance(); try s.setCategory(.playback, mode: .default, options: []); try s.setActive(true); let e = AVAudioEngine(); engine = e
            nodes = buffers.map { b in let n = AVAudioPlayerNode(); e.attach(n); e.connect(n, to: e.mainMixerNode, format: b.format); return n }
            try e.start(); for (n, b) in zip(nodes, buffers) { n.scheduleBuffer(b, at: nil, options: .loops) }; mix()
            let t = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.1)); nodes.forEach { $0.play(at: t) }; playing = true
        } catch { stop(); failed = "Non riesco ad aprire l'audio. Chiudi le altre app che lo usano e riprova." }
    }
    func stop() { nodes.forEach { $0.stop() }; engine?.stop(); nodes = []; engine = nil; if playing { playing = false; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }
    private func mix() { for (i, n) in nodes.enumerated() { n.volume = i == pick ? 1 : 0 } }
}

struct ListenPage: View {
    @Environment(Store.self) private var store
    @State private var player = Listener()
    @State private var choosing = false
    var body: some View {
        let names = ["Originale", "Adesso", "Dopo"]
        Page(title: "Prima e dopo") {
            Section {
                VStack(spacing: 16) {
                    Text(player.title).font(.headline).lineLimit(1)
                    Button { player.toggle() } label: { Group { if player.busy { ProgressView().tint(.white) } else { Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.system(size: 30)) } }.foregroundStyle(Theme.onInk).frame(width: 76, height: 76).background(Circle().fill(Theme.ink)).contentShape(.circle) }.buttonStyle(.plain).disabled(player.busy || player.ready == 0).accessibilityLabel(Text(player.playing ? "Pausa" : "Ascolta"))
                    Picker("Versione", selection: $player.pick) { ForEach(0..<max(1, player.ready), id: \.self) { Text(names[min($0, 2)]).tag($0) } }.pickerStyle(.segmented)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10)
            } footer: { Text(what) }
            compare
            Section { Button("Scegli un tuo brano", systemImage: "music.note") { choosing = true }; if let f = player.failed { Text(f).foregroundStyle(.orange) } } footer: { Text("Usa cuffie buone: gli altoparlanti del telefono non fanno i bassi. Simula i bassi della stanza, non il rimbombo.") }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { r in if case .success(let u) = r { player.load(u, curves) } }
        .onAppear { player.prepare(curves); if store.fixes == nil { store.compare() } }
        .onChange(of: store.fixes?.count) { _, n in if n != nil { player.prepare(curves) } }
        .onDisappear { player.stop() }.sensoryFeedback(.selection, trigger: player.pick)
    }
    /// Due disposizioni salvate a confronto.
    private var compare: some View {
        Section {
            if store.referenceCurve != nil { CurveView(full: true); Button("Scambia con quella salvata", systemImage: "arrow.left.arrow.right") { withAnimation { store.swapReference() } }; Button("Togli il confronto", role: .destructive) { store.dropReference() } }
            else { Button("Salva la disposizione di adesso", systemImage: "square.and.arrow.down") { store.saveReference() }.disabled(store.curve == nil) }
        } header: { Text("Confronta due disposizioni") } footer: { Text(store.referenceCurve == nil ? "Salvala, sposta qualcosa e guarda le due curve insieme." : "Grigia quella salvata, blu quella di adesso.") }
    }
    private var best: Project.Fix? { store.fixes?.min { $0.flat < $1.flat } }
    private var curves: [[Double]] { ([store.curve.map { c in c.sum.map { $0 - c.mean } }, best?.curve] as [[Double]?]).compactMap { $0 } }
    private var what: String { switch player.pick { case 0: "Il brano com'è, senza stanza."; case 1: "Come lo sentono le tue orecchie nella stanza di adesso."; default: "Con il rimedio migliore: \(best?.name.lowercased() ?? "")." } }
}
