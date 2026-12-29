import Foundation

/// Circuito elettrico, meccanico e acustico di altoparlante e cassa. Vale per tutti i tipi.
enum Enclosure {
    static let rho = 1.18, c = 343.0
    struct Point { var p: Cx; var mm: Double; var ohm: Double; var air: Double }
    static func add(_ a: Cx, _ b: Cx) -> Cx { a + b }
    static func par(_ a: Cx, _ b: Cx) -> Cx { a * b / (a + b) }
    /// Pressione a 1 m su pavimento, corsa di picco, impedenza e velocità dell'aria nel tubo.
    static func at(_ one: Woofer, _ b: Box, _ f: Double, volts e: Double) -> Point {
        let d = one.times(b.count), w = 2 * Double.pi * f, ws = 2 * Double.pi * d.fs, sd = d.sd / 1e4, cms = d.vas / 1000 / (rho * c * c * sd * sd), mms = 1 / (ws * ws * cms), bl2 = ws * mms * d.re / d.qes, qms = d.qes > d.qts ? d.qts * d.qes / (d.qes - d.qts) : 20, rms = ws * mms / qms
        func air(_ litres: Double) -> Cx { Cx(0, -rho * c * c / (w * max(0.1, litres) / 1000)) }
        // Tubo: massa d'aria che accorda il volume, con le sue perdite.
        func tube(_ litres: Double) -> Cx { let wb = 2 * Double.pi * b.fb, m = rho * c * c / (wb * wb * litres / 1000); return Cx(0, w * m) }
        func leak(_ litres: Double) -> Cx { Cx(7 * rho * c * c / (2 * Double.pi * b.fb * litres / 1000)) }
        let area = b.kind == .chiusa || b.kind == .tromba ? 0 : b.mouthArea / 10000
        var load = Cx(0), out = Cx(1), port = Cx(0)   // out: portata utile per unità di portata del cono
        switch b.kind {
        case .chiusa: load = air(b.litres)
        case .reflex:
            let v = b.litres, inside = par(air(v), leak(v)), t = tube(v); load = par(inside, t)
            port = load / t; out = Cx(1) + port * -1
        case .passabanda:
            let v1 = b.litres * b.rear, v2 = b.litres * (1 - b.rear), t = tube(v2), front = par(par(air(v2), leak(v2)), t); load = air(v1) + front; port = front / t; out = port
        case .tromba:
            let r = horn(b, f); load = air(b.litres) + r.z; out = r.flow
        case .labirinto:
            let r = duct(b, f); load = r.z; port = r.flow; out = Cx(1) + port * -1
        }
        let zm = Cx(rms, w * mms - 1 / (w * cms)) + load * (sd * sd), zt = zm + Cx(bl2 / d.re), u = Cx(bl2.squareRoot() * e / d.re) / zt, q = u * sd * out
        return Point(p: Cx(0, w * rho / (2 * .pi)) * q, mm: u.abs / w * 1000 * 2.0.squareRoot(), ohm: (Cx(d.re) + Cx(bl2) / zm).abs, air: area > 0 ? (u * sd * port).abs / area * 2.0.squareRoot() : 0)
    }
    /// Condotto a sezione costante chiuso dietro il cono e aperto in fondo. La fibra sulle pareti toglie energia, di più alle note alte: qui è la parte immaginaria del numero d'onda.
    static func duct(_ b: Box, _ f: Double, loss: Double = 0.1) -> (z: Cx, flow: Cx) {
        let m = b.maze, s: Double = m.area / 1e4, k: Double = 2 * Double.pi * f / c, a: Double = (s / Double.pi).squareRoot(), z0: Double = rho * c / s, ka: Double = k * a, k2: Double = ka * ka, rr: Double = k2 / 2 / (1 + k2 / 2), xx: Double = 0.85 * ka / (1 + 0.6 * k2)
        let x: Double = k * m.long, y: Double = x * loss * max(1, f / m.note).squareRoot(), co = Cx(cos(x) * cosh(y), sin(x) * sinh(y)), si = Cx(sin(x) * cosh(y), -cos(x) * sinh(y)), p = Cx(z0 * rr, z0 * xx), j = Cx(0, 1)
        let js: Cx = j * si, one: Cx = p * co, two: Cx = js * z0, pin: Cx = one + two, three: Cx = js * p, qin: Cx = three * (1 / z0) + co; return (pin / qin, Cx(1) / qin)
    }
    /// Tromba esponenziale a fette coniche, caricata dalla bocca su pavimento.
    static func horn(_ b: Box, _ f: Double) -> (z: Cx, flow: Cx) {
        let n = 40, k = 2 * Double.pi * f / c, L = b.horn, dx = L / Double(n), s0 = b.throat / 1e4, s1 = Build.mouth(b) / 1e4, m = log(s1 / s0) / L, a = (s1 / .pi).squareRoot(), z0 = rho * c / s1, ka = k * a
        // Pistone su piano: approssimazione con il giusto comportamento in basso e in alto.
        let rr = ka * ka / 2 / (1 + ka * ka / 2), xx = 0.85 * ka / (1 + 0.6 * ka * ka)
        var p = Cx(z0 * rr, z0 * xx), q = Cx(1)
        for i in stride(from: n - 1, through: 0, by: -1) {
            let s = s0 * exp(m * (Double(i) + 0.5) * dx), z = rho * c / s, co = cos(k * dx), si = sin(k * dx), p2 = p * co + Cx(0, z * si) * q, q2 = Cx(0, si / z) * p + q * co; p = p2; q = q2
        }
        return (p / q, Cx(1) / q)
    }
    /// Risposta riferita al livello medio dell'altoparlante, come per le casse normali.
    static func shape(_ d: Woofer, _ b: Box, _ f: Double) -> Cx { let r = at(d, b, f, volts: 1).p; return r / Cx(reference(d.times(b.count))) }
    static func reference(_ d: Woofer) -> Double {
        let ws = 2 * Double.pi * d.fs, sd = d.sd / 1e4, cms = d.vas / 1000 / (rho * c * c * sd * sd), mms = 1 / (ws * ws * cms), bl = (ws * mms * d.re / d.qes).squareRoot(); return rho * sd * bl / (2 * .pi * d.re * mms)
    }
    static func spl(_ p: Cx) -> Double { 20 * log10(max(1e-9, p.abs) / 2e-5) }
    /// Livello massimo: si ferma alla corsa, alla potenza o all'aria nel tubo.
    static func maxSPL(_ one: Woofer, _ b: Box, _ f: Double, watt: Double? = nil) -> (db: Double, limit: String) {
        let r = at(one, b, f, volts: 1), d = one.times(b.count), vp = ((watt ?? d.pe) * d.re).squareRoot(), vx = d.xmax / max(1e-9, r.mm), va = r.air > 0 ? 20 / r.air : .infinity, v = min(vp, vx, va)
        return (spl(r.p) + 20 * log10(v), v == vx ? "corsa" : v == va ? "tubo" : "potenza")
    }
}

