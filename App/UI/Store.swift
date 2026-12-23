import AVFoundation
import SwiftUI

@Observable final class Store {
    static let shared = Store()
    private(set) var project = Project()
    private(set) var solution: Solution?
    private(set) var curve: Curve?
    private(set) var busy = false
    private(set) var undoStack: [Project] = []
    var selected: Item?
    var top = false
    var measured: [Double]?
    var reference: Project?
    private(set) var referenceCurve: Curve?
    private(set) var heat: Project.Heat?
    @ObservationIgnored private var lastEdit = (key: AnyHashable(0), at: Date.distantPast)
    @ObservationIgnored private let queue = DispatchQueue(label: "sala.motore", qos: .userInitiated)
    @ObservationIgnored private var ticket = 0
    @ObservationIgnored private var solvedKey: Key?
    @ObservationIgnored private var saveTask: DispatchWorkItem?
    @ObservationIgnored private let stop = UnsafeMutablePointer<Int32>.allocate(capacity: 1)
    private struct Saved: Codable { var project: Project; var measured: [Double]? = nil; var reference: Project? = nil }
    private struct Key: Equatable { var poly: [Pt]; var ceiling: Ceiling; var mats: [Mat]; var solid: [Furniture]; var pads: [AcousticPanel]; var ear: Pt; var z: [Double] }
    private static let file = URL.documentsDirectory.appending(path: "progetto.json")

