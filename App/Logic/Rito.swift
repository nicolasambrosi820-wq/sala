import Foundation

// I gesti sul rack: accendere, attaccare i cavi, curare un disco. Qui solo le regole, il disegno sta altrove.

enum Rite: String { case metti, gira, pulisci }

extension Gear {
    /// In che ordine si accende: prima la corrente e le sorgenti, per ultimo chi muove le casse. Niente per chi non si accende.
    var wakes: Int? {
        switch self {
        case .corrente: 0; case .giradischi, .cd, .streamer, .tuner, .cassette, .bobine, .minidisc, .video, .server: 1
        case .phono, .dac, .eq, .spettro, .vu: 2; case .pre: 3; case .ampli, .gemello, .finale, .cuffie: 4; default: nil }
    }
}
extension Furniture {
    /// Quello che si accende in questo mobile, nell'ordine giusto.
    var sleepers: [Gear] { racks.enumerated().filter { $0.element.wakes != nil }.sorted { ($0.element.wakes ?? 0, $0.offset) < ($1.element.wakes ?? 0, $1.offset) }.map(\.element) }
    /// Per spegnere si va al contrario: prima chi muove le casse.
    func late(_ q: Gear, _ on: Set<Gear>) -> Bool { (q.wakes ?? 9) < 4 && sleepers.contains { $0.wakes == 4 && on.contains($0) } }
    /// Acceso troppo presto: c'è ancora spento qualcosa che va prima di chi muove le casse.
    func early(_ q: Gear, _ on: Set<Gear>) -> Bool { q.wakes == 4 && sleepers.contains { ($0.wakes ?? 9) < 4 && !on.contains($0) } }
}
extension Project {
    /// Acceso o spento: resta così anche quando chiudi l'app.
    func isOn(_ g: Gear) -> Bool { off?.contains(g.rawValue) != true }
    mutating func power(_ g: Gear, _ on: Bool) { var s = Set(off ?? []); if on { s.remove(g.rawValue) } else { s.insert(g.rawValue) }; off = s.isEmpty ? nil : s.sorted() }
    /// Chi è acceso in questo mobile.
    func running(_ f: Furniture) -> Set<Gear> { Set(f.sleepers.filter(isOn)) }
    /// I cavi di questo mobile che si possono attaccare a mano: almeno un capo sta su un suo apparecchio.
    func pluggable(_ f: Furniture) -> [Wire] { let l = wires.filter { goal($0, f) != nil }, h = homes(f, l); return l.filter { h[$0.id + "." + $0.parts[0].rawValue] != nil } }
    /// L'apparecchio e la presa dove va il capo libero.
    func goal(_ w: Wire, _ f: Furniture) -> (gear: Gear, key: String, end: Bool)? {
        if case .gear(let q) = w.to, f.racks.contains(q) { return (q, w.kind == .massa ? "gnd" : w.kind == .corrente ? "ac" : w.kind == .digitale ? "dig" : w.id, true) }
        if case .gear(let q) = w.from, f.racks.contains(q) { return (q, w.kind == .massa ? "gnd" : w.id == "sub" ? "sub" : w.kind == .casse ? w.id : w.kind == .corrente ? "ac" : w.kind == .digitale ? "dig" : "out", false) }
        return nil
    }
}

