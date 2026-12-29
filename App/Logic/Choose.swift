import Foundation

// MARK: Ampli e casse
/// Stanno bene insieme? Solo quello che si può calcolare: volume, carico e canali. Il timbro resta gusto.
struct Verdict { enum Level: Int { case bad, edge, good }; var level: Level; var why: [String]
    var title: String { switch level { case .good: L("Stanno bene insieme"); case .edge: L("Insieme sono al limite"); case .bad: L("Insieme no") } }
}
extension Project {
    var ampVerdict: Verdict? {
        guard let m = amp.model else { return nil }; var l = Verdict.Level.good, w: [String] = []; func drop(_ x: Verdict.Level) { if x.rawValue < l.rawValue { l = x } }
        let ohm = speaker.ohm ?? amp.ohm, top = level(farthest), miss = goal - top, name = String(Int(ohm.rounded()))
        if speaker.active { return Verdict(level: .bad, why: [L("Queste casse hanno già l'ampli dentro: un altro ampli non si collega."), L("Basta un lettore con l'uscita regolabile.")]) }
        if amp.channels < channelsNeeded { drop(.bad); w.append(L("Servono \(channelsNeeded) canali, ne ha \(amp.channels).")) }
        if miss > 3 { drop(miss > 9 ? .bad : .edge); w.append(L("Da te arriva a \(Int(top.rounded())) dB: per i picchi ne servono \(Int(goal)).")) } else { w.append(L("Da te arriva a \(Int(top.rounded())) dB, con \(Int(amp.watt.rounded())) W per cassa: il volume basta.")) }
        // Un carico basso chiede corrente: chi non scrive i watt a 4 ohm non promette niente.
        if ohm < 5, m.w4 <= 0 { drop(.edge); w.append(L("Le casse sono da \(name) Ω e l'ampli non dichiara i watt a 4 Ω: controlla sulla scheda che li accetti.")) }
        else if ohm < 5, m.w8 > 0, m.w4 < m.w8 * 1.15 { drop(.edge); w.append(L("Le casse sono da \(name) Ω e a 4 Ω l'ampli non cresce: ad alto volume si scalda di più.")) }
        else { w.append(L("Il carico va bene: le casse sono da \(name) Ω.")) }
        let own = speakerPeak - goal; if own < -3, miss <= 3 { drop(.edge); w.append(L("Il limite sono le casse, non l'ampli: sui bassi forti finiscono prima loro.")) }
        return Verdict(level: l, why: w)
    }
}

