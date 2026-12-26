import Foundation

// Quello che cambia ogni giorno: il disco di oggi, i ricordi, la sfida, l'ora vera. Tutto calcolato sul telefono, senza rete e senza la tua posizione.

extension Taccuino {
    /// Quando hai messo su ogni disco l'ultima volta, prima di un certo momento.
    private func seen(before t: Date) -> [UUID: Date] { var o: [UUID: Date] = [:]; for s in diary where s.at < t { if let q = o[s.record], q > s.at { continue }; o[s.record] = s.at }; return o }
    private func spins(from a: Date, to b: Date) -> [Spin] { diary.filter { $0.at >= a && $0.at < b } }
    /// Il disco del giorno: uno di quelli che riposano da più tempo. Resta lo stesso fino a mezzanotte, anche se lo ascolti.
    func daily(at t: Date = .now, _ cal: Calendar = .current) -> Record? {
        let start = cal.startOfDay(for: t), day = Int((start.timeIntervalSinceReferenceDate / 86400).rounded()), free = records.filter { ($0.lent ?? "").isEmpty }, old = free.filter { $0.added < start }, last = seen(before: start)
        let l = (old.isEmpty ? free : old).enumerated().sorted { a, b in let x = last[a.element.id] ?? .distantPast, y = last[b.element.id] ?? .distantPast; return x == y ? a.offset < b.offset : x < y }.map(\.element)
        guard !l.isEmpty else { return nil }; let n = max(min(3, l.count), (l.count + 1) / 2); return l[((day % n) + n) % n]
    }
    /// Che cosa ascoltavi in questi giorni un anno fa, o più indietro. Se il diario è giovane, un mese fa.
    func memory(at t: Date = .now, _ cal: Calendar = .current) -> (record: Record, title: String)? {
        func near(_ d: Date?, _ days: Double) -> Record? { guard let d else { return nil }; return diary.filter { abs($0.at.timeIntervalSince(d)) <= days * 86400 }.sorted { abs($0.at.timeIntervalSince(d)) < abs($1.at.timeIntervalSince(d)) }.lazy.compactMap { s in records.first { $0.id == s.record } }.first }
        for y in 1...20 { if let r = near(cal.date(byAdding: .year, value: -y, to: t), 3.5) { return (r, y == 1 ? L("Un anno fa ascoltavi") : L("\(y) anni fa ascoltavi")) } }
        return near(cal.date(byAdding: .month, value: -1, to: t), 1.5).map { ($0, L("Un mese fa ascoltavi")) }
    }
    /// La sfida della settimana: cambia ogni settimana, tra quelle che con i tuoi dischi si possono fare.
    func weekly(at t: Date = .now, _ cal: Calendar = .current) -> Goal? {
        guard !records.isEmpty, let w = cal.dateInterval(of: .weekOfYear, for: t) else { return nil }
        let now = spins(from: w.start, to: w.end), ids = Set(now.map(\.record)), n = Int((w.start.timeIntervalSinceReferenceDate / 604800).rounded()), old = records.filter { $0.added < w.start }, last = seen(before: w.start)
        func count(_ r: Record) -> Int { now.reduce(0) { $0 + ($1.record == r.id ? 1 : 0) } }
        var o = [Goal(id: "giorni", title: L("Metti su un disco in 3 giorni diversi"), icon: "calendar", have: Set(now.map { cal.startOfDay(for: $0.at) }).count, want: 3)]
        let new = old.filter { $0.plays - count($0) <= 0 }; if new.count >= 3 { o.append(Goal(id: "mai", title: L("Ascolta 3 dischi mai messi su"), icon: "sparkles", have: new.filter { ids.contains($0.id) }.count, want: 3)) }
        let tired = old.filter { r in last[r.id].map { w.start.timeIntervalSince($0) > 60 * 86400 } ?? false }; if tired.count >= 2 { o.append(Goal(id: "riposati", title: L("Riprendi 2 dischi fermi da due mesi"), icon: "clock.arrow.circlepath", have: tired.filter { ids.contains($0.id) }.count, want: 2)) }
        if Set(old.map(\.artist).filter { !$0.isEmpty }).count >= 3 { o.append(Goal(id: "artisti", title: L("Ascolta 3 artisti diversi"), icon: "person.3", have: Set(records.filter { ids.contains($0.id) }.map(\.artist).filter { !$0.isEmpty }).count, want: 3)) }
        let kinds = Set(old.map(\.kind)).count; if kinds >= 2 { o.append(Goal(id: "formati", title: kinds == 3 ? L("Un vinile, un CD e una cassetta") : L("Un ascolto per ogni formato che hai"), icon: "square.on.square", have: Set(records.filter { ids.contains($0.id) }.map(\.kind)).count, want: kinds)) }
        return o[((n % o.count) + o.count) % o.count]
    }
    /// Da 0 a 3: quanto è cresciuta la piantina. Contano i giorni in cui hai ascoltato nelle ultime tre settimane.
    func sprout(at t: Date = .now, _ cal: Calendar = .current) -> Int { let n = Set(spins(from: t.addingTimeInterval(-21 * 86400), to: t.addingTimeInterval(1)).map { cal.startOfDay(for: $0.at) }).count; return n == 0 ? 0 : n < 3 ? 1 : n < 6 ? 2 : 3 }