/// Un traguardo: conta cose vere, dischi messi in elenco e dischi messi su. Non le ore, perché l'app non suona.
struct Goal: Identifiable, Equatable { var id: String, title: String, icon: String, have: Int, want: Int; var done: Bool { have >= want } }
extension Taccuino {
    var goals: [Goal] {
        func n(_ m: Media) -> Int { records.filter { $0.kind == m }.count }; func p(_ m: Media) -> Int { records.reduce(0) { $0 + ($1.kind == m ? $1.plays : 0) } }
        let all = records.count, plays = records.reduce(0) { $0 + $1.plays }, loved = records.filter { $0.loved == true }.count
        func did(_ s: String) -> Int { feats.filter { $0.hasPrefix(s) }.count }
        return [Goal(id: "cavi", title: L("Il primo impianto collegato da te"), icon: "cable.connector", have: did("cavi"), want: 1), Goal(id: "errore", title: L("Trova un cavo sbagliato"), icon: "magnifyingglass", have: did("errore"), want: 1), Goal(id: "lezioni", title: L("Tutte le lezioni di Scopri"), icon: "book", have: did("lezione."), want: Lesson.allCases.count), Goal(id: "stanze", title: L("Visita tutte le stanze"), icon: "safari", have: did("stanza."), want: Ready.allCases.count), Goal(id: "museo", title: L("Tutto il museo, sala per sala"), icon: "building.columns", have: did("museo."), want: Decade.allCases.count), Goal(id: "difetto", title: L("Trova tutti i difetti"), icon: "ear", have: did("difetto."), want: Caso.allCases.count), Goal(id: "budget", title: L("Accontenta tutti con 500 €"), icon: "eurosign.circle", have: did("budget."), want: Cliente.allCases.count), Goal(id: "ottanta", title: L("La tua stanza sopra 80"), icon: "star", have: did("ottanta"), want: 1), Goal(id: "valvole", title: L("Monta un ampli a valvole"), icon: "lightbulb", have: did("officina.monta"), want: 1), Goal(id: "cose", title: L("Fai tutto quello che c'è nelle stanze"), icon: "hand.point.up.left", have: did("cosa."), want: Cosa.count), Goal(id: "restauro", title: L("Rimetti a nuovo un ampli"), icon: "paintbrush", have: did("officina.restauro"), want: 1),
                Goal(id: "primo", title: L("Il primo disco sul piatto"), icon: "record.circle", have: p(.vinile), want: 1), Goal(id: "cassetta", title: L("La prima cassetta"), icon: "recordingtape", have: p(.cassetta), want: 1), Goal(id: "cd", title: L("Il primo CD"), icon: "opticaldisc", have: p(.cd), want: 1),
                Goal(id: "dieci", title: L("10 titoli in collezione"), icon: "square.stack", have: all, want: 10), Goal(id: "ascolti", title: L("50 dischi messi su"), icon: "play.circle", have: plays, want: 50), Goal(id: "cuori", title: L("10 preferiti"), icon: "heart", have: loved, want: 10),
                Goal(id: "cento", title: L("100 titoli in collezione"), icon: "square.stack.3d.up", have: all, want: 100), Goal(id: "tutti", title: L("Ogni disco messo su almeno una volta"), icon: "checkmark.seal", have: records.filter { $0.plays > 0 }.count, want: max(10, all))]
    }
}

/// Quello che sente il microfono, ridotto a una lancetta e 24 barre. Non si salva niente.
struct Ear {
    static let count = 24, low = 50.0, high = 12000.0
    static func freq(_ k: Int) -> Double { low * pow(high / low, Double(k) / Double(count - 1)) }
    private(set) var level = 0.0, bands = [Double](repeating: 0, count: Ear.count)
    private var top = 1e-4, topBand = 1e-4
    /// Un pezzetto di suono. I massimi scendono piano: così si vede bene sia a volume basso sia alto. Il rumore di fondo resta fermo.
    mutating func hear(_ x: [Float], _ fs: Double) {
        guard x.count > 63, fs > 0 else { return }; let n = Double(x.count); var e = 0.0; for v in x { e += Double(v) * Double(v) }; let r = (e / n).squareRoot(); top = max(top * 0.997, r, 0.004)
        let to = min(1, r / top); level += (to - level) * (to > level ? 0.6 : 0.22); var raw = [Double](repeating: 0, count: Ear.count)
        for k in 0..<Ear.count { let f = Ear.freq(k); guard f < fs * 0.48 else { continue }; let c = 2 * cos(2 * .pi * f / fs); var a = 0.0, b = 0.0; for (i, v) in x.enumerated() { let w = 0.5 - 0.5 * cos(2 * .pi * Double(i) / n), t = Double(v) * w + c * a - b; b = a; a = t }; raw[k] = max(0, a * a + b * b - c * a * b).squareRoot() / n * 4 }
        topBand = max(topBand * 0.997, raw.max() ?? 0, 0.003)
        for k in 0..<Ear.count { let v = max(0, min(1, 1 + log10(max(1e-9, raw[k] / topBand)) / 1.8)); bands[k] += (v - bands[k]) * (v > bands[k] ? 0.7 : 0.25) }
    }
}