    init() {
        stop.pointee = 0
        if !CommandLine.arguments.contains("-demo"), let d = try? Data(contentsOf: Self.file), let s = Self.read(d), Room.valid(s.project.room.poly) { project = s.project; measured = s.measured; reference = s.reference }
        project.tidy()
        solve()
    }
    /// I progetti salvati da versioni vecchie non hanno i campi nuovi: si riempiono con quelli di partenza.
    private static func read(_ d: Data) -> Saved? {
        func merge(_ base: Any, _ over: Any) -> Any { guard var b = base as? [String: Any], let o = over as? [String: Any] else { return over }; for (k, v) in o { b[k] = b[k].map { merge($0, v) } ?? v }; return b }
        guard let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Saved(project: Project()))), let old = try? JSONSerialization.jsonObject(with: d) else { return nil }
        guard var all = merge(base, old) as? [String: Any] else { return nil }
        if let r = (old as? [String: Any])?["reference"] as? [String: Any], let p = (base as? [String: Any])?["project"] { all["reference"] = merge(p, r) }
        guard let j = try? JSONSerialization.data(withJSONObject: all) else { return nil }; return try? JSONDecoder().decode(Saved.self, from: j)
    }
    /// Cosa si sta guardando: un pannello solo alla volta, stesso posto per tutto.
    var panel: Panel?
    var shop = Shop.sub
    var board = false
    var part: String?
    var open = false
    var shopBox: Box { shop == .sub ? project.box : project.mainBox }
    var shopWoofer: Woofer { shop == .sub ? project.woofer : project.mainWoofer }
    func openShop(_ s: Shop) { shop = s; panel = .build }
    private(set) var fixes: [Project.Fix]?
    private(set) var fixing = false
    func compare() {
        guard let s = solution, !fixing else { return }; fixing = true; fixes = nil; let p = project
        DispatchQueue.global(qos: .userInitiated).async { let f = p.fixes(s); DispatchQueue.main.async { self.fixing = false; if self.project == p { withAnimation { self.fixes = f } } } }
    }
    private var key: Key { let p = project; return Key(poly: p.room.poly, ceiling: p.room.ceiling, mats: p.room.walls + [p.room.floor, p.room.top], solid: p.room.furniture.filter { $0.kind.solid }, pads: p.room.panels, ear: p.ear, z: [p.earZ, p.speakerZ, p.speaker.h, p.subLook.h]) }

    /// Unico punto da cui cambia il progetto: annulla, salvataggio e calcolo partono da qui.
    func edit(_ k: AnyHashable = UUID(), _ f: (inout Project) -> Void) {
        var p = project; f(&p); guard p != project else { return }
        if k != lastEdit.key || Date.now.timeIntervalSince(lastEdit.at) > 1.2 { undoStack.append(project); if undoStack.count > 50 { undoStack.removeFirst() } }
        lastEdit = (k, .now); project = p; changed()
    }
    func undo() { guard let p = undoStack.popLast() else { return }; lastEdit = (0, .distantPast); project = p; if let s = selected, p.position(s) == nil { selected = nil }; changed() }
    /// Durante il trascinamento: aggiorna la curva senza riempire "annulla".
    func dragging(_ i: Item, to p: Pt) -> Pt { let q = project.placed(i, p); project.move(i, to: q); if i != .ear, let s = solution { curve = project.curve(s) }; return q }
    func beginDrag(_ i: Item) { undoStack.append(project); lastEdit = (0, .distantPast); selected = i; if heat != nil { heat = nil } }
    func endDrag() { if undoStack.last == project { undoStack.removeLast() }; changed() }
    private func changed() { note = nil; fixes = nil; if heat != nil { heat = nil }; save(); if key != solvedKey { solve() } else { refresh() } }
    private func refresh() { guard let s = solution else { return }; curve = project.curve(s) }
    private func solve() {
        ticket += 1; stop.pointee = 1; busy = true; let t = ticket, p = project, k = key, ref = reference, stop = stop
        queue.async { [weak self] in
            guard let self, t == self.current() else { return }; stop.pointee = 0
            let s = Sim.solve(p, stop: UnsafePointer(stop)); let rc = self.referenceCurve == nil ? ref.flatMap { r in Sim.solve(r).map { r.curve($0) } } : nil
            DispatchQueue.main.async { guard t == self.ticket else { return }; self.busy = false; if let rc { self.referenceCurve = rc }; if let s { self.solution = s; self.solvedKey = k; self.refresh() } }
        }
    }
    private func current() -> Int { DispatchQueue.main.sync { ticket } }
    func save() {
        saveTask?.cancel(); let s = Saved(project: project, measured: measured, reference: reference)
        let w = DispatchWorkItem { if let d = try? JSONEncoder().encode(s) { try? d.write(to: Self.file, options: .atomic) } }; saveTask = w; DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.5, execute: w)
    }

    // Azioni
    var movingSub: Int { if case .sub(let n) = selected { n } else { 0 } }
    func toggleHeat() { if heat != nil { heat = nil } else if let s = solution { heat = project.heat(s, moving: movingSub) } }
    func clearHeat() { if heat != nil { heat = nil } }
    var note: String?
    /// Posto, livello, ritardo e fase in un tocco solo.
    func optimize() {
        guard let s = solution, let old = curve?.flat else { return }; let n = movingSub, had = project.subs, p = project.optimized(s, moving: n); edit { $0 = p }; let new = p.curve(s).flat
        note = old - new < 0.1 ? "È già nel posto migliore." : (p.subs == had ? "Il posto andava bene, ho sistemato livello e ritardo" : "Spostato e allineato") + ": scarto da \(num(old)) a \(num(new)) dB."
    }
    func align() { guard let s = solution else { return }; let f = project.aligned(s); edit { $0.filter = f } }
    func correct() -> Bool {
        guard let s = solution else { return false }; var p = project; p.eqOn = false
        let b = measured.map { Audio.autoEQ(Audio.mf, $0) } ?? Audio.autoEQ(Sim.freqs, p.curve(s).sum, 20, 160); edit { $0.eq = b; $0.eqOn = !b.isEmpty }; return !b.isEmpty
    }
    func saveReference() { reference = project; referenceCurve = curve; save() }
    func swapReference() { guard let r = reference else { return }; let c = curve, p = project; edit { $0 = r }; reference = p; referenceCurve = c; selected = nil; save() }
    func dropReference() { reference = nil; referenceCurve = nil; save() }
    func bind<V: Equatable>(_ k: WritableKeyPath<Project, V>) -> Binding<V> { Binding(get: { self.project[keyPath: k] }, set: { v in self.edit(k) { $0[keyPath: k] = v; $0.tidy() } }) }
    func number(_ k: WritableKeyPath<Project, Double>, _ r: ClosedRange<Double>) -> Binding<Double> { Binding(get: { self.project[keyPath: k] }, set: { v in self.edit(k) { $0[keyPath: k] = min(r.upperBound, max(r.lowerBound, v)); if $0.room.ceiling.low > $0.room.ceiling.high { $0.room.ceiling.low = $0.room.ceiling.high }; $0.tidy() } }) }
}

/// Suona lo sweep, registra e ricava la curva della stanza.
@Observable final class Meter {
    enum Phase: Equatable { case idle, running(Double), failed(String), done }
    var phase = Phase.idle
    @ObservationIgnored private var engine: AVAudioEngine?
    var running: Bool { if case .running = phase { true } else { false } }

