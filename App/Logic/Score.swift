import Foundation

/// Quanto rende il tuo impianto nella tua stanza, da 0 a 100. Non giudica la marca: conta solo quello che si può calcolare.
struct Score: Equatable {
    struct Part: Identifiable, Equatable { var id: String, name: String, say: String, points: Int, weight: Double }
    var parts: [Part]
    /// Media geometrica: una voce ottima non può nascondere una pessima.
    /// Posizione e potenza sono il minimo per ascoltare bene: se mancano tolgono punti, se ci sono non ne regalano.
    var exact: Double {
        func mean(_ q: [Part]) -> Double { let w = q.reduce(0) { $0 + $1.weight }; return w > 0 ? exp(q.reduce(0) { $0 + log(max(5, Double($1.points))) * $1.weight } / w) : 0 }
        var q = parts.filter { $0.id != "posto" && $0.id != "potenza" }; for g in parts where g.id == "posto" || g.id == "potenza" { if Double(g.points) < mean(q) { q.append(g) } }; return mean(q)
    }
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
    static func mud(_ p: Project, _ all: [Echo]? = nil) -> Double {
        let ear = SIMD3(p.ear.x, p.ear.y, p.earZ), n = max(1, p.speakers.count); func len(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }
        return (all ?? Wave.echoes(p)).reduce(0.0) { o, e in
            let u = e.hit - e.from, w = ear - e.from, turn = (u * w).sum() / max(1e-6, len(u) * len(w)), high = p.speaker.beam(turn), low = 20 * log10(0.72 + 0.28 * turn), t = max(0.2, e.ms)
            let near = exp(-t / 6), a = pow(10, e.db / 10), b = pow(10, (e.db - high + low) / 10); return o + (a + b) / 2 * near / Double(n)
        }
    }
    /// La regola delle sale d'ascolto da studio (ITU-R BS.1116, EBU 3276): nei primi 15 ms ogni rimbalzo sta almeno 10 dB sotto il suono diretto. Si perde un punto e mezzo per ogni dB di troppo.
    static func clean(_ p: Project, _ all: [Echo]? = nil) -> Int { let over = (all ?? Wave.echoes(p)).filter { $0.ms <= 15 }.reduce(0.0) { $0 + max(0, $1.db + 10) } / Double(max(1, p.speakers.count)); return max(20, Int((100 - over * 1.5).rounded())) }
    /// Da 120 a 500 Hz: suono diretto più primi rimbalzi, con la loro fase. Dove si annullano resta un buco nelle voci basse. Media a terzi d'ottava, come nelle norme: tre dB di scarto sono il limite.
    static func warm(_ p: Project, _ known: [Echo]? = nil) -> Int {
        let ear = SIMD3(p.ear.x, p.ear.y, p.earZ), all = known ?? Wave.echoes(p); func len(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }; guard !p.speakers.isEmpty else { return 100 }
        var tot = 0.0
        for n in p.speakers.indices {
            let mine = all.filter { $0.speaker == n }.map { e -> (Double, Double) in let u = e.hit - e.from, w = ear - e.from, turn = (u * w).sum() / max(1e-6, len(u) * len(w)); return (e.ms / 1000, pow(10, (e.db - p.speaker.beam(turn) + 20 * log10(0.72 + 0.28 * turn)) / 20)) }
            let v = (0...6).map { k -> Double in let f0 = 125 * pow(2, Double(k) / 3); return 10 * log10((-4...4).map { j -> Double in let w = 2 * Double.pi * f0 * pow(2, Double(j) / 27); let re = mine.reduce(1.0) { $0 + $1.1 * cos(w * $1.0) }, im = mine.reduce(0.0) { $0 - $1.1 * sin(w * $1.0) }; return re * re + im * im }.reduce(0, +) / 9) }
            let m = v.reduce(0, +) / 7; tot += (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / 7).squareRoot()
        }
        return ramp(tot / Double(p.speakers.count), [(1, 100), (2, 86), (3, 68), (4.5, 45), (7, 20)])
    }
    static func bass(_ sum: [Double], _ flat: Double) -> Int {
        let s = Sound(sum), even = s.lows.map { min(flat, $0 > 26 ? Self.even(sum, from: $0) : flat) }.reduce(0, +) / Double(max(1, s.lows.count))
        // Una nota sola fuori posto pesa per quanto è fuori. I rimbombi si sentono più dei buchi (Bücklein 1981), quindi costano di più.
        let high = ramp(s.peak?.db ?? 0, [(5, 100), (6, 90), (8, 70), (11, 50), (15, 30)]), hole = ramp(-(s.dip?.db ?? 0), [(6, 100), (10, 82), (15, 62), (22, 45), (30, 35)])
        return min(ramp(even, [(1.8, 100), (3, 86), (4.5, 66), (6.5, 42), (10, 12)]), high, hole)
    }
    init(_ p: Project, sum: [Double], flat: Double, side: [[Double]] = []) {
        let s = Sound(sum); parts = []
        // Dove stanno le casse e dove stai tu.
        let bad = p.wrong, tight = p.cramped, room = p.airAround, need = p.airNeed; var place = 100
        let hide = p.hidden?.much ?? 0
        if p.speakers.count == 2, p.car == nil {
            let d = p.speakers.map { hypot($0.x - p.ear.x, $0.y - p.ear.y) }, w = hypot(p.speakers[0].x - p.speakers[1].x, p.speakers[0].y - p.speakers[1].y), a = acos(max(-1, min(1, (d[0] * d[0] + d[1] * d[1] - w * w) / max(0.01, 2 * d[0] * d[1])))) * 180 / .pi
            // Ogni difetto cresce un po' alla volta: un centimetro non fa passare da giusto a sbagliato.
            let v = p.look, ahead = p.speakers.map { ($0.x - p.ear.x) * v.x + ($0.y - p.ear.y) * v.y }, mx = (p.speakers[0].x + p.speakers[1].x) / 2 - p.ear.x, my = (p.speakers[0].y + p.speakers[1].y) / 2 - p.ear.y, m = hypot(mx, my), facing = m > 0.05 ? (mx * v.x + my * v.y) / m : 1
            place = max(5, min(Self.ramp(abs(a - 58), [(6, 100), (14, 88), (26, 62), (34, 45), (50, 36)]) - Int(min(25, abs(d[0] - d[1]) * 70)) - Int(tight * 30), Self.ramp(abs(d[0] - d[1]), [(0.2, 100), (0.28, 60), (0.45, 30)]), Self.ramp(d.min()! - p.least, [(-0.6, 32), (-0.25, 60), (-0.1, 100)]), Self.ramp(facing, [(0, 5), (0.6, 20), (0.8, 60), (0.92, 100)]), Self.ramp(ahead.min()!, [(-0.3, 5), (0.15, 40), (0.5, 100)]), Self.ramp(hide, [(0, 100), (1, 8)])))
            if a < 48 || a > 66 || abs(d[0] - d[1]) >= 0.08 { place = min(place, 86) } // stessi limiti del controllo completo
        }
        parts.append(Part(id: "posto", name: L("Posizione"), say: bad?.title ?? (place > 87 ? L("Tu e le casse siete messi bene.") : L("Quasi un triangolo: si può affinare.")), points: place, weight: 12))
        // Quanto i primi rimbalzi si mescolano al suono diretto: attaccate al muro o in mezzo ai mobili arrivano subito e forti.
        // Gli alti vanno dritti: se il tweeter punta alle ginocchia o sopra la testa arrivano spenti.
        let tilt = p.speakers.count == 2 ? p.steep : 0, dull = Int(min(42, max(0, tilt - 7) * 2.4)), cm = Int((abs(p.lift) * 100).rounded())
        let hits = Wave.echoes(p), mud = Self.mud(p, hits), neat = Self.clean(p, hits), loud = neat < 88; parts.append(Part(id: "scena", name: L("Voci e scena"), say: bad != .covered && dull > 6 ? L("I tweeter sono \(cm) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie: gli alti arrivano spenti.") : bad == .covered ? L("Tra te e una cassa c'è un mobile: voci e dettagli non arrivano.") : tight > 0.25 ? (need.back - room.back > need.side - room.side ? L("Le casse sono a \(Int((room.back * 100).rounded())) cm dal muro dietro le casse: con almeno \(Int((need.back * 20).rounded()) * 5) la scena prende profondità.") : L("Una cassa è a \(Int((room.side * 100).rounded())) cm dal muro di lato: con almeno \(Int((need.side * 20).rounded()) * 5) le voci sono più pulite.")) : mud > 0.6 ? L("I primi rimbalzi arrivano subito e coprono le voci.") : mud > 0.28 ? L("Più aria intorno alle casse darebbe più profondità.") : loud ? L("Le casse respirano, ma muri, soffitto o pavimento rimandano ancora troppo suono.") : L("Le casse respirano: voci pulite e scena profonda."), points: max(8, min(Self.ramp(hide, [(0, 100), (1, 10)]), Self.ramp(mud, [(0.15, 100), (0.3, 85), (0.56, 60), (0.95, 38), (1.6, 12)]), neat, p.tuned == true && p.eqOn ? max(95, Self.warm(p, hits)) : Self.warm(p, hits)) - dull - Int(tight * 45)), weight: 20))
        // Quanto ballano le note che la cassa sa suonare. Che non scenda in basso si conta sotto, una volta sola.
        // Vale metà dove sei seduto e metà i due punti a 20 cm: nessuno tiene la testa ferma.
        let here = Self.bass(sum, flat), near = side.map { Self.bass($0, Audio.flatness($0)) }, bass = near.isEmpty ? here : Int((Double(here) * 0.5 + Double(near.reduce(0, +)) / Double(near.count) * 0.5).rounded())
        parts.append(Part(id: "regolari", name: L("Bassi regolari"), say: here - bass > 12 ? L("Qui i bassi vanno bene, ma se ti sposti di 20 cm cambiano.") : s.plainRough, points: bass, weight: 22))
        // La stanza aiuta in basso, ma una sola nota che risuona non è un basso profondo: al massimo mezza ottava sotto quello che fanno le casse o il sub.
        // Il limite è dove il livello scende di 9 dB. Una nota che sta a un pelo dalla soglia non deve far saltare il voto: si fa la media tra 7 e 11.
        let own0 = p.subs.isEmpty ? p.speaker.knee : min(p.speaker.knee, p.subModel?.knee ?? Audio.f3(p.woofer, p.box)), deep = max(s.low, own0 * 0.7), reach = s.lows.map { Self.ramp(max($0, own0 * 0.7), [(24, 100), (34, 86), (45, 68), (60, 44), (90, 12)]) }
        parts.append(Part(id: "profondi", name: L("Bassi profondi"), say: L("Scendono fino a \(Int(deep.rounded())) Hz."), points: reach.reduce(0, +) / max(1, reach.count), weight: 13))
        // Quanto valgono le casse in sé, da come sono fatte: né marca né prezzo.
        let breath = p.speakerPeak - p.goal, own = Double(Self.ramp(breath, [(-16, 20), (-8, 45), (-2, 66), (4, 80), (10, 90), (18, 100)])) * 0.65 + Double(p.speaker.waysPoints) * 0.35
        parts.append(Part(id: "casse", name: L("Casse"), say: breath < -8 ? L("I woofer sono piccoli per questa distanza: ad alto volume faticano.") : breath < 0 ? L("Bene a volume normale, sui picchi forti sono al limite.") : p.speaker.waysPoints > 95 ? L("Reggono i picchi senza sforzo e hanno un altoparlante apposta per le voci.") : L("Reggono i picchi senza sforzo."), points: Int(own.rounded()), weight: 16))
        // La potenza conta solo se si sa quale ampli c'è.
        if p.amp.model != nil {
            let top = p.level(p.farthest), k = p.amp.channels < p.channelsNeeded ? 15 : Self.ramp(top - p.goal, [(-14, 10), (-6, 50), (-3, 74), (0, 90), (4, 100)]); parts.append(Part(id: "potenza", name: L("Potenza"), say: p.ampSay, points: k, weight: 15))
        }
        // Stessa norma: la coda giusta dipende da quanto è grande la stanza, tra 0,2 e 0,4 secondi.
        let r = p.room.reverb, aim = min(0.4, max(0.2, 0.25 * pow(p.room.volume / 100, 1.0 / 3))), off = r - aim
        // I bassi possono restare al massimo 0,3 secondi in più (EBU 3276). Se restano troppo ogni nota copre la successiva: l'equalizzatore non basta, servono trappole.
        let long = p.room.rumble, tail = String(format: "%.1f", long).replacingOccurrences(of: ".", with: Lingua.italian ? "," : "."), over = max(0, long - aim - 0.3), slow = Self.ramp(over, [(0, 100), (0.15, 86), (0.4, 62), (0.8, 40), (1.6, 18)]), live = off < 0 ? Self.ramp(-off, [(0.05, 100), (0.12, 85), (0.2, 60)]) : Self.ramp(off, [(0.05, 100), (0.15, 86), (0.3, 70), (0.55, 50), (0.9, 28), (2, 8)])
        parts.append(Part(id: "stanza", name: L("Stanza"), say: slow < live && slow < 86 ? L("I bassi restano nell'aria \(tail) secondi: servono trappole negli angoli.") : r > 0.95 ? L("Rimbomba: servono tende, tappeti o pannelli.") : off < -0.08 ? L("Un po' troppo spenta.") : off > 0.15 ? L("Un po' viva: qualcosa di morbido aiuta.") : L("Né vuota né spenta."), points: min(live, slow), weight: 20))
    }
    init(_ p: Project, _ c: Curve) { self.init(p, sum: c.sum, flat: c.flat, side: c.side) }
    init(_ f: Project.Fix) { self.init(f.project, sum: f.curve, flat: f.flat, side: f.side) }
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
    /// Quanto cala il suono di voci e alti fuori asse, in dB. `turn` è il coseno dell'angolo.
    /// Una cassa normale fa come mezza sfera morbida; una tromba stringe il fascio: metà pressione già a circa 45 gradi.
    func beam(_ turn: Double) -> Double { 20 * log10(max(0.12, pow(0.5 + 0.5 * turn, cones.contains { $0.kind == .horn } ? 4 : 1))) }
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
