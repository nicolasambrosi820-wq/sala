import Foundation

// Il tuo impianto come cosa da comporre e da guardare: rack, giradischi, cavi, impianto dei sogni, atmosfera.

/// Un giradischi vero: misure dichiarate da chi lo fa. Il modello in 3D è rifatto da più foto, senza loghi.
struct Deck: Identifiable, Equatable {
    enum Look: String { case ghiera, vetro, pulito, classico }
    var id: String, brand: String, name: String, w: Double, d: Double, h: Double, look: Look, hues: [UInt32]
    var label: String { brand.isEmpty ? L("Giradischi semplice") : brand + " " + name }
    static let all: [Deck] = [
        Deck(id: "semplice", brand: "", name: "", w: 430, d: 350, h: 130, look: .pulito, hues: [0x1B1C1F, 0xE9E8E4, 0x8A5F3C]),
        Deck(id: "sl1200", brand: "Technics", name: "SL-1200GR2", w: 453, d: 372, h: 173, look: .ghiera, hues: [0xC4C6C9, 0x1A1B1D]),
        Deck(id: "lp120", brand: "Audio-Technica", name: "AT-LP120X", w: 452, d: 352, h: 142, look: .ghiera, hues: [0xB9BBBF, 0x1D1E20]),
        Deck(id: "planar3", brand: "Rega", name: "Planar 3", w: 447, d: 360, h: 117, look: .vetro, hues: [0x0C0D0E, 0xF0F0ED, 0x9A1F1C]),
        Deck(id: "evo", brand: "Pro-Ject", name: "Debut Carbon EVO", w: 415, d: 320, h: 113, look: .pulito, hues: [0x7A4E31, 0x141517, 0x22344C, 0x2C3B2E, 0xE2B733, 0xB3261C]),
        Deck(id: "td1601", brand: "Thorens", name: "TD 1601", w: 454, d: 369, h: 180, look: .classico, hues: [0x4A2519, 0x101113]),
    ]
    static func find(_ id: String?) -> Deck { all.first { $0.id == id } ?? all[0] }
}
/// Il mobile che tiene gli apparecchi. Ogni posto ha un centro, una quota e lo spazio libero sopra.
struct Slot: Codable, Equatable { var x: Double, y: Double, free: Double, w: Double }
enum Cabinet: String, Codable, CaseIterable, Identifiable {
    case classico, basso, largo, torre, vetro, doppio
    var id: String { rawValue }
    var name: String { switch self { case .classico: L("Quattro piani"); case .basso: L("Basso"); case .largo: L("Largo"); case .torre: L("Alto"); case .vetro: L("Acciaio e vetro"); case .doppio: L("Doppio") } }
    var size: (w: Double, d: Double, h: Double) { switch self { case .classico: (0.6, 0.44, 0.838); case .basso: (0.62, 0.45, 0.46); case .largo: (1.3, 0.46, 0.62); case .torre: (0.6, 0.45, 1.1); case .vetro: (0.64, 0.48, 0.68); case .doppio: (1.26, 0.45, 0.94) } }
    /// Quote dei piani col mobile alla sua altezza normale, dal basso.
    var slots: [Slot] {
        switch self {
        case .classico: [Slot(x: 0, y: 0.068, free: 0.344, w: 0.54), Slot(x: 0, y: 0.438, free: 0.174, w: 0.54), Slot(x: 0, y: 0.638, free: 0.174, w: 0.54), Slot(x: 0, y: 0.838, free: 9, w: 0.6)]
        case .basso: [Slot(x: 0, y: 0.08, free: 0.35, w: 0.56), Slot(x: 0, y: 0.46, free: 9, w: 0.62)]
        case .largo: [Slot(x: -0.32, y: 0.1, free: 0.49, w: 0.59), Slot(x: 0.32, y: 0.1, free: 0.49, w: 0.59), Slot(x: -0.32, y: 0.62, free: 9, w: 0.64), Slot(x: 0.32, y: 0.62, free: 9, w: 0.64)]
        case .torre: [Slot(x: 0, y: 0.07, free: 0.345, w: 0.54), Slot(x: 0, y: 0.44, free: 0.175, w: 0.54), Slot(x: 0, y: 0.64, free: 0.175, w: 0.54), Slot(x: 0, y: 0.84, free: 0.235, w: 0.54), Slot(x: 0, y: 1.1, free: 9, w: 0.6)]
        case .vetro: [Slot(x: 0, y: 0.08, free: 0.185, w: 0.58), Slot(x: 0, y: 0.28, free: 0.185, w: 0.58), Slot(x: 0, y: 0.48, free: 0.185, w: 0.58), Slot(x: 0, y: 0.68, free: 9, w: 0.64)]
        case .doppio: [-0.3, 0.3].flatMap { x in [Slot(x: x, y: 0.07, free: 0.345, w: 0.54), Slot(x: x, y: 0.44, free: 0.195, w: 0.54), Slot(x: x, y: 0.66, free: 0.255, w: 0.54), Slot(x: x, y: 0.94, free: 9, w: 0.6)] }
        }
    }
    var tint: UInt32 { switch self { case .classico: 0xA66E43; case .basso, .largo: 0x7A4E31; case .torre, .doppio: 0xB98A5B; case .vetro: 0x1B1C1F } }
}
extension Furniture {
    var frame: Cabinet { cabinet ?? .classico }
    /// I posti con le misure di questo mobile, che può essere stato allargato o alzato.
    var slots: [Slot] { if let spots, !spots.isEmpty { return spots }; let s = frame.size; return frame.slots.map { Slot(x: $0.x * w / s.w, y: $0.y * h / s.h, free: $0.free > 5 ? 9 : $0.free * h / s.h, w: $0.w * w / s.w) } }
    /// Il giradischi vuole aria per il coperchio e la mano, i vinili 32 cm in piedi.
    func choices(_ n: Int) -> [Gear] {
        guard slots.indices.contains(n) else { return [.vuoto] }; let q = slots[n], open = q.free > 5
        return (q.free >= 0.4 ? [.giradischi] : []) + [.ampli, .gemello, .cd] + (!open && q.free >= 0.32 ? [.vinili] : []) + Gear.more.filter { $0.size.h <= q.free && $0.size.w <= q.w + 0.002 && (!open || $0.media == nil) } + [.vuoto]
    }
    /// Un altro mobile, con dentro le stesse cose: ognuna va nel primo posto che la accetta. Quello che non ci sta torna indietro.
    @discardableResult mutating func change(_ c: Cabinet) -> [Gear] {
        let had = racks; spots = nil; if made != nil { made = nil }; cabinet = c == .classico ? nil : c; let s = c.size; w = s.w; d = s.d; h = s.h; color = nil; var g = [Gear](repeating: .vuoto, count: c.slots.count), out: [Gear] = []; gear = g
        for (i, q) in had.enumerated().sorted(by: { rank($0.element) < rank($1.element) }) where q != .vuoto { let free = g.indices.filter { g[$0] == .vuoto && choices($0).contains(q) }; if let k = free.min(by: { abs($0 - i) < abs($1 - i) }) { g[k] = q } else { out.append(q) } }
        gear = g; return out
    }
    private func rank(_ g: Gear) -> Int { switch g { case .giradischi: 0; case .vinili, .bobine: 1; case .ampli, .finale, .gemello: 2; default: 3 } }
    /// Sposta un apparecchio su un altro posto; se è occupato si scambiano. Falso se uno dei due non ci può stare.
    @discardableResult mutating func swap(_ a: Int, _ b: Int) -> Bool {
        var g = racks; guard a != b, g.indices.contains(a), g.indices.contains(b), choices(b).contains(g[a]), choices(a).contains(g[b]) else { return false }; g.swapAt(a, b); gear = g; return true
    }
}
struct RackNote: Identifiable, Equatable { var id: Int; var bad: Bool; var say: String }
extension Project {
    var turntable: Deck { Deck.find(deck) }
    /// Misure di quello che sta su un posto, in metri.
    func bulk(_ g: Gear) -> (w: Double, h: Double, d: Double) {
        switch g { case .giradischi: let t = turntable; return (t.w / 1000, t.h / 1000, t.d / 1000); case .ampli, .gemello: return amp.model.map { ($0.w / 1000, $0.h / 1000, $0.d / 1000) } ?? g.size; default: return unit(g).map { ($0.w / 1000, $0.h / 1000, $0.d / 1000) } ?? g.size }
    }
    /// Cosa non va nel rack: quello che non ci sta e quello che non respira.
    /// 10 cm sopra è quanto chiede Yamaha per un suo finale (PC4800N): vale come regola prudente, il manuale del tuo comanda.
    func rackNotes(_ f: Furniture) -> [RackNote] {
        let s = f.slots; func cm(_ v: Double) -> String { "\(Int((v * 100).rounded()))" }
        return f.racks.enumerated().compactMap { n, g in
            guard g != .vuoto, s.indices.contains(n) else { return nil }; let b = bulk(g), q = s[n]
            if b.w > q.w + 0.002 { return RackNote(id: n, bad: true, say: L("\(g.name): largo \(cm(b.w)) cm, il piano ne ha \(cm(q.w)).")) }
            if b.h > q.free { return RackNote(id: n, bad: true, say: L("\(g.name): alto \(cm(b.h)) cm, lo spazio è \(cm(q.free)).")) }
            if b.d > f.d + 0.06 { return RackNote(id: n, bad: true, say: L("\(g.name): profondo \(cm(b.d)) cm, sporge troppo.")) }
            let air = q.free - b.h; if g == .ampli || g == .gemello, air < 0.1 { return RackNote(id: n, bad: false, say: L("L'ampli scalda: ha \(cm(air)) cm d'aria sopra, meglio almeno 10.")) }; if g == .finale, air < 0.1 { return RackNote(id: n, bad: false, say: L("Il finale scalda: ha \(cm(air)) cm d'aria sopra, meglio almeno 10.")) }
            return nil
        }
    }
    /// Il pezzo senza cui l'impianto non suona, se manca.
    var missing: String? {
        let g = Set(room.furniture.flatMap(\.racks)); if let m = amp.model {
            if m.bare, !hasVolume, !g.contains(.pre) { return L("Il tuo ampli è solo potenza: gli serve un preamplificatore che regoli il volume.") }
            if twin, !m.bare, !g.contains(.pre) { return L("Con due ampli il volume va regolato insieme: ti serve un preamplificatore.") }
            return nil
        }
        guard !g.contains(.ampli) else { return nil }
        if g.contains(.pre), !g.contains(.finale) { return L("Al preamplificatore serve un finale: da solo non muove le casse.") }
        if g.contains(.finale), !g.contains(.pre) { return L("Al finale serve un preamplificatore: è lui che regola il volume.") }
        return nil
    }
    /// Il mobile che mette l'app nasce già giusto: se l'ampli è troppo alto per il ripiano normale, si prende quello alto, che ha un vano più grande.
    private mutating func roomy(_ k: Int) {
        let was = room.furniture[k]; guard rackNotes(was).contains(where: \.bad) else { return }; let s = Cabinet.torre.size
        room.furniture[k].cabinet = .torre; room.furniture[k].w = s.w; room.furniture[k].d = s.d; room.furniture[k].h = s.h; room.furniture[k].gear = [.vinili, .vuoto, .vuoto, .ampli, .giradischi]
        if rackNotes(room.furniture[k]).contains(where: \.bad) { room.furniture[k] = was; room.furniture[k].gear = [.ampli, .vuoto, .vuoto, .giradischi]; if rackNotes(room.furniture[k]).contains(where: \.bad) { room.furniture[k] = was } } // i più alti stanno in basso, al posto dei dischi
    }
    var rack: Furniture? { room.furniture.first { $0.kind == .rack && $0.racks.contains(.giradischi) } ?? racked ?? room.furniture.first { $0.kind == .rack } }
    var hasDeck: Bool { room.furniture.contains { $0.racks.contains(.giradischi) } }
    /// Mette il giradischi in casa: nel rack che c'è, altrimenti con un rack nuovo.
    mutating func bringDeck() {
        if hasDeck { return }; if !room.furniture.contains(where: { $0.kind == .rack }) { add(.rack); if let k = room.furniture.lastIndex(where: { $0.kind == .rack }) { room.furniture[k].gear = [.vinili, amp.model == nil ? .vuoto : .ampli, .vuoto, .giradischi]; if amp.model != nil { roomy(k) } }; tidy(); return }
        for k in room.furniture.indices where room.furniture[k].kind == .rack { let f = room.furniture[k]; var g = f.racks; if let n = g.indices.last(where: { f.choices($0).contains(.giradischi) }) { let old = g[n]; g[n] = .giradischi; if old != .vuoto, let m = g.indices.first(where: { g[$0] == .vuoto && f.choices($0).contains(old) }) { g[m] = old }; room.furniture[k].gear = g; return } }
    }
}