    func start(play: Bool) {
        guard !running else { return }; phase = .running(0)
        AVAudioApplication.requestRecordPermission { ok in DispatchQueue.main.async { if ok { self.record(play) } else { self.phase = .failed("Il microfono non è permesso. Lo attivi in Impostazioni > Sala.") } } }
    }
    private func finish(_ p: Phase) { engine?.inputNode.removeTap(onBus: 0); engine?.stop(); engine = nil; try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation); phase = p }
    private func record(_ play: Bool) {
        do {
            let s = AVAudioSession.sharedInstance(); try s.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowAirPlay, .allowBluetoothA2DP]); try s.setActive(true)
            let e = AVAudioEngine(); engine = e; let input = e.inputNode, f = input.outputFormat(forBus: 0), fs = f.sampleRate; guard fs > 0, f.channelCount > 0 else { throw CocoaError(.featureUnsupported) }
            let x = Audio.sweep(fs), total = Int(fs * (play ? 7 : 20)), box = Tape(total)
            input.installTap(onBus: 0, bufferSize: 4096, format: f) { [weak self] b, _ in
                guard let d = b.floatChannelData?[0] else { return }; let full = box.add(d, Int(b.frameLength)), part = Double(box.count) / Double(total)
                DispatchQueue.main.async { guard let self, self.running, self.engine != nil else { return }; if full { self.finish(.running(1)); self.analyse(box.data, x, fs) } else { self.phase = .running(part) } }
            }
            if play {
                let n = AVAudioPlayerNode(); e.attach(n); let pf = AVAudioFormat(standardFormatWithSampleRate: fs, channels: 1)!; e.connect(n, to: e.mainMixerNode, format: pf)
                let b = AVAudioPCMBuffer(pcmFormat: pf, frameCapacity: AVAudioFrameCount(x.count))!; b.frameLength = AVAudioFrameCount(x.count); x.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: x.count) }
                try e.start(); n.scheduleBuffer(b, at: AVAudioTime(sampleTime: AVAudioFramePosition(fs * 0.8), atRate: fs)); n.play()
            } else { try e.start() }
        } catch { finish(.failed("Non riesco ad aprire l'audio. Chiudi le altre app che lo usano e riprova.")) }
    }
    private func analyse(_ r: [Float], _ x: [Float], _ fs: Double) {
        DispatchQueue.global(qos: .userInitiated).async {
            let w = Int(fs * 0.4); var mx: Float = 0, mn = Float.infinity, pk: Float = 0, i = w
            while i + w < r.count { var q: Float = 0; for k in i..<(i + w) { q += r[k] * r[k]; pk = max(pk, abs(r[k])) }; q = (q / Float(w)).squareRoot(); mx = max(mx, q); mn = min(mn, q); i += w }
            let bad = mx < mn * 4 || mx < 1e-5 ? "Segnale troppo debole. Alza un po' il volume e riprova." : pk > 0.98 ? "Troppo forte: il microfono distorce. Abbassa il volume e riprova." : nil
            let c = bad == nil ? Audio.analyse(r, x, fs) : []
            DispatchQueue.main.async { if let bad { self.phase = .failed(bad) } else { Store.shared.measured = c; Store.shared.save(); self.phase = .done } }
        }
    }
    private final class Tape { var data: [Float]; private(set) var count = 0; init(_ n: Int) { data = [Float](repeating: 0, count: n) }; func add(_ p: UnsafePointer<Float>, _ n: Int) -> Bool { for i in 0..<n where count < data.count { data[count] = p[i]; count += 1 }; return count >= data.count } }
    /// File WAV dello sweep, da far suonare a un altro apparecchio.
    static func file() -> URL? {
        let u = URL.temporaryDirectory.appending(path: "sweep-sala.wav"); if FileManager.default.fileExists(atPath: u.path()) { return u }
        let x = Audio.sweep(48000); var d = Data(); func a<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append(Data("RIFF".utf8)); a(UInt32(36 + x.count * 2)); d.append(Data("WAVEfmt ".utf8)); a(UInt32(16)); a(UInt16(1)); a(UInt16(1)); a(UInt32(48000)); a(UInt32(96000)); a(UInt16(2)); a(UInt16(16)); d.append(Data("data".utf8)); a(UInt32(x.count * 2)); for v in x { a(Int16(v * 32767)) }
        do { try d.write(to: u); return u } catch { return nil }
    }
}