// MARK: Prova prima di comprare
/// Una cosa morbida da provare nella stanza prima di pagarla.
struct Trial: Identifiable { var id: String; var name: String; var say: String; var icon: String; var project: Project; var gain: Double; var before: Double; var after: Double }
extension Project {
    /// Tappeti, tende, stoffa del divano e pannelli a soffitto, provati uno per uno. Il più utile per primo.
    func trials(_ c: Curve) -> [Trial] {
        let now = Score(self, c).exact, eco = room.reverb; var o: [Trial] = []
        func put(_ id: String, _ n: String, _ s: String, _ i: String, _ f: (inout Project) -> Void) { var q = self; f(&q); q.tidy(); guard q.room != room else { return }; let e = q.room.reverb; guard abs(e - eco) > 0.002 else { return }; o.append(Trial(id: id, name: n, say: s, icon: i, project: q, gain: Score(q, c).exact - now, before: eco, after: e)) }
        let have = room.furniture.first { $0.kind == .tappeto }
        for mm in Furniture.piles.dropFirst() {
            let say = Pile.say(mm)
            if let h = have {
                guard mm > h.plush else { continue }
                put("tappeto\(Int(mm))", L("Un tappeto più spesso"), say, "rectangle") { (p: inout Project) in if let k = p.room.furniture.firstIndex(where: { $0.id == h.id }) { p.room.furniture[k].thick = mm } }
            } else { put("tappeto\(Int(mm))", L("Un tappeto \(room.area < 14 ? "1,4 × 2" : "2 × 3") m tra te e le casse"), say, "rectangle") { (p: inout Project) in
                let f = p.front, big: Bool = p.room.area >= 14; var far: Double = 0
                for q in p.speakers { let a: Double = (q.x - p.ear.x) * f.x, b: Double = (q.y - p.ear.y) * f.y; far += a + b }
                let d: Double = far / Double(max(1, p.speakers.count)) / 2
                var r = Furniture(kind: .tappeto, x: p.ear.x + f.x * d, y: p.ear.y + f.y * d, turns: abs(f.x) > abs(f.y) ? 1 : 0); r.w = big ? 3 : 2; r.d = big ? 2 : 1.4; r.thick = mm; p.room.furniture.append(r)
            } }
        }
        let glass = room.openings.indices.filter { room.openings[$0].kind == .finestra && !room.openings[$0].open }
        for c in [Curtain.media, .pesante] where glass.contains(where: { room.openings[$0].curtain.map { $0.mid < c.mid } ?? true || !room.openings[$0].closed }) {
            put("tenda\(c.rawValue)", glass.count == 1 ? L("Una tenda alla finestra, chiusa") : L("Tende alle finestre, chiuse"), c.weight, "curtains.closed") { p in for k in glass where p.room.openings[k].curtain.map({ $0.mid <= c.mid }) ?? true { p.room.openings[k].curtain = c; p.room.openings[k].closed = true } }
        }
        if room.furniture.contains(where: { $0.padded && $0.hide == true }) { put("stoffa", L("Il divano di stoffa al posto della pelle"), L("Basta anche una coperta grande sopra."), "sofa") { p in for k in p.room.furniture.indices { p.room.furniture[k].hide = nil } } }
        put("soffitto", L("Pannelli a soffitto"), L("Fermano il rimbalzo dall'alto, tra te e le casse"), "square.grid.2x2") { $0.addClouds() }
        put("pareti", L("Pannelli sui rimbalzi"), L("Tipo e misura scelti provandoli qui"), "square.split.2x1") { p in if let s = Sim.solve(self) { p = self.reflectionsTreated(s).p } }
        return o.sorted { $0.gain > $1.gain }
    }
}
extension Pile { static func say(_ mm: Double) -> String { mm <= 3 ? L("Sottile, 3 mm") : mm <= 6 ? L("Pelo normale, 6 mm") : mm <= 12 ? L("Pelo alto, 12 mm") : L("Pelo alto col sottotappeto, 20 mm") } }
extension Curtain { var weight: String { switch self { case .leggera: L("Cotone leggero, quasi teso"); case .media: L("Tessuto fitto"); case .pesante: L("Cotone pesante, ben arricciato") } } }

// MARK: Cosa compro
/// Le tre risposte: quanto spendi, per cosa, quanto spazio.
struct Spend: Equatable { var budget = 1000.0; var films = false; var form: String?
    static let budgets: [Double] = [500, 1000, 2000, 4000] }