/// Un cavo vero: da dove parte, dove arriva e come si attacca.
/// Il tipo di cavo: cambia come si vede, non come suona.
enum Cord: String, Codable, CaseIterable, Identifiable {
    case nero, argento, blu, rame, bianco, serie
    var id: String { rawValue }
    var name: String { switch self { case .nero: L("Tessuto nero"); case .argento: L("Tessuto argento"); case .blu: L("Tessuto blu"); case .rame: L("Rame a vista"); case .bianco: L("Tessuto bianco"); case .serie: L("Di serie") } }
}
extension Project { func cord(_ w: Wire) -> Cord { cords?[w.id] ?? cords?["*"] ?? .nero } }
struct Wire: Identifiable, Equatable {
    enum Kind: String { case segnale, massa, casse, sub, corrente, digitale }
    enum End: Hashable { case gear(Gear), speaker(Int), sub }
    var id: String, from: End, to: End, kind: Kind, title: String, say: String
    /// Un solo spinotto: il cavo di un canale.
    var single: Spinotto.Part? = nil
}
extension Project {
    /// I cavi che ci vogliono con quello che hai adesso, nell'ordine in cui li attacchi.
    var wires: [Wire] {
        var o: [Wire] = []; let g = Set(room.furniture.flatMap(\.racks)), split = g.contains(.finale) && !twin, first = g.contains(.pre), plain = speaker.active && amp.model == nil && !split
        // `hub` è dove entrano le sorgenti, `power` chi muove le casse.
        let hub: Wire.End = first ? .gear(.pre) : plain ? .speaker(0) : .gear(.ampli), power: Wire.End = split ? .gear(.finale) : .gear(.ampli), bare = plain && !first
        func line(_ q: Gear, _ say: String, to: Wire.End? = nil) { if g.contains(q) { o.append(Wire(id: q.rawValue, from: .gear(q), to: to ?? hub, kind: .segnale, title: q.name, say: say)) } }
        let aux = bare ? L("Nell'ingresso di linea delle casse.") : L("In un ingresso di linea. Mai in Phono: suona fortissimo e distorto.")
        if g.contains(.giradischi) {
            let own = g.contains(.phono), to: Wire.End = own ? .gear(.phono) : hub
            o.append(Wire(id: "phono", from: .gear(.giradischi), to: to, kind: .segnale, title: L("Giradischi"), say: own ? L("Nell'ingresso del pre phono. Rosso a destra, bianco a sinistra.") : bare ? L("Prima in un pre phono, poi nell'ingresso delle casse. Se il giradischi ha il pre dentro, vai diretto.") : L("Nell'ingresso Phono. Se l'ampli non ce l'ha, serve un pre phono in mezzo. Rosso a destra, bianco a sinistra.")))
            o.append(Wire(id: "massa", from: .gear(.giradischi), to: to, kind: .massa, title: L("Filo di massa"), say: L("Il filo sottile con la forcella, sulla vite GND. Se non lo colleghi, ronza.")))
        }
        if g.contains(.phono) { o.append(Wire(id: "linea", from: .gear(.phono), to: hub, kind: .segnale, title: L("Pre phono"), say: L("In un ingresso di linea, non in Phono: il segnale è già pronto."))) }
        if g.contains(.cd) { o.append(Wire(id: "cd", from: .gear(.cd), to: hub, kind: .segnale, title: L("Lettore CD"), say: bare ? L("Nell'ingresso di linea delle casse.") : L("Nell'ingresso CD o in uno di linea. Mai in Phono: suona fortissimo e distorto."))) }
        if g.contains(.dac) { if g.contains(.streamer) { o.append(Wire(id: "streamer", from: .gear(.streamer), to: .gear(.dac), kind: .digitale, title: Gear.streamer.name, say: L("Al DAC, col cavo ottico o coassiale: così la conversione la fa lui."))) } } else { line(.streamer, aux) }; line(.dac, aux)
        line(.tuner, L("Nell'ingresso Tuner o in uno di linea. Attacca anche l'antenna."))
        line(.minidisc, aux); line(.video, L("HDMI alla TV per l'immagine, e l'audio in un ingresso di linea.")); for q in [Gear.cassette, .bobine] { line(q, L("Due cavi: uno a Tape In per ascoltare, uno da Rec Out per registrare.")) }
        line(.eq, L("Nel giro Tape, o tra pre e finale: il segnale esce, passa di qui e rientra.")); for q in [Gear.spettro, .vu] { line(q, L("Da Rec Out: guarda il segnale senza toccarlo.")) }; line(.cuffie, L("Da Rec Out o da un'altra uscita di linea."))
        if twin {
            // Un cavo per ampli: il bianco a quello di sinistra, il rosso a quello di destra.
            let from: Wire.End = first ? .gear(.pre) : .gear(.ampli), out = first ? L("Da Pre Out del preamplificatore") : L("Da Pre Out dell'altro ampli")
            if first { o.append(Wire(id: "pre", from: from, to: .gear(.ampli), kind: .segnale, title: L("All'ampli sinistro"), say: L("\(out): il canale sinistro, bianco."), single: .bianco)) }
            o.append(Wire(id: "pre2", from: from, to: .gear(.gemello), kind: .segnale, title: L("All'ampli destro"), say: L("\(out): il canale destro, rosso."), single: .rosso))
        } else if first { o.append(Wire(id: "pre", from: .gear(.pre), to: plain ? .speaker(0) : power, kind: .segnale, title: L("Preamplificatore"), say: plain ? L("Dalla sua uscita all'ingresso delle casse.") : split ? L("Da Pre Out all'ingresso del finale. Destra con destra, sinistra con sinistra.") : L("Da Pre Out all'ingresso Main In dell'ampli. Se non c'è, in uno di linea."))) }
        else if split { o.append(Wire(id: "pre", from: .gear(.ampli), to: power, kind: .segnale, title: L("Finale di potenza"), say: L("Da Pre Out dell'ampli all'ingresso del finale. Se il tuo ampli non ha Pre Out, serve un preamplificatore."))) }
        if !plain { for k in speakers.indices.prefix(2) { o.append(Wire(id: "cassa\(k)", from: twin ? .gear(k == 0 ? .ampli : .gemello) : power, to: .speaker(k), kind: .casse, title: speakers.count == 1 ? L("Cassa") : k == 0 ? L("Cassa sinistra") : L("Cassa destra"), say: L("Rosso col rosso, nero col nero, ad ampli spento.") + (cable(k).map { " " + L("Ne servono circa \(Lingua.point("\($0)").replacingOccurrences(of: ",0", with: "").replacingOccurrences(of: ".0", with: "")) m.") } ?? ""))) } }
        if !subs.isEmpty { o.append(Wire(id: "sub", from: hub, to: .sub, kind: .sub, title: L("Sub"), say: bare ? L("Dall'uscita Sub delle casse, se c'è. Altrimenti il segnale entra nel sub e da lì va alle casse.") : L("Dall'uscita Sub Out o Pre Out all'ingresso del sub. Basta un cavo."))) }
        if g.contains(.corrente) { o.append(Wire(id: "corrente", from: .gear(.corrente), to: plain ? hub : power, kind: .corrente, title: L("Corrente"), say: L("Le spine di tutti vanno qui, per ultime e a interruttore spento. Controlla quanti watt regge."))) }
        return o
    }
}