    /// Un mese in poche righe.
    struct Recap: Equatable { var month: Date, plays: Int, hours: Double, days: Int, added: Int, top: Record?, times: Int, artist: String? }
    /// Nei primi giorni del mese racconta quello appena finito.
    func recap(at t: Date = .now, _ cal: Calendar = .current) -> Recap? {
        func of(_ d: Date) -> Recap? {
            guard let m = cal.dateInterval(of: .month, for: d) else { return nil }; let l = spins(from: m.start, to: m.end); guard !l.isEmpty else { return nil }
            var n: [UUID: Int] = [:], who: [String: Int] = [:], h = 0.0; for s in l { guard let r = records.first(where: { $0.id == s.record }) else { continue }; n[r.id, default: 0] += 1; h += r.minutes / 60; if !r.artist.isEmpty { who[r.artist, default: 0] += 1 } }
            var top: Record?; for r in records where (n[r.id] ?? 0) > (top.map { n[$0.id] ?? 0 } ?? 0) { top = r }
            return Recap(month: m.start, plays: l.count, hours: h, days: Set(l.map { cal.startOfDay(for: $0.at) }).count, added: records.filter { $0.added >= m.start && $0.added < m.end }.count, top: top, times: top.flatMap { n[$0.id] } ?? 0, artist: who.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.first?.key)
        }
        if cal.component(.day, from: t) <= 7, let p = cal.date(byAdding: .month, value: -1, to: t), let r = of(p) { return r }; return of(t)
    }
    /// Indovina il disco: un pezzetto di copertina e quattro nomi.
    struct Quiz: Equatable { var answer: Record, options: [Record], x: Double, y: Double }
    func quiz(_ seed: UInt64) -> Quiz? {
        var s = seed &* 0x9E3779B97F4A7C15 &+ 0x1234567; func roll(_ n: Int) -> Int { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Int(s % UInt64(max(1, n))) }
        let c = records.filter { $0.cover != nil && !$0.title.isEmpty }; guard !c.isEmpty else { return nil }; let a = c[roll(c.count)]; var names: Set<String> = [a.name], rest = records.filter { !$0.title.isEmpty && $0.id != a.id }, o = [a]
        while o.count < 4, !rest.isEmpty { let r = rest.remove(at: roll(rest.count)); if names.insert(r.name).inserted { o.append(r) } }
        guard o.count == 4 else { return nil }; o.swapAt(0, roll(4)); return Quiz(answer: a, options: o, x: 0.2 + 0.6 * Double(roll(1000)) / 1000, y: 0.35 + 0.5 * Double(roll(1000)) / 1000)
    }
}

/// Alba e tramonto dal fuso orario e dal giorno dell'anno. Senza posizione l'errore può arrivare a una mezz'ora, abbastanza per la luce di una stanza.
enum Sun {
    private static let south = ["Australia/", "Antarctica/", "America/Argentina", "America/Buenos", "America/Sao_Paulo", "America/Santiago", "America/Montevideo", "Africa/Johannesburg", "Africa/Harare", "Pacific/Auckland"]
    static func hours(_ t: Date, _ z: TimeZone) -> (rise: Double, set: Double) {
        var c = Calendar(identifier: .gregorian); c.timeZone = z; let day = Double(c.ordinality(of: .day, in: .year, for: t) ?? 1), lat = (south.contains { z.identifier.hasPrefix($0) } ? -34.0 : 43.0) * .pi / 180, tilt = 23.44 * .pi / 180 * sin(2 * .pi * (284 + day) / 365)
        let q = (sin(-0.833 * .pi / 180) - sin(lat) * sin(tilt)) / (cos(lat) * cos(tilt)), half = acos(max(-1, min(1, q))) * 12 / .pi, noon = 12 + z.daylightSavingTimeOffset(for: t) / 3600; return (noon - half, noon + half)
    }
    static func sky(_ t: Date = .now, _ z: TimeZone = .current) -> Mood.Sky {
        var c = Calendar(identifier: .gregorian); c.timeZone = z; let k = c.dateComponents([.hour, .minute], from: t), h = Double(k.hour ?? 12) + Double(k.minute ?? 0) / 60, s = hours(t, z)
        if h > s.rise + 0.7 && h < s.set - 1 { return .giorno }; return h > s.rise - 0.4 && h < s.set + 0.4 ? .tramonto : .sera
    }
}
/// Cosa si vede fuori dalla finestra. Lo scegli tu: non è il meteo vero.
enum Outside: String, Codable, CaseIterable, Identifiable { case sereno, pioggia, neve, foglie; var id: String { rawValue }
    var name: String { switch self { case .sereno: L("Sereno"); case .pioggia: L("Pioggia"); case .neve: L("Neve"); case .foglie: L("Autunno") } }
    var icon: String { switch self { case .sereno: "sun.max"; case .pioggia: "cloud.rain"; case .neve: "snowflake"; case .foglie: "leaf" } }
}