/// Pezzi, fogli e materiali.
enum Build {
    struct Piece: Identifiable, Hashable { var name: String; var w: Double; var h: Double; var n: Int; var id: String { name } }
    static func pieces(_ b: Box) -> [Piece] {
        let iw = b.w - 2 * b.t, id = b.d - 2 * b.t, ih = b.h - 2 * b.t
        var p = [Piece(name: L("Fronte"), w: b.w, h: b.h, n: 1), Piece(name: L("Retro"), w: b.w, h: b.h, n: 1), Piece(name: L("Fianchi"), w: id, h: b.h, n: 2), Piece(name: L("Sopra e sotto"), w: iw, h: id, n: 2)]
        if b.kind == .passabanda { p.append(Piece(name: L("Divisorio con altoparlante"), w: iw, h: ih, n: 1)) }
        if b.kind == .labirinto { p.append(Piece(name: L("Setti del labirinto"), w: iw, h: max(1, ih - b.maze.deep), n: b.channels - 1)) }
        if b.slotted, b.kind == .reflex || b.kind == .passabanda { let l = max(3, min(max(5, Audio.portLength(b)), id - b.slot - 1)); p.append(Piece(name: L("Condotto a feritoia"), w: iw, h: (l * 2).rounded() / 2, n: 1)) }
        if b.ribs > 0 { p.append(Piece(name: L("Rinforzi a cornice"), w: iw + (b.joint == .fresata ? 1.2 : 0), h: b.kind == .passabanda ? id / 2 : id, n: b.ribs)) }
        return p
    }
    struct Spot: Hashable { var piece: String; var x: Double; var y: Double; var w: Double; var h: Double }
    /// Taglio a ghigliottina: ogni pezzo nello spazio libero dove avanza meno, larghi prima.
    static func layout(_ ps: [Piece], copies: Int, sheet: (Double, Double) = (250, 125), kerf: Double = 0.4) -> (sheets: [[Spot]], tooBig: [String]) {
        var list: [(String, Double, Double)] = [], big: [String] = []
        for p in ps { for _ in 0..<(p.n * copies) { if min(p.w, p.h) > min(sheet.0, sheet.1) || max(p.w, p.h) > max(sheet.0, sheet.1) { if !big.contains(p.name) { big.append(p.name) } } else { list.append((p.name, max(p.w, p.h), min(p.w, p.h))) } } }
        list.sort { $0.1 * $0.2 > $1.1 * $1.2 }
        var sheets: [[Spot]] = [], free: [[(x: Double, y: Double, w: Double, h: Double)]] = []
        for q in list {
            var best: (s: Int, f: Int, w: Double, h: Double, left: Double)?
            for s in free.indices { for (i, r) in free[s].enumerated() { for (w, h) in [(q.1, q.2), (q.2, q.1)] where w <= r.w && h <= r.h { let left = min(r.w - w, r.h - h); if left < best?.left ?? .infinity { best = (s, i, w, h, left) } } } }
            if best == nil { sheets.append([]); free.append([(0, 0, sheet.0, sheet.1)]); let f = q.1 <= sheet.0 && q.2 <= sheet.1; best = (sheets.count - 1, 0, f ? q.1 : q.2, f ? q.2 : q.1, 0) }
            let b = best!, r = free[b.s].remove(at: b.f); sheets[b.s].append(Spot(piece: q.0, x: r.x, y: r.y, w: b.w, h: b.h))
            let rw = r.w - b.w - kerf, rh = r.h - b.h - kerf
            if rw > rh { if rw > 3 { free[b.s].append((r.x + b.w + kerf, r.y, rw, r.h)) }; if rh > 3 { free[b.s].append((r.x, r.y + b.h + kerf, b.w, rh)) } }
            else { if rh > 3 { free[b.s].append((r.x, r.y + b.h + kerf, r.w, rh)) }; if rw > 3 { free[b.s].append((r.x + b.w + kerf, r.y, rw, b.h)) } }
        }
        return (sheets, big)
    }
    static func weight(_ b: Box) -> Double { pieces(b).reduce(0) { $0 + $1.w * $1.h * Double($1.n) * b.t * ($1.name.hasPrefix(L("Rinforzi")) ? 0.45 : 1) } / 1e6 * b.wood.density }
    /// Ferramenta e materiali di contorno per una cassa.
    static func extras(_ b: Box) -> [(String, String)] {
        let seam: Double = 4 * (b.w + b.h + b.d), screws = Int((seam / 15).rounded(.up)), wool: Double = b.litres * (b.kind == .chiusa ? 0.5 : 0.2), long = Int(b.t * 5) * 5, glue = max(100, Int(seam * 0.35 / 50) * 50)
        var r: [(String, String)] = [(L("Viti 4 × \(long) mm"), "\(screws)"), (L("Colla vinilica"), "\(glue) g"), (L("Fibra fonoassorbente"), L("\(Int(wool.rounded())) litri")), (L("Guarnizione altoparlante"), "\(b.count)"), (b.back.name, "1"), (L("Dadi a griffa e viti per i coni"), "\(8 * b.count)"), (L("Cavo da 2,5 mm²"), "\(num2(max(0.5, (b.d + b.h) / 100))) m"), (L("Piedini in gomma"), "4")]
        if b.kind == .reflex || b.kind == .passabanda, !b.slotted { r.append((L("Tubo reflex svasato da \(Int(b.port.rounded())) cm"), "\(b.ports)")); if portPlan(b).elbow { r.append((L("Gomito a 90 gradi"), "\(b.ports)")) } }
        return r
    }
    /// Sezione della tromba a passi regolari.
    /// La bocca non può essere più stretta della gola.
    static func mouth(_ b: Box) -> Double { max(b.mouth, b.throat * 1.1) }
    static func profile(_ b: Box, steps: Int = 8) -> [(Double, Double)] { (0...steps).map { let x = Double($0) / Double(steps); return (x * b.horn, b.throat * pow(mouth(b) / b.throat, x)) } }
    static func hornLitres(_ b: Box) -> Double { let m = log(mouth(b) / b.throat) / b.horn; return (mouth(b) - b.throat) / 1e4 / max(0.001, m) * 1000 }
    /// Frequenza più bassa che la tromba guida bene: sotto taglia il profilo o la lunghezza.
    static func hornLimit(_ b: Box) -> Double { max(343 * log(mouth(b) / b.throat) / b.horn / (4 * .pi), 343 / (4 * (b.horn + 0.6 * (mouth(b) / 1e4 / .pi).squareRoot()))) }
    /// Punto di partenza giusto per l'altoparlante, con le formule classiche.
    static func auto(_ b: Box, _ w: Woofer, main: Bool = false) -> Box {
        if b.kind == .labirinto { return labyrinth(b, w, main: main, note: max(18, min(main ? 60 : 45, w.fs))) }
        var q = b; let vas = w.vas * Double(b.count), shut: Double = w.qts < 0.62 ? vas / (pow(0.707 / w.qts, 2) - 1) : vas * 1.5, cap = 400.0, d = (w.sd / .pi).squareRoot() * 2; var v = min(cap, max(3, shut))
        q.port = max(4, (d * 0.36 * Double(b.count).squareRoot()).rounded()); q.ports = 1; q.slot = max(1.5, (.pi * q.port * q.port / 4 / max(10, q.w - 2 * q.t) * 2).rounded() / 2)
        switch b.kind {
        case .chiusa: break
        case .reflex: v = min(cap, max(4, 15 * pow(w.qts, 2.87) * vas)); q.fb = min(120, max(12, 0.42 * w.fs * pow(w.qts, -0.9))); q.fb = (q.fb * 2).rounded() / 2
        case .passabanda: let fc = w.fs * (1 + w.vas / v).squareRoot(); q.rear = 0.5; q.fb = min(120, (fc * 2).rounded() / 2); v *= 2
        case .labirinto: break
        case .tromba: v = min(cap, max(4, w.vas / 4)); q.throat = (w.sd * 0.6 / 10).rounded() * 10; q.mouth = min(8000, max(1500, (w.sd * 8 / 100).rounded() * 100)); q.horn = min(5, max(0.6, (343 / (4 * w.fs * 1.3) * 10).rounded() / 10))
        }
        q.loss = max(0.5, (v * 0.05).rounded()); return fit(sized(q, litres: v), w, main: main, litres: v)
    }
    /// Il labirinto che rinforza la nota chiesta: prova da 2 a 6 canali e tiene la cassa meno ingombrante.
    static func labyrinth(_ b: Box, _ w: Woofer, main: Bool, note: Double) -> Box {
        func up(_ x: Double) -> Double { (x * 2).rounded(.up) / 2 }
        var best: Box?, size = Double.infinity
        for n in 2...6 {
            var q = b; q.folds = n; q.back = b.back == .piastra ? .vaschetta : b.back; q.w = up(max(wide(q, w), (w.sd * 1.2).squareRoot() * 1.15 + 2 * q.t)); let iw = q.w - 2 * q.t, k = Double(n)
            let a = max(speakerDeep(q, w), w.sd * 1.2 / iw); q.d = up(k * a + (k + 1) * q.t)
            let r: Double = (q.maze.area / 1e4 / Double.pi).squareRoot(), need: Double = 343 / (4 * note) - 0.85 * r, run: Double = (need * 100 - (k - 1) * q.t) / k; q.h = ((run + 2 * q.t) * 2).rounded() / 2
            let least = up(max(front(q, w, main: main).least, 2 * q.maze.deep + 2 * q.t + 4)); if q.h < least { if best != nil { continue }; q.h = least }
            let s = max(q.h * (main ? 0.6 : 1), max(q.w, q.d)); if s < size { size = s; best = q }
        }
        var q = best ?? b; q.fb = (q.maze.note * 2).rounded() / 2; return q
    }
    /// Dove vanno le cose sul fronte, dal basso: condotto, cono, tweeter. `least` è l'altezza minima per farci stare tutto.
    static func front(_ b: Box, _ w: Woofer, main: Bool) -> (port: Double, cone: Double, tweeter: Double, least: Double) {
        let s = speakerHole(w, b), band = b.kind == .passabanda, vent = b.kind == .reflex || band, half = b.dome.rim / 2 + 1, tw = main ? b.dome.rim + 1 : 0, flare = b.port * 1.3
        let port: Double = b.slotted ? b.t + b.slot / 2 : band && !main ? b.h / 2 : b.t + 1 + flare / 2
        let low: Double = !vent ? 1 : b.slotted ? 2 * b.t + b.slot : b.t + 1 + flare
        if band { let l = max(max(s.hole + 1, s.rim) + 2 * b.t + 1, main ? low + tw + 2 : flare + 2 * b.t + 2); return (port, b.h / 2, max(low + half, min(b.h - half, b.h * 0.83)), l) }
        // Il foro resta sempre dentro lo spessore di fondo e coperchio.
        let edge: Double = max(1, b.t + 0.5 - (s.rim - s.hole) / 2), floor: Double = vent ? low + 1 : edge, stack = s.rim * Double(b.count) + Double(b.count - 1), least = floor + stack + tw + edge
        // Più coni salgono in fila dal basso verso il tweeter; in una torre stanno in alto, vicino all'orecchio.
        let lo = floor + s.rim / 2, hi = b.h - edge - tw - stack + s.rim / 2, tall = main && (b.h > 70 || b.count > 1), want = b.kind == .labirinto || tall ? hi : main ? b.h * 0.38 : ((vent ? b.h * 0.62 : b.h / 2) - (stack - s.rim) / 2), cone = max(lo, min(hi, want))
        return (port, cone, tall ? min(b.h - half, cone + stack - s.rim / 2 + half) : max(cone + s.rim / 2 + half, min(b.h - half, b.h * 0.83)), least)
    }
    /// Altezza del centro di ogni cono, dal basso.
    static func cones(_ b: Box, _ w: Woofer, main: Bool) -> [Double] { let y = front(b, w, main: main).cone, s = speakerHole(w, b).rim + 1; return (0..<b.count).map { y + Double($0) * s } }
    static func wide(_ b: Box, _ w: Woofer) -> Double {
        let s = speakerHole(w, b), vent = b.kind == .reflex || b.kind == .passabanda, n = Double(b.ports), cone: Double = max(s.rim + 1, s.hole + 2 * b.t + 0.5)
        let tubes: Double = vent && !b.slotted ? b.port * (1.4 * (n - 1) + 1.3) + 2 * b.t + 1 : 0
        return max(b.kind == .passabanda ? max(cone, s.rim + 2 * b.t + 1) : cone, tubes, b.back == .piastra ? b.back.cut.w + 2 * b.t + 1 : 0)
    }
    /// Profondità minima: magnete più due dita d'aria dietro.
    static func speakerDeep(_ b: Box, _ w: Woofer) -> Double { (b.depth > 20 ? b.depth / 10 : speakerHole(w, b).hole * 0.45) + 2 }
    static func deep(_ b: Box, _ w: Woofer) -> Double { if b.kind == .labirinto { let n = Double(b.channels); return n * speakerDeep(b, w) + (n + 1) * b.t }; let m = speakerDeep(b, w) - 2, r = b.kind == .passabanda ? max(0.2, min(0.8, b.rear)) : 1; return (m + 2) / r + 2 * b.t }
    /// Allarga la cassa quanto basta perché cono, condotto e tweeter ci stiano davvero, e sistema il condotto.
    static func fit(_ b: Box, _ w: Woofer, main: Bool, litres v: Double, keep: Bool = false) -> Box {
        if b.kind == .labirinto { return labyrinth(b, w, main: main, note: b.tune) }
        var q = b, grown = keep; let vent = b.kind == .reflex || b.kind == .passabanda, cone = (w.sd / .pi).squareRoot() * 2; func up(_ x: Double) -> Double { (x * 2).rounded(.up) / 2 }
        func shape() { q.w = max(b.w, up(wide(q, w))); q.h = max(b.h, up(front(q, w, main: main).least)); if q.back == .piastra { q.h = max(q.h, up(q.back.cut.h + 2 * q.t + 2)) }; q.d = up(deep(q, w)); while q.litres < v, q.d < 150 { q.d += 0.5 } }
        shape(); guard vent else { return q }
        for _ in 0..<160 {
            let p = portPlan(q)
            if p.length < 3 { grown = true; if q.slotted { if q.slot >= 20 { break }; q.slot += 0.5 } else if q.port >= 25 { if q.ports >= 4 { break }; q.ports += 1 } else { q.port += 0.5 }; shape() }
            else if !p.fits { if !grown, q.slotted ? q.slot > 2 : q.port > max(5, cone * 0.27) { if q.slotted { q.slot -= 0.5 } else { q.port -= 0.5 }; shape() } else if q.d < 150 { q.d += 1 } else { break } }
            else { break }
        }
        return q
    }
    /// Cosa non torna nelle misure scelte a mano. Vuoto se si può costruire.
    static func problems(_ b: Box, _ w: Woofer, main: Bool) -> [String] {
        var o: [String] = []; let W = wide(b, w), H = front(b, w, main: main).least, D = deep(b, w)
        if b.w < W - 0.05 { o.append(L("Troppo stretta: servono almeno \(num2(W)) cm.")) }; if b.h < H - 0.05 { o.append(L("Troppo bassa: per farci stare tutto servono \(num2(H)) cm.")) }; if b.d < D - 0.05 { o.append(L("Poco profonda per questo altoparlante: servono \(num2(D)) cm.")) }
        if b.kind == .reflex || b.kind == .passabanda { let p = portPlan(b); if p.length <= 1 { o.append(L("Condotto troppo stretto per questo accordo: allargalo.")) } else if !p.fits { o.append(L("Il condotto, \(num2(p.length)) cm, non ci sta neanche col gomito.")) } }
        if b.kind == .labirinto {
            if b.maze.area < w.sd * 0.8 { o.append(L("Condotto troppo stretto per questo cono: allarga la cassa o togli un canale.")) }
            if b.back == .piastra { o.append(L("L'ampli a piastra chiuderebbe il condotto: tienilo fuori dalla cassa.")) }
        }
        if b.kind == .tromba, b.mouth <= b.throat { o.append(L("La bocca deve essere più grande della gola.")) }
        return o
    }
    /// Dimensioni esterne per ottenere un volume utile, con proporzioni che evitano risonanze uguali.
    static func sized(_ b: Box, litres v: Double) -> Box { var q = b; let r = (1.0, 1.26, 0.8); var lo = 10.0, hi = 200.0; for _ in 0..<40 { let k = (lo + hi) / 2; q.w = k * r.2 * 1.1; q.h = k * r.1; q.d = k; if (q.w - 2 * q.t) * (q.h - 2 * q.t) * (q.d - 2 * q.t) / 1000 - q.loss - q.back.litres < v { lo = k } else { hi = k } }; q.w = (q.w * 2).rounded() / 2; q.h = (q.h * 2).rounded() / 2; q.d = (q.d * 2).rounded() / 2; return q }
}

