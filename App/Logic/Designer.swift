import Foundation

/// Che cassa vuoi: da qui l'app sa quanto può essere alta, grande e con quanti woofer.
enum Style: String, Codable, CaseIterable, Identifiable {
    case sub, torre, scaffale, monitor
    var id: String { rawValue }
    var name: String { switch self { case .sub: L("Sub"); case .torre: L("Torre"); case .scaffale: L("Scaffale"); case .monitor: L("Monitor") } }
    var yours: String { switch self { case .sub: L("Il tuo sub"); case .torre: L("Le tue torri"); case .scaffale: L("Le tue casse"); case .monitor: L("I tuoi monitor") } }
    var info: String { switch self { case .sub: L("Solo i bassi, si aggiunge alle casse."); case .torre: L("Da terra, anche con più woofer. Suona piena da sola."); case .scaffale: L("Su un mobile o uno stativo."); case .monitor: L("Vicino a te, sulla scrivania.") } }
}
/// Una proposta completa: woofer, quanti, tweeter, cassa e taglio.
struct Design: Identifiable { var pick: Pick; var tweeter: Driver?; var fc: Double; var style: Style; var id: String { pick.id + "\(pick.box.count)" }
    var words: String { let n = pick.box.count, i = String(format: "%g", pick.driver.inches).replacingOccurrences(of: ".", with: Lingua.italian ? "," : "."); return n == 1 ? L("Un woofer da \(i) pollici") : L("\(n) woofer da \(i) pollici") } }

/// La forma di una proposta: basta a capire se poi l'hai ritoccata. Legno, colore e watt non la cambiano.
struct Made: Codable, Equatable { var woofer: String; var kind: BoxKind; var w: Double, h: Double, d: Double; var count: Int
    init(_ q: Woofer, _ b: Box) { woofer = q.name; kind = b.kind; w = b.w; h = b.h; d = b.d; count = b.count } }

