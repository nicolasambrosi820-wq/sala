import Foundation

// Il valvolare che ti costruisci: tre progetti, i pezzi, i fili che tiri dove vuoi tu, i guasti e la taratura. Il 3D sta in `AmpBuild`.

enum Progetto: String, Codable, CaseIterable, Identifiable {
    case piccolo, classico, mono
    var id: String { rawValue }
    var name: String { switch self { case .piccolo: L("Il piccolo"); case .classico: L("Il classico"); case .mono: L("Due finali") } }
    var say: String { switch self { case .piccolo: L("Una valvola per cassa. Pochi watt, pochi pezzi: il primo da fare."); case .classico: L("Due valvole per cassa che lavorano in coppia. Muove quasi tutte le casse."); case .mono: L("Uno per cassa, solo potenza. Ne costruisci uno, l'altro è uguale. Serve un preamplificatore.") } }
    /// Misure in decimetri, come nel modello: x a destra, y verso chi guarda.
    struct Pianta { var w: Double, d: Double, fin: [SIMD2<Double>], pic: [SIMD2<Double>], tra: SIMD2<Double>, usc: [SIMD2<Double>], con: [SIMD2<Double>], vol: Double, rca: [Double], mor: [Double], tav: (y: Double, n: Int) }
    var map: Pianta {
        switch self {
        case .piccolo: Pianta(w: 2.9, d: 2.5, fin: [SIMD2(-0.62, 0.20), SIMD2(0.62, 0.20)], pic: [SIMD2(0, 0.84)], tra: SIMD2(0, -0.70), usc: [SIMD2(-0.98, -0.70), SIMD2(0.98, -0.70)], con: [SIMD2(-1.14, 0.20), SIMD2(1.14, 0.20)], vol: 0.95, rca: [0.30, 0.45], mor: [-1.05, -0.77, 0.92, 1.18], tav: (-0.53, 7))
        case .classico: Pianta(w: 3.7, d: 2.6, fin: [SIMD2(-1.05, 0.18), SIMD2(-0.45, 0.18), SIMD2(0.45, 0.18), SIMD2(1.05, 0.18)], pic: [SIMD2(-0.34, 0.85), SIMD2(0.34, 0.85)], tra: SIMD2(0, -0.78), usc: [SIMD2(-1.25, -0.78), SIMD2(1.25, -0.78)], con: [SIMD2(-1.58, 0.18), SIMD2(1.58, 0.18)], vol: 1.30, rca: [0.66, 0.81], mor: [-1.0, -0.72, 1.18, 1.44], tav: (-0.51, 9))
        case .mono: Pianta(w: 2.6, d: 3.0, fin: [SIMD2(-0.58, 0.30), SIMD2(0.58, 0.30)], pic: [SIMD2(0, 0.98)], tra: SIMD2(-0.48, -0.92), usc: [SIMD2(0.62, -0.92)], con: [SIMD2(-0.95, 0.98), SIMD2(0.95, 0.98)], vol: 0.80, rca: [0.50], mor: [-0.85, -0.57], tav: (-0.66, 7))
        }
    }
    /// Le finali che ci stanno, ognuna con la sua forma e i suoi watt.
    var tubes: [Finale] { switch self { case .piccolo: [.el84, .sei, .el34]; case .classico: [.el34, .l6, .kt88]; case .mono: [.el34, .kt88, .kt150] } }
    func watt(_ t: Finale) -> Double {
        switch (self, t) { case (.piccolo, .el84): 5; case (.piccolo, .sei): 4; case (.piccolo, _): 8; case (.classico, .l6): 30; case (.classico, .kt88): 50; case (.classico, _): 35; case (.mono, .kt88): 75; case (.mono, .kt150): 100; default: 50 }
    }
}
/// Le valvole finali che si possono montare.
enum Finale: String, Codable, CaseIterable, Identifiable {
    case el84, sei = "6v6", el34, l6 = "6l6", kt88, kt150
    var id: String { rawValue }
    var name: String { rawValue.uppercased() }
    var say: String { switch self { case .el84: L("Piccola e sottile."); case .sei: L("Panciuta, da radio di una volta."); case .el34: L("Alta e dritta, la più usata."); case .l6: L("A forma di bottiglia."); case .kt88: L("Larga, tanta corrente."); case .kt150: L("A uovo, la più grossa.") } }
    /// Altezza e raggio in metri.
    var size: (h: Double, r: Double) { switch self { case .el84: (0.068, 0.0110); case .sei: (0.078, 0.0165); case .el34: (0.092, 0.0165); case .l6: (0.098, 0.0205); case .kt88: (0.096, 0.0230); case .kt150: (0.108, 0.0255) } }
    /// Milliampere a riposo che vuole.
    var rest: Double { switch self { case .el84, .sei: 36; case .el34: 40; case .l6: 42; case .kt88: 55; case .kt150: 65 } }
}
/// Le scelte di gusto. Non cambiano il suono, tranne la valvola che cambia i watt.
struct Abito: Codable, Equatable {
    var tube = Finale.el34, metal = 0, wood = 0, knob = 0
    static let metals: [(name: String, hex: UInt32)] = [(L("Oro"), 0xD8BF8C), (L("Argento"), 0xE2E4E7), (L("Nero"), 0x2A2B2E), (L("Verde"), 0x6F8F7E), (L("Bordeaux"), 0x7E2F33), (L("Crema"), 0xEFE3C8)]
    static let woods: [(name: String, hex: UInt32)] = [(L("Noce"), 0x8A5234), (L("Rovere"), 0xD2A873), (L("Ciliegio"), 0xA85A38), (L("Ebano"), 0x3A2A24), (L("Laccato bianco"), 0xFAF7F0)]
    static let knobs: [(name: String, hex: UInt32)] = [(L("Alluminio"), 0xE6E7EA), (L("Ottone"), 0xD8AE5A), (L("Nero"), 0x26272A)]
}
/// Un punto dove si può saldare un filo.
struct Capo: Equatable { var key: String, name: String, at: SIMD3<Double> }
/// Un filo da tirare, da un capo all'altro. `power`: se sbagli, salta il fusibile.
struct Filo: Equatable { var name: String, say: String, hue: UInt32, from: String, to: String, power: Bool }