/// Fascia di marca e serie, a spanne: 1 accessibile, 2 media, 3 il resto. Non è un prezzo: serve solo a non proporre un ampli da migliaia di euro a chi ne spende mille.
enum Tier {
    private static let one = ["Dayton", "Edifier", "Micca", "Magnat", "Heco", "Indiana Line", "Triangle", "Mission", "Pioneer", "Sony", "Yamaha", "Audioengine", "PreSonus", "KRK", "Kali", "Mackie CR", "M-Audio", "Behringer", "Jamo", "Infinity", "Emotiva", "Alesis", "Fostex", "Avantone", "Polk", "Wharfedale Diamond", "Q Acoustics 30", "Q Acoustics M20", "Dali Spektor", "Dali Oberon", "Dali Zensor", "Elac Debut", "Klipsch R-", "Klipsch RP-", "JBL Stage", "JBL 305", "JBL 306", "JBL 308", "Monitor Audio Bronze", "Monitor Audio Monitor", "KEF Q", "B&W 60", "B&W 68", "SVS Prime", "Tannoy Mercury", "Focal Chora", "Focal Alpha", "Fyne Audio F30", "Canton GLE", "PSB Alpha", "Paradigm Monitor", "Adam Audio T", "Ascend Acoustics CBM", "Nubert nuBox", "Denon SC",
        "Yamaha A-S2", "Denon PMA-600", "Denon PMA-900", "Denon DRA", "Denon AVR-X1", "Denon AVR-X2", "Marantz PM6007", "Marantz NR", "Cambridge Audio AXA", "NAD C 3", "Onkyo", "Topping", "WiiM", "Rega io", "Rotel A8", "Rotel A11", "Audiolab 6000"]
    private static let two = ["Yamaha A-S7", "Yamaha A-S8", "Yamaha A-S1", "Yamaha RX-A", "Polk R7", "Klipsch RP-8", "KEF Q9", "KEF R", "KEF LS", "B&W 70", "B&W CM", "Wharfedale", "Q Acoustics", "Dali Opticon", "Dali Menuet", "Elac", "Klipsch The Fives", "Monitor Audio Silver", "SVS", "Tannoy Revolution", "Tannoy Gold", "Focal Aria", "Focal Shape", "Fyne Audio", "Canton", "PSB", "Paradigm Premier", "Adam Audio A", "Ascend", "Nubert", "Arendal", "Buchardt", "Dynaudio Emit", "Dynaudio Evoke", "Dynaudio LYD", "Sonus faber Lumina", "Definitive", "Teufel", "XTZ", "Mackie", "Martin Logan Motion", "Neumann KH 80", "Neumann KH 120", "Genelec 80", "Eve Audio", "Castle", "Quad", "Pylon", "Sonos", "IK Multimedia", "Philharmonic", "Magnepan LRS",
        "Denon PMA-1", "Denon AVR-X3", "Marantz", "Cambridge Audio", "NAD", "Audiolab", "Arcam", "Rega Brio", "Rega Elex", "Rotel", "Technics", "Naim Nait", "Hegel H95"]
    /// Vince il nome più lungo: "KEF Q9" conta più di "KEF Q".
    static func of(_ full: String) -> Int {
        if full.hasPrefix("KEF Reference") || full.hasPrefix("KEF R11") { return 3 }
        let a = one.filter { full.hasPrefix($0) }.map(\.count).max() ?? 0, b = two.filter { full.hasPrefix($0) }.map(\.count).max() ?? 0; return a == 0 && b == 0 ? 3 : a >= b ? 1 : 2
    }
    static func top(_ budget: Double) -> Int { budget <= 1200 ? 1 : budget <= 3000 ? 2 : 3 }
}
struct Match: Identifiable { var speaker: SpeakerModel; var amp: AmpModel?; var project: Project; var score: Double; var id: String { speaker.id + (amp?.id ?? "") }
    /// Dove metterle perché rendano di più, se non è dove stanno adesso.
    var tip: String?
    var keys: [(id: String, name: String)] { [(speaker.id, speaker.label)] + (amp.map { [($0.id, $0.label)] } ?? []) } }