/// Un pezzo dell'impianto, sempre con lo stesso nome: serve alle schede, alla lista dei desideri e alla cura.
struct GearPiece: Identifiable, Equatable, Hashable {
    enum Kind: String, Codable, CaseIterable { case casse, sub, ampli, giradischi, cd, surround, altro
        var name: String { switch self { case .casse: L("Casse"); case .sub: L("Sub"); case .ampli: L("Ampli"); case .giradischi: L("Giradischi"); case .cd: L("Lettore CD"); case .surround: L("Surround"); case .altro: L("Nel rack") } }
        var icon: String { switch self { case .casse: "hifispeaker.2"; case .sub: "dot.square"; case .ampli: "amplifier"; case .giradischi: "record.circle"; case .cd: "opticaldisc"; case .surround: "film"; case .altro: "cabinet" } } }
    var kind: Kind, name: String, count = 1
    var id: String { kind.rawValue + "|" + name }
}
/// Tutto quello che cambia quando cambi impianto. La stanza, i mobili e il posto dove ti siedi restano quelli.
struct Impianto: Codable, Equatable {
    var speaker: SpeakerModel, speakerZ: Double, speakerFinish: Finish, rests: [String: Rest], speakers: [Pt], subModel: SpeakerModel?, subFinish: Finish, subs: [Sub], amp: Amp, sens: Double, format: Format, extras: [Extra], surround: Surround, phantom: Bool, filter: SubFilter, eqOn: Bool, eq: [Band], aim: Aim?, aimAngle: Double?, plan: [Step], deck: String?, deckHue: Int?, units: [String: String]?, racks: [Furniture], poly: [Pt]
    init(_ p: Project) { speaker = p.speaker; speakerZ = p.speakerZ; speakerFinish = p.speakerFinish; rests = p.rests; speakers = p.speakers; subModel = p.subModel; subFinish = p.subFinish; subs = p.subs; amp = p.amp; sens = p.sens; format = p.format; extras = p.extras; surround = p.surround; phantom = p.phantom; filter = p.filter; eqOn = p.eqOn; eq = p.eq; aim = p.aim; aimAngle = p.aimAngle; plan = p.plan; deck = p.deck; deckHue = p.deckHue; units = p.units; racks = p.room.furniture.filter { $0.kind == .rack }; poly = p.room.poly }
    var pieces: [GearPiece] {
        func full(_ m: SpeakerModel) -> String { m.brand.isEmpty ? m.name : m.brand + " " + m.name }; let g = racks.flatMap(\.racks); var o = [GearPiece(kind: .casse, name: full(speaker), count: 2)]
        if !subs.isEmpty { o.append(GearPiece(kind: .sub, name: subModel.map(full) ?? L("Costruito da te"), count: subs.count)) }
        if let m = amp.model { o.append(GearPiece(kind: .ampli, name: m.full)) }
        if g.contains(.giradischi) { o.append(GearPiece(kind: .giradischi, name: Deck.find(deck).label)) }
        if g.contains(.cd) { o.append(GearPiece(kind: .cd, name: Unit.find(units?[Gear.cd.rawValue])?.label ?? L("Lettore CD"))) }; for q in Gear.more where q.media == nil && !Gear.Group.belle.all.contains(q) && g.contains(q) { o.append(GearPiece(kind: .altro, name: Unit.find(units?[q.rawValue])?.label ?? q.name)) }
        if format.parts[0] > 2 { o.append(GearPiece(kind: .surround, name: surround.model.map(full) ?? format.rawValue)) }
        return o
    }
}
extension Project {
    var pieces: [GearPiece] { Impianto(self).pieces }
    /// Mette un altro impianto in questa stanza. Se nel frattempo la stanza è cambiata le casse restano dove sono adesso.
    mutating func wear(_ r: Impianto) {
        let here = r.poly == room.poly, spots = speakers, lows = subs
        speaker = r.speaker; speakerZ = r.speakerZ; speakerFinish = r.speakerFinish; subModel = r.subModel; subFinish = r.subFinish; amp = r.amp; sens = r.sens; format = r.format; surround = r.surround; phantom = r.phantom; filter = r.filter; eqOn = r.eqOn && here; eq = here ? r.eq : []; aim = r.aim; aimAngle = r.aimAngle; plan = here ? r.plan : []; deck = r.deck; deckHue = r.deckHue; units = r.units; cant = nil; cantSpots = nil
        speakers = here ? r.speakers : spots; subs = here ? r.subs : r.subs.isEmpty ? [] : lows.isEmpty ? [Sub(x: room.bounds.x1 - 0.4, y: room.bounds.y0 + 0.4)] : Array(lows.prefix(r.subs.count)); extras = here ? r.extras : []
        room.furniture.removeAll { $0.kind == .rack }; if here { room.furniture += r.racks } else { for q in r.racks { let id = UUID(); add(.rack, id: id); if let k = room.furniture.firstIndex(where: { $0.id == id }) { room.furniture[k].cabinet = q.cabinet; room.furniture[k].gear = q.gear; room.furniture[k].color = q.color; room.furniture[k].w = q.w; room.furniture[k].d = q.d; room.furniture[k].h = q.h } } }
        let alive = Set(room.furniture.map(\.id)); rests = here ? r.rests.filter { alive.contains($0.value.on) } : [:]
        if !here, format.parts[0] > 2 { arrange() }; tidy()
    }
    /// Passa dall'impianto vero a quello dei sogni e viceversa. La prima volta il sogno parte da quello che hai.
    mutating func dream(_ on: Bool) {
        guard on != (dreaming == true) else { return }; let now = Impianto(self); if let r = other { wear(r) }; other = now; dreaming = on ? true : nil
    }
    /// I due impianti, sempre in quest'ordine.
    var rigs: (real: Impianto, dream: Impianto)? { other.map { dreaming == true ? ($0, Impianto(self)) : (Impianto(self), $0) } }
    /// Quello che c'è nel sogno e non in casa.
    var wishes: [GearPiece] { guard let r = rigs else { return [] }; let have = Set(r.real.pieces.map(\.id)); return r.dream.pieces.filter { !have.contains($0.id) } }
    /// Copia nel sogno i pezzi scelti da un altro impianto. Se guardavi il tuo, passa ai sogni.
    mutating func copy(_ k: Set<GearPiece.Kind>, from r: Impianto) {
        guard !k.isEmpty else { return }; dream(true)
        if k.contains(.casse) { speaker = r.speaker; speakerFinish = r.speakerFinish; speakerZ = r.speakerZ; aim = r.aim; if r.speaker.form == "f" { rests = rests.filter { !$0.key.hasPrefix("cassa") } } }
        if k.contains(.sub), !r.subs.isEmpty { subModel = r.subModel; subFinish = r.subFinish; if subs.isEmpty { subs = [Sub(x: room.bounds.x1 - 0.4, y: room.bounds.y0 + 0.4)]; filter = r.filter } }
        if k.contains(.ampli), let m = r.amp.model { pick(m) }
        if k.contains(.giradischi) { bringDeck(); deck = r.deck; deckHue = r.deckHue }
        tidy()
    }
    /// La stanza vera con dentro un solo pezzo del sogno.
    func trying(_ k: GearPiece.Kind) -> Project? {
        guard let r = rigs else { return nil }; var p = self; if dreaming == true { p.dream(false) }; p.other = nil
        switch k {
        case .casse: p.speaker = r.dream.speaker; p.speakerFinish = r.dream.speakerFinish; p.speakerZ = r.dream.speakerZ; if r.dream.speaker.form == "f" { p.rests = p.rests.filter { !$0.key.hasPrefix("cassa") } }
        case .sub: p.subModel = r.dream.subModel; if p.subs.isEmpty { p.subs = r.dream.subs; p.filter = r.dream.filter }
        case .ampli: if let m = r.dream.amp.model { p.pick(m) }
        default: return nil
        }
        p.tidy(); return p
    }
    /// Quanto sale il voto comprando un pezzo solo, dal più utile. Giradischi e lettore non cambiano il voto: dipende dai dischi.
    func worth() -> [(piece: GearPiece, gain: Double)] {
        guard let r = rigs else { return [] }; var home = self; if dreaming == true { home.dream(false) }; home.other = nil; guard let s = Sim.solve(home) else { return [] }; let was = Score(home, home.curve(s)).exact; _ = r
        return wishes.compactMap { w in trying(w.kind).flatMap { p in Sim.solve(p).map { (w, Score(p, p.curve($0)).exact - was) } } }.sorted { $0.1 > $1.1 }
    }
}