extension Progetto {
    /// Tutti i capi sotto il telaio. Il sotto è il sopra capovolto: x uguale, y girata.
    var ends: [Capo] {
        let m = map; func lug(_ c: SIMD2<Double>, _ n: Int, _ i: Int) -> SIMD3<Double> { SIMD3(c.x - 0.08 * Double(n - 1) / 2 + 0.08 * Double(i), -c.y - 0.10, 0.19) }
        func pin(_ c: SIMD2<Double>, _ r: Double, _ n: Int, _ i: Int) -> SIMD3<Double> { let a = 0.4 + 2 * .pi * Double(i) / Double(n); return SIMD3(c.x + r * 0.72 * cos(a), -c.y + r * 0.72 * sin(a), 0.22) }
        var o = [Capo(key: "alta", name: L("Trasformatore, alta tensione"), at: lug(m.tra, 6, 0)), Capo(key: "bassa", name: L("Trasformatore, pochi volt"), at: lug(m.tra, 6, 5)), Capo(key: "serbatoio", name: L("Condensatore"), at: SIMD3(m.con[0].x + 0.06, -m.con[0].y, 0.16)), Capo(key: "ingresso", name: L("Presa d'ingresso"), at: SIMD3(m.rca[0], m.d / 2 - 0.28, 0.38)), Capo(key: "volume.in", name: L("Volume, entrata"), at: SIMD3(m.vol + 0.08, -m.d / 2 + 0.44, 0.30)), Capo(key: "volume.out", name: L("Volume, uscita"), at: SIMD3(m.vol - 0.08, -m.d / 2 + 0.44, 0.30))]
        o.append(Capo(key: "piccola.in", name: L("Valvola piccola, entrata"), at: pin(m.pic[m.pic.count - 1], 0.12, 9, 0))); o.append(Capo(key: "piccola.out", name: L("Valvola piccola, uscita"), at: pin(m.pic[0], 0.12, 9, 4)))
        let last = m.fin.count - 1; o.append(Capo(key: "finale.in", name: L("Valvola finale, entrata"), at: pin(m.fin[0], 0.185, 8, 7))); o.append(Capo(key: "finale.out", name: L("Valvola finale, uscita"), at: pin(m.fin[last], 0.185, 8, 1))); o.append(Capo(key: "filamento", name: L("Valvola finale, filamento"), at: pin(m.fin[last == 3 ? 2 : last], 0.185, 8, 3)))
        o.append(Capo(key: "uscita.in", name: L("Trasformatore di uscita, entrata"), at: lug(m.usc[m.usc.count - 1], 4, 0))); o.append(Capo(key: "uscita.out", name: L("Trasformatore di uscita, lato casse"), at: lug(m.usc[0], 4, 3))); o.append(Capo(key: "morsetto", name: L("Morsetto rosso"), at: SIMD3(m.mor[0], m.d / 2 - 0.18, 0.36))); return o
    }
    func end(_ k: String) -> Capo? { ends.first { $0.key == k } }
    static let wires: [Filo] = [
        Filo(name: L("Filo rosso: alta tensione"), say: L("Dal trasformatore, lato alta tensione, al condensatore."), hue: 0xC9302A, from: "alta", to: "serbatoio", power: true),
        Filo(name: L("Filo verde: i filamenti"), say: L("Dal trasformatore, lato pochi volt, al filamento della finale. È quello che la fa diventare arancione."), hue: 0x3E8B4A, from: "bassa", to: "filamento", power: true),
        Filo(name: L("Filo bianco: l'ingresso"), say: L("Qui entra la musica: dalla presa all'entrata del volume."), hue: 0xF0EFEA, from: "ingresso", to: "volume.in", power: false),
        Filo(name: L("Filo giallo: al primo stadio"), say: L("Dall'uscita del volume all'entrata della valvola piccola."), hue: 0xF0C22E, from: "volume.out", to: "piccola.in", power: false),
        Filo(name: L("Filo blu: alle finali"), say: L("Dall'uscita della piccola all'entrata della finale: il segnale è già cresciuto."), hue: 0x2B5FA8, from: "piccola.out", to: "finale.in", power: false),
        Filo(name: L("Filo arancione: all'uscita"), say: L("Dall'uscita della finale al trasformatore di uscita."), hue: 0xE0762A, from: "finale.out", to: "uscita.in", power: true),
        Filo(name: L("Filo nero: alle casse"), say: L("L'ultimo tratto: dal trasformatore di uscita al morsetto rosso."), hue: 0x1B1C1F, from: "uscita.out", to: "morsetto", power: false)]
    /// Dove stanno i quattro componenti sulla basetta.
    var bits: [SIMD3<Double>] { let t = map.tav, h = 0.105 * Double(t.n - 1); return [SIMD3(-h + 0.21, t.y, 0.17), SIMD3(h - 0.21, t.y, 0.17), SIMD3(0, t.y + 0.20, 0.17), SIMD3(0, t.y + 0.42, 0.17)] }
}
enum Passo: Hashable {
    case zoccolo(Int), trafo, uscita(Int), cond(Int), volume, giu, pezzo(Int), filo(Int), stagno(Int), su, valvola(Int), fusibile, accensione, taratura(Int), cerca, via(Int)
    /// La parte che tieni in mano: dice in quale scomparto del cassetto sta.
    var tray: Int? { switch self { case .zoccolo: 0; case .cond: 1; case .pezzo(let n): n < 2 ? 2 : 3; case .volume: 4; case .valvola: 5; default: nil } }
    var under: Bool { switch self { case .pezzo, .filo, .stagno, .su, .cerca: true; default: false } }
}
extension Progetto {
    var steps: [Passo] {
        let m = map; var l: [Passo] = (0..<(m.fin.count + m.pic.count)).map { .zoccolo($0) }; l.append(.trafo); l += m.usc.indices.map { .uscita($0) }; l += [.cond(0), .cond(1), .volume, .giu]; l += (0..<4).map { .pezzo($0) }
        for k in Progetto.wires.indices { l += [.filo(k), .stagno(k)] }; l.append(.su); l += (0..<(m.pic.count + m.fin.count)).map { .valvola($0) }; l += [.fusibile, .accensione]; l += m.fin.indices.map { .taratura($0) }; return l
    }
    /// I capitoli della barra in alto.
    var parts: [(name: String, from: Int)] {
        let s = steps; func at(_ p: Passo) -> Int { s.firstIndex(of: p) ?? 0 }
        return [(L("Zoccoli"), 0), (L("Pezzi pesanti"), at(.trafo)), (L("Sotto il telaio"), at(.giu)), (L("Fili e saldature"), at(.filo(0))), (L("Valvole"), at(.valvola(0))), (L("Prova"), at(.fusibile))]
    }
    func title(_ p: Passo) -> String {
        let m = map, f = m.fin.count, s = m.pic.count, u = m.usc.count
        switch p {
        case .zoccolo(let n): return n < f ? L("Zoccolo grande, \(n + 1) di \(f)") : s == 1 ? L("Zoccolo piccolo") : L("Zoccolo piccolo, \(n - f + 1) di \(s)")
        case .trafo: return L("Trasformatore di alimentazione"); case .uscita(let n): return u == 1 ? L("Trasformatore di uscita") : L("Trasformatore di uscita, \(n + 1) di 2"); case .cond(let n): return L("Condensatore, \(n + 1) di 2"); case .volume: return L("Volume")
        case .giu: return L("Giralo a pancia in su"); case .pezzo(let n): return n < 2 ? L("Resistenza, \(n + 1) di 2") : L("Condensatore a carta, \(n - 1) di 2")
        case .filo(let n): return Progetto.wires[n].name; case .stagno: return L("Salda"); case .su: return L("Rigiralo"); case .valvola(let n): return n < s ? (s == 1 ? L("Valvola piccola") : L("Valvola piccola, \(n + 1) di \(s)")) : L("Valvola finale, \(n - s + 1) di \(f)")
        case .fusibile: return L("Il fusibile"); case .accensione: return L("Prima accensione"); case .taratura(let n): return L("Taratura, \(n + 1) di \(f)"); case .cerca: return L("Trova il filo sbagliato"); case .via: return L("Togli quella stanca")
        }
    }
    func say(_ p: Passo) -> String {
        switch p {
        case .zoccolo(0): return L("Le valvole si cambiano, quindi non si saldano: si infilano qui. Prendilo dal cassetto."); case .zoccolo: return L("Prendilo dal cassetto e mettilo nel suo foro.")
        case .trafo: return L("Alza la tensione di casa a centinaia di volt. È il pezzo più pesante."); case .uscita(0): return L("Cambia i tanti volt delle valvole nella corrente che vogliono le casse."); case .uscita: return L("Uno per canale.")
        case .cond(0): return L("Fa da serbatoio: tiene ferma la tensione."); case .cond: return L("Se invecchiano, senti un ronzio."); case .volume: return self == .mono ? L("Qui regola quanto entra dal preamplificatore.") : L("Decide quanto segnale far entrare.")
        case .giu: return L("Il lavoro vero è sotto. Toccalo."); case .pezzo(0): return L("Tiene la corrente al punto giusto."); case .pezzo(2): return L("Lascia passare la musica e ferma la tensione continua."); case .pezzo: return L("Posalo sulle sue due linguette.")
        case .filo(let n): return Progetto.wires[n].say; case .stagno: return L("Tieni premuto sul punto. Lascia quando lo stagno è lucido e ha coperto il filo."); case .su: return L("Sotto è finito. Toccalo.")
        case .valvola(0): return L("I piedini entrano in un verso solo. Fa crescere il segnale."); case .valvola(let n) where n == map.pic.count: return L("Sono queste a spingere le casse."); case .valvola: return L("Infilala nel suo zoccolo.")
        case .fusibile: return L("Un filo sottile che si rompe per primo, se qualcosa non va. Mettilo nelle sue mollette."); case .accensione: return L("Mai tutta la corrente insieme: gira piano il regolatore fino a 230 e guarda le valvole.")
        case .taratura: return L("Gira la vite col cacciavite finché l'ago sta nel verde. Le altre si spostano un po': sono collegate."); case .cerca: return L("Tocca un filo per vedere da dove a dove va. Quello sbagliato staccalo."); case .via: return L("Si scalda poco e ha il vetro scuro in cima. Sfilala verso l'alto e portala via.")
        }
    }
}
/// Un filo già tirato: dove finisce e la strada che gli hai fatto fare.
struct Tratto: Codable, Equatable { var to: String, path: [[Double]] }
/// Il lavoro sul banco: resta dov'eri quando chiudi.
struct Lavoro: Codable, Equatable {
    var plan = Progetto.classico, dress = Abito(), step = 0, wires: [Int: Tratto] = [:], extra: [String] = [], currents: [Double] = [], lit = false
    /// Quando l'hai finito, e quale finale si consumerà per prima.
    var done: Date?, tired = 0, changed = 0
    init() {}
    init(_ p: Progetto) { plan = p; dress.tube = p.tubes.contains(.el34) && p != .piccolo ? .el34 : p.tubes[0]; currents = p.map.fin.indices.map { [0.12, 0.84, 0.22, 0.90][$0 % 4] }; tired = p.map.fin.count - 1 }
    private static func code(_ p: Passo) -> String { switch p { case .giu: "giu"; case .cerca: "cerca"; case .su: "su"; case .fusibile: "fusibile"; case .filo(let n): "filo\(n)"; case .stagno(let n): "stagno\(n)"; case .valvola(let n): "valvola\(n)"; case .via(let n): "via\(n)"; case .taratura(let n): "taratura\(n)"; default: "" } }
    private static func read(_ s: String) -> Passo? { let n = Int(s.drop { !$0.isNumber }) ?? 0; switch s.prefix { $0.isLetter } { case "giu": return .giu; case "cerca": return .cerca; case "su": return .su; case "fusibile": return .fusibile; case "filo": return .filo(n); case "stagno": return .stagno(n); case "valvola": return .valvola(n); case "via": return .via(n); case "taratura": return .taratura(n); default: return nil } }
    /// Cosa fare adesso: prima la riparazione, se c'è.
    var now: Passo? { if let e = extra.first { return Lavoro.read(e) }; let s = plan.steps; return s.indices.contains(step) ? s[step] : nil }
    var fixing: Bool { !extra.isEmpty && done == nil }
    var built: Bool { extra.isEmpty && step >= plan.steps.count }
    func right(_ k: Int) -> Bool { wires[k]?.to == Progetto.wires[k].to }
    var wrong: [Int] { Progetto.wires.indices.filter { wires[$0] != nil && !right($0) } }
    /// Passi già fatti: quelli da disegnare.
    var past: [Passo] { let s = plan.steps; return Array(s.prefix(min(step, s.count))) }
    func soldered(_ k: Int) -> Bool { wires[k] != nil && past.contains(.stagno(k)) && !extra.contains("stagno\(k)") }
    mutating func next() { if extra.isEmpty { step = min(step + 1, plan.steps.count) } else { extra.removeFirst() } }
    mutating func pull(_ k: Int, to: String, _ path: [SIMD3<Double>]) { wires[k] = Tratto(to: to, path: path.map { [$0.x, $0.y, $0.z] }); next() }
    /// Cosa succede a dare corrente. `v` da 0 a 1. Un filo di potenza sbagliato fa saltare il fusibile appena la tensione sale.
    enum Esito: Equatable { case ok, salta, muto }
    func test(_ v: Double) -> Esito { if v > 0.34, wrong.contains(where: { Progetto.wires[$0].power }) { return .salta }; if v > 0.97, !wrong.isEmpty { return .muto }; return .ok }
    /// Si torna sotto a cercare. Il fusibile si cambia solo se è saltato.
    mutating func fault(_ e: Esito) { guard e != .ok else { return }; extra = ["giu", "cerca", "su"] + (e == .salta ? ["fusibile"] : []) }
    /// Hai toccato un filo e lo stacchi. Vero se era quello sbagliato: si ritira e si risalda.
    @discardableResult mutating func cut(_ k: Int) -> Bool { guard extra.first == "cerca", wires[k] != nil, !right(k) else { return false }; wires[k] = nil; extra.removeFirst(); extra = ["filo\(k)", "stagno\(k)"] + extra; if !wrong.isEmpty { extra.insert("cerca", at: 2) }; return true }
    /// Le finali si dividono la stessa alimentazione: girando una vite le altre si spostano un poco.
    mutating func trim(_ k: Int, by d: Double) { guard currents.indices.contains(k) else { return }; currents[k] = min(1, max(0, currents[k] + d)); for j in currents.indices where j != k { currents[j] = min(1, max(0, currents[j] - d * 0.06)) } }
    func tuned(_ k: Int) -> Bool { currents.indices.contains(k) && abs(currents[k] - 0.5) < 0.07 }
    func milli(_ k: Int) -> Double { currents.indices.contains(k) ? currents[k] * 2 * dress.tube.rest : 0 }
    /// Dopo qualche mese una finale si stanca. Le altre restano.
    func worn(_ t: Date = .now, spins: Int = 0) -> Bool { guard let d = done else { return false }; return t.timeIntervalSince(d) > Double(changed + 1) * 90 * 86400 || spins > (changed + 1) * 60 }
    /// Il cambio della finale stanca: la togli, metti la nuova e la tari.
    mutating func swap() { let n = plan.map.pic.count + tired; currents.indices.contains(tired) ? currents[tired] = 0.16 : (); extra = ["via\(n)", "valvola\(n)", "taratura\(tired)"] }
    /// La parte è sul telaio? Una valvola da cambiare no.
    func mounted(_ p: Passo) -> Bool { past.contains(p) && !extra.contains(Lavoro.code(p)) }
    mutating func renew() { changed += 1; tired = (tired + 1) % max(1, plan.map.fin.count) }
    /// L'ampli finito, pronto per la stanza.
    var model: AmpModel {
        let m = plan.map, w = plan.watt(dress.tube), name = plan == .mono ? L("Finale da \(Int(w)) W (mono)") : L("Valvolare da \(Int(w)) W")
        return AmpModel(brand: L("Fatto da te"), name: name, kind: plan == .mono ? .finale : .valvole, channels: plan == .mono ? 1 : 2, w8: w, w4: w, w: m.w * 100, h: (0.08 + dress.tube.size.h + 0.004) * 1000, d: (m.d + 0.35) * 100, seen: false, own: [plan.rawValue, dress.tube.rawValue, "\(dress.metal)", "\(dress.wood)", "\(dress.knob)"].joined(separator: "."))
    }
    private static let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("valvolare.json")
    static func load() -> Lavoro? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Lavoro.self, from: $0) } }
    func save() { try? FileManager.default.createDirectory(at: Lavoro.file.deletingLastPathComponent(), withIntermediateDirectories: true); if let d = try? JSONEncoder().encode(self) { try? d.write(to: Lavoro.file) } }
    static func clear() { try? FileManager.default.removeItem(at: file) }
}
extension AmpModel {
    /// Com'è fatto quello costruito da te: il progetto e le scelte di gusto.
    var mine: (plan: Progetto, dress: Abito)? {
        guard let p = own?.split(separator: ".").map(String.init), p.count == 5, let g = Progetto(rawValue: p[0]), let t = Finale(rawValue: p[1]), let a = Int(p[2]), let b = Int(p[3]), let c = Int(p[4]), Abito.metals.indices.contains(a), Abito.woods.indices.contains(b), Abito.knobs.indices.contains(c) else { return nil }
        return (g, Abito(tube: t, metal: a, wood: b, knob: c))
    }
}
extension Retro {
    /// Le prese del tuo: stanno dove le hai montate.
    static func mine(_ g: Progetto, _ h: Double) -> Retro? {
        let m = g.map, w = m.w / 10; func x(_ v: Double) -> String { String(format: "%.1f", (0.5 - v / 10 / w) * 100) }; let y = String(format: "%.1f", 4.5 / (h * 100) * 100)
        var l = ["iec ac \(x((m.mor[1] + m.rca[0]) / 2)) \(y)"]; if m.mor.count > 2 { l += ["h in \(x((m.rca[0] + m.rca[1]) / 2)) \(y) Line", "+/- cassa0 \(x(m.mor[0])) \(y) \(x(m.mor[1])) \(y) L", "+/- cassa1 \(x(m.mor[2])) \(y) \(x(m.mor[3])) \(y) R"] } else { l.append("+/- cassa0 \(x(m.mor[0])) \(y) \(x(m.mor[1])) \(y)"); l.append("1 in \(x(m.rca[0])) \(y)") }
        return Retro(l.joined(separator: ";")[...])
    }
}