extension Project {
    /// Casse e ampli provati tutti qui dentro, nel posto dove hai le casse adesso. Una coppia per marca, dalla migliore.
    /// I prezzi li conosce solo chi li ha scritti: senza prezzo una coppia resta in lista, con un prezzo troppo alto esce.
    func matches(_ w: Spend, prices: [String: Double], take: Int = 3, short: Int = 8) -> [Match] { Deep.run {
        let base = self, loud = w.films ? 100.0 : 95.0, top = Tier.top(w.budget); var out: [Match] = []
        /// Un prezzo scritto vale più della fascia.
        func fits(_ id: String, _ full: String) -> Bool { if let v = prices[id], v > 0 { return v <= w.budget }; return Tier.of(full) <= top }
        for form in ["s", "f"] where w.form == nil || w.form == form {
            let all = Catalog.speakers.filter { $0.form == form && $0.db != nil && $0.brand != "Generica" }; guard let one = all.first else { continue }
            func fitted(_ m: SpeakerModel) -> Project { var q = base; q.speaker = m; q.speakerZ = form == "f" ? 0 : max(0.5, q.speakerZ); q.amp.model = nil; return q }
            guard let s = Sim.solve({ var q = fitted(one); q.tidy(); return q }()) else { continue }
            let half = NSLock(); var got: [Match] = []
            Deep.each(all.count) { k in
                var q = fitted(all[k]); guard fits(all[k].id, all[k].full) else { return }
                if !q.speaker.active {
                    // L'ampli più piccolo che basta davvero, tra quelli che non sfondano la spesa.
                    let left = w.budget - (prices[all[k].id] ?? 0), ok = Amps.all.filter { a in a.channels >= q.channelsNeeded && a.kind != .finale && a.kind != .valvole && a.brand != "Generico" && (a.kind != .av || q.channelsNeeded > 2) && fits(a.id, a.full) && (prices[a.id] ?? 0) <= left && { var t = q; t.pick(a); return t.ampVerdict?.level == .good && t.level(t.farthest) >= loud - 3 }() }
                    guard let a = ok.min(by: { (Tier.of($0.full), $0.w8, $0.id) < (Tier.of($1.full), $1.w8, $1.id) }) else { return }; q.pick(a)
                }
                let v = Score(q, q.curve(s)).exact; half.lock(); got.append(Match(speaker: all[k], amp: q.amp.model, project: q, score: v)); half.unlock()
            }
            out += got
        }
        var brands = Set<String>(), r: [Match] = []; for m in out.sorted(by: { ($1.score, $0.id) < ($0.score, $1.id) }) where brands.insert(m.speaker.brand).inserted { r.append(m); if r.count == max(take, short) { break } }
        // Le migliori si riprovano con le loro altezze vere e ognuna nel suo posto migliore: una cassa grande vuole più aria di una piccola.
        let half = NSLock(), first = r; Deep.each(first.count) { k in
            var m = first[k]; m.project.tidy(); guard let s = Sim.solve(m.project) else { return }; let here = m.project; m.score = Score(here, here.curve(s)).exact
            if !barred.contains("casse"), let q = here.pushed(s) { let v = Score(q, q.curve(s)).exact; if v > m.score + 0.7 { m.project = q; m.score = v; m.tip = here.moves(to: q).first?.0 } }
            half.lock(); r[k] = m; half.unlock()
        }
        return Array(r.sorted { ($1.score, $0.id) < ($0.score, $1.id) }.prefix(take))
    } }
    /// Due casse nello stesso posto: i numeri che si possono confrontare.
    func duel(_ m: SpeakerModel) -> (score: Double, low: Double, peak: Double, amp: Verdict?)? {
        var q = self; q.speaker = m; q.speakerZ = m.form == "f" ? 0 : max(0.5, q.speakerZ); q.tidy(); guard let s = Sim.solve(q) else { return nil }; let c = q.curve(s); return (Score(q, c).exact, Sound(c.sum).low, q.speakerPeak, q.ampVerdict)
    }
}