private func num2(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }

// MARK: fori e condotti

extension Build {
    /// Foro o fresata su un pannello, in cm dal bordo sinistro e dal basso.
    struct Cut: Identifiable, Hashable { var id: String; var x: Double; var y: Double; var w: Double; var h: Double; var round: Bool; var deep: Double; var note: String }
    struct Drawing: Identifiable { var name: String; var w: Double; var h: Double; var cuts: [Cut]; var id: String { name } }
    /// Quanto entra il condotto: se dritto non ci sta gira ad angolo dentro la cassa.
    static func portPlan(_ b: Box) -> (length: Double, straight: Double, elbow: Bool, fits: Bool) {
        let l = Audio.portLength(b), gap = b.slotted ? b.slot : b.port, room = b.d - 2 * b.t - gap; if l + 0 <= room { return (l, l, false, l > 0) }
        return (l, max(0, room), true, room > gap && l - room < b.h - 2 * b.t - gap * 2)
    }
    static func speakerHole(_ w: Woofer, _ b: Box) -> (hole: Double, rim: Double) { let cone = (w.sd / .pi).squareRoot() * 2, h = b.hole > 20 ? b.hole / 10 : cone * 1.12; return (h, b.rim > b.hole && b.rim > 20 ? b.rim / 10 : h * 1.1) }
    /// Fronte, retro e un fianco con le quote per tagliare.
    static func drawings(_ b: Box, _ w: Woofer, main: Bool) -> [Drawing] {
        let s = speakerHole(w, b), port = b.kind == .reflex || b.kind == .passabanda, cx = b.w / 2; var f: [Cut] = [], out: [Drawing] = []
let at = front(b, w, main: main)
        if b.kind != .passabanda { for (k, cy) in cones(b, w, main: main).enumerated() { let n = k == 0 ? "" : "\(k)"; if b.sink > 0 { f.append(Cut(id: "svasatura" + n, x: cx, y: cy, w: s.rim, h: s.rim, round: true, deep: b.sink, note: L("Svasatura"))) }; f.append(Cut(id: "cono" + n, x: cx, y: cy, w: s.hole, h: s.hole, round: true, deep: 0, note: b.count > 1 ? L("Woofer \(k + 1)") : L("Altoparlante"))) } }
        if main { f.append(Cut(id: "tweeter", x: cx, y: at.tweeter, w: b.dome.hole, h: b.dome.hole, round: true, deep: 0, note: b.tweeterHole == nil ? L("Tweeter, guarda la scheda") : "Tweeter")) }
        if port { if b.slotted { f.append(Cut(id: "feritoia", x: cx, y: b.t + b.slot / 2, w: b.w - 2 * b.t, h: b.slot, round: false, deep: 0, note: L("Feritoia"))) } else { for i in 0..<b.ports { f.append(Cut(id: "tubo\(i)", x: cx + (Double(i) - Double(b.ports - 1) / 2) * b.port * 1.4, y: at.port, w: b.port + 0.6, h: b.port + 0.6, round: true, deep: 0, note: L("Tubo"))) } } }
        out.append(Drawing(name: L("Fronte"), w: b.w, h: b.h, cuts: f))
        let c = b.back.cut, z = b.maze, exit = b.kind == .labirinto ? [Cut(id: "bocca", x: cx, y: mazeUp(b, b.channels - 1) ? b.h - b.t - z.deep / 2 : b.t + z.deep / 2, w: b.w - 2 * b.t, h: z.deep, round: false, deep: 0, note: L("Bocca del labirinto"))] : []; out.append(Drawing(name: L("Retro"), w: b.w, h: b.h, cuts: [Cut(id: "retro", x: cx, y: b.kind == .labirinto ? b.h / 2 : b.back == .piastra ? min(b.h - b.t - c.h / 2 - 2, b.h * 0.6) : b.t + c.h / 2 + 5, w: c.w, h: c.h, round: b.back.round, deep: 0, note: b.back.name)] + exit))
        if b.kind == .passabanda { out.append(Drawing(name: L("Divisorio"), w: b.w - 2 * b.t, h: b.h - 2 * b.t, cuts: [Cut(id: "cono", x: cx - b.t, y: b.h / 2 - b.t, w: s.hole, h: s.hole, round: true, deep: 0, note: L("Altoparlante"))])) }
        if b.ribs > 0 {
            let id = b.d - 2 * b.t, iw = b.w - 2 * b.t
            if b.joint == .fresata { out.append(Drawing(name: L("Fianchi, lato interno"), w: id, h: b.h, cuts: braceHeights(b, w, main: main).enumerated().map { Cut(id: "sede\($0.offset)", x: id / 2, y: $0.element, w: id, h: b.t, round: false, deep: 0.6, note: L("Fresata per il rinforzo")) })) }
            let l = max(4, min(id, iw) * 0.18); out.append(Drawing(name: L("Rinforzo"), w: iw + (b.joint == .fresata ? 1.2 : 0), h: b.kind == .passabanda ? id / 2 : id, cuts: [Cut(id: "finestra", x: (iw + (b.joint == .fresata ? 1.2 : 0)) / 2, y: (b.kind == .passabanda ? id / 2 : id) / 2, w: iw - 2 * l, h: max(2, (b.kind == .passabanda ? id / 2 : id) - 2 * l), round: false, deep: 0, note: L("Finestra per l'aria"))]))
        }
        return out
    }
    /// Altezza dei rinforzi, evitando cono e condotto quando si può.
    /// Il canale `k` finisce in alto? Il primo scende dall'altoparlante, il secondo risale e così via.
    static func mazeUp(_ b: Box, _ k: Int) -> Bool { k % 2 == 1 }
    static func braceHeights(_ b: Box, _ w: Woofer, main: Bool) -> [Double] {
        guard b.ribs > 0 else { return [] }
        let at = front(b, w, main: main), s = speakerHole(w, b), lo = b.t * 1.5 + 2, hi = b.h - lo, vent = b.kind == .reflex, port = b.slotted ? 2 * b.t + b.slot + b.t : at.port + b.port / 2 + b.t; var done: [Double] = []
        let rows = b.kind == .passabanda ? [at.cone] : cones(b, w, main: main)
        func free(_ y: Double) -> Bool { rows.allSatisfy { abs(y - $0) > s.hole / 2 + b.t / 2 + 0.3 } && (!vent || y > port) && done.allSatisfy { abs($0 - y) > b.t + 4 } }
        for i in 0..<b.ribs {
            let want = b.braces == 1 ? b.h * 0.3 : b.t + (b.h - 2 * b.t) * Double(i + 1) / Double(b.braces + 1); var y = min(hi, max(lo, want))
            for k in 0...200 { let a = Double(k) * 0.5; if y + a <= hi, free(y + a) { y += a; break }; if y - a >= lo, free(y - a) { y -= a; break } }; done.append(y)
        }
        return done.sorted()
    }
}

// MARK: quanto fa col DSP

/// Una cassa più piccola del giusto si può raddrizzare col DSP: costa potenza e corsa, qui si vede quanta.
enum Reach {
    /// Frequenza e Q della cassa chiusa.
    static func closed(_ w: Woofer, _ b: Box) -> (f: Double, q: Double) { let k = (1 + w.vas * Double(b.count) / b.litres).squareRoot(); return (w.fs * k, w.qts * k) }
    /// Filtro acceso: sposta il taglio dove hai chiesto. Solo su cassa chiusa, sotto l'accordo di un reflex non serve spingere.
    static func gain(_ w: Woofer, _ b: Box, _ f: Double) -> Cx {
        guard b.reach > 0, b.kind == .chiusa else { return Cx(1) }; let c = closed(w, b), u = 2 * Double.pi, a = c.f * u, t = b.reach * u
        return Audio.poly([a * a, a / c.q, 1], f * u) / Audio.poly([t * t, t / 0.707, 1], f * u)
    }
    static func boost(_ w: Woofer, _ b: Box) -> Double { let c = closed(w, b); return b.reach > 0 && b.kind == .chiusa ? max(0, 40 * log10(c.f / b.reach)) : 0 }
    struct Row: Identifiable { var hz: Double; var db: Double; var limit: String; var watt: Double; var id: Double { hz } }
    /// Livello piatto che regge da `hz` in su: lo decide la frequenza più difficile. `room` aggiunge la spinta della stanza.
    static func flat(_ w: Woofer, _ b: Box, to hz: Double, room: (Double) -> Double = { _ in 0 }) -> Row {
        var best = Row(hz: hz, db: 999, limit: "", watt: 0); var f = hz
        while f <= max(80, hz * 1.5) { let m = Enclosure.maxSPL(w, b, f, watt: b.watt), v = m.db + room(f); if v < best.db { best = Row(hz: hz, db: v, limit: m.limit, watt: 0) }; f *= 1.06 }
        // Watt davvero usati a quel livello, nel punto più pesante.
        f = hz; while f <= max(80, hz * 1.5) { let r = Enclosure.at(w, b, f, volts: 1), v = pow(10, (best.db - room(f) - Enclosure.spl(r.p)) / 20); best.watt = max(best.watt, v * v / w.times(b.count).re); f *= 1.06 }
        return best
    }
    static func table(_ w: Woofer, _ b: Box, room: @escaping (Double) -> Double = { _ in 0 }) -> [Row] { [16.0, 20, 25, 30, 40].map { flat(w, b, to: $0, room: room) } }
    /// Watt oltre i quali non suona più forte da 25 Hz in su: il cono è già a fine corsa.
    static func useful(_ w: Woofer, _ b: Box) -> Double { var q = b; q.watt = 100_000; return min(flat(w, q, to: b.kind == .chiusa ? 25 : max(20, b.tune)).watt, w.pe * Double(b.count)) }
}

