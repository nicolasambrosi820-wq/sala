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
    static func make(_ all: [Driver], _ s: Style, size: Int, _ p: Project, _ sol: Solution?, take: Int = 8) -> [Design] {
        var w = wish(s, size: size, p); w.full = true; let gain: (Double) -> Double = s == .sub ? Chooser.roomGain(p, sol) : { _ in 0 }
        var seen = Set<String>()
        return Chooser.pick(all, w, prices: p.prices, gain: gain).compactMap { q -> Design? in
            guard seen.insert(q.driver.name).inserted else { return nil }
            if s == .sub { return Design(pick: q, tweeter: nil, fc: 80, style: s) }
            guard let t = tweeter(all, for: q.driver, count: q.box.count) else { return nil }; return Design(pick: q, tweeter: t.0, fc: t.1, style: s)
        }.prefix(take).map { $0 }
    }
}
extension Project {
    mutating func use(_ d: Design) {
        guard let w = d.pick.driver.woofer else { return }; var b = d.pick.box; b.wood = .betulla; b.braces = d.style == .torre ? 2 : d.style == .sub ? 2 : 1
        if d.style == .sub { woofer = w; box = b; stepSub = 0 } else { style = d.style; mainWoofer = w; mainBox = b; if let t = d.tweeter { tweeter = t.name }; passive = Passive(slope: .lr4, fc: d.fc, ohm: 8); stepMain = 0 }
    }
    /// Cambia quanti woofer ci sono: la cassa cresce o cala in proporzione, così il suono resta quello.
    mutating func count(_ n: Int, sub: Bool) {
        var b = sub ? box : mainBox; let w = sub ? woofer : mainWoofer, old = b.count, v = b.litres * Double(n) / Double(old); guard n != old, n >= 1, n <= 4 else { return }
        b.woofers = n > 1 ? n : nil; b.loss = max(0.5, b.loss * Double(n) / Double(old)); b.port = max(4, b.port * (Double(n) / Double(old)).squareRoot()); b.watt *= Double(n) / Double(old)
        if sub || b.h <= 70 && n == 1 { b = Build.sized(b, litres: v) } else { b.w = 17; b.d = 20; b.h = max(b.h, n > 1 ? 85 : b.h) }
        b = Build.fit(b, w, main: !sub, litres: v); if sub { box = b } else { mainBox = b }
    }
}
