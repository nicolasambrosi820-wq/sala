import Foundation

/// Quanto rende il tuo impianto nella tua stanza, da 0 a 100. Non giudica la marca: conta solo quello che si può calcolare.
struct Score: Equatable {
    struct Part: Identifiable, Equatable { var id: String, name: String, say: String, points: Int, weight: Double }
    var parts: [Part]
    var exact: Double { let w = parts.reduce(0) { $0 + $1.weight }; return w > 0 ? parts.reduce(0) { $0 + Double($1.points) * $1.weight } / w : 0 }
    var total: Int { Int(exact.rounded()) }
    var name: String { switch total { case ..<45: L("Da sistemare"); case ..<65: L("Può dare molto di più"); case ..<80: L("Buona base"); case ..<90: L("Quasi al meglio"); default: L("Messo al meglio") } }
    /// Tra due valori noti si va dritti, fuori ci si ferma.
    static func ramp(_ v: Double, _ p: [(Double, Double)]) -> Int {
        guard let a = p.first, let z = p.last else { return 0 }; if v <= a.0 { return Int(a.1) }; if v >= z.0 { return Int(z.1) }
        for (a, b) in zip(p, p.dropFirst()) where v <= b.0 { return Int((a.1 + (b.1 - a.1) * (v - a.0) / (b.0 - a.0)).rounded()) }; return Int(z.1)
    }
    /// Scarto medio delle note da `f0` a 120 Hz, con la stessa media corta di `Audio.flatness`.
    static func even(_ d: [Double], from f0: Double) -> Double {
        var v: [Double] = []; for i in 1..<(Sim.nf - 1) where Sim.freqs[i] >= f0 && Sim.freqs[i] <= 120 { v.append((d[i - 1] + d[i] * 2 + d[i + 1]) / 4) }
        guard v.count > 8 else { return Audio.flatness(d) }; let m = v.reduce(0, +) / Double(v.count); return (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count)).squareRoot()
    }
    /// Energia dei rimbalzi nei primi millisecondi rispetto al suono diretto, media delle casse. Sotto i 600 Hz una cassa suona anche all'indietro, quindi conta pure il muro dietro.
    static func mud(_ p: Project) -> Double {
        let ear = SIMD3(p.ear.x, p.ear.y, p.earZ), n = max(1, p.speakers.count); func len(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
        return Wave.echoes(p).reduce(0.0) { o, e in
            let u = e.hit - e.from, w = ear - e.from, turn = (u * w).sum() / max(1e-6, len(u) * len(w)), high = 20 * log10(max(0.12, 0.5 + 0.5 * turn)), low = 20 * log10(0.72 + 0.28 * turn), t = max(0.2, e.ms)
            let near = exp(-t / 6), a = pow(10, e.db / 10), b = pow(10, (e.db - high + low) / 10); return o + (a + b) / 2 * near / Double(n)
        }
    }
    init(_ p: Project, sum: [Double], flat: Double) {
        let s = Sound(sum); parts = []
        // Dove stanno le casse e dove stai tu.
        let bad = p.wrong, tight = p.cramped, room = p.airAround, need = p.airNeed; var place = 100
        if let bad { place = switch bad { case .covered: 8; case .behind: 5; case .side: 20; case .near: 32; case .narrow: 45; case .wide: 45; case .uneven: 30 } }
        else if p.speakers.count == 2 {
            let d = p.speakers.map { hypot($0.x - p.ear.x, $0.y - p.ear.y) }, w = hypot(p.speakers[0].x - p.speakers[1].x, p.speakers[0].y - p.speakers[1].y), a = acos(max(-1, min(1, (d[0] * d[0] + d[1] * d[1] - w * w) / max(0.01, 2 * d[0] * d[1])))) * 180 / .pi
            place = Self.ramp(abs(a - 58), [(6, 100), (14, 88), (30, 62)]) - Int(min(25, abs(d[0] - d[1]) * 70)) - Int(tight * 30)
            if a < 48 || a > 66 || abs(d[0] - d[1]) >= 0.08 { place = min(place, 86) } // stessi limiti del controllo completo
        }
        parts.append(Part(id: "posto", name: L("Posizione"), say: bad?.title ?? (place > 87 ? L("Tu e le casse siete messi bene.") : L("Quasi un triangolo: si può affinare.")), points: place, weight: 20))
        // Quanto i primi rimbalzi si mescolano al suono diretto: attaccate al muro o in mezzo ai mobili arrivano subito e forti.
        // Gli alti vanno dritti: se il tweeter punta alle ginocchia o sopra la testa arrivano spenti.
        let tilt = p.speakers.count == 2 ? p.steep : 0, dull = Int(min(42, max(0, tilt - 7) * 2.4)), cm = Int((abs(p.lift) * 100).rounded())
        let mud = Self.mud(p); parts.append(Part(id: "scena", name: L("Voci e scena"), say: bad != .covered && dull > 6 ? L("I tweeter sono \(cm) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie: gli alti arrivano spenti.") : bad == .covered ? L("Tra te e una cassa c'è un mobile: voci e dettagli non arrivano.") : tight > 0.25 ? (need.back - room.back > need.side - room.side ? L("Le casse sono a \(Int((room.back * 100).rounded())) cm dal muro dietro: con almeno \(Int((need.back * 20).rounded()) * 5) la scena prende profondità.") : L("Una cassa è a \(Int((room.side * 100).rounded())) cm dal muro di lato: con almeno \(Int((need.side * 20).rounded()) * 5) le voci sono più pulite.")) : mud > 0.6 ? L("I primi rimbalzi arrivano subito e coprono le voci.") : mud > 0.28 ? L("Più aria intorno alle casse darebbe più profondità.") : L("Le casse respirano: voci pulite e scena profonda."), points: bad == .covered ? 10 : max(8, Self.ramp(mud, [(0.15, 100), (0.3, 85), (0.56, 60), (0.95, 38), (1.6, 12)]) - dull - Int(tight * 45)), weight: 20))
        // Quanto ballano le note che la cassa sa suonare. Che non scenda in basso si conta sotto, una volta sola.
        let even = min(flat, s.low > 26 ? Self.even(sum, from: s.low) : flat)
        parts.append(Part(id: "regolari", name: L("Bassi regolari"), say: s.plainRough, points: min(Self.ramp(even, [(1.8, 100), (3, 86), (4.5, 66), (6.5, 42), (10, 12)]), (s.peak?.db ?? 0) > 6 ? 55 : s.dip != nil ? 60 : 100), weight: 22))
        parts.append(Part(id: "profondi", name: L("Bassi profondi"), say: L("Scendono fino a \(Int(s.low.rounded())) Hz."), points: Self.ramp(s.low, [(24, 100), (34, 86), (45, 68), (60, 44), (90, 12)]), weight: 13))
        // Quanto valgono le casse in sé, da come sono fatte: né marca né prezzo.
        let breath = p.speakerPeak - p.goal, own = Double(Self.ramp(breath, [(-16, 20), (-8, 50), (-2, 74), (4, 90), (10, 100)])) * 0.65 + Double(p.speaker.waysPoints) * 0.35
        parts.append(Part(id: "casse", name: L("Casse"), say: breath < -8 ? L("I woofer sono piccoli per questa distanza: ad alto volume faticano.") : breath < 0 ? L("Bene a volume normale, sui picchi forti sono al limite.") : p.speaker.waysPoints > 95 ? L("Reggono i picchi senza sforzo e hanno un altoparlante apposta per le voci.") : L("Reggono i picchi senza sforzo."), points: Int(own.rounded()), weight: 12))
        // La potenza conta solo se si sa quale ampli c'è.
        if p.amp.model != nil {
            let top = p.level(p.farthest), k = p.amp.channels < p.channelsNeeded ? 15 : Self.ramp(top - p.goal, [(-14, 10), (-6, 50), (-3, 74), (0, 90), (4, 100)]); parts.append(Part(id: "potenza", name: L("Potenza"), say: p.ampSay, points: k, weight: 15))
        }
        let r = p.room.reverb; parts.append(Part(id: "stanza", name: L("Stanza"), say: r > 0.95 ? L("Rimbomba: servono tende, tappeti o pannelli.") : r < 0.2 ? L("Un po' troppo spenta.") : r > 0.65 ? L("Un po' viva: qualcosa di morbido aiuta.") : L("Né vuota né spenta."), points: Self.ramp(r, [(0.12, 60), (0.25, 100), (0.55, 100), (0.8, 78), (1.1, 56), (1.6, 28), (2.4, 8)]), weight: 15))
    }
    init(_ p: Project, _ c: Curve) { self.init(p, sum: c.sum, flat: c.flat) }
    init(_ f: Project.Fix) { self.init(f.project, sum: f.curve, flat: f.flat) }
}
extension Sound { var plainRough: String { if let p = peak, p.db > 6 { return L("Una nota rimbomba più delle altre.") }; if dip != nil { return L("Una nota quasi sparisce.") }; return rough > 4.5 ? L("Qualche nota esce più forte.") : L("Arrivano tutti allo stesso volume.") } }
extension Project {
    /// Le mosse che fanno salire il punteggio, prima quelle gratis, poi dalla più utile.
    func climbs(_ f: [Fix], from now: Score) -> [(fix: Fix, gain: Int)] { f.map { ($0, Score($0).total - now.total) }.filter { $0.1 > 0 }.sorted { $0.0.buy != $1.0.buy ? !$0.0.buy : $0.1 > $1.1 } }
    /// Quanto cambia con un ampli che basta davvero, e quanti watt servono. Vuoto se quello che hai va già bene.
    func stronger(_ now: Score) -> (watt: Int, gain: Int)? {
        guard amp.model != nil, let i = now.parts.firstIndex(where: { $0.id == "potenza" }), amp.channels >= channelsNeeded, level(farthest) < goal else { return nil }
        var s = now; s.parts[i].points = 90; let w = amp.watt * pow(10, (goal - level(farthest)) / 10), g = s.total - now.total; return g > 0 && w < 400 ? (Int((w / 10).rounded(.up) * 10), g) : nil
    }
}
extension SpeakerModel {
    /// I coni che fanno i bassi: i più grandi, tutti quelli della stessa misura.
    var bassCones: [Double] { let c = cones.filter { $0.kind == nil && $0.mm > 60 || $0.kind == .coax }.map(\.mm), m = c.max() ?? 0; return c.filter { $0 > m * 0.9 } }
    /// Aria che spostano, in metri cubi: superficie vera del cono per la corsa tipica di quella misura.
    var moved: Double { bassCones.reduce(0) { let d = $1 * 0.8 / 1000, x = $1 < 90 ? 2.0 : $1 < 118 ? 3 : $1 < 145 ? 4 : $1 < 185 ? 5.5 : $1 < 230 ? 7 : 9; return $0 + Double.pi * d * d / 4 * x / 1000 } }
    /// Come si dividono il lavoro: un medio tutto per le voci è il meglio, un cono grande che sale fino al tweeter è il peggio.
    var waysPoints: Int {
        let c = cones.filter { $0.kind == nil && $0.mm > 60 || $0.kind == .coax }, m = c.map(\.mm).max() ?? 0, guide = cones.contains { $0.kind == .horn || $0.kind == .guide }
        if c.contains(where: { $0.mm < m * 0.9 }) || c.contains(where: { $0.kind == .coax }) && c.contains(where: { $0.kind == nil }) { return 100 }
        if c.contains(where: { $0.kind == .coax }) { return 86 }; return min(100, (m <= 170 ? 76 : m <= 215 ? 64 : 54) + (guide ? 12 : 0))
    }
}
extension Project {
    /// Il volume pulito che i woofer riescono a fare dove ascolti, a 60 Hz: 80 se i bassi li fa il sub. Due casse insieme, appoggiate al pavimento.
    var speakerPeak: Double {
        let f = subs.isEmpty ? 60.0 : max(60, filter.fc), w = 2 * Double.pi * f, one = 20 * log10(max(1e-9, Thing.air * w * w * speaker.moved / (4 * Double.pi) / 2.0.squareRoot() / 2e-5)); return one + (speakers.count > 1 ? 6 : 0) + 6 - 20 * log10(max(0.8, farthest))
    }
}