/// Filtri da copiare nel processore.
enum DSP {
    static func biquads(_ p: Project, fs: Double = 48000) -> [(String, [Double])] {
        func norm(_ b: [Double], _ a: [Double]) -> [Double] { [b[0] / a[0], b[1] / a[0], b[2] / a[0], a[1] / a[0], a[2] / a[0]] }
        func pass(_ high: Bool, _ f: Double, _ q: Double) -> [Double] { let w = 2 * Double.pi * f / fs, c = cos(w), al = sin(w) / (2 * q); return high ? norm([(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + al, -2 * c, 1 - al]) : norm([(1 - c) / 2, 1 - c, (1 - c) / 2], [1 + al, -2 * c, 1 - al]) }
        func bell(_ b: Band) -> [Double] { let A = pow(10, b.g / 40), w = 2 * Double.pi * b.f / fs, c = cos(w), al = sin(w) / (2 * b.q); return norm([1 + al * A, -2 * c, 1 - al * A], [1 + al / A, -2 * c, 1 - al / A]) }
        func one(_ f: Double) -> [Double] { let k = tan(.pi * f / fs); return [k / (1 + k), k / (1 + k), 0, (k - 1) / (k + 1), 0] }
        var r: [(String, [Double])] = [(L("Protezione a \(Int(p.lowCut)) Hz"), pass(true, p.lowCut, 0.707))]
        if p.subModel == nil, p.box.kind == .chiusa, p.box.reach > 0 { // trasformata: stesso filtro della curva, portato in digitale
            let c = Reach.closed(p.woofer, p.box), a = 2 * Double.pi * c.f, t = 2 * Double.pi * p.box.reach, K = 2 * fs, n = [a * a, a / c.q, 1.0], d = [t * t, t / 0.707, 1.0]
            func z(_ q: [Double]) -> [Double] { [q[2] * K * K + q[1] * K + q[0], 2 * q[0] - 2 * q[2] * K * K, q[2] * K * K - q[1] * K + q[0]] }; r.append((L("Discesa a \(Int(p.box.reach)) Hz"), norm(z(n), z(d))))
        }
        if p.filter.on { let f = p.filter.fc; switch p.filter.slope { case .bw1: r.append((L("Taglio"), one(f))); case .lr2: r.append((L("Taglio"), pass(false, f, 0.5))); case .bw3: r += [(L("Taglio 1"), one(f)), (L("Taglio 2"), pass(false, f, 1))]; case .lr4: r += [(L("Taglio 1"), pass(false, f, 0.7071)), (L("Taglio 2"), pass(false, f, 0.7071))] } }
        if p.eqOn { r += p.eq.map { ("\($0.g) dB a \($0.f) Hz", bell($0)) } }
        return r
    }
    static func mini(_ p: Project, fs: Double = 48000) -> String { biquads(p, fs: fs).enumerated().map { i, b in let v = b.1.map { String(format: "%.12f", $0) }; return "biquad\(i + 1),\nb0=\(v[0]),\nb1=\(v[1]),\nb2=\(v[2]),\na1=\(String(format: "%.12f", -b.1[3])),\na2=\(String(format: "%.12f", -b.1[4]))" }.joined(separator: ",\n") }
    static func camilla(_ p: Project) -> String {
        let bs = biquads(p); var s = "filters:\n"
        for (i, b) in bs.enumerated() { s += L("  sub\(i + 1): # \(b.0)\n    type: Biquad\n    parameters: { type: Free, b0: \(b.1[0]), b1: \(b.1[1]), b2: \(b.1[2]), a1: \(b.1[3]), a2: \(b.1[4]) }\n") }
        s += L("  livello:\n    type: Gain\n    parameters: { gain: \(p.filter.gain), inverted: \(p.filter.invert) }\n  ritardo:\n    type: Delay\n    parameters: { delay: \(p.filter.delay), unit: ms }\n")
        return s + L("# Catena del sub: ") + (bs.indices.map { "sub\($0 + 1)" } + ["livello", "ritardo"]).joined(separator: ", ") + L("\n# Coefficienti per 48000 Hz\n")
    }
}

// MARK: trattamento

extension Room {
    struct Pad { var wall: Int; var s0: Double; var s1: Double; var z0: Double; var z1: Double; var a: Double }
    func pads(_ a: KeyPath<AcousticPanel, Double>) -> [Pad] { regions { $0[keyPath: a] } }
    func regions(_ value: (AcousticPanel) -> Double) -> [Pad] {
        panels.flatMap { p -> [Pad] in
            guard poly.indices.contains(p.wall) else { return [] }; let k = p.size, v = value(p)
            if p.kind.corner { let q = (p.wall + poly.count - 1) % poly.count; return [Pad(wall: p.wall, s0: 0, s1: k.w, z0: 0, z1: k.h, a: v), Pad(wall: q, s0: length(q) - k.w, s1: length(q), z0: 0, z1: k.h, a: v)] }
            return [Pad(wall: p.wall, s0: p.s - k.w / 2, s1: p.s + k.w / 2, z0: p.z - k.h / 2, z1: p.z + k.h / 2, a: v)]
        }
    }
    /// Porte e finestre come tratti di parete.
    var holes: [Pad] { openings.compactMap { o in poly.indices.contains(o.wall) ? Pad(wall: o.wall, s0: o.s - o.w / 2, s1: o.s + o.w / 2, z0: o.z, z1: o.z + o.h, a: o.alpha) : nil } }
    /// Le stesse, ma per voci e alti: qui contano le tende.
    var veils: [Pad] { openings.compactMap { o in poly.indices.contains(o.wall) ? Pad(wall: o.wall, s0: o.s - o.w / 2, s1: o.s + o.w / 2, z0: o.z, z1: o.z + o.h, a: o.mid) : nil } }
    func window(near p: Pt, reach: Double) -> Bool { openings.contains { o in poly.indices.contains(o.wall) && { let q = onWall(o.wall, o.s); return hypot(q.x - p.x, q.y - p.y) < o.w / 2 + reach + 0.05 }() } }
    var area: Double { abs(poly.indices.reduce(0.0) { let a = poly[$1], b = poly[next($1)]; return $0 + a.x * b.y - b.x * a.y }) / 2 }
    var volume: Double { let niches = openings.reduce(0.0) { $0 + $1.w * $1.h * ($1.deep ?? 0) }; if ceiling.kind == .flat, drops == nil { return area * ceiling.high + niches }; let b = bounds, N = drops == nil ? 20 : 60; var s = 0.0, n = 0.0; for i in 0..<N { for j in 0..<N { let x = b.x0 + (Double(i) + 0.5) / Double(N) * (b.x1 - b.x0), y = b.y0 + (Double(j) + 0.5) / Double(N) * (b.y1 - b.y0); if contains(x, y) { s += height(x, y); n += 1 } } }; return area * s / max(1, n) + niches }
    /// Quanto restano nell'aria i bassi, tra 40 e 125 Hz, con la stessa formula. Quanto assorbe ogni mobile è ricavato dal motore a onde, tra 63 e 125 Hz.
    var rumble: Double {
        var A = envelope(0).absorption
        for f in furniture { switch f.kind { case .letto, .lettoDoppio: A += f.w * f.d * 1.5; case .divano: A += f.w * f.d * 1.7; case .poltrona, .pouf: A += f.w * f.d * 2.5; case .armadio, .libreria, .mobileTV, .comodino, .rack: A += pow(f.w * f.d * f.h * f.stuffed, 2.0 / 3); default: break } }
        return min(4, 0.161 * volume / max(0.1, A))
    }
    /// Come `rumble`, ma nota per nota: lana e trappole a 40 Hz assorbono circa la metà che a 100. Quattro conti e in mezzo si interpola.
    var fades: (Double) -> Double {
        let flat = rumble; guard panels.contains(where: { $0.kind.wool && $0.force == nil && $0.testedBands == nil && $0.stuff == nil }) else { return { _ in flat } }
        let at = [32.0, 50, 80, 140], t = at.map { f -> Double in var r = self; for i in r.panels.indices where r.panels[i].kind.wool && r.panels[i].force == nil && r.panels[i].testedBands == nil && r.panels[i].stuff == nil { r.panels[i].force = r.panels[i].alpha(f) }; return r.rumble }
        return { f in guard f > at[0] else { return t[0] }; guard let k = at.firstIndex(where: { $0 >= f }) else { return t[3] }; let u = log(f / at[k - 1]) / log(at[k] / at[k - 1]); return t[k - 1] * pow(t[k] / t[k - 1], u) }
    }
    func onWall(_ i: Int, _ s: Double) -> Pt { let a = poly[i], b = poly[next(i)], l = max(1e-9, length(i)); return Pt(x: a.x + (b.x - a.x) * s / l, y: a.y + (b.y - a.y) * s / l) }
    /// L'angolo d'inizio parete è rientrante verso la stanza e non è vetro o aperto.
    func trapFits(_ i: Int, _ k: Double = PanelKind.trappola.size.w) -> Bool {
        let n = poly.count, p = poly[(i + n - 1) % n], a = poly[i], b = poly[next(i)], cr = (a.x - p.x) * (b.y - a.y) - (a.y - p.y) * (b.x - a.x), sg = poly.indices.reduce(0.0) { let q = poly[$1], r = poly[next($1)]; return $0 + q.x * r.y - r.x * q.y }
        let q = (i + n - 1) % n; guard cr * sg > 0, length(i) > k * 2, length(q) > k * 2 else { return false }
        return ![i, q].contains { walls.indices.contains($0) && (walls[$0] == .vetro || walls[$0] == .aperto) } && !panels.contains { $0.kind.corner && $0.wall == i }
    }
}
extension Project {
    /// Una trappola in ogni angolo libero, la più grande che ci sta: più è profonda e più scende.
    mutating func addTraps(_ limit: Double? = nil, tube: Bool = false, tall top: Double? = nil, side: Int = 0) {
        let most = limit ?? (room.area < 12 ? 0.5 : room.area < 20 ? 0.6 : 0.7)
        let f = front; for i in room.poly.indices {
            // Solo i due angoli dietro di te, o solo quelli davanti: a volte bastano.
            if side != 0 { let c = room.poly[i], ahead = (c.x - ear.x) * f.x + (c.y - ear.y) * f.y; if (ahead > 0) != (side > 0) { continue } }
            let prev = (i + room.poly.count - 1) % room.poly.count, c = room.poly[i], tall = room.furniture.map { f in (f, half(.furniture(f.id))) }.filter { $0.0.kind != .tappeto && !$0.0.kind.airy }
            for w in [0.7, 0.6, 0.5, 0.4, 0.3] where w <= most + 0.001 && (w > 0.35 || limit != nil) && (!tube || w <= 0.6) && room.trapFits(i, w) {
                if room.openings.contains(where: { $0.wall == i && $0.s - $0.w / 2 < w || $0.wall == prev && $0.s + $0.w / 2 > room.length(prev) - w }) || tall.contains(where: { abs($0.0.x - c.x) < $0.1.0 + w * 0.76 && abs($0.0.y - c.y) < $0.1.1 + w * 0.76 }) { continue }
                let h: Double = min(top ?? 3, ((room.height(c.x, c.y) - 0.05) * 10).rounded(.down) / 10); if h < 0.8 { break }
                var q = AcousticPanel(kind: tube ? .tubo : .trappola, wall: i); q.w = w; q.h = h
                // Dove c'è già una cassa o il sub la trappola non ci va, o ci va più piccola.
                if (speakers.indices.map { Item.speaker($0) } + subs.indices.map { Item.sub($0) }).contains(where: { o in guard support(o) == nil, let at = position(o) else { return false }; let s = half(o); return trapped(q, at.x, at.y, s.0, s.1) }) { continue }
                if !room.suitableTreatment(q) { continue }; room.panels.append(q); break
            }
        }
    }
    /// Pannelli a soffitto dove il suono rimbalza dall'alto.
    mutating func addClouds() { for e in Wave.echoes(self) where e.place == L("Soffitto") && !e.calm { cloud(e.hit.x, e.hit.y) } }
    mutating func cloud(_ x: Double, _ y: Double) {
        guard room.ceiling.kind == .flat, !room.clouds.contains(where: { let (a, b) = $0.half; return abs($0.x - x) < a - 0.05 && abs($0.y - y) < b - 0.05 }) else { return }
        // Per il lungo da te verso le casse: copre meglio il punto se ti sposti.
        let f = front; room.clouds.append(Cloud(x: x, y: y, turned: abs(f.y) > abs(f.x))); tidy()
    }
    /// Pannelli dove il suono rimbalza verso di te, trovati con le sorgenti specchiate. Tipo e misura vengono dal posto: dietro vicino lana spessa, dietro lontano un diffusore, ai lati 10 cm staccati dal muro.
    mutating func addReflections(side: PanelKind = .spesso, back: PanelKind? = nil) {
        let old = Set(room.panels.map(\.id)), f = front, shapes: [(Double, Double)] = room.area < 12 ? [(0.6, 1.2)] : room.area < 20 ? [(0.9, 1.5), (0.6, 1.5), (0.6, 1.2)] : [(1.2, 1.8), (0.9, 1.5), (0.6, 1.5), (0.6, 1.2)]
        for s in speakers { for i in room.poly.indices {
            if room.walls.indices.contains(i), [.vetro, .aperto, .tenda, .trappola].contains(room.walls[i]) { continue }
            let a = room.poly[i], b = room.poly[room.next(i)], l: Double = room.length(i), nx: Double = (b.y - a.y) / l, ny: Double = -(b.x - a.x) / l, d: Double = (s.x - a.x) * nx + (s.y - a.y) * ny, e: Double = (ear.x - a.x) * nx + (ear.y - a.y) * ny, m = Pt(x: s.x - 2 * d * nx, y: s.y - 2 * d * ny)
            guard abs(e + d) > 0.01 else { continue }; let t = d / (d + e), hit = Pt(x: m.x + (ear.x - m.x) * t, y: m.y + (ear.y - m.y) * t), v = Sim.along(hit.x, hit.y, a, b), h = room.height(hit.x - nx * 0.05, hit.y - ny * 0.05); if h < 1.3 { continue }
            let behind = (hit.x - ear.x) * f.x + (hit.y - ear.y) * f.y < -0.2, kind: PanelKind = !behind ? side : back ?? (abs(e) > 1.8 ? .diffusore : .profondo)
            for (W, H) in shapes where H <= h - 0.1 {
                let w = W / 2; guard v > w, v < l - w else { continue }
                if room.panels.contains(where: { $0.wall == i && !$0.kind.corner && abs($0.s - v) < w + $0.size.w / 2 }) { continue }
                if room.panels.contains(where: { $0.kind.corner && ($0.wall == i && v - w < $0.size.w || $0.wall == room.next(i) && v + w > l - $0.size.w) }) { continue }
                if room.openings.contains(where: { $0.wall == i && abs($0.s - v) < $0.w / 2 + w }) { continue }
                var q = AcousticPanel(kind: kind, wall: i, s: v, z: min(h - H / 2 - 0.03, max(H / 2 + 0.1, earZ))); q.w = W; q.h = H; if kind == .spesso || kind == .sottile { q.gap = 0.05 }; if taken(q, room.panels) { continue }; if !room.suitableTreatment(q) { continue }; room.panels.append(q); break
            }
        } }
        // Tutti uguali: più facili da comprare e da guardare.
        let mine = room.panels.indices.filter { !old.contains(room.panels[$0].id) && room.panels[$0].kind == side }; if let w = mine.map({ room.panels[$0].size.w }).min(), let h = mine.map({ room.panels[$0].size.h }).min() { for k in mine { room.panels[k].w = w; room.panels[k].h = h } }
        // Troppa lana spegne la stanza: se succede si torna alla misura piccola.
        if room.reverb < 0.28 { for k in room.panels.indices where !old.contains(room.panels[k].id) { room.panels[k].w = 0.6; room.panels[k].h = 1.2 } }
    }
    /// Cosa si aggiunge, contato per tipo e misura.
    func added(to old: Project) -> [(n: Int, pad: AcousticPanel)] {
        var o: [(n: Int, pad: AcousticPanel)] = []; for q in room.panels where !old.room.panels.contains(where: { $0.id == q.id }) { if let k = o.firstIndex(where: { $0.pad.name == q.name && $0.pad.measure == q.measure }) { o[k].n += 1 } else { o.append((1, q)) } }; return o
    }
    private func shopping(_ old: Project) -> String { Units.turn(added(to: old).map { "\($0.n) × \($0.pad.name.lowercased()), \($0.pad.measure)" }.joined(separator: "; ") + ".") }
    struct Fix: Identifiable { var curve: [Double] = []; var side: [[Double]] = []; var id: String; var name: String; var detail: String; var flat: Double; var reverb: Double; var project: Project
        /// Cosa fare e cosa cambia, in parole.
        var act = ""; var say = ""
        /// Cosa sentirai di diverso, in una frase da persona normale.
        var hear = ""
        /// Quanto fidarsi. Provato su stanze a caso con misure, muri e posizioni un po' sbagliate: da 4 punti in su la mossa migliora sempre, da 2 a 4 nove volte su dieci, sotto è un ritocco.
        static func sure(_ gain: Double) -> String { gain >= 4 ? L("quasi sicuro") : gain >= 2 ? L("probabile") : L("un ritocco, prova e ascolta") }
        /// Serve comprare qualcosa.
        var buy = false }
    /// Prova ogni rimedio sulla stanza vera e dice quanto migliora.
    func fixes(_ s: Solution, _ hunt: Hunt? = nil) -> [Fix] { Deep.run { search(s, hunt) } }
    private func search(_ s: Solution, _ hunt: Hunt?) -> [Fix] {
        func fix(_ id: String, _ n: String, _ d: String, _ p: Project, _ q: Solution) -> Fix { { let c = p.curve(q); return Fix(curve: c.sum.map { $0 - c.mean }, side: c.side, id: id, name: n, detail: d, flat: c.flat, reverb: p.room.reverb, project: p) }() }
        func dsp(_ p: Project, _ q: Solution) -> Project { var r = p; r.eqOn = false; let c = r.curve(q).sum; r.eq = Audio.autoEQ(Sim.freqs, c, 20, 160); r.eqOn = !r.eq.isEmpty; return r }
        let now = curve(s).sum, sound = Sound(now), none = subs.isEmpty
        /// Cosa fare e cosa cambia, in parole.
        func dress(_ f: Fix) -> Fix {
            var f = f; f.say = f.id == "pannelli" ? L("Meno eco sulle voci e sugli alti. Sui bassi cambia poco.") : sound.change(now, f.curve); let q = f.project
            switch f.id {
            case "assetto": f.act = wrong == .covered ? L("Sposta la cassa dove la vedi da seduto.") : wrong == .behind || wrong == .side ? L("Metti le casse davanti a te.") : L("Metti le casse dove ti mostro."); let d = hypot(q.speakers[0].x - q.ear.x, q.speakers[0].y - q.ear.y), w = hypot(q.speakers[0].x - q.speakers[1].x, q.speakers[0].y - q.speakers[1].y); f.say = L("A \(num2(d)) m da te e \(num2(w)) m tra loro.") + (speaker.form != "f" && support(.speaker(0)) != nil && q.support(.speaker(0)) == nil ? L(" Sul mobile non possono suonare bene: mettile su due stand.") : q.support(.speaker(0)) != nil ? (support(.speaker(0)) == nil ? L(" Appoggiale sulla scrivania, ai due lati.") : L(" Restano sul mobile.")) : "") + (q.wrong == .near ? L(" La stanza è piccola per queste casse: è il meglio che si può.") : "")
            case "casse":
                let v = front, a = ((q.speakers[0].x - speakers[0].x) * v.x + (q.speakers[0].y - speakers[0].y) * v.y) * 100, w0 = hypot(speakers[0].x - speakers[1].x, speakers[0].y - speakers[1].y), w1 = hypot(q.speakers[0].x - q.speakers[1].x, q.speakers[0].y - q.speakers[1].y), k = Int((abs(a) / 5).rounded()) * 5, e = Int((abs(w1 - w0) * 50 / 5).rounded()) * 5
                var t: [String] = []; if k > 0 { t.append(a < 0 ? L("porta le casse \(k) cm verso di te") : L("porta le casse \(k) cm verso il muro")) }; if e > 0 { t.append(t.isEmpty ? L("\(w1 > w0 ? L("allarga") : L("avvicina")) le casse di \(e) cm per parte") : L("\(w1 > w0 ? L("allargale") : L("avvicinale")) di \(e) cm per parte")) }; let j = t.joined(separator: L(" e ")); f.act = j.prefix(1).uppercased() + j.dropFirst() + "."
            case "insieme": let m = moves(to: q); f.act = m.count == 1 ? m[0].0 + "." : m.count == 2 ? m[0].0 + L(" e ") + m[1].0.prefix(1).lowercased() + m[1].0.dropFirst() + "." : L("Metti tutto dove ti mostro."); f.say = m.count > 2 ? m.map(\.1).joined(separator: ", ").prefix(1).uppercased() + m.map(\.1).joined(separator: ", ").dropFirst() + L(". Poi basta: non serve altro.") : L("Fatto questo, non c'è altro da spostare.")
            case "altezza": let c = Int((q.stand * 100).rounded()), m = Int((abs(q.stand - stand) * 100).rounded()); f.act = stand < 0.2 ? L("Metti le casse su due stand da \(c) cm.") : L("\(q.stand > stand ? L("Alza") : L("Abbassa")) le casse di \(m) cm."); f.say = L("Il tweeter arriva all'altezza delle orecchie: gli alti tornano chiari.")
            case "siediti": let v = front, a = ((q.ear.x - ear.x) * v.x + (q.ear.y - ear.y) * v.y) * 100; f.act = L("Siediti \(Int((abs(a) / 5).rounded()) * 5) cm più \(a > 0 ? L("avanti") : L("indietro")).")
            case "posto": f.act = q.subs.first.map { "\(none ? L("Aggiungi un sub") : L("Metti il sub")) \(q.whereIs(Pt(x: $0.x, y: $0.y)))." } ?? ""
            case "due": let w = q.subs.map { q.whereIs(Pt(x: $0.x, y: $0.y)).replacingOccurrences(of: L("contro il muro, "), with: "").replacingOccurrences(of: L("nell'angolo "), with: "") }; f.act = L("\(none ? L("Due") : "\(w.count)") sub: ") + (Set(w).count == 1 ? L("tutti \(w[0])") : w.joined(separator: L(" e "))) + "."
            case "dsp": f.act = L("Abbassa i rimbombi con un equalizzatore.")
            // Prima cosa fare, in parole; le misure da comprare stanno nella riga sotto e nei passi.
            case "trappole": let list = q.added(to: self), n = list.reduce(0) { $0 + $1.n }; f.act = !list.allSatisfy(\.pad.kind.corner) ? (n == 1 ? L("Metti un pannello per i bassi dove ti mostro.") : L("Metti \(n) pannelli per i bassi dove ti mostro.")) : n == 1 ? L("Metti una trappola per i bassi in un angolo.") : L("Metti \(n) trappole per i bassi negli angoli."); f.say += " " + f.detail
            case "pannelli": let n = q.added(to: self).reduce(0) { $0 + $1.n }; f.act = n == 1 ? L("Metti un pannello dove il suono rimbalza.") : L("Metti \(n) pannelli dove il suono rimbalza."); f.say += " " + f.detail
            default: f.act = f.detail
            }
            if f.id == "assetto", wrong != nil { let m = moves(to: q).filter { $0.1 != "casse" && !$0.1.hasPrefix("casse ") }; if !m.isEmpty { f.say += " " + m.map(\.0).joined(separator: ". ") + "." } }
            f.hear = ["assetto", "altezza"].contains(f.id) && wrong != nil || f.id == "assetto" ? L("La voce torna in mezzo alle casse") : f.id == "altezza" ? L("Piatti e voci arrivano più chiari") : f.id == "pannelli" ? L("Le voci si capiscono meglio") : sound.plainChange(now, f.curve)
            // Il cavo che c'è adesso non lo conosciamo: se la strada si allunga, lo si dice prima.
            let far = zip(speakers, q.speakers).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 0; if far > 1, !["due", "trappole", "pannelli", "dsp"].contains(f.id) { f.say += " " + L("Controlla che i cavi arrivino.") }
            f.buy = ["due", "trappole", "pannelli", "dsp", "tutto"].contains(f.id) || f.id == "posto" && none || f.id == "altezza" && stand < 0.2; return f
        }
        var out: [Fix] = []; if wrong != nil, !keeps("casse"), let f = bestSpeakers(s) { out.append(f) }
        // Una mossa sola che vale per tutte: casse, altezza, posto e sub scelti insieme, così dopo non c'è altro da spostare.
        let all1 = settled(s, hunt); if hunt?.stop == true { return [] }
        if let (q, t) = all1 { out.removeAll { $0.id == "assetto" }; out.insert(fix(wrong != nil ? "assetto" : "insieme", wrong != nil ? L("Metti le casse al loro posto") : L("Metti tutto al posto giusto"), L("Gratis."), q, t), at: 0); if wrong == nil { hunt?.early?(dress(out[0])) } }
        let moved = optimized(s, moving: 0); if hunt?.stop == true { return [] }; out.append(none ? fix("posto", L("Aggiungi un sub"), L("Già nel posto migliore e allineato alle casse."), moved, s) : fix("posto", L("Sposta e allinea il sub"), L("Gratis. Cambia posto, livello e ritardo."), moved, s))
        if speakers.count == 2, flush != true, let q = level, let t = Sim.solve(q) { out.append(fix("altezza", stand < 0.2 ? L("Metti le casse su due stand") : q.stand > stand ? L("Alza le casse") : L("Abbassa le casse"), L("Il tweeter va all'altezza delle orecchie."), q, t)) }
        if let q = pushed(s) { out.append(fix("casse", L("Sposta le casse"), L("Gratis."), q, s)) }; if let (q, t) = seated(Score(self, curve(s)).exact) { out.append(fix("siediti", L("Cambia posto"), L("Gratis."), q, t)) }
        out.append(fix("dsp", L("Correggi con un DSP"), L("Taglia i picchi. I buchi restano."), dsp(self, s), s))
        if hunt?.stop == true { return [] }
        var two = moved; if two.subs.count < 4 { let b = room.bounds, corners = [Pt(x: b.x0, y: b.y0), Pt(x: b.x1, y: b.y0), Pt(x: b.x1, y: b.y1), Pt(x: b.x0, y: b.y1)], have = two.subs; func near(_ c: Pt) -> Double { have.map { hypot($0.x - c.x, $0.y - c.y) }.min() ?? 0 }; let far = corners.max { near($0) < near($1) } ?? corners[0]; two.subs.append(Sub(x: far.x, y: far.y)); two.tidy(); two = two.optimized(s, moving: two.subs.count - 1); // Si riparte anche dal primo: con due sub il posto migliore di uno può cambiare.
            for k in two.subs.indices.dropLast() { let t = two.optimized(s, moving: k); if t.curve(s).flat < two.curve(s).flat { two = t } }
            if two.curve(s).flat < moved.curve(s).flat - 0.8 { out.append(fix("due", none ? L("Aggiungi due sub") : L("Aggiungi un altro sub"), L("In due si compensano e riempiono anche i buchi."), two, s)) } }
        // Tipi e misure si scelgono provandoli tutti qui, non con una ricetta uguale per ogni stanza.
        let bass = bassTreated(s, stop: hunt); if hunt?.stop == true { return [] }
        if let b = bass { out.append(fix("trappole", b.plan.corner > 0 && b.plan.flat == nil ? L("Trappole negli angoli") : L("Trattamento per i bassi"), b.p.shopping(self) + " " + L("Scelto provando \(b.tried) soluzioni: è la più piccola tra le migliori."), b.p, b.s)) }
        if hunt?.stop == true { return [] }
        let (mid, tried) = reflectionsTreated(s); if mid.room.panels != room.panels { out.append(fix("pannelli", L("Pannelli sui rimbalzi"), mid.shopping(self) + " " + L("Scelto provando \(tried) soluzioni: è la più piccola tra le migliori."), mid, s)) }
        var all = moved; all.add(bass?.plan ?? BassPlan(corner: 0.5)); all = all.reflectionsTreated(s).p; if let q = Sim.solve(all) { all = dsp(all.optimized(q, moving: 0), q); out.append(fix("tutto", L("Tutto insieme"), none ? L("Un sub, trappole, pannelli e DSP.") : L("Posto, trappole, pannelli e DSP."), all, q)) }
        let shut = limits; return out.filter { !blocksDoor($0.project) && !shut.contains($0.id) }.map(dress)
    }
    /// La mossa da proporre: prima quelle gratis, poi quelle da comprare, e solo se il voto sale davvero.
    func choose(_ f: [Fix], now: Score) -> Fix? {
        guard let q = pick(f, now: now) else { return nil }
        // Se un'altra mossa gratis rende di più e non lascia difetti peggiori, si propone quella.
        let mine = Score(q).exact, no = barred, flaw = q.project.wrong?.weight ?? 0
        let other = f.filter { !$0.buy && $0.id != q.id && !no.contains($0.id) && (q.buy ? ($0.project.wrong?.weight ?? 0) <= flaw : true) }.map { ($0, Score($0).exact) }.max { $0.1 < $1.1 }
        if let o = other, o.1 > mine + (q.buy ? 1 : 3) { return o.0 }
        // Mezzo punto non si sente: niente mobili spostati per niente. Se un'altra mossa rende di più si dice quella, se no si è finito.
        if mine < now.exact + 0.5 { return choose(f.filter { $0.id != q.id }, now: now) }
        return q
    }
    /// Sopra questo voto non si propone più niente da comprare: resta tutto nella pagina dei rimedi, per chi vuole andare oltre.
    static let paidStop = 85.0
    /// Vale la spesa? Se la stanza va già bene no. E chi ha già trattato i bassi non ne riempie i muri: un secondo giro deve rendere almeno 6 punti, un terzo non si propone.
    func spend(_ q: Fix, _ now: Score) -> Bool {
        if now.exact >= Project.paidStop { return false }; guard q.id == "trappole" else { return true }
        let have = room.panels.filter { $0.kind.corner || $0.kind == .profondo || $0.kind == .accordato }.count
        return have == 0 || have < 6 && Score(q).exact > now.exact + 6
    }
    private func pick(_ f: [Fix], now: Score) -> Fix? {
        let no = barred
        // Se si può sistemare tutto in una volta, si dice quello e basta.
        if let q = f.first(where: { $0.id == "insieme" }), !no.contains(q.id), Score(q).exact > now.exact + 0.7 { return q }
        if let a = f.first(where: { $0.id == "assetto" }), !no.contains(a.id), a.project.wrong == nil, Score(a).exact > now.exact {
            // Rimettere a posto le casse guadagna poco e spostarsi di più: si dice la mossa che rende.
            let mine = Score(a).exact; if mine < now.exact + 1, let b = f.filter({ ["siediti", "casse"].contains($0.id) && !no.contains($0.id) && $0.project.wrong == nil }).max(by: { Score($0).exact < Score($1).exact }), Score(b).exact > mine + 0.7 { return b }
            return a
        }
        // Se le casse da sole non bastano a sistemare la distanza, si sposta chi ascolta.
        if wrong != nil, let q = f.first(where: { $0.id == "siediti" }), !no.contains(q.id), q.project.wrong == nil, Score(q).exact > now.exact { return q }
        if let a = f.first(where: { $0.id == "assetto" }), !no.contains(a.id), Score(a).exact > now.exact { return a }
        // Chi ha già casse grandi da terra il sub non lo cerca, a meno che non guardi film. E un no al sub vale per tutti gli angoli.
        let big = speaker.form == "f" && subs.isEmpty && format.parts[0] <= 2
        let ok = f.filter { q in q.id != "tutto" && q.id != "insieme" && q.id != "assetto" && !no.contains(q.id) && !(subs.isEmpty && ["posto", "due"].contains(q.id) && (big || no.contains("posto") || no.contains("due"))) }.map { ($0, Score($0).exact - now.exact) }
        func best(_ least: Double, _ t: (Fix) -> Bool) -> Fix? { ok.filter { t($0.0) && $0.1 > least }.max { $0.1 < $1.1 }?.0 }
        // Gratis se si sente; se comprare vale molto di più si dice quello. Un ritocco piccolo va bene solo quando non c'è altro.
        // Il tetto del difetto più grave può nascondere un miglioramento vero: per le mosse gratis si guarda quanto migliora l'insieme.
        let free = ok.filter { !$0.0.buy && $0.1 > 0.3 }.map { ($0.0, Score($0.0).open - now.open) }.filter { $0.1 > 2 }.max { $0.1 < $1.1 }?.0, paid = best(2) { $0.buy && spend($0, now) }
        if let a = free { return a }; return paid ?? best(0.7) { !$0.buy && $0.id != "dsp" }
    }
    /// Il posto migliore per le casse in tutta la parte davanti a te. Vale anche se guadagna poco.
    func bestSpeakers(_ s: Solution) -> Fix? { Deep.run { bestPlace(s) } }
    private func bestPlace(_ s: Solution) -> Fix? {
        guard speakers.count == 2 else { return nil }
        if wrong == nil { // già a posto: si cerca solo di meglio, senza muovere te
            var best = self, bf = curve(s).flat + placeCost - 0.1; if support(.speaker(0)) != nil { if let q = shelved(s), q.curve(s).flat + q.placeCost < bf { best = q } } else if support(.speaker(1)) == nil { for q in places() { var u = q.p; if !u.subs.isEmpty { u.filter = u.aligned(s) }; let c = u.curve(s).flat + q.cost; if c < bf { bf = c; best = u } } }
            let c = best.curve(s); return Fix(curve: c.sum.map { $0 - c.mean }, side: c.side, id: "casse", name: L("Sposta le casse"), detail: L("Gratis."), flat: c.flat, reverb: best.room.reverb, project: best)
        }
        guard let q = arranged(s) else { return nil }; let c = q.p.curve(q.s); return Fix(curve: c.sum.map { $0 - c.mean }, side: c.side, id: "assetto", name: L("Metti le casse al loro posto"), detail: L("Gratis."), flat: c.flat, reverb: q.p.room.reverb, project: q.p)
    }
    /// Il difetto di dove stanno adesso, con lo stesso metro usato per i posti nuovi.
    var placeCost: Double {
        let v = look, deep = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }.max() ?? 3, mx = (speakers[0].x + speakers[1].x) / 2 - ear.x, my = (speakers[0].y + speakers[1].y) / 2 - ear.y, a = mx * v.x + my * v.y, h = hypot(speakers[0].x - speakers[1].x, speakers[0].y - speakers[1].y) / 2
        return max(0, abs(2 * atan2(h, max(0.1, a)) * 180 / .pi - 58) - 8) * 0.09 + max(0, deep - a - 0.7) * 2 + cramped * 4
    }
    /// Quanto l'angolo tra le casse esce da quello che il controllo chiama giusto: una mossa non deve mai portarti fuori per poi farti tornare indietro.
    var spread: Double { guard speakers.count == 2, flush != true else { return 0 }; let a = abs(angle(speakers[0])) + abs(angle(speakers[1])); return max(0, 48 - a, a - 66) * 0.35 + max(0, 45.5 - a, a - 68.4) * 3 }
    /// Le casse un po' più avanti, indietro, larghe o strette: di solito pochi centimetri; oltre 60 solo se il voto sale molto, e mai dove non ci stanno.
    func pushed(_ s: Solution, _ hunt: Hunt? = nil, fine: Bool = false) -> Project? {
        guard speakers.count == 2, flush != true, support(.speaker(0)) == nil, support(.speaker(1)) == nil else { return nil }
        let v = front, l = max(0.01, hypot(v.x, v.y)), fx = v.x / l, fy = v.y / l, sx = speakers[1].x - speakers[0].x, sy = speakers[1].y - speakers[0].y, w = max(0.01, hypot(sx, sy)), ux = sx / w, uy = sy / w; var best: Project?, bf = -Score(self, curve(s)).exact + spread - (fine ? 0.3 : 0.7)
        // Nessuno vive con le casse in mezzo alla stanza: oltre 1,2 m dal muro non si va, a meno che non ci siano già.
        let g = look, wall = room.poly.map { ($0.x - ear.x) * g.x + ($0.y - ear.y) * g.y }.max() ?? 3; func out(_ q: [Pt]) -> Double { wall - (q.map { ($0.x - ear.x) * g.x + ($0.y - ear.y) * g.y }.min() ?? 0) - body(.speaker(0)).d / 2 }; let far0 = max(1.2, out(speakers) + 0.01)
        let near = [-0.1, -0.05, 0, 0.05, 0.1]; for a in fine ? near : [-1.2, -0.9, -0.6, -0.45, -0.3, -0.15, 0, 0.15, 0.3] { if hunt?.stop == true { return nil }; hunt?.add(8); for e in fine ? near : [-1.05, -0.75, -0.45, -0.3, -0.15, 0, 0.15, 0.3] where (a != 0 || e != 0) && w + 2 * e > 1.1 {
            var t = self; let p = [Pt(x: speakers[0].x + fx * a - ux * e, y: speakers[0].y + fy * a - uy * e), Pt(x: speakers[1].x + fx * a + ux * e, y: speakers[1].y + fy * a + uy * e)]; t.speakers = p
            guard p.indices.allSatisfy({ let h = t.half(.speaker($0)); return t.fits(p[$0].x, p[$0].y, h.0, h.1) && !t.collides(.speaker($0), p[$0].x, p[$0].y) && hypot(p[$0].x - ear.x, p[$0].y - ear.y) > least }), out(p) <= far0, t.wrong == nil, !blocksDoor(t) else { continue }
            if !t.subs.isEmpty { t.filter = t.aligned(s) }; let far: Double = max(0, abs(a) - 0.6) + max(0, abs(e) - 0.3), deep: Double = max(0, out(p) - max(0.85, out(speakers))) * 12, step: Double = abs(a) + (e < 0 ? 2.5 : 1.5) * abs(e); let c: Double = deep + step + 3 * far + t.spread - Score(t, t.curve(s)).exact; if c < bf { bf = c; best = t }
        } }
        return best
    }
    /// Nessuno vive col divano in mezzo alla stanza: se dietro resta più di metà della profondità, ogni passo avanti deve valerne la pena.
    var middle: Double {
        let v = look, t = room.poly.map { ($0.x - ear.x) * v.x + ($0.y - ear.y) * v.y }, a = t.max() ?? 1, b = -(t.min() ?? -1); return max(0, b / max(0.5, a + b) - 0.5) * 60
    }
    /// Tutto insieme: si prova ogni posto a sedere con la sua posizione migliore delle casse, poi altezza e sub, e si ripete finché non resta più niente da guadagnare gratis. Vuoto se è già a posto.
    func settled(_ s: Solution, _ hunt: Hunt? = nil) -> (Project, Solution)? {
        guard speakers.count == 2, car == nil else { return nil }; let no = Set(barred + (flush == true ? ["casse", "altezza"] : [])); var p = self, q = s, moved = false
        if wrong != nil { guard !no.contains("assetto"), let a = arranged(s) else { return nil }; p = a.p; q = a.s; moved = true; if p.wrong != nil { return (p, q) } }
        if !no.contains("altezza"), stand > 0.2 || p.stand > 0.2, let t = p.level, let u = Sim.solve(t) { p = t; q = u; moved = true }
        for _ in 0..<6 {
            if hunt?.stop == true { return nil }
            let now = Score(p, p.curve(q)).exact - p.middle - p.spread; var best: (Project, Solution)?, bf = now + 0.7
            // I posti a sedere vicini, ognuno con le casse sistemate apposta.
            let seats = no.contains("siediti") ? [] : [0.3, 0.6, -0.3, -0.6].compactMap { a -> Project? in
                guard let t = p.sitting(a) else { return nil }; let gap = t.room.poly.indices.map { Sim.segment(t.ear.x, t.ear.y, t.room.poly[$0], t.room.poly[t.room.next($0)]) }.min() ?? 1; return gap < 0.4 ? nil : t }
            let lock = NSLock(); var found: [Int: (Project, Solution, Double)] = [:]; let base = p, here = q
            Deep.each(seats.count + 1) { k in
                Calm.rest()
                let t = k == 0 ? base : seats[k - 1]; guard let u = k == 0 ? here : Sim.solve(t) else { return }; var o: (Project, Solution, Double)?
                func look(_ v: Project, _ cost: Double) { guard v.wrong == nil else { return }; var v = v; if !v.subs.isEmpty { v.filter = v.aligned(u) }; let c = Score(v, v.curve(u)).exact - cost - v.spread; if c > (o?.2 ?? -.infinity) { o = (v, u, c) } }
                let mid = t.middle; if k > 0 { look(t, 0.4 + mid) }; if !no.contains("casse"), let v = t.pushed(u, hunt) { look(v, (k > 0 ? 0.6 : 0) + mid) }
                if let o { lock.lock(); found[k] = o; lock.unlock() }
            }
            for k in found.keys.sorted() { if let o = found[k], o.2 > bf { bf = o.2; best = (o.0, o.1) } }
            if !subs.isEmpty, !no.contains("posto") { let (a, b) = best ?? (p, q), t = a.optimized(b, moving: 0), c = Score(t, t.curve(b)).exact - t.middle - t.spread; if c > bf + (best == nil ? 0 : 0.7) { bf = c; best = (t, b) } }
            guard let b = best else {
                // Avvicinandosi un tweeter fuori altezza si nota di più: si ricontrolla alla fine.
                if !no.contains("altezza"), p.stand > 0.2, let t = p.level, let u = Sim.solve(t), Score(t, t.curve(u)).exact - t.middle - t.spread > now - 1 { p = t; q = u; moved = true; continue }; break }
            p = b.0; q = b.1; moved = true
        }
        if moved { (p, q) = p.refined(q, no, hunt) }
        return moved && Score(p, p.curve(q)).exact > (wrong == nil ? Score(self, curve(s)).exact + 0.7 : -1) ? (p, q) : nil
    }
    /// L'ultimo ritocco, cinque centimetri alla volta: prima il divano, poi le casse.
    private func refined(_ s: Solution, _ no: Set<String>, _ hunt: Hunt?) -> (Project, Solution) {
        var p = self, q = s; guard p.wrong == nil else { return (p, q) }; func plain(_ t: Project, _ u: Solution) -> Double { Score(t, t.curve(u)).exact }; let floor = plain(p, q)
        if !no.contains("siediti") {
            let seats = [-0.15, -0.1, -0.05, 0.05, 0.1, 0.15].compactMap { p.sitting($0) }.filter { t in t.wrong == nil && (t.room.poly.indices.map { Sim.segment(t.ear.x, t.ear.y, t.room.poly[$0], t.room.poly[t.room.next($0)]) }.min() ?? 1) > 0.4 }, lock = NSLock(); var got: [Int: (Project, Solution, Double)] = [:]
            Deep.each(seats.count) { k in Calm.rest(); guard hunt?.stop != true, let u = Sim.solve(seats[k]) else { return }; var t = seats[k]; if !t.subs.isEmpty { t.filter = t.aligned(u) }; let c = Score(t, t.curve(u)).exact - t.middle - t.spread; lock.lock(); got[k] = (t, u, c); lock.unlock() }
            var top = Score(p, p.curve(q)).exact - p.middle - p.spread + 0.4; for k in got.keys.sorted() { if let g = got[k], g.2 > top, plain(g.0, g.1) >= floor { top = g.2; p = g.0; q = g.1 } }
        }
        if !no.contains("casse"), let t = p.pushed(q, hunt, fine: true), plain(t, q) >= plain(p, q) { p = t }
        return (p, q)
    }
    /// Cosa cambia, a parole: la frase intera e quella corta.
    func moves(to q: Project) -> [(String, String)] {
        var o: [(String, String)] = []; func cm(_ v: Double) -> Int { Int((abs(v) * 20).rounded()) * 5 }; func far(_ v: Double) -> String { let c = cm(v); return c < 100 ? "\(c) cm" : String(format: "%.1f m", Double(c) / 100).replacingOccurrences(of: ".", with: Lingua.italian ? "," : ".") }
        let v = front; func along(_ k: Int) -> Double { let dx: Double = q.speakers[k].x - speakers[k].x, dy: Double = q.speakers[k].y - speakers[k].y; return dx * v.x + dy * v.y }; func gap(_ p: Project) -> Double { let dx: Double = p.speakers[0].x - p.speakers[1].x, dy: Double = p.speakers[0].y - p.speakers[1].y; return hypot(dx, dy) }
        let a: Double = (along(0) + along(1)) / 2, w: Double = gap(q) - gap(self)
        var t: [String] = []; if cm(a) > 0 { t.append(L("\(far(a)) verso \(a < 0 ? L("di te") : L("il muro"))")) }; if cm(w / 2) > 0 { t.append(L("più \(w > 0 ? L("larghe") : L("vicine tra loro")) di \(far(w / 2)) per parte")) }
        if !t.isEmpty { o.append((L("Porta le casse ") + t.joined(separator: L(" e ")), "casse " + t.joined(separator: L(" e ")))) }
        let z = q.stand - stand; if abs(z) > 0.04, speaker.form != "f" { o.append((L("\(z > 0 ? L("Alza") : L("Abbassa")) le casse di \(far(z))"), L("casse \(z > 0 ? L("più alte") : L("più basse")) di \(far(z))"))) }
        let g = (q.ear.x - ear.x) * v.x + (q.ear.y - ear.y) * v.y; if cm(g) > 0 { o.append((L("Siediti \(far(g)) più \(g > 0 ? L("avanti") : L("indietro"))"), L("tu \(far(g)) più \(g > 0 ? L("avanti") : L("indietro"))"))) }
        if let a = subs.first, let b = q.subs.first, hypot(a.x - b.x, a.y - b.y) > 0.1 { let w = q.whereIs(Pt(x: b.x, y: b.y)); o.append((L("Metti il sub \(w)"), L("sub \(w)"))) }
        return o
    }
    /// Il posto d'ascolto spostato in avanti o indietro, col divano o la poltrona dietro.
    private func seated(_ now: Double) -> (Project, Solution)? {
        var best: (Project, Solution)?, bf = -now - 0.7; let bad = wrong; guard bad == nil || bad == .near || bad == .wide || bad == .narrow else { return nil }; if bad != nil { bf = .infinity }
        // Mai più vicino di quanto serve alle casse, mai con la testa contro il muro.
        let tries = (bad == nil ? [0.3, 0.6, -0.3, -0.6] : bad == .narrow ? [0.3, 0.6, 0.9, 1.2] : [-0.3, -0.45, -0.6, -0.9]).compactMap { a -> Project? in guard let t = sitting(a), t.wrong == nil else { return nil }; let gap = t.room.poly.indices.map { Sim.segment(t.ear.x, t.ear.y, t.room.poly[$0], t.room.poly[t.room.next($0)]) }.min() ?? 1; return gap < (bad == nil ? 0.4 : 0.3) ? nil : t }
        // Una prova per ogni nucleo: sul telefono sono quattro calcoli insieme invece che in fila.
        let lock = NSLock(); var found: [Int: Solution] = [:]; Deep.each(tries.count) { k in Calm.rest(); if let q = Sim.solve(tries[k]) { lock.lock(); found[k] = q; lock.unlock() } }
        for k in tries.indices { guard let q = found[k] else { continue }; var t = tries[k]; if !t.subs.isEmpty { t.filter = t.aligned(q) }; let c = t.spread - Score(t, t.curve(q)).exact; if c < bf { bf = c; best = (t, q) } }
        return best
    }
}