// MARK: Il cavo giusto
/// Il cavo delle casse: la sezione più piccola che perde meno del 5% dell'impedenza, regola comune per non cambiare il suono. Rame a 20 gradi.
struct Lead: Equatable {
    static let sizes = [1.5, 2.5, 4, 6, 10]
    var metres: Double, ohm: Double, mm: Double
    static func drop(_ metres: Double, _ mm: Double) -> Double { 2 * metres * 0.0175 / mm }
    init(_ metres: Double, _ ohm: Double) { self.metres = metres; self.ohm = ohm; mm = Lead.sizes.first { Lead.drop(metres, $0) <= ohm * 0.05 + 1e-9 } ?? 10 }
    var loss: Double { 20 * log10(1 + Lead.drop(metres, mm) / ohm) }
    var enough: Bool { Lead.drop(metres, mm) <= ohm * 0.05 + 1e-9 }
}
extension Project {
    /// Il cavo da comprare, lungo uguale per le due casse. Niente per le casse attive: l'ampli l'hanno dentro.
    var lead: Lead? { guard !speaker.active, let a = cable(0), let b = cable(1) else { return nil }; return Lead(max(a, b), amp.ohm) }
}

// MARK: Pannelli fai da te
/// Quanto materiale serve per costruirsi un pannello.
struct PadRecipe: Identifiable, Equatable {
    var id: UUID, name: String, measure: String
    /// Assi di legno: lunghezze in metri e larghezza in centimetri. Lastre di lana 60 per 120 per 5 cm. Stoffa in metri quadri.
    var planks: [Double] = [], plank = 0.0, slabs = 0.0, cloth = 0.0, slats = 0, slat = 0.0, screws = 0
    var wood: Double { planks.reduce(0, +) }
}
extension AcousticPanel {
    /// Niente per quelli difficili da fare in casa.
    var recipe: PadRecipe? {
        let q = size; var r = PadRecipe(id: id, name: name, measure: measure); func slabs(_ v: Double) -> Double { v / (0.6 * 1.2 * 0.05) }
        switch kind {
        case .sottile, .spesso, .profondo:
            r.planks = [q.h, q.h, max(0, q.w - 0.04), max(0, q.w - 0.04)]; if q.h > 1.3 { r.planks.append(max(0, q.w - 0.04)) }; r.plank = q.d * 100 + 2; r.slabs = slabs(q.w * q.h * q.d); r.cloth = (q.w + 2 * q.d + 0.16) * (q.h + 2 * q.d + 0.16); r.screws = 8 + (q.h > 1.3 ? 2 : 0); return r
        case .trappola: r.planks = [q.h, q.h, q.w - 0.04, q.w - 0.04, q.w - 0.04].map { max(0, $0) }; r.plank = 5; r.slabs = slabs(q.w * q.d * 0.5 * q.h); r.cloth = (q.w + 0.2) * (q.h + 0.2); r.screws = 10; return r
        case .doghe: r.slats = max(1, Int(q.w / 0.04)); r.slat = q.h; r.cloth = q.w * q.h; r.screws = r.slats * 3; return r
        case .tubo, .diffusore, .accordato: return nil
        }
    }
}
extension Room {
    var recipes: [PadRecipe] { panels.compactMap(\.recipe) + clouds.map { c in var r = AcousticPanel(kind: .sottile, wall: 0).recipe!; r.id = c.id; r.name = L("Pannello a soffitto"); return r } }
    /// L'eco senza nessun pannello, per dire quanto servono.
    var bare: Room { var r = self; r.panels = []; r.clouds = []; return r }
}