/// L'ora e la luce della stanza.
struct Mood: Codable, Equatable {
    enum Sky: String, Codable, CaseIterable, Identifiable { case giorno, tramonto, sera; var id: String { rawValue }
        var name: String { switch self { case .giorno: L("Giorno"); case .tramonto: L("Tramonto"); case .sera: L("Sera") } }
        var icon: String { switch self { case .giorno: "sun.max"; case .tramonto: "sunset"; case .sera: "moon.stars" } } }
    var sky = Sky.giorno
    /// Striscia di led dietro la TV o il mobile.
    var strip: UInt32?
    /// La luce segue l'orologio. E cosa c'è fuori.
    var live: Bool?, out: Outside?
    var outside: Outside { out ?? .sereno }
}
extension Project {
    var air: Mood { var m = mood ?? Mood(); if m.live == true { m.sky = Sun.sky() }; return m }
    /// Dove si attacca la striscia: dietro la TV, il mobile basso o il rack, altrimenti lungo il muro delle casse.
    var stripLine: (p: Pt, along: (x: Double, y: Double), w: Double, z: Double) {
        let l = room.furniture; if let f = l.first(where: { $0.kind == .tv }) ?? l.first(where: { $0.kind == .mobileTV }) ?? l.first(where: { $0.kind == .rack }) {
            let a = -Double(f.turns) * .pi / 2, v = -f.d / 2 + 0.005; return (Pt(x: f.x + sin(a) * v, y: f.y + cos(a) * v), (cos(a), -sin(a)), f.w * 0.9, f.kind == .tv ? f.z + f.h * 0.5 : f.z + f.h - 0.02)
        }
        let f = front, b = room.bounds, x = (b.x0 + b.x1) / 2, y = (b.y0 + b.y1) / 2; let side = abs(f.x) > abs(f.y)
        if side { let q: Double = f.x > 0 ? b.x1 - 0.03 : b.x0 + 0.03; return (p: Pt(x: q, y: y), along: (x: 0, y: 1), w: (b.y1 - b.y0) * 0.6, z: 0.08) }
        let q: Double = f.y > 0 ? b.y1 - 0.03 : b.y0 + 0.03; return (p: Pt(x: x, y: q), along: (x: 1, y: 0), w: (b.x1 - b.x0) * 0.6, z: 0.08)
    }
}