/// Una ricerca in corso: quante posizioni ha provato, la prima mossa buona appena c'è, e il modo di fermarla.
/// Mentre la vista si muove i calcoli lunghi si fermano un attimo: il processore serve allo schermo.
enum Calm {
    private static let lock = NSLock(); private static var until = 0.0
    private static var now: Double { ProcessInfo.processInfo.systemUptime }
    static func hold(_ s: Double) { let t = now + s; lock.lock(); if t > until { until = t }; lock.unlock() }
    static func free() { lock.lock(); until = 0; lock.unlock() }
    /// Aspetta che la vista stia ferma, ma mai più di tre secondi di fila.
    static func rest() { for _ in 0..<150 { lock.lock(); let t = until; lock.unlock(); if now >= t { return }; Thread.sleep(forTimeInterval: 0.02) } }
}
final class Hunt: @unchecked Sendable {
    private let lock = NSLock(); private var n = 0, off = false
    var early: ((Project.Fix) -> Void)?
    init(early: ((Project.Fix) -> Void)? = nil) { self.early = early }
    func add(_ k: Int) { Calm.rest(); lock.lock(); n += k; lock.unlock() }
    var tried: Int { lock.lock(); defer { lock.unlock() }; return n }
    var stop: Bool { get { lock.lock(); defer { lock.unlock() }; return off } set { lock.lock(); off = newValue; lock.unlock() } }
}
extension Project {
    /// Perché le due casse non sono alla stessa distanza dai lati: di solito è il divano a non stare in mezzo. In cm, positivo se il divano è più a destra.
    var offAxis: Int? {
        guard speakers.count == 2 else { return nil }; var l: Double?, r: Double?
        for k in room.poly.indices { let d = Sim.segment(ear.x, ear.y, room.poly[k], room.poly[room.next(k)]); switch side(k) { case .left: l = min(l ?? 99, d); case .right: r = min(r ?? 99, d); default: break } }
        guard let l, let r else { return nil }; let o = Int(((l - r) * 50).rounded()); return abs(o) >= 5 ? o : nil
    }
}

