import Foundation

/// Formati di ascolto, dallo stereo ad Atmos.
enum Format: String, Codable, CaseIterable, Identifiable {
    case mono = "1.0", m11 = "1.1"
    case stereo = "2.0", s21 = "2.1", s31 = "3.1", s51 = "5.1", s71 = "7.1", s512 = "5.1.2", s514 = "5.1.4", s714 = "7.1.4", s724 = "7.2.4"
    var id: String { rawValue }
    var parts: [Int] { rawValue.split(separator: ".").compactMap { Int($0) } }
    var subs: Int { parts[1] }
    var tops: Int { parts.count > 2 ? parts[2] : 0 }
    var info: String { switch self { case .mono: L("Una cassa sola o una soundbar"); case .m11: L("Una cassa sola con un sub"); case .stereo: L("Musica, due casse"); case .s21: L("Musica con un sub"); case .s31: L("Film con voce centrale"); case .s51: L("Il classico per i film"); case .s71: L("Film con casse anche dietro"); case .s512: L("Atmos con due casse in alto"); case .s514: L("Atmos con quattro in alto"); case .s714: L("Atmos completo"); case .s724: L("Atmos completo, due sub") } }
    var atmos: Bool { tops > 0 }
    /// Casse oltre a sinistra e destra.
    var channels: [Channel] {
        var c: [Channel] = []; let n = parts[0]; if n >= 3 { c.append(.c) }; if n == 5 { c += [.sl, .sr] }; if n == 7 { c += [.sl, .sr, .bl, .br] }
        if tops == 2 { c += [.tml, .tmr] }; if tops == 4 { c += [.tfl, .tfr, .trl, .trr] }; return c
    }
}
enum Channel: String, Codable, CaseIterable {
    case c, sl, sr, bl, br, tml, tmr, tfl, tfr, trl, trr
    var name: String { switch self { case .c: L("Centrale"); case .sl: L("Laterale sinistra"); case .sr: L("Laterale destra"); case .bl: L("Dietro a sinistra"); case .br: L("Dietro a destra"); case .tml: L("Alto a sinistra"); case .tmr: L("Alto a destra"); case .tfl: L("Alto davanti a sinistra"); case .tfr: L("Alto davanti a destra"); case .trl: L("Alto dietro a sinistra"); case .trr: L("Alto dietro a destra") } }
    var top: Bool { rawValue.hasPrefix("t") }
    var left: Bool { rawValue.hasSuffix("l") }
}
struct Extra: Codable, Equatable, Identifiable { var ch: Channel; var x: Double; var y: Double; var z: Double; var id: String { ch.rawValue } }
struct Surround: Codable, Equatable {
    enum Mount: String, Codable, CaseIterable, Identifiable { case piedistallo, parete; var id: String { rawValue }; var name: String { Ld(rawValue.capitalized) } }
    /// Dirette puntano a te, bipolari sparano di lato e riempiono di più.
    var bipole = false; var mount = Mount.piedistallo; var raise = 0.25; var model: SpeakerModel?; var centre: SpeakerModel?
}
struct Amp: Codable, Equatable { var channels = 2; var watt = 80.0; var ohm = 8.0; var model: AmpModel?
    /// Il mobile scelto da te, "terra", oppure niente: decide l'app.
    var place: String?
    /// Uno per cassa. Vuoto: uno solo per tutte e due.
    var twin: Bool? }

