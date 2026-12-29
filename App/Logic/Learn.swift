import Foundation

/// Una misura col microfono e il punto in cui è stata fatta.
enum CaptureRole: String, Codable { case taratura, ripetibilita, verifica_oos }
struct Take: Codable, Equatable { var ear: Pt; var z: Double; var data: [Double]; var spots: [Pt]?; var decay: DecayAudit?; var setup: MeasurementSetup?; var timestamp: Date?
    var acquisitionID: UUID? = UUID()
    var role: CaptureRole? = .taratura
    var amplifierMode: AmpMode118?
    var trains: Bool { (role ?? .taratura) == .taratura }
}

struct MeasurementSetup: Codable, Equatable {
    let survey: RoomSurvey?
    let room: Room
    let speaker: SpeakerModel
    let sub: SpeakerModel?
    let heights: [Double]
    let filter: SubFilter
    let box: Box
    let woofer: Woofer
    let eq: [Band]
    init(_ p: Project) {
        survey = p.survey; room = p.room; speaker = p.speaker; sub = p.subModel
        heights = p.markHeights; filter = p.filter; box = p.box; woofer = p.woofer
        eq = p.eqOn ? p.eq : []
    }
}

/// Usa le misure per correggere due cose che dal disegno non si sanno: quanto assorbono i muri veri e dove smettono di scendere le casse.
enum Learn {
    struct Result { var damp: Double; var low: Double; var before: Double; var after: Double
        /// Se a occhio i muri potevano essere di due tipi, quello che spiega meglio la misura.
        var walls: [Mat]? }
    static let band = 35.0...160.0
    /// La misura portata sulle frequenze del calcolo.
    static func onSim(_ m: [Double]) -> [Double] {
        Sim.freqs.map { f in guard let k = Audio.mf.firstIndex(where: { $0 >= f }), k > 0 else { return m.first ?? 0 }; let t = log(f / Audio.mf[k - 1]) / log(Audio.mf[k] / Audio.mf[k - 1]); return m[k - 1] * (1 - t) + m[k] * t }
    }
    static func soft(_ d: [Double], _ n: Int) -> [Double] { var o = d; for _ in 0..<n { let q = o; for i in 1..<(q.count - 1) { o[i] = (q[i - 1] + 2 * q[i] + q[i + 1]) / 4 } }; return o }
    /// Quanti dB sbaglia in media il calcolo, dopo aver pareggiato il volume.
    static func error(_ calc: [Double], _ real: [Double]) -> Double {
        let a = soft(calc, 4), b = soft(real, 4), k = Sim.freqs.indices.filter { band.contains(Sim.freqs[$0]) }, off = Audio.level(Sim.freqs, a) - Audio.level(Sim.freqs, b)
        return (k.map { pow(a[$0] - b[$0] - off, 2) }.reduce(0, +) / Double(k.count)).squareRoot()
    }
    static func error(_ p: Project, _ s: Solution, _ t: Take) -> Double { var q = p; q.eqOn = false; return error(q.curve(s).sum, onSim(t.data)) }
    static func fit(_ p: Project, _ takes: [Take], step: @escaping (Double) -> Void = { _ in }) -> Result? { Deep.run { tune(p, takes.filter { $0.trains }, step: step) } }
    private static func tune(_ p: Project, _ takes: [Take], step: (Double) -> Void) -> Result? {
        guard !takes.isEmpty else { return nil }; var base = p; base.eqOn = false; base.room.damp = 1; base.low = 1
        let real = takes.map { onSim($0.data) }, damps = [1.0, 1.8, 3, 5, 8, 13], lows = stride(from: 0.8, through: 1.4, by: 0.04).map { $0 }; var best: Result?, before = 0.0, bs = Double.infinity, n = 0
        var todo = damps, at = 0
        while at < todo.count {
            let d = todo[at]; at += 1; defer { if at == damps.count, let b = best?.damp, let k = damps.firstIndex(of: b) { todo += [k > 0 ? (damps[k - 1] * b).squareRoot() : nil, k + 1 < damps.count ? (damps[k + 1] * b).squareRoot() : nil].compactMap { $0 } } } // poi si affina intorno al migliore
            var q = base; q.room.damp = d; var sums = [Double](repeating: 0, count: lows.count), plain = 0.0
            for (t, r) in zip(takes, real) {
                q.ear = t.ear; q.earZ = t.z; guard let s = Sim.solve(q) else { return nil }
                for (i, l) in lows.enumerated() { q.low = l; sums[i] += error(q.curve(s).sum, r) }; if d == 1 { q.low = 1; plain += error(q.curve(s).sum, r) }
                n += 1; step(min(1, Double(n) / Double((damps.count + 2) * takes.count)))
            }
            if d == 1 { before = plain / Double(takes.count) }
            // A parità di risultato si resta vicini ai valori da manuale.
            for (i, l) in lows.enumerated() { let e = sums[i] / Double(takes.count), cost = e + 0.05 * abs(log2(d)) + 0.5 * abs(l - 1); if cost < bs { bs = cost; best = Result(damp: d, low: l, before: before, after: e) } }
        }
        // Muro pieno o cartongesso? Se non lo sai si prova anche l'altro, e si cambia solo se la misura ci somiglia nettamente di più.
        if !base.room.unsure.isEmpty { for m in [Mat.muro, .gesso] {
            var w = base; for i in base.room.unsure { w.room.walls[i] = m }; if w.room.walls == base.room.walls { continue }
            for d in m == .gesso ? [1.0, 1.4] : [1.0, 3] {
                var q = w; q.room.damp = d; var sums = [Double](repeating: 0, count: lows.count)
                for (t, r) in zip(takes, real) { q.ear = t.ear; q.earZ = t.z; guard let s = Sim.solve(q) else { return nil }; for (i, l) in lows.enumerated() { q.low = l; sums[i] += error(q.curve(s).sum, r) } }
                for (i, l) in lows.enumerated() { let e = sums[i] / Double(takes.count), cost = e + 0.05 * abs(log2(d)) + 0.5 * abs(l - 1) + 0.3; if cost < bs { bs = cost; best = Result(damp: d, low: l, before: before, after: e, walls: w.room.walls) } }
            }
        } }
        best?.before = before; return best
    }
}
