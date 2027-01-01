import Foundation

// Collegare l'impianto a mano: ogni spinotto è un pezzo a sé e può finire anche nella presa sbagliata. Qui si decide cosa succede quando accendi.

/// Il capo di un cavo che tieni in mano.
struct Spinotto: Hashable, Identifiable {
    enum Part: String { case bianco, rosso, piu, meno, solo }
    var wire: String, part: Part
    var id: String { wire + "." + part.rawValue }
}
/// Un foro sul retro di un apparecchio.
struct Foro: Hashable { var gear: Gear, key: String, part: Spinotto.Part }
/// Com'è fatta la presa: uno spinotto entra solo in una fatta come lui.
enum Forma { case rca, morsetto, massa, corrente, ottica }

struct Fault: Identifiable, Equatable {
    enum Kind: String { case spento, muto, meta, lati, fase, faseDoppia, ritorno, ronzio, piano, forte, uscita, altrove, fermo }
    var kind: Kind, wire: String, title: String, say: String
    var id: String { kind.rawValue + "." + wire }
}
/// Gli spinotti già attaccati.
struct Patch: Equatable {
    /// La sfida parte con tutto attaccato e un errore nascosto.
    var game = false, placed: [String: Foro] = [:], tried = false
    func tip(in h: Foro) -> String? { placed.first { $0.value == h }?.key }
}