extension Project {
    /// Avanti: da te verso il centro delle casse.
    var front: (x: Double, y: Double) { guard speakers.count > 1 else { guard let s = speakers.first else { return (0, -1) }; let x = s.x - ear.x, y = s.y - ear.y, l = hypot(x, y); return l < 0.05 ? (0, -1) : (x / l, y / l) }; let mx = (speakers[0].x + speakers[1].x) / 2 - ear.x, my = (speakers[0].y + speakers[1].y) / 2 - ear.y, l = hypot(mx, my); return l < 0.05 ? (0, -1) : (mx / l, my / l) }
    /// Angolo in pianta, 0 davanti, positivo a destra di chi ascolta.
    func angle(_ p: Pt) -> Double { let f = front, dx = p.x - ear.x, dy = p.y - ear.y; return atan2(-f.y * dx + f.x * dy, f.x * dx + f.y * dy) * 180 / .pi }
    /// Alzata per le casse in alto: 0 davanti, 90 sopra la testa, 180 dietro.
    func lift(_ e: Extra) -> Double { let f = front, a = (e.x - ear.x) * f.x + (e.y - ear.y) * f.y; return atan2(e.z - earZ, a) * 180 / .pi }
    /// Intervallo consigliato da Dolby e valore di partenza, in gradi.
    func target(_ c: Channel) -> (lo: Double, best: Double, hi: Double) {
        switch c { case .c: (0, 0, 5); case .sl, .sr: format.parts[0] == 7 || surround.bipole ? (90, 100, 110) : (110, 115, 120); case .bl, .br: (135, 142, 150); case .tml, .tmr: (65, 80, 100); case .tfl, .tfr: (30, 45, 55); case .trl, .trr: (125, 135, 150) }
    }
    func measured(_ e: Extra) -> Double { e.ch.top ? lift(e) : abs(angle(Pt(x: e.x, y: e.y))) }
    func good(_ e: Extra) -> Bool { let t = target(e.ch), v = measured(e); return v >= t.lo - 2 && v <= t.hi + 2 }
    /// Dal punto d'ascolto fino al muro, in quella direzione.
    private func ray(_ deg: Double, max m: Double, gap: Double = 0.13) -> Pt { let f = front, a = deg * .pi / 180, dx = f.x * cos(a) - f.y * sin(a), dy = f.y * cos(a) + f.x * sin(a); var r = 0.05; while r < m, fits(ear.x + dx * (r + 0.05), ear.y + dy * (r + 0.05), gap, gap) { r += 0.05 }; return Pt(x: ear.x + dx * r, y: ear.y + dy * r) }
    /// La centrale va sul mobile basso davanti a te, se c'è.
    private func center(_ L: Double) -> Pt {
        let f = front, free = ray(0, max: L * 0.97)
        /// Il mobile più lontano davanti a te: quello della TV, non il tavolino.
        for m in room.furniture.filter({ $0.kind.flat && $0.h < 1.1 }).sorted(by: { ($0.x - ear.x) * f.x + ($0.y - ear.y) * f.y > ($1.x - ear.x) * f.x + ($1.y - ear.y) * f.y }) { let (a, b) = half(.furniture(m.id)), t = (m.x - ear.x) * f.x + (m.y - ear.y) * f.y; guard t > 0.6 else { continue }; let q = Pt(x: ear.x + f.x * t, y: ear.y + f.y * t); if abs(q.x - m.x) < a - 0.1, abs(q.y - m.y) < b + 0.05 { return Pt(x: abs(f.x) > abs(f.y) ? m.x : q.x, y: abs(f.x) > abs(f.y) ? q.y : m.y) } }
        return free
    }
    /// Da due casse a una sola e indietro. Quella sola va sul mobile davanti a te, se c'è.
    mutating func line(_ n: Int) {
        guard speakers.count != n, let a = speakers.first, car == nil else { return }; let f = front, d = max(1, hypot(a.x - ear.x, a.y - ear.y)); flush = nil; tuned = nil; rests = rests.filter { !$0.key.hasPrefix("cassa") }
        if n == 1 {
            let c = speaker.form == "b" ? center(20) : center(d); speakers = [c]
            let on = room.furniture.filter { m in let (w, k) = half(.furniture(m.id)); return m.kind.flat && m.z + m.h < 1.1 && abs(m.x - c.x) < w && abs(m.y - c.y) < k }.max { $0.z + $0.h < $1.z + $1.h }
            if let on, let r = bestSeat(.speaker(0), on: on) { seat(.speaker(0), r) }
        } else { let k = d * 0.5; speakers = [Pt(x: a.x + f.y * k, y: a.y - f.x * k), Pt(x: a.x - f.y * k, y: a.y + f.x * k)]; if angle(speakers[0]) > angle(speakers[1]) { speakers.swapAt(0, 1) } }
    }
    /// Quante casse hai davvero, senza toccare il sub.
    mutating func single(_ on: Bool) { format = on ? .mono : .stereo; extras = []; line(on ? 1 : 2); tidy() }
    /// Monta queste casse. La soundbar è un pezzo solo; tolta quella, tornano due.
    mutating func fit(_ m: SpeakerModel) { let bar = speaker.form == "b"; speaker = m; speakerZ = m.form == "f" ? 0 : max(0.5, speakerZ); if m.form == "b" { single(true) } else if bar { single(false) } else { tidy() } }
    mutating func apply(_ f: Format) {
        if f.parts[0] > 1, speaker.form == "b" { speaker = Catalog.first }; format = f; line(f.parts[0] == 1 ? 1 : 2); while subs.count > f.subs { subs.removeLast() }
        while subs.count < f.subs { let b = room.bounds; subs.append(subs.isEmpty ? Sub(x: b.x1, y: b.y0) : Sub(x: b.x0, y: b.y1)) }
        rests = rests.filter { !$0.key.hasPrefix("altra-") }; extras = []; arrange()
    }
    /// Formato vero, contando i sub che ci sono adesso.
    /// Due casse e un sub sono un 2.1, anche se il sub l'hai aggiunto dopo.
    var shownFormat: Format { format == .stereo && !subs.isEmpty ? .s21 : format == .mono && !subs.isEmpty ? .m11 : format }
    /// I canali in uso: la centrale fantasma non conta.
    var channels: [Channel] { format.channels.filter { $0 != .c || !phantom } }
    var formatName: String { "\(format.parts[0] - (phantom && format.parts[0] > 2 ? 1 : 0)).\(subs.count)" + (format.tops > 0 ? ".\(format.tops)" : "") }
    /// In alto segue il soffitto, la centrale si appoggia al mobile che trova sotto.
    /// Ingombro del centrale in metri.
    var centreSize: (w: Double, h: Double, d: Double) { let m = surround.centre; return ((m?.w ?? 460) / 1000, (m?.h ?? 170) / 1000, (m?.d ?? 240) / 1000) }
    func extraZ(_ e: Extra) -> Double {
        if e.ch.top { return room.height(e.x, e.y) }
        if support(.extra(e.id)) != nil { return base(.extra(e.id)) + body(.extra(e.id)).h / 2 }
        if e.ch == .c { let t = room.furniture.filter { f in let (a, b) = half(.furniture(f.id)); return f.kind != .tappeto && f.kind.flat && f.h < 1.1 && abs(f.x - e.x) < a + 0.05 && abs(f.y - e.y) < b + 0.05 }.map { $0.z + $0.h }.max(); return t.map { $0 + centreSize.h / 2 + 0.005 } ?? 0.6 }
        return max(0.3, min(earZ + surround.raise, room.height(e.x, e.y) - 0.2))
    }
    /// Ogni cassa al suo angolo, il più lontano possibile ma dentro la stanza.
    mutating func arrange() {
        let f = front, L = speakers.isEmpty ? 2 : speakers.map { hypot($0.x - ear.x, $0.y - ear.y) }.reduce(0, +) / Double(speakers.count), wide = speakers.count > 1 ? hypot(speakers[0].x - speakers[1].x, speakers[0].y - speakers[1].y) / 2 : 1
        extras = channels.map { c in
            let t = target(c)
            if c.top { // in linea con le casse davanti, alla giusta alzata
                let h = max(0.3, room.height(ear.x, ear.y) - earZ), a = h / tan(t.best * .pi / 180); var k = 1.0, p = ear
                while k > 0.05 { p = Pt(x: ear.x + f.x * a * k - f.y * wide * (c.left ? -1 : 1) * min(1, k + 0.2), y: ear.y + f.y * a * k + f.x * wide * (c.left ? -1 : 1) * min(1, k + 0.2)); if fits(p.x, p.y, 0.13, 0.13) { break }; k -= 0.05 }
                return Extra(ch: c, x: p.x, y: p.y, z: room.height(p.x, p.y))
            }
            if rests["altra-\(c.rawValue)"] != nil, let old = extras.first(where: { $0.ch == c }), support(.extra(old.id)) != nil { return old } // l'hai messa tu su un mobile
            let p = c == .c ? center(L) : ray(c.left ? -t.best : t.best, max: 6); var e = Extra(ch: c, x: p.x, y: p.y, z: 0); e.z = extraZ(e); return e
        }
        // A sinistra di chi ascolta ci va la prima cassa.
        if speakers.count > 1, angle(speakers[0]) > angle(speakers[1]) { speakers.swapAt(0, 1) }
        amp.channels = max(amp.channels, 2)
    }
    var channelsNeeded: Int { min(2, max(1, speakers.count)) + channels.count }
    /// Livello dove ascolti con tutta la potenza su una cassa: sensibilità, watt, distanza e 3 dB di stanza.
    func level(_ d: Double) -> Double { sens + 10 * log10(max(0.1, amp.watt)) - 20 * log10(max(0.5, d)) + 3 }
    var farthest: Double { (speakers + extras.map { Pt(x: $0.x, y: $0.y) }).map { hypot($0.x - ear.x, $0.y - ear.y) }.max() ?? 2 }
}