// MARK: scelta dell'altoparlante

struct Driver: Codable, Identifiable, Hashable {
    var id: String; var brand: String; var model: String; var kind: String; var mm: Double
    var fs: Double?; var qts: Double?; var qes: Double?; var vas: Double?; var re: Double?; var sd: Double?; var xmax: Double?; var pe: Double?; var sens: Double?; var hi: Double?; var lo: Double?; var ohm: Double?; var hole: Double?; var out: Double?; var depth: Double?; var kg: Double?; var url: String?
    var name: String { brand + " " + model }
    var inches: Double { (mm / 25.4 * 2).rounded() / 2 }
    var woofer: Woofer? { guard let fs, let qts, let qes, let vas, let re, let sd, let xmax else { return nil }; return Woofer(name: name, fs: fs, qts: qts, qes: qes, vas: vas, re: re, sd: sd, xmax: xmax, pe: pe ?? 100) }
}
struct Wish: Equatable { var sub = true; var litres = 60.0; var low = 30.0; var kind: BoxKind?; var maxInch = 15.0; var budget: Double?; var amp = 300.0; var brand: String?; var depth: Double?; var low4 = false
    /// Quanti woofer provare, altezza della cassa se è una torre, diametro minimo e oltre quanti dB non serve andare.
    var counts = [1]; var height: Double?; var minInch = 0.0; var loud = 108.0
    /// La grandezza è stata scelta: niente casse molto più piccole.
    var full = false }