extension Wire {
    var parts: [Spinotto.Part] { if let single { return [single] }; return switch kind { case .segnale: [.bianco, .rosso]; case .casse: [.piu, .meno]; default: [.solo] } }
    var shape: Forma { switch kind { case .segnale, .sub: .rca; case .casse: .morsetto; case .massa: .massa; case .corrente: .corrente; case .digitale: .ottica } }
    /// Guarda il segnale invece di darlo: prende da un'uscita.
    var taps: Bool { ["spettro", "vu", "cuffie", "eq"].contains(id) }
}
enum Socket {
    static func line(_ k: String) -> Bool { k == "cd" || k == "in" || k == "tuner" || k.hasPrefix("linea") }
    static func rec(_ k: String) -> Bool { k.hasPrefix("rec") }
    static func shape(_ k: String) -> Forma { k == "gnd" ? .massa : k == "ac" ? .corrente : k.hasPrefix("cassa") ? .morsetto : k == "dig" ? .ottica : .rca }
    static func parts(_ k: String) -> [Spinotto.Part] { switch shape(k) { case .rca: k == "sub" ? [.solo] : [.bianco, .rosso]; case .morsetto: [.piu, .meno]; default: [.solo] } }
    /// Dove sta il foro rispetto al centro della presa, guardando da dietro.
    static func shift(_ p: Spinotto.Part) -> SIMD2<Double> { switch p { case .bianco: SIMD2(0, 0.009); case .rosso: SIMD2(0, -0.009); case .piu: SIMD2(0.011, 0); case .meno: SIMD2(-0.011, 0); case .solo: SIMD2(0, 0) } }
}
extension Project {
    /// Le prese di un apparecchio, rispetto alla sua base. Da dietro la destra è la sinistra. Ampli e pre hanno tanti ingressi quanti ne servono.
    func sockets(_ q: Gear) -> [(String, SIMD2<Double>)] {
        let b = bulk(q), w = b.w, y = b.h < 0.07 ? b.h * 0.56 : max(0.042, 0.02 + (b.h - 0.034) * 0.5)
        func at(_ k: String, _ x: Double) -> (String, SIMD2<Double>) { (k, SIMD2(w * x, y)) }
        switch q {
        case .giradischi: return [("out", SIMD2(-w * 0.24, 0.05)), ("gnd", SIMD2(-w * 0.35, 0.05))]
        case .ampli where amp.model?.bare == true: return twin ? [at("in", 0.3), at("cassa0", 0), at("ac", -0.4)] : [at("in", 0.36), at("cassa0", 0.05), at("cassa1", -0.24), at("ac", -0.42)]
        case .gemello where amp.model?.bare != true: return [at("in", 0.3), at("cassa1", 0), at("ac", -0.4)]
        case .gemello: return [at("in", 0.3), at("cassa1", 0), at("ac", -0.4)]
        case .ampli, .pre:
            let into = wires.filter { $0.to == .gear(q) && $0.kind == .segnale && $0.id != "phono" && $0.id != "cd" }, lines = max(1, into.filter { !$0.taps }.count), recs = max(1, into.filter(\.taps).count)
            var k = ["gnd", "phono", "cd", "in"]; for n in 1..<max(2, lines) where n < lines { k.append("linea\(n + 1)") }
            k.append("rec"); for n in 1..<max(2, recs) where n < recs { k.append("rec\(n + 1)") }; k += ["sub", "out"]
            if q == .ampli, let r = Retro.of(amp.model), !r.seen {
                // Quante e quali, quelle vere di questo modello; l'ordine è quello tipico.
                k = r.phono == .no || r.phono == .opt ? [] : ["gnd", "phono"]; if r.lines > 0 { k.append(r.lines > 1 ? "cd" : "in") }; if r.lines > 1 { k.append("in") }; for n in 2..<max(3, r.lines) where n < r.lines { k.append("linea\(n)") }
                if r.rec { k.append("rec") }; if r.main { k.append("main") }; if r.sub { k.append("sub") }; if r.out { k.append("out") }
            }
            let end = q == .pre ? -0.28 : 0.01, step = (0.42 - end) / Double(max(1, k.count - 1)); var o = k.enumerated().map { at($0.element, 0.42 - Double($0.offset) * step) }
            if q == .ampli { o += twin ? [at("cassa0", -0.18)] : [at("cassa0", -0.11), at("cassa1", -0.27)] }; o.append(at("ac", -0.42)); return o
        case .finale: return [at("in", 0.36), at("cassa0", 0.05), at("cassa1", -0.24), at("ac", -0.42)]
        case .phono: return [at("phono", 0.3), at("gnd", 0), at("out", -0.3)]
        case .dac: return [at("dig", 0.3), at("in", 0.16), at("out", -0.04)]
        case .eq, .cassette, .bobine, .minidisc: return [at("in", 0.28), at("out", 0.08)]
        case .cd, .streamer: return [at("out", 0.3), at("dig", 0.12)]
        case .tuner, .video: return [at("out", 0.3)]
        case .spettro, .vu, .cuffie: return [at("in", 0.3)]
        case .corrente: return [at("ac", 0.3)]
        default: return []
        }
    }
    func tips(_ f: Furniture) -> [Spinotto] { pluggable(f).flatMap { w in w.parts.map { Spinotto(wire: w.id, part: $0) } } }
    /// Tutti i fori di questo mobile.
    func holes(_ f: Furniture) -> [Foro] { Set(f.racks).sorted { $0.rawValue < $1.rawValue }.flatMap { q in jacks(q).flatMap { s in s.tips.map { Foro(gear: q, key: s.key, part: $0.part) } } } }
    /// Ogni spinotto nella sua presa: due sorgenti non finiscono mai nella stessa.
    func wired(_ f: Furniture) -> [String: Foro] { homes(f, pluggable(f)) }
    func homes(_ f: Furniture, _ l: [Wire]) -> [String: Foro] {
        var o: [String: Foro] = [:], used: Set<Foro> = []
        for w in l {
            guard let g = goal(w, f) else { continue }; let j = jacks(g.gear).filter(\.live), all = j.map(\.key).filter { Socket.shape($0) == w.shape }, first = w.parts[0]
            func free(_ t: (String) -> Bool) -> String? { all.first { n in t(n) && j.contains { x in x.key == n && x.tips.contains { $0.part == first } } && !used.contains(Foro(gear: g.gear, key: n, part: first)) } }
            // Dalle uscite si prende solo da un'uscita: se non c'è, quel cavo non si può attaccare.
            if !g.end, w.kind == .sub, !all.contains("sub") { let h = Foro(gear: g.gear, key: "out", part: .bianco); if all.contains("out"), !used.contains(h) { used.insert(h); o[Spinotto(wire: w.id, part: .solo).id] = h }; continue } // basta un canale
            if !g.end, w.kind == .sub || w.kind == .segnale { guard let k = free({ $0 == g.key }) ?? free({ $0 == "out" }) else { continue }; for p in w.parts { let h = Foro(gear: g.gear, key: k, part: p); used.insert(h); o[Spinotto(wire: w.id, part: p).id] = h }; continue }
            let hub = g.end && (g.gear == .ampli || g.gear == .pre)
            var k: String?
            if hub && w.taps { k = free(Socket.rec) } else {
                k = free { $0 == g.key }; if k == nil, w.id == "pre" || w.id == "pre2" { k = free { $0 == "main" } }
                if k == nil, hub, w.kind == .segnale, w.id != "phono" { k = free { Socket.line($0) && $0 != "cd" } }
                if k == nil { k = free { $0 == "in" } }; if k == nil, w.id == "phono" || w.kind != .segnale { k = free { w.kind != .segnale || Socket.line($0) } }
            }
            guard let k else { continue }; for p in w.parts { let h = Foro(gear: g.gear, key: k, part: p); used.insert(h); o[Spinotto(wire: w.id, part: p).id] = h }
        }
        return o
    }
    /// Lo spinotto entra? Conta la forma, non se è il posto giusto.
    func fits(_ t: Spinotto, _ h: Foro) -> Bool { wires.first { $0.id == t.wire }.map { $0.shape == Socket.shape(h.key) } ?? false }

