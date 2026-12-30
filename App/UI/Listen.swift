import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

/// Fa suonare lo stesso brano in più versioni allineate: si passa da una all'altra senza interruzioni.
@Observable final class Listener {
    var title = L("Giro di prova")
    private(set) var ready = 0
    private(set) var busy = false
    /// Sta leggendo il brano scelto.
    private(set) var reading = false
    private(set) var playing = false
    var failed: String?
    var mono = false
    var blind = false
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
        stop(); reading = true; failed = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = u.startAccessingSecurityScopedResource(); let r = try? Self.read(u); if ok { u.stopAccessingSecurityScopedResource() }
            DispatchQueue.main.async {
                self.reading = false
                if let r { self.source = r; self.title = u.deletingPathExtension().lastPathComponent; self.prepare(curves) }
                else { self.failed = L("Non riesco a leggere questo brano. I file protetti di Apple Music non si possono usare: prova un mp3, m4a o wav tuo.") }
            }
        }
    }
    /// Al massimo 40 secondi, presi dopo l'inizio se il brano è lungo.
    private static func read(_ u: URL) throws -> (l: [Float], r: [Float], fs: Double) {
        let f = try AVAudioFile(forReading: u), fs = f.processingFormat.sampleRate, want = AVAudioFrameCount(min(Double(f.length), fs * 40)); if Double(f.length) > fs * 90 { f.framePosition = AVAudioFramePosition(fs * 30) }
        guard want > 0, let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: want) else { throw CocoaError(.fileReadCorruptFile) }; try f.read(into: b, frameCount: want)
        guard let d = b.floatChannelData, b.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }; let n = Int(b.frameLength), l = Array(UnsafeBufferPointer(start: d[0], count: n)), r = f.processingFormat.channelCount > 1 ? Array(UnsafeBufferPointer(start: d[1], count: n)) : l
        return (l, r, fs)
    }
    /// La prima versione è il brano com'è, le altre passano dalla curva della stanza.
    func prepare(_ curves: [[Double]]) {
        let was = playing; stop(); busy = true; job += 1; let j = job, useMono = mono, match = blind
        DispatchQueue.global(qos: .userInitiated).async {
            let s = self.source ?? { let x = Audio.loop(48000); return (x, x, 48000) }(); var all: [([Float], [Float])] = [(s.l, s.r)]
            for c in curves { all.append(Audio.convolve(s.l, s.r, Audio.impulse(Sim.freqs, c, s.fs))) }
            if useMono || match { all = ListeningTest.prepare(all,mono:useMono,match:match) }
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
        } catch { stop(); failed = L("Non riesco ad aprire l'audio. Chiudi le altre app che lo usano e riprova.") }
    }
    func stop() { nodes.forEach { $0.stop() }; engine?.stop(); nodes = []; engine = nil; if playing { playing = false; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) } }
    private func mix() { for (i, n) in nodes.enumerated() { n.volume = i == pick ? 1 : 0 } }
}

struct ListenPage: View {
    @Environment(Store.self) private var store
    @State private var player = Listener()
    @State private var choosing = false
    @State private var first = 1
    @State private var revealed = false
    private func restart() {
        first = Bool.random() ? 1 : 2
        revealed = false
        player.pick = player.blind ? first : 0
        player.prepare(curves)
    }
    var body: some View {
        let names = [L("Originale")] + versions.map(\.name)
        Page(title: L("Prima e dopo")) {
            Section {
                VStack(spacing: 16) {
                    Text(player.title).font(.body.weight(.semibold)).lineLimit(1)
                    Button { player.toggle() } label: { Group { if player.busy { ProgressView().tint(.white) } else { Image(systemName: player.playing ? "pause.fill" : "play.fill").font(.title) } }.foregroundStyle(Theme.onInk).frame(width: 76, height: 76).background(Circle().fill(Theme.blue)).contentShape(.circle) }.buttonStyle(.plain).disabled(player.busy || player.ready == 0).accessibilityLabel(Text(player.playing ? L("Pausa") : L("Ascolta")))
                    if player.blind && player.ready >= 3 {
                        Picker("A/B",selection:$player.pick) {
                            Text("A").tag(first)
                            Text("B").tag(3-first)
                        }.pickerStyle(.segmented)
                    } else if player.ready > 1 { Picker(L("Versione"), selection: $player.pick) { ForEach(0..<max(1, player.ready), id: \.self) { Text(names[min($0, names.count - 1)]).tag($0) } }.pickerStyle(.segmented) }
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10)
            } footer: { Text(player.blind && !revealed ? L("Confronta A e B senza guardare i nomi.") : what).font(.footnote).foregroundStyle(Theme.soft) }
            Section {
                Toggle("Mono",isOn:$player.mono)
                    .onChange(of:player.mono) { _,_ in restart() }
                if versions.count >= 2 {
                    Toggle(L("Prova alla cieca"),isOn:$player.blind)
                        .onChange(of:player.blind) { _,_ in restart() }
                    if player.blind {
                        Button(revealed ? L("Nuovo confronto") : L("Mostra le versioni")) {
                            if revealed { restart() } else { revealed = true }
                        }
                        if revealed && names.count >= 3 {
                            Text("A · "+names[first]+"\nB · "+names[3-first])
                        }
                    }
                }
            } footer: {
                Text(L("In mono usa una voce e controlla che resti al centro. La prova A/B pareggia il livello RMS delle due versioni.")).font(.footnote)
            }.disabled(player.busy || player.reading)
            Section { Button { choosing = true } label: { HStack { Label(L("Scegli un tuo brano"), systemImage: "music.note"); Spacer(); if choosing || player.reading { ProgressView() } } }.disabled(choosing || player.reading); if let f = player.failed { Text(f).foregroundStyle(.orange) } } footer: { Text(L("Usa le cuffie: il telefono non fa i bassi.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { r in if case .success(let u) = r { player.load(u, curves) } }
        .onAppear { player.prepare(curves); if store.fixes == nil { store.compare() } }
        .onChange(of: store.fixes?.count) { _, n in if n != nil { if player.blind && versions.count < 2 { player.blind = false }; restart() } }
        .onDisappear { player.stop() }.sensoryFeedback(.selection, trigger: player.pick)
    }
    /// "Dopo" è la stessa mossa che vedi in Suono; "Con tutto" somma anche quello che c'è da comprare.
    private var versions: [(name: String, curve: [Double], say: String)] {
        guard let c = store.curve else { return [] }; var o = [(name: L("Adesso"), curve: c.sum.map { $0 - c.mean }, say: L("Come lo sentono le tue orecchie nella stanza di adesso."))]; let b = store.best
        if let b { o.append((L("Dopo"), b.curve, L("Con la mossa consigliata: ") + (b.act.isEmpty ? b.name : b.act))) }
        if let t = store.fixes?.first(where: { $0.id == "tutto" }), t.id != b?.id { o.append((L("Con tutto"), t.curve, L("Con tutti i rimedi insieme, anche quelli da comprare."))) }
        return o
    }
    private var curves: [[Double]] { versions.map(\.curve) }
    private var what: String { let v = versions; return player.pick == 0 || !v.indices.contains(player.pick - 1) ? L("Il brano com'è, senza stanza.") : v[player.pick - 1].say }
}