struct Pick: Identifiable { var driver: Driver; var box: Box; var f3: Double; var db: Double; var limit: String; var score: Double; var id: String { driver.id } }

enum Chooser {
    /// Quanto la stanza alza o abbassa i bassi dal posto del sub fino a te.
    static func roomGain(_ p: Project, _ s: Solution?) -> (Double) -> Double {
        guard let s, let q = p.subs.first else { return { _ in 0 } }; let g = s.tone(s.spot(0, Pt(x: q.x, y: q.y))).map(\.abs)
        return { f in let v = Sim.freqs.indices.filter { Sim.freqs[$0] > f / 1.15 && Sim.freqs[$0] < f * 1.15 }.map { g[$0] * g[$0] }; return v.isEmpty ? 0 : 10 * log10(v.reduce(0, +) / Double(v.count) + 1e-9) }
    }
    static func pick(_ all: [Driver], _ w: Wish, prices: [String: Double], gain: (Double) -> Double) -> [Pick] {
        let band = w.sub ? [w.low, w.low * 1.26, w.low * 1.6, w.low * 2] : [w.low, w.low * 1.5, w.low * 2.5, 200], g = band.map(gain)
        func one(_ d: Driver) -> Pick? {
            guard let t = d.woofer, d.inches <= w.maxInch, d.inches >= w.minInch, w.brand == nil || d.brand == w.brand, t.qts > 0.1, t.qts < 1.2, t.qes > t.qts else { return nil }
            if !w.sub, (d.hi ?? 0) < 2500 || d.inches > 10 { return nil }
            if let b = w.budget, let c = prices[d.id], c > b { return nil }
            if let m = w.depth, (d.depth ?? 999) > m { return nil }; if w.low4, (d.ohm ?? 8) > 4.5 { return nil }
            if !w.sub, d.kind != "lf_woofer" { return nil }
            var best: Pick?
            for n in w.counts where n == 1 || (d.ohm ?? 0) >= 6 { for k in w.kind.map({ [$0] }) ?? [.chiusa, .reflex] { for v in w.full ? [1.0, 0.75] : [1.0, 0.7, 0.45] {
                var b = Box(kind: k); b.t = w.sub ? 2.2 : 1.9; b.loss = w.litres * 0.04; b.watt = min(w.amp, t.pe); b.port = w.sub ? 10 : 5; b.throat = t.sd * 0.6; b.mouth = t.sd * 5; b.hole = d.hole ?? 0; b.rim = d.out ?? 0; b.depth = d.depth ?? 0; b.slot = 2; b.woofers = n > 1 ? n : nil; if n > 1 { b.port *= Double(n).squareRoot(); b.watt = min(w.amp, t.pe * Double(n)) }; if let h = w.height { b.w = 17; b.h = h; b.d = 20 } else { b = Build.sized(b, litres: w.litres * v) }; b = Build.fit(b, t, main: !w.sub, litres: w.litres * v); let cap = w.height == nil ? 1.08 : 1.3; if b.litres > w.litres * cap { continue }; let base = b
                for fb in k == .chiusa || k == .tromba ? [0] : [w.low * 0.85, w.low, w.low * 1.2] {
                    b = base; if fb > 0 { b.fb = fb; b = Build.fit(b, t, main: !w.sub, litres: base.litres); if b.litres > w.litres * cap || !Build.portPlan(b).fits { continue } }
                    let m = band.indices.map { i -> (Double, String) in let q = Enclosure.maxSPL(t, b, band[i], watt: b.watt); return (q.db + g[i], q.limit) }
                    let lo = m.map(\.0).min()!, peak = m.map(\.0).max()!, rough = max(0, peak - lo - 12) * 0.4
                    // Gonfiore vicino all'accordo o Q troppo alto: suona male, si paga.
                    let bump = stride(from: w.low, through: 160, by: 8).map { dB(Audio.response(t, b, $0).abs) }.max()!, f3 = Audio.f3(t, b), late = max(0, log2(f3 / (w.low * 1.15))) * (w.full && !w.sub ? 14 : 9)
                    // Oltre un certo punto il volume in più conta poco: meglio chi scende davvero.
                    let useful = lo > w.loud ? w.loud + (lo - w.loud) * 0.3 : lo
                    let sc = useful - rough - late - max(0, bump - 1.5) * 3 - (d.kg ?? 5) * 0.05 - b.litres * 0.02
                    if sc > best?.score ?? -.infinity { let i = m.firstIndex { $0.0 == lo }!; best = Pick(driver: d, box: b, f3: f3, db: lo, limit: m[i].1, score: sc) }
                }
            } } }
            return best
        }
        // Ogni nucleo prova la sua parte di catalogo.
        var parts = [[Pick]](repeating: [], count: 8); let lock = NSLock()
        Deep.each(8) { n in let mine = stride(from: n, to: all.count, by: 8).compactMap { k in Calm.rest(); return one(all[k]) }; lock.lock(); parts[n] = mine; lock.unlock() }
        let r = parts.flatMap { $0 }
        return Array(r.sorted { $0.score != $1.score ? $0.score > $1.score : $0.driver.id < $1.driver.id }.prefix(40))
    }
}