    /// Cosa succede accendendo con gli spinotti messi così. Vuoto: suona tutto come deve.
    func faults(_ f: Furniture, _ placed: [String: Foro]) -> [Fault] {
        let right = wired(f), l = pluggable(f), tubes = amp.model?.kind == .valvole; var o: [Fault] = []
        func put(_ k: Fault.Kind, _ w: Wire, _ t: String, _ s: String) { o.append(Fault(kind: k, wire: w.id, title: t, say: s)) }
        func hole(_ w: Wire, _ p: Spinotto.Part) -> Foro? { placed[w.id + "." + p.rawValue] }
        var turned: [Wire] = [], crossed: [Wire] = [], speakers = 0
        for w in l {
            guard let home = right[Spinotto(wire: w.id, part: w.parts[0]).id] else { continue }; let at = w.parts.map { hole(w, $0) }, gone = at.filter { $0 == nil }.count
            switch w.kind {
            case .corrente: if gone > 0 { put(.spento, w, L("Non si accende niente"), L("Manca la corrente: attacca la spina.")) }
            case .digitale: if gone > 0 { put(.muto, w, L("\(w.title): non si sente"), L("Il suo cavo è staccato.")) }
            case .massa: if at[0]?.gear != home.gear { put(.ronzio, w, L("Si sente un ronzio"), L("Al giradischi manca la massa. Il filo con la forcella va sulla vite GND, dove entra il suo segnale.")) }
            case .sub:
                if gone > 0 { put(.muto, w, L("Il sub tace"), L("Il suo cavo è staccato. Va nell'uscita Sub Out.")) }
                else if let h = at[0], h.gear != home.gear || !["sub", "out"].contains(h.key) { put(.uscita, w, L("Il sub tace"), L("Il suo cavo non è su un'uscita per il sub. Spostalo su Sub Out.")) }
            case .casse:
                speakers += 1
                if gone > 0 { put(.muto, w, L("\(w.title): non suona"), tubes ? L("Servono tutti e due i fili. E un ampli a valvole acceso senza casse si può rompere.") : L("Servono tutti e due i fili: rosso e nero.")); continue }
                guard let a = at[0], let b = at[1] else { continue }
                if a.gear != b.gear || a.key != b.key { put(.ritorno, w, L("\(w.title): fili mescolati"), L("Rosso e nero sono su due uscite diverse. Con molti ampli si rischia un guasto: spegni subito.")); continue }
                if a.key.prefix(6) != home.key.prefix(6) { crossed.append(w) }; if a.part == .meno { turned.append(w) }
            case .segnale:
                if gone == at.count { if w.taps { put(.fermo, w, L("\(w.title): fermo"), L("Non gli arriva il segnale: il suo cavo va su Rec Out.")) } else { put(.muto, w, L("\(w.title): non si sente"), L("Il suo cavo è staccato.")) }; continue }
                if gone == 1 { put(.meta, w, L("\(w.title): suona da una parte sola"), L("Uno dei due spinotti è staccato.")); continue }
                guard let a = at[0], let b = at[at.count - 1] else { continue }
                if a.gear != b.gear || a.key != b.key { put(.meta, w, L("\(w.title): suona da una parte sola"), L("I due spinotti sono su prese diverse. Vanno insieme, uno sopra l'altro.")); continue }
                if a.gear != home.gear { put(.altrove, w, L("\(w.title): non si sente"), L("Il cavo va su \(home.gear.name), non su \(a.gear.name).")); continue }
                if Socket.line(home.key), a.key == "phono" { put(.forte, w, L("\(w.title): fortissimo e distorto"), L("È nell'ingresso Phono, fatto per il segnale piccolissimo del giradischi. Spostalo su un ingresso di linea.")); continue }
                if home.key == "phono", Socket.line(a.key) { put(.piano, w, L("Giradischi: pianissimo e senza bassi"), L("È in un ingresso di linea. Il segnale della puntina è piccolissimo: serve l'ingresso Phono.")); continue }
                if Socket.line(home.key), a.key == "main" { put(.forte, w, L("\(w.title): a tutto volume"), L("È in Main In, che salta il volume: suona subito al massimo. Spostalo su un ingresso di linea.")); continue }
                let same = a.key == home.key || Socket.line(a.key) && Socket.line(home.key) || Socket.rec(a.key) && Socket.rec(home.key)
                if !same { if w.taps { put(.fermo, w, L("\(w.title): fermo"), L("È su una presa sbagliata: vuole l'uscita Rec Out.")) } else { put(.uscita, w, L("\(w.title): non si sente"), L("Il cavo è su un'uscita. Un'uscita dà il segnale, non lo riceve: serve un ingresso.")) }; continue }
                if a.part == .rosso, w.single == nil { put(.lati, w, L("\(w.title): destra e sinistra scambiate"), L("Il bianco è la sinistra, il rosso la destra. Scambia i due spinotti.")) }
            }
        }
        if let w = turned.first {
            if turned.count == speakers, speakers > 1 { put(.faseDoppia, w, L("Tutte e due le casse al contrario"), L("Sono d'accordo tra loro, quindi i bassi ci sono. Ma la regola è una: rosso col rosso, nero col nero.")) }
            else if speakers > 1 { put(.fase, w, L("I bassi spariscono"), L("Una cassa spinge mentre l'altra tira, e le voci non stanno più al centro. Scambia rosso e nero: \(w.title).")) }
            else { put(.faseDoppia, w, L("Cassa al contrario"), L("Rosso col rosso, nero col nero.")) }
        }
        if let w = crossed.first { put(.lati, w, L("Destra e sinistra scambiate"), L("Il cavo di una cassa è sull'uscita dell'altra. Scambia i cavi: L è la sinistra, R la destra.")) }
        // Prima quello che ferma tutto o fa danni, poi quello che si sente.
        let order: [Fault.Kind] = [.spento, .ritorno, .muto, .altrove, .uscita, .forte, .piano, .meta, .fase, .ronzio, .lati, .faseDoppia, .fermo]
        return o.enumerated().sorted { (order.firstIndex(of: $0.element.kind) ?? 99, $0.offset) < (order.firstIndex(of: $1.element.kind) ?? 99, $1.offset) }.map(\.element)
    }