// MARK: Puntina
/// I conti per montare una testina. Punti di zero di Baerwald per i dischi a 33 giri, secondo la norma IEC.
enum Arm {
    static let near = 66.0, far = 120.9
    /// Di quanto la puntina passa oltre il perno del piatto, in millimetri.
    static func overhang(_ long: Double) -> Double { long - (long * long - near * far).squareRoot() }
    static func offset(_ long: Double) -> Double { asin((near + far) / 2 / long) * 180 / .pi }
    struct Step: Identifiable { var id: Int; var title: String; var say: String; var number: String? }
    static func steps(weight: Double, long: Double) -> [Step] {
        func n(_ v: Double, _ d: Int) -> String { String(format: "%.\(d)f", v).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }
        return [Step(id: 0, title: L("Metti il braccio in equilibrio"), say: L("Antiskating a zero, cappuccio tolto. Gira il contrappeso finché il braccio resta sospeso da solo, diritto."), number: nil),
                Step(id: 1, title: L("Dai il peso alla puntina"), say: L("Azzera la ghiera senza girare il contrappeso, poi giralo tutto insieme fino a questo numero. Se hai una bilancina, fidati di quella."), number: n(weight, 2) + " g"),
                Step(id: 2, title: L("Allinea la testina"), say: L("La puntina deve passare di tanto così oltre il perno del piatto. Sulla dima, a 66 e a 120,9 mm dal centro, la testina sta dritta con le righe."), number: n(overhang(long), 1) + " mm"),
                Step(id: 3, title: L("Regola l'antiskating"), say: L("Parti dallo stesso numero del peso. Se nei punti forti senti gracchiare solo a destra, alzalo di poco; solo a sinistra, abbassalo."), number: n(weight, 1)),
                Step(id: 4, title: L("Controlla l'altezza"), say: L("Con la puntina sul disco il braccio deve stare parallelo al piatto. Se pende dietro il suono è cupo, se pende davanti è aspro."), number: nil)]
    }
}

// MARK: Misura affidabile
/// Più misure nello stesso punto: la media, e su quali note sono d'accordo.
struct Repeat { var mean: [Double]; var spread: [Double]; var good: ClosedRange<Double>?
    static let least = 3, limit = 1.5
    init?(_ runs: [[Double]], calibrated: Bool) {
        guard runs.count > 1, let n = runs.first?.count, n == Audio.mf.count, runs.allSatisfy({ $0.count == n }) else { return nil }
        // Il volume può cambiare un po' tra una e l'altra: si pareggia prima di confrontarle.
        let lv = runs.map { Audio.level(Audio.mf, $0) }, all = lv.reduce(0, +) / Double(lv.count), v = runs.indices.map { r in runs[r].map { $0 - lv[r] + all } }
        mean = (0..<n).map { k in 10 * log10(v.reduce(0) { $0 + pow(10, $1[k] / 10) } / Double(v.count)) }
        let raw = (0..<n).map { k -> Double in let m = v.reduce(0) { $0 + $1[k] } / Double(v.count); return (v.reduce(0) { $0 + pow($1[k] - m, 2) } / Double(v.count - 1)).squareRoot() }
        // Un terzo d'ottava per volta: una riga sola fuori posto non conta.
        spread = (0..<n).map { k in let a = max(0, k - 2), b = min(n - 1, k + 2); return raw[a...b].reduce(0, +) / Double(b - a + 1) }
        // Senza file di taratura gli estremi del microfono del telefono non si conoscono.
        let span = calibrated ? 20.0...20000.0 : 30.0...10000.0; var best = 0..<0, from: Int?
        for k in 0...n { let ok = k < n && spread[k] < Self.limit && span.contains(Audio.mf[k]); if ok { if from == nil { from = k } } else if let f = from { if k - f > best.count { best = f..<k }; from = nil } }
        good = best.count > 8 ? Audio.mf[best.lowerBound]...Audio.mf[best.upperBound - 1] : nil
    }
    private static func round(_ f: Double) -> Int { f < 100 ? Int((f / 5).rounded()) * 5 : f < 1000 ? Int((f / 10).rounded()) * 10 : Int((f / 100).rounded()) * 100 }
    var say: String { guard let g = good else { return L("Le misure non sono d'accordo tra loro. Tieni fermo il telefono, fai silenzio e riprova.") }
        return L("Affidabile da \(Self.round(g.lowerBound)) a \(Self.round(g.upperBound)) Hz.") + (g.lowerBound > 60 ? " " + L("Sotto c'è troppo rumore: alza un po' il volume o aspetta che passi il traffico.") : "") }
}
