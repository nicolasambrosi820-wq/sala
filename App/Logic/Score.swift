import Foundation

/// Quanto rende il tuo impianto nella tua stanza, da 0 a 100. Non giudica la marca: conta solo quello che si può calcolare.
struct Score: Equatable {
    struct Part: Identifiable, Equatable { var id: String, name: String, say: String, points: Int, weight: Double, todo = "" }
    var parts: [Part]
    /// Le voci che contano. Posizione e potenza sono il minimo per ascoltare bene: se mancano tolgono punti, se ci sono non ne regalano.
    private var counted: [Part] {
        var q = parts.filter { $0.id != "posto" && $0.id != "potenza" }; for g in parts where g.id == "posto" || g.id == "potenza" { if Double(g.points) < Self.mean(q) { q.append(g) } }; return q
    }
    private static func mean(_ q: [Part]) -> Double { let w = q.reduce(0) { $0 + $1.weight }; return w > 0 ? exp(q.reduce(0) { $0 + log(max(5, Double($1.points))) * $1.weight } / w) : 0 }
    /// Il voto più alto che un difetto lascia prendere. Una stanza che rimbomba resta tale anche con casse ottime.
    /// Bassi profondi e casse non mettono un tetto: una cassa piccola non è un errore.
    static func roof(_ p: Part) -> Double {
        let table: [(Double, Double)] = [(0, 15), (20, 38), (45, 58), (66, 76), (86, 92), (96, 100)]
        guard ["posto", "scena", "regolari", "stanza", "potenza", "modi"].contains(p.id) else { return 100 }
        let v = Double(p.points)
        for (a, b) in zip(table, table.dropFirst()) where v <= b.0 { return a.1 + (b.1 - a.1) * max(0, v - a.0) / (b.0 - a.0) }; return 100
    }
    /// Media geometrica con un tetto: il difetto più grave decide quasi tutto. Resta un po' di media, così ogni miglioramento vero si vede.
    var exact: Double { let q = counted, m = Self.mean(q), top = q.map(Self.roof).min() ?? 100; return min(m, top) * 0.85 + m * 0.15 }
    /// La stessa media senza il tetto.
    var open: Double { Self.mean(counted) }
    /// Quanti punti toglie ogni voce, dalla più pesante. La somma è quello che manca per arrivare a 100.
    var losses: [(part: Part, points: Double)] {
        let q = counted, w = q.reduce(0) { $0 + $1.weight }, m = Self.mean(q); guard w > 0 else { return [] }
        let share = q.map { $0.weight * log(100 / max(5, Double($0.points))) }, all = share.reduce(0, +), low = q.indices.min { Self.roof(q[$0]) < Self.roof(q[$1]) }
        return q.indices.map { i in (q[i], (all > 0 ? (100 - m) * share[i] / all : 0) + (i == low ? m - exact : 0)) }.filter { $0.1 >= 0.5 }.sorted { $0.1 > $1.1 }
    }
    /// Solo i difetti veri: una voce già buona non si mostra come problema.
    var faults: [(part: Part, points: Double)] { losses.filter { $0.part.points < 90 } }
    var total: Int { Int(exact.rounded()) }
    var name: String { switch total { case ..<45: L("Da sistemare"); case ..<65: L("Può dare molto di più"); case ..<80: L("Buona base"); case ..<90: L("Quasi al meglio"); default: L("Messo al meglio") } }
    /// Tra due valori noti si va dritti, fuori ci si ferma.
    static func ramp(_ v: Double, _ p: [(Double, Double)]) -> Int {
        guard let a = p.first, let z = p.last else { return 0 }; if v <= a.0 { return Int(a.1) }; if v >= z.0 { return Int(z.1) }
        for (a, b) in zip(p, p.dropFirst()) where v <= b.0 { return Int((a.1 + (b.1 - a.1) * (v - a.0) / (b.0 - a.0)).rounded()) }; return Int(z.1)
    }
    /// Scarto medio delle note da `f0` a `top` Hz, con la stessa media corta di `Audio.flatness`.
    static func even(_ d: [Double], from f0: Double, to top: Double = 120) -> Double {
        var v: [Double] = []; for i in 1..<(Sim.nf - 1) where Sim.freqs[i] >= f0 && Sim.freqs[i] <= top { v.append((d[i - 1] + d[i] * 2 + d[i + 1]) / 4) }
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
    /// Le note entro un terzo d'ottava: l'orecchio non distingue differenze più strette, e un buco sottile non si nota.
    private static let third: [ClosedRange<Int>] = Sim.freqs.indices.map { i in let k = Sim.freqs.indices.filter { abs(log2(Sim.freqs[$0] / Sim.freqs[i])) <= 1.0 / 6 }; return k.first!...k.last! }
    /// Quanto ballano i bassi a terzi d'ottava, in dB, da dove la cassa comincia a suonare fino a 200 Hz.
    static func sway(_ sum: [Double], from f0: Double) -> Double {
        let e = sum.map { pow(10, $0 / 10) }, v = Sim.freqs.indices.filter { Sim.freqs[$0] >= f0 }.map { i in 10 * log10(e[third[i]].reduce(0, +) / Double(third[i].count)) }
        let m = v.reduce(0, +) / Double(max(1, v.count)); return (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(max(1, v.count))).squareRoot()
    }
    static func bass(_ sum: [Double], _ flat: Double) -> Int {
        let s = Sound(sum), move = s.lows.map { Self.sway(sum, from: max(26, $0)) }.reduce(0, +) / Double(max(1, s.lows.count))
        // Una nota sola fuori posto pesa per quanto è fuori. I rimbombi si sentono più dei buchi (Bücklein 1981), quindi costano di più.
        let high = ramp(s.peak?.db ?? 0, [(5, 100), (6, 92), (8, 78), (11, 56), (15, 30)]), hole = ramp(-(s.dip?.db ?? 0), [(7, 100), (10, 86), (15, 66), (22, 45), (30, 35)])
        // La stessa misura della frase "Bassi un po' irregolari": se la frase compare, il voto lo deve dire.
        return min(ramp(move, [(2, 100), (3.2, 90), (4.5, 76), (6, 58), (8, 36), (10.5, 12)]), ramp(s.rough, [(3.2, 100), (3.8, 87), (5.5, 66), (8, 42), (12, 12)]), high, hole)
    }
    /// Quanto la voce arriva prima dell'eco, in dB: energia nei primi 50 millesimi contro tutto quello che resta (C50, formula di Barron). Più la stanza è viva e più sei lontano, più scende.
    static func clear(_ p: Project) -> Double {
        let t = max(0.1, (p.room.echo(2) + p.room.echo(3)) / 2), d = p.speakers.map { hypot($0.x - p.ear.x, $0.y - p.ear.y) }, m = max(0.5, d.reduce(0, +) / Double(max(1, d.count))), late = 31200 * t / max(5, p.room.volume), keep = exp(-0.69 / t)
        return 10 * log10((300 / (m * m) + late * (1 - keep)) / max(1e-6, late * keep))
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
        // Una cassa sola: vale quanto è larga vista da te, con la stessa scala di due casse troppo vicine tra loro.
        let one = p.speakers.count == 1 && p.car == nil, bar = p.speaker.form == "b"
        if one { let s = p.speakers[0], d = max(0.4, hypot(s.x - p.ear.x, s.y - p.ear.y)), a = bar ? 2 * atan(p.speaker.w / 2000 / d) * 180 / .pi : 0; place = bad == nil ? Self.ramp(abs(a - 58), [(6, 100), (14, 88), (26, 62), (34, 45), (50, 36)]) : 20 }
        parts.append(Part(id: "posto", name: L("Posizione"), say: bad?.title ?? (one ? (bar ? L("È una soundbar: la musica resta stretta davanti a te.") : L("È una cassa sola: destra e sinistra non ci sono.")) : place > 87 ? L("Tu e le casse siete messi bene.") : L("Quasi un triangolo: si può affinare.")), points: place, weight: 12, todo: bad == .covered ? L("Togli il mobile tra te e la cassa.") : one ? L("Non è un errore di posizione: è il limite di un pezzo solo. Con due casse staccate la musica si apre.") : L("Fai un triangolo con i lati uguali tra te e le due casse.")))
        // Quanto i primi rimbalzi si mescolano al suono diretto: attaccate al muro o in mezzo ai mobili arrivano subito e forti.
        // Gli alti vanno dritti: se il tweeter punta alle ginocchia o sopra la testa arrivano spenti.
        let tilt = p.speakers.count == 2 ? p.steep : 0, dull = Int(min(42, max(0, tilt - 7) * 2.4)), cm = Int((abs(p.lift) * 100).rounded())
        let hits = Wave.echoes(p), mud = Self.mud(p, hits), neat = Self.clean(p, hits), loud = neat < 88, warm = p.tuned == true && p.eqOn ? max(95, Self.warm(p, hits)) : Self.warm(p, hits), clear = Self.ramp(Self.clear(p), [(-6, 8), (0, 32), (3, 52), (6, 74), (9, 90), (12, 100)])
        // Quattro cose diverse: rimbalzi vicini, regola dello studio, voci basse, eco. Ognuna pesa per quanto si sente: la terza vale per un punto solo della testa, quindi conta poco.
        let mix = exp(0.35 * log(Double(max(5, Self.ramp(mud, [(0.15, 100), (0.3, 88), (0.56, 62), (0.95, 38), (1.6, 12)])))) + 0.15 * log(Double(neat)) + 0.15 * log(Double(max(5, warm))) + 0.35 * log(Double(clear)))
        let voice = max(8, min(Self.ramp(hide, [(0, 100), (1, 10)]), Int(mix.rounded())) - dull - Int(tight * 45)); parts.append(Part(id: "scena", name: L("Voci e scena"), say: bad != .covered && dull > 6 ? L("I tweeter sono \(cm) cm \(p.lift > 0 ? L("sopra") : L("sotto")) le orecchie: gli alti arrivano spenti.") : bad == .covered ? L("Tra te e una cassa c'è un mobile: voci e dettagli non arrivano.") : tight > 0.25 ? (need.back - room.back > need.side - room.side ? L("Le casse sono a \(Int((room.back * 100).rounded())) cm dal muro dietro le casse: con almeno \(Int((need.back * 20).rounded()) * 5) la scena prende profondità.") : L("Una cassa è a \(Int((room.side * 100).rounded())) cm dal muro di lato: con almeno \(Int((need.side * 20).rounded()) * 5) le voci sono più pulite.")) : mud > 0.6 ? L("I primi rimbalzi arrivano subito e coprono le voci.") : clear < 60 ? L("L'eco della stanza copre un po' le voci.") : mud > 0.4 ? L("Più aria intorno alle casse darebbe più profondità.") : loud ? L("Le casse respirano, ma muri, soffitto o pavimento rimandano ancora troppo suono.") : voice < 90 ? L("Voci già chiare, ma qualche rimbalzo si sente ancora.") : L("Le casse respirano: voci pulite e scena profonda."), points: voice, weight: 20, todo: bad == .covered ? L("Togli il mobile tra te e la cassa.") : dull > 6 ? L("Porta i tweeter all'altezza delle orecchie.") : tight > 0.25 ? L("Stacca le casse dai muri.") : mud > 0.4 && mud <= 0.6 && clear >= 60 ? L("Stacca le casse dai muri e dai mobili vicini.") : p.rug ? L("Metti tende o pannelli dove il suono rimbalza.") : L("Metti un tappeto davanti alle casse, poi tende o pannelli dove il suono rimbalza.")))
        // Quanto ballano le note che la cassa sa suonare. Che non scenda in basso si conta sotto, una volta sola.
        // Vale metà dove sei seduto e metà i due punti a 20 cm: nessuno tiene la testa ferma.
        let here = Self.bass(sum, flat), near = side.map { Self.bass($0, Audio.flatness($0)) }, bass = near.isEmpty ? here : Int((Double(here) * 0.5 + Double(near.reduce(0, +)) / Double(near.count) * 0.5).rounded())
        parts.append(Part(id: "regolari", name: L("Bassi regolari"), say: here - bass > 12 ? L("Qui i bassi vanno bene, ma se ti sposti di 20 cm cambiano.") : bass < 90 && s.rough <= Sound.uneven && s.dip == nil && (s.peak?.db ?? 0) <= 6 ? L("Qualche nota esce più forte.") : s.plainRough, points: bass, weight: 22, todo: s.dip != nil && (s.peak?.db ?? 0) <= 6 ? L("Sposta te o le casse di 20-30 cm. Alzare quella nota con l'equalizzatore non serve.") : L("Prima sposta casse e divano. Poi trappole negli angoli, e l'equalizzatore solo per abbassare le note forti.")))
        // La stanza aiuta in basso, ma una sola nota che risuona non è un basso profondo: al massimo mezza ottava sotto quello che fanno le casse o il sub.
        // Il limite è dove il livello scende di 9 dB. Una nota che sta a un pelo dalla soglia non deve far saltare il voto: si fa la media tra 7 e 11.
        let own0 = p.subs.isEmpty ? p.speaker.knee : min(p.speaker.knee, p.subModel?.knee ?? Audio.f3(p.woofer, p.box)), deep = max(s.low, own0 * 0.7), reach = s.lows.map { Self.ramp(max($0, own0 * 0.7), [(24, 100), (34, 86), (45, 68), (60, 44), (90, 12)]) }
        parts.append(Part(id: "profondi", name: L("Bassi profondi"), say: L("Scendono fino a \(Int(deep.rounded())) Hz."), points: reach.reduce(0, +) / max(1, reach.count), weight: 10, todo: L("Più giù ci arriva solo un sub. Non è un errore.")))
        // Quanto valgono le casse in sé, da come sono fatte: né marca né prezzo.
        let breath = p.speakerPeak - p.goal, own = Double(Self.ramp(breath, [(-16, 20), (-8, 45), (-2, 66), (4, 80), (10, 90), (18, 100)])) * 0.65 + Double(p.speaker.waysPoints) * 0.35
        parts.append(Part(id: "casse", name: L("Casse"), say: breath < -8 ? L("I woofer sono piccoli per questa distanza: ad alto volume faticano.") : breath < 0 ? L("Bene a volume normale, sui picchi forti sono al limite.") : p.speaker.waysPoints > 95 ? L("Reggono i picchi senza sforzo e hanno un altoparlante apposta per le voci.") : own < 90 ? L("Reggono i picchi. Un altoparlante apposta per le voci farebbe di più.") : L("Reggono i picchi senza sforzo."), points: Int(own.rounded()), weight: 12, todo: breath < 0 ? L("Siediti più vicino o ascolta più piano. Un sub toglie fatica ai woofer.") : L("È il limite di queste casse, non un errore.")))
        // La potenza conta solo se si sa quale ampli c'è.
        if p.amp.model != nil {
            let top = p.level(p.farthest), k = p.amp.channels < p.channelsNeeded ? 15 : Self.ramp(top - p.goal, [(-14, 10), (-6, 50), (-3, 74), (0, 90), (4, 100)]); parts.append(Part(id: "potenza", name: L("Potenza"), say: p.ampSay, points: k, weight: 15, todo: L("Serve un ampli più potente, oppure siediti più vicino.")))
        }
        // Stessa norma: la coda giusta dipende da quanto è grande la stanza, tra 0,2 e 0,4 secondi.
        let r = (p.room.echo(2) + p.room.echo(3)) / 2, aim = min(0.4, max(0.2, 0.25 * pow(p.room.volume / 100, 1.0 / 3))), off = r - aim
        // Solo voci e alti: quanto restano i bassi si conta sotto, una volta sola.
        let live = off < 0 ? Self.ramp(-off, [(0.05, 100), (0.12, 85), (0.2, 60)]) : Self.ramp(off, [(0.05, 100), (0.15, 88), (0.3, 72), (0.55, 50), (0.9, 28), (2, 8)])
        parts.append(Part(id: "stanza", name: L("Stanza"), say: p.bare && off > 0.05 ? L("È quasi vuota: il suono rimbalza e resta nell'aria.") : r > 0.95 ? L("Rimbomba: servono tende, tappeti o pannelli.") : off < -0.08 ? L("Un po' troppo spenta.") : live < 90 ? L("Un po' viva: qualcosa di morbido aiuta.") : L("Né vuota né spenta."), points: live, weight: 16, todo: off < -0.08 ? L("Togli qualcosa di morbido.") : p.rug ? L("Aggiungi tende pesanti, una libreria piena o qualche pannello.") : L("Aggiungi un tappeto, tende pesanti e una libreria piena.")))
        // Quanto restano le note basse, contro quanto deve durare una risonanza perché si senta nella musica.
        let t = p.room.tail; parts.append(Part(id: "modi", name: L("Durata dei bassi"), say: t.say, points: t.points, weight: 18, todo: L("Le misure non si cambiano. Trappole grandi negli angoli accorciano queste note.")))
    }
    init(_ p: Project, _ c: Curve) { self.init(p, sum: c.sum, flat: c.flat, side: c.side) }
    init(_ f: Project.Fix) { self.init(f.project, sum: f.curve, flat: f.flat, side: f.side) }
}
extension Sound {
    /// Da qui in su i bassi si dicono irregolari: la stessa soglia dove il voto comincia a scendere sul serio.
    static let uneven = 3.8
    var plainRough: String { if let p = peak, p.db > 6 { return L("Una nota rimbomba più delle altre.") }; if dip != nil { return L("Una nota quasi sparisce.") }; return rough > Sound.uneven ? L("Qualche nota esce più forte.") : L("Arrivano tutti allo stesso volume.") }
}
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
        // Le trombe di misure diverse si dividono il lavoro: la più grande fa le voci.
        if Set(cones.filter { $0.kind == .horn }.map(\.mm)).count > 1, !c.isEmpty { return 100 }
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
extension Room {
    /// Come si distribuiscono le risonanze. Dalle misure vere e da quanto la stanza trattiene i bassi si calcola l'energia di tutti i modi, nota per nota, fino a 140 Hz.
    /// Ogni modo è largo 2,2 / T60: due sulla stessa nota si sommano in un picco e lasciano un vuoto accanto. `spread` è lo scarto in dB dalla linea che la stanza avrebbe con le note ben divise.
    /// Vale per stanze rettangolari col soffitto piano, dove la formula è esatta. Per le altre resta la curva del motore.
    var modal: (spread: Double, peak: Double, axes: [Int], alone: Bool, hz: [Double], over: [Double])? {
        let b = bounds, w = b.x1 - b.x0, l = b.y1 - b.y0, h = ceiling.high; guard ceiling.kind == .flat, poly.count == 4, abs(area - w * l) < 0.001, min(w, l, h) > 0.5, max(w, l, h) <= 40 else { return nil }
        let c = soundSpeed, fade = fades, top = 200.0; func half(_ f: Double) -> Double { 1.1 / max(0.15, fade(f)) }; var m: [(f: Double, i: Int, j: Int, k: Int)] = []
        for i in 0...Int(2 * w * top / c) { for j in 0...Int(2 * l * top / c) { for k in 0...Int(2 * h * top / c) where i + j + k > 0 {
            let x = Double(i) / w, y = Double(j) / l, z = Double(k) / h, f = c / 2 * (x * x + y * y + z * z).squareRoot(); if f < top { m.append((f, i, j, k)) } } } }
        let wide = m.map { half($0.f) }
        var hz: [Double] = [], v: [Double] = [], f = c / 2 / max(w, l, h); while f <= 140 { var e = 1 / (f * f); for (n, q) in m.enumerated() { let d = f * f - q.f * q.f, a = 2 * f * wide[n]; e += f * f / (d * d + a * a) }; hz.append(f); v.append(10 * log10(e)); f *= pow(2, 1.0 / 48) }
        guard v.count > 24 else { return nil }; let n = Double(v.count), x = hz.map { log2($0) }, mx = x.reduce(0, +) / n, my = v.reduce(0, +) / n
        var xy = 0.0, xx = 0.0; for i in v.indices { xy += (x[i] - mx) * (v[i] - my); xx += (x[i] - mx) * (x[i] - mx) }
        var sum = 0.0, peak = (-1e9, hz[0]), over: [Double] = []; for i in v.indices { let r = v[i] - my - xy / xx * (x[i] - mx); over.append(r); sum += r * r; if r > peak.0 { peak = (r, hz[i]) } }
        // Chi suona su quella nota: i modi dentro la sua larghezza. I lati si nominano solo se lo spingono da soli.
        let near = m.filter { abs($0.f - peak.1) <= max(half(peak.1), peak.1 * 0.03) }; var axes: [Int] = []; for q in near { let o = [q.i, q.j, q.k]; if o.filter({ $0 > 0 }).count == 1, let a = o.firstIndex(where: { $0 > 0 }), !axes.contains(a) { axes.append(a) } }
        return ((sum / n).squareRoot(), peak.1, axes.sorted(), near.count < 2, hz, over)
    }
    /// Da quanti secondi in su una risonanza si sente nella musica: 0,51 a 63 Hz e 0,12 a 250 Hz (Fazenda, Stephenson e Goldberg, JASA 2015). Sotto i 63 Hz vale la prova coi suoni di laboratorio, 0,9 a 32 Hz.
    static func heard(_ f: Double) -> Double {
        let t: [(Double, Double)] = [(32, 0.9), (63, 0.51), (250, 0.12)], g = min(250, max(32, f)); for (a, b) in zip(t, t.dropFirst()) where g <= b.0 { return a.1 * pow(b.1 / a.1, log(g / a.0) / log(b.0 / a.0)) }; return 0.12
    }
    /// Quanto dura ogni nota contro quanto basta per sentirla. Una nota che parte più forte ci mette di più a sparire: ogni 20 dB in più vale una volta la sua durata.
    /// Così due lati uguali pesano da soli, senza nessuna regola: le loro note si sommano, partono più forti e finiscono dopo.
    var tail: (points: Int, say: String) {
        let long = rumble, fade = fades, m = modal, hz = m?.hz ?? stride(from: 32.0, through: 140, by: 4).map { $0 }, over = m?.over ?? hz.map { _ in 2 }
        let stay = hz.indices.map { fade(hz[$0]) * (1 + max(0, over[$0]) / 20) }, k = hz.indices.map { log2(stay[$0] / Self.heard(hz[$0])) }, mean = k.reduce(0, +) / Double(k.count), rough = m.map { max(0, $0.spread - 1.2) * 0.22 } ?? 0.2
        let points = Score.ramp(mean + rough, [(0.1, 100), (0.6, 90), (1.1, 76), (1.8, 54), (2.6, 32), (4, 10)])
        func s(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }
        if points >= 88 { return (points, L("I bassi si fermano in fretta.")) }
        guard let m, let i = hz.firstIndex(where: { $0 >= m.peak }) else { return (points, L("I bassi restano nell'aria \(s(long)) secondi e coprono la nota dopo.")) }
        let f = Int(m.peak.rounded()), side = [L("larghezza"), L("profondità"), L("altezza")], time = s(min(4, stay[i])), limit = s(Self.heard(hz[i]))
        if m.axes.count == 2 { return (points, L("A \(f) Hz \(side[m.axes[0]]) e \(side[m.axes[1]]) risuonano insieme: la nota dura \(time) secondi, e si sente già da \(limit).")) }
        if m.axes.count == 3 { return (points, L("A \(f) Hz tutti i lati risuonano insieme: la nota dura \(time) secondi, e si sente già da \(limit).")) }
        return (points, L("A \(f) Hz la nota dura \(time) secondi, e si sente già da \(limit)."))
    }
}
extension Project {
    var rug: Bool { room.furniture.contains { $0.kind == .tappeto } }
    /// Niente che trattenga il suono: né morbidi, né tende, né pannelli.
    var bare: Bool {
        let soft = room.furniture.contains { [.divano, .letto, .lettoDoppio, .poltrona, .tappeto, .libreria].contains($0.kind) }
        return !soft && room.panels.isEmpty && room.clouds.isEmpty && room.floor != .moquette && !room.openings.contains { $0.curtain != nil && $0.drawn != false }
    }
}