    /// La sfida: tutto attaccato bene, tranne un errore. Con lo stesso numero esce lo stesso errore.
    func puzzle(_ f: Furniture, _ roll: Int) -> Patch? {
        let good = wired(f); var l: [[String: Foro]] = []
        func swap(_ a: String, _ b: String) { guard let x = good[a], let y = good[b] else { return }; var o = good; o[a] = y; o[b] = x; l.append(o) }
        for w in pluggable(f) {
            let t = w.parts.map { Spinotto(wire: w.id, part: $0).id }; if t.count == 2 { swap(t[0], t[1]) }
            if w.kind == .massa || w.kind == .sub { var o = good; o[t[0]] = nil; l.append(o) }
            if w.kind == .segnale { var o = good; o[t[t.count - 1]] = nil; l.append(o) }
        }
        for (a, b) in [("phono", "cd"), ("cassa0", "cassa1")] { if let x = pluggable(f).first(where: { $0.id == a }), good[b + "." + x.parts[0].rawValue] != nil { var o = good; for p in x.parts { let i = a + "." + p.rawValue, j = b + "." + p.rawValue; o[i] = good[j]; o[j] = good[i] }; l.append(o) } }
        l = l.filter { !faults(f, $0).isEmpty }; guard !l.isEmpty else { return nil }; return Patch(game: true, placed: l[((roll % l.count) + l.count) % l.count])
    }
}