enum Designer {
    /// Litri, discesa e diametri di partenza. La stanza li sposta: più è grande, più aria va mossa.
    static func wish(_ s: Style, size k: Int, _ p: Project) -> Wish {
        let v = max(10, p.room.volume), big = min(1.35, max(0.75, pow(v / 38, 0.33))), far = p.speakers.first.map { max(0.8, hypot($0.x - p.ear.x, $0.y - p.ear.y)) } ?? 2.5, i = min(2, max(0, k)); var w = Wish()
        switch s {
        case .sub: w.sub = true; w.litres = [34.0, 62, 115][i] * big; w.low = [32.0, 26, 21][i]; w.minInch = 8; w.maxInch = [10.0, 12.5, 15][i]; w.amp = [250.0, 400, 600][i]; w.loud = 104 + 20 * log10(big); w.counts = i == 2 ? [1, 2] : [1]
        case .torre: w.sub = false; w.litres = [26.0, 42, 66][i] * big; w.low = [44.0, 38, 33][i]; w.minInch = 5; w.maxInch = [6.0, 7, 8][i]; w.height = [85.0, 98, 112][i]; w.counts = [[1, 2], [2], [2, 4]][i]; w.amp = [80.0, 120, 160][i]; w.kind = .reflex; w.loud = 96 + 20 * log10(max(1, far / 2))
        case .scaffale: w.sub = false; w.litres = [7.0, 14, 24][i] * big; w.low = [62.0, 50, 42][i]; w.minInch = [4.0, 5, 6][i]; w.maxInch = [5.0, 6.5, 8][i]; w.amp = [50.0, 80, 100][i]; w.loud = 91 + 20 * log10(max(1, far / 2))
        case .monitor: w.sub = false; w.litres = [5.0, 9, 16][i]; w.low = [65.0, 55, 45][i]; w.minInch = [4.0, 5, 6][i]; w.maxInch = [5.0, 6, 7][i]; w.amp = [40.0, 60, 80][i]; w.loud = 90
        }
        return w
    }
    /// Il tweeter che sta al passo: stessa forza del woofer in stanza, e che scende abbastanza da incontrarlo.
    static func tweeter(_ all: [Driver], for d: Driver, count n: Int) -> (Driver, Double)? {
        // Un cono largo stringe il suono salendo: oltre questa frequenza deve già suonare il tweeter.
        let push = n == 1 ? 0.0 : n == 3 ? 9.5 : 6, want = (d.sens ?? 87) + push - 4, r = ((d.sd ?? 130) / .pi).squareRoot() / 100, top = max(1900, min(3500, min((d.hi ?? 4000) * 0.8, 3.1 * 343 / (2 * .pi * r))))
        /// Da dove si può usare: quello che dice la casa, e mai troppo vicino alla sua risonanza.
        func from(_ t: Driver) -> Double? { guard t.mm >= 19, t.mm <= 35, let q = t.sens, q >= want - 0.5, q <= want + 9 else { return nil }; if t.lo == nil, t.fs == nil { return nil }; return max(t.lo.map { $0 >= 1200 ? $0 : 1800 } ?? 0, (t.fs ?? 0) * 2.3, 1500) }
        let ok = all.compactMap { t -> (Driver, Double)? in guard t.kind == "tweeter", let f = from(t), f <= top else { return nil }; return (t, f) }
        guard let t = ok.min(by: { a, b in abs((a.0.sens ?? 0) - want - 2) * 90 + a.1 * 0.35 < abs((b.0.sens ?? 0) - want - 2) * 90 + b.1 * 0.35 }) else { return nil }
        return (t.0, (max(1800, min(top, t.1 * 1.15)) / 50).rounded() * 50)
    }
    /// Le migliori proposte per la tua stanza, dalla più adatta. Ogni altoparlante compare una volta sola.
    static func make(_ all: [Driver], _ s: Style, size: Int, _ p: Project, _ sol: Solution?, take: Int = 8) -> [Design] { Deep.run { build(all, s, size: size, p, sol, take: take) } }
    private static func build(_ all: [Driver], _ s: Style, size: Int, _ p: Project, _ sol: Solution?, take: Int) -> [Design] {
        let r = every(all, s, size: size, p, sol)
        // Più grande deve voler dire anche più giù: se la prima scelta non batte la taglia sotto, passa avanti la migliore che ci riesce.
        guard size > 0, let less = make(all, s, size: size - 1, p, sol, take: 1).first, let a = r.first, a.pick.f3 > less.pick.f3 else { return Array(r.prefix(take)) }
        guard let k = r.firstIndex(where: { $0.pick.f3 <= less.pick.f3 }) else { return Array(r.sorted { $0.pick.f3 < $1.pick.f3 }.prefix(take)) }
        var o = r; o.insert(o.remove(at: k), at: 0); return Array(o.prefix(take))
    }
    private static func every(_ all: [Driver], _ s: Style, size: Int, _ p: Project, _ sol: Solution?) -> [Design] {
        var w = wish(s, size: size, p); w.full = true; let gain: (Double) -> Double = s == .sub ? Chooser.roomGain(p, sol) : { _ in 0 }
        var seen = Set<String>()
        return Chooser.pick(all, w, prices: p.prices, gain: gain).compactMap { q -> Design? in
            guard seen.insert(q.driver.name).inserted else { return nil }
            if s == .sub { return Design(pick: q, tweeter: nil, fc: 80, style: s) }
            guard let t = tweeter(all, for: q.driver, count: q.box.count) else { return nil }; return Design(pick: q, tweeter: t.0, fc: t.1, style: s)
        }
    }
    /// Poche proposte che si distinguono davvero, ognuna col suo perché. Le altre fanno quasi la stessa cosa.
    static func distinct(_ r: [Design]) -> [(why: String, design: Design)] {
        guard let a = r.first else { return [] }; var o = [(L("La più adatta"), a)]; func litres(_ d: Design) -> Double { d.pick.box.w * d.pick.box.h * d.pick.box.d / 1000 }
        func add(_ t: String, _ d: Design?) { if let d, !o.contains(where: { $0.1.id == d.id }) { o.append((t, d)) } }
        add(L("Scende di più"), r.min { $0.pick.f3 < $1.pick.f3 }.flatMap { $0.pick.f3 < a.pick.f3 * 0.93 ? $0 : nil })
        add(L("Più piccola"), r.min { litres($0) < litres($1) }.flatMap { litres($0) < litres(a) * 0.88 ? $0 : nil })
        add(L("Suona più forte"), r.max { $0.pick.db < $1.pick.db }.flatMap { $0.pick.db > a.pick.db + 1.5 ? $0 : nil })
        // Il listino non c'è: un altoparlante leggero e di altra marca è l'unica alternativa onesta quando le altre coincidono.
        if o.count < 3 { add(L("Altra marca, quasi uguale"), r.first { d in d.pick.driver.brand != a.pick.driver.brand && !o.contains { $0.1.id == d.id } }) }
        return o
    }
}
extension Project {
    /// Monta un tweeter: il foro e l'altezza sul frontale vengono dalla sua piastra vera.
    mutating func fit(tweeter t: Driver) {
        tweeter = t.name; mainBox.tweeterRim = t.out.flatMap { $0 > 30 ? $0 : nil }; mainBox.tweeterHole = t.hole.flatMap { h in h > 20 && h < (t.out ?? 999) ? h : nil }
        let v = mainBox.litres; mainBox = Build.fit(mainBox, mainWoofer, main: true, litres: v, keep: true)
    }
    /// Non è più la proposta dell'app: l'hai ritoccata, o viene da un progetto pronto.
    func custom(_ s: Style) -> Bool { s == .sub ? madeSub != Made(woofer, box) : madeMain != Made(mainWoofer, mainBox) }
    /// Mai toccata: qui l'app può proporre lei senza coprire il lavoro di nessuno.
    func untouched(_ s: Style) -> Bool {
        let q = Project(); if s == .sub { return madeSub == nil && phaseSub == 0 && stepSub == 0 && box == q.box && woofer == q.woofer && (subs.isEmpty || subModel != nil) && car == nil }
        return madeMain == nil && phaseMain == 0 && stepMain == 0 && mainBox == q.mainBox && mainWoofer == q.mainWoofer && speaker != mainLook && car == nil
    }
    /// ", tweeter Tale": la parola non si ripete quando è già nel nome.
    var tweeterTail: String { tweeter.localizedCaseInsensitiveContains("tweeter") ? ", " + tweeter.prefix(1).lowercased() + tweeter.dropFirst() : L(", tweeter \(tweeter)") }
    mutating func use(_ d: Design) {
        defer { if d.style == .sub { madeSub = Made(woofer, box) } else { madeMain = Made(mainWoofer, mainBox) } }
        guard let w = d.pick.driver.woofer else { return }; var b = d.pick.box; b.wood = .betulla; b.braces = d.style == .torre ? 2 : d.style == .sub ? 2 : 1
        if d.style == .sub { woofer = w; box = b; stepSub = 0 } else { style = d.style; mainWoofer = w; mainBox = b; if let t = d.tweeter { fit(tweeter: t) }; passive = Passive(slope: .lr4, fc: d.fc, ohm: 8); stepMain = 0 }
    }
    /// Cambia quanti woofer ci sono: la cassa cresce o cala in proporzione, così il suono resta quello.
    mutating func count(_ n: Int, sub: Bool) {
        var b = sub ? box : mainBox; let w = sub ? woofer : mainWoofer, old = b.count, v = b.litres * Double(n) / Double(old); guard n != old, n >= 1, n <= 4 else { return }
        b.woofers = n > 1 ? n : nil; b.loss = max(0.5, b.loss * Double(n) / Double(old)); b.port = max(4, b.port * (Double(n) / Double(old)).squareRoot()); b.watt *= Double(n) / Double(old)
        if sub || b.h <= 70 && n == 1 { b = Build.sized(b, litres: v) } else { b.w = 17; b.d = 20; b.h = max(b.h, n > 1 ? 85 : b.h) }
        b = Build.fit(b, w, main: !sub, litres: v); if sub { box = b } else { mainBox = b }
    }
}
