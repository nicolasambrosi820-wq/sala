import Foundation

// MARK: ascolto

extension Audio {
    /// Impulso a fase minima che riproduce una curva in dB sotto i 200 Hz e lascia intatto il resto.
    static func impulse(_ f: [Double], _ db: [Double], _ fs: Double, _ N: Int = 32768) -> [Double] {
        var a = [Double](repeating: 0, count: N), b = a
        for i in 0...(N / 2) {
            let q = max(f[0], Double(i) * fs / Double(N)); var v = 0.0
            if q < f[f.count - 1] { var k = 0; while k < f.count - 2, f[k + 1] < q { k += 1 }; let t = min(1, max(0, log(q / f[k]) / log(f[k + 1] / f[k]))); v = max(-18, min(15, db[k] * (1 - t) + db[k + 1] * t)); if q > 140 { v *= max(0, 1 - log(q / 140) / log(200 / 140.0)) } }
            a[i] = v * log(10) / 20; if i > 0, i < N / 2 { a[N - i] = a[i] }
        }
        sala_fft(&a, &b, Int32(N), 1); for i in 0..<N { b[i] = 0; if i > 0, i < N / 2 { a[i] *= 2 } else if i > N / 2 { a[i] = 0 } }
        sala_fft(&a, &b, Int32(N), 0); for i in 0..<N { let e = exp(a[i]), p = b[i]; a[i] = e * cos(p); b[i] = e * sin(p) }
        sala_fft(&a, &b, Int32(N), 1); let M = N
        let edge = M * 3 / 4; return (0..<M).map { (i: Int) -> Double in if i <= edge { return a[i] }; let u: Double = Double(i - edge) / Double(M - edge); return a[i] * (0.5 + 0.5 * cos(Double.pi * u)) }
    }
    /// Due canali alla volta: uno nella parte reale, uno in quella immaginaria.
    static func convolve(_ l: [Float], _ r: [Float], _ h: [Double]) -> ([Float], [Float]) {
        var n = 1; while n < h.count * 4 { n <<= 1 }; let step = n - h.count
        var hr = h + [Double](repeating: 0, count: n - h.count), hi = [Double](repeating: 0, count: n); sala_fft(&hr, &hi, Int32(n), 0)
        var ol = [Float](repeating: 0, count: l.count), or = ol, at = 0
        while at < l.count {
            var a = [Double](repeating: 0, count: n), b = a; let m = min(step, l.count - at); for i in 0..<m { a[i] = Double(l[at + i]); b[i] = Double(r[at + i]) }
            sala_fft(&a, &b, Int32(n), 0); for i in 0..<n { let x = a[i] * hr[i] - b[i] * hi[i]; b[i] = a[i] * hi[i] + b[i] * hr[i]; a[i] = x }; sala_fft(&a, &b, Int32(n), 1)
            for i in 0..<min(n, l.count - at) { ol[at + i] += Float(a[i]); or[at + i] += Float(b[i]) }; at += step
        }
        return (ol, or)
    }
    /// Giro di basso e batteria generato qui: serve a sentire subito qualcosa.
    static func loop(_ fs: Double) -> [Float] {
        let beat = 60 / 96.0, n = Int(fs * beat * 16), notes = [41.2, 41.2, 55, 49, 61.7, 55, 49, 46.2]; var o = [Float](repeating: 0, count: n), s: UInt32 = 7; let tau = 2 * Double.pi
        func noise() -> Double { s = s &* 1664525 &+ 1013904223; return Double(s >> 8) / 8388608 - 1 }
        for i in 0..<n {
            let t: Double = Double(i) / fs, b: Double = t / beat, kt: Double = b.truncatingRemainder(dividingBy: 1) * beat, st: Double = (b + 1).truncatingRemainder(dividingBy: 2) * beat, ht: Double = (b * 2).truncatingRemainder(dividingBy: 1) * beat / 2, k = Int(b / 2) % 8, nt: Double = b.truncatingRemainder(dividingBy: 2) * beat, f = notes[k]
            let ph: Double = 48 * kt + 5.5 * (1 - exp(-kt * 28)); var v: Double = 0.55 * exp(-kt * 9) * sin(tau * ph); v += 0.16 * exp(-st * 16) * noise(); v += 0.05 * exp(-ht * 60) * noise()
            let env: Double = min(1, nt / 0.01) * exp(-nt * 1.1) * min(1, max(0, (2 * beat - nt) / 0.02)), w: Double = tau * f * t; v += env * 0.3 * sin(w); v += env * 0.12 * sin(2 * w); v += env * 0.05 * sin(3 * w); o[i] = Float(v * 0.8)
        }
        return o
    }
}

// MARK: progetti pronti

/// Punto di partenza già calcolato. Disegni originali, misure ricavate dal motore.
struct Template: Identifiable {
    var id: String; var name: String; var info: String; var sub: Bool; var kind: BoxKind; var driver: String; var litres: Double; var fb = 0.0; var port = 0.0; var ports = 1; var tweeter = ""; var fc = 2500.0; var slope = Slope.lr4
    static let all = [
        Template(id: "musica", name: L("Il preciso"), info: L("Chiuso da 12 pollici. Bassi asciutti, il più facile da costruire."), sub: true, kind: .chiusa, driver: "dayton__rss315hf_4__4ohm", litres: 60),
        Template(id: "compatto", name: L("Il compatto"), info: L("Reflex da 10 pollici per stanze piccole. Scende tanto per quanto è grande."), sub: true, kind: .reflex, driver: "sbacoustics__sw26dac76_8__8ohm", litres: 55, fb: 25, port: 10),
        Template(id: "cinema", name: L("Il cinema"), info: L("Reflex da 15 pollici. Per film e stanze grandi, serve spazio."), sub: true, kind: .reflex, driver: "dayton__rss390hf_4__4ohm", litres: 170, fb: 20, port: 15),
        Template(id: "festa", name: L("La festa"), info: L("Reflex da 15 pollici ad alta efficienza. Fortissimo, scende meno."), sub: true, kind: .reflex, driver: "eighteensound__15nlw4500__8ohm", litres: 95, fb: 42, port: 15, ports: 2),
        Template(id: "scrivania", name: L("Da scrivania"), info: L("Chiuse da 5 pollici, piccole e pulite. Meglio con un sub."), sub: false, kind: .chiusa, driver: "sbacoustics__sb13pfcr25_8__8ohm", litres: 8, tweeter: "SB Acoustics SB26STC-C000-4", fc: 2600),
        Template(id: "scaffale", name: L("Da scaffale"), info: L("Reflex da 6 pollici, il classico tuttofare."), sub: false, kind: .reflex, driver: "sbacoustics__sb17nrxc35_8__8ohm", litres: 18, fb: 40, port: 6.5, tweeter: "SB Acoustics SB26STAC-C000-4", fc: 2200),
        Template(id: "torre", name: L("La torre"), info: L("Reflex alta da pavimento. Suona piena anche senza sub."), sub: false, kind: .reflex, driver: "dayton__rs180_8__8ohm", litres: 32, fb: 42, port: 7.5, tweeter: "Dayton Audio ND25FW-4", fc: 2000),
    ]
    /// Riempie solo la parte di Officina che riguarda: la stanza non si tocca.
    func apply(_ p: inout Project, _ drivers: [Driver]) -> Bool {
        guard let d = drivers.first(where: { $0.id == driver }), let w = d.woofer else { return false }
        var b = Box(kind: kind); b.t = sub ? 2.2 : 1.9; b.wood = sub ? .betulla : .mdf; b.watt = min(w.pe, sub ? (id == "compatto" ? 140 : 400) : 80); b.braces = sub ? 2 : 1; b.hole = d.hole ?? 0; b.rim = d.out ?? 0; b.depth = d.depth ?? 0; b = Build.auto(b, w, main: !sub)
        b.loss = max(0.5, (litres * 0.05).rounded()); b = Build.sized(b, litres: litres); if fb > 0 { b.fb = fb; b.port = port; b.ports = ports }
        if id == "torre" { b.w = 21; b.h = 95 }
        b = Build.fit(b, w, main: !sub, litres: litres, keep: true)
        if sub { p.woofer = w; p.box = b; p.madeSub = nil; p.sizeSub = p.sizeSub ?? 1; p.stepSub = 0 } else { p.mainWoofer = w; p.mainBox = b; if let t = drivers.first(where: { $0.name == tweeter }) { p.fit(tweeter: t) } else { p.tweeter = tweeter }; p.madeMain = nil; p.passive = Passive(slope: slope, fc: fc, ohm: 8); p.stepMain = 0 }
        return true
    }
}

// MARK: montaggio

struct BuildStep { var title: String; var text: String }
extension Build {
    static func steps(_ b: Box, main: Bool) -> [BuildStep] {
        let port = b.kind == .reflex || b.kind == .passabanda
        return [
            BuildStep(title: L("Taglia e controlla"), text: L("Taglia i pezzi della distinta e provali a secco, senza colla. Le due facce uguali devono combaciare.")),
            BuildStep(title: L("Fondo e fianchi"), text: (b.joint == .fresata && b.ribs > 0 ? L("Prima fai sui fianchi le fresate da 6 mm per i rinforzi. ") : "") + L("Colla sui bordi, poi viti ogni 15 cm con un preforo. Controlla che gli angoli siano a 90 gradi prima che tiri.")),
            b.kind == .labirinto ? BuildStep(title: L("Setti e sopra"), text: L("Incolla i \(b.channels - 1) setti: il primo tocca il pannello sopra e lascia aperto sotto, il secondo al contrario, e così via. Lascia sempre \(Int(b.maze.deep.rounded())) cm di passaggio. Poi chiudi sopra.")) : BuildStep(title: b.kind == .passabanda ? L("Sopra e divisorio") : L("Sopra e rinforzi"), text: b.kind == .passabanda ? L("Chiudi sopra e incolla il divisorio con l'altoparlante già provato nel suo foro. Sigilla tutto il giro.") : L("Incolla i rinforzi dentro, poi il pannello sopra. Un filo di colla in ogni giunto: la cassa non deve perdere aria.")),
            BuildStep(title: L("Retro"), text: L("Prima fai il foro per \(b.back == .piastra ? L("l'ampli a piastra") : b.back == .vaschetta ? L("la vaschetta") : L("il cavo")), poi incolla e avvita il retro.")),
            BuildStep(title: port ? L("Fronte e tubo") : L("Fronte"), text: L("Fai i fori prima di incollare il fronte.") + (port ? L(" Taglia il tubo a \(Int(max(0, Audio.portLength(b)).rounded())) cm: tienilo un po' più lungo e accorcialo dopo la prova.") : "") + L(" Lascia asciugare 24 ore.")),
            BuildStep(title: L("Fibra e cavi"), text: L("\(b.kind == .chiusa ? L("Riempi a metà con la fibra, senza schiacciarla.") : b.kind == .labirinto ? L("Fibra sulle pareti della prima metà del condotto, senza chiudere il passaggio.") : L("Fibra solo sulle pareti, lontano dal tubo.")) Monta \(b.back == .piastra ? L("l'ampli e chiudilo dietro con una scatola a tenuta") : L("il retro con la guarnizione")). Porta i cavi\(main ? L(" al crossover e poi agli altoparlanti") : L(" all'altoparlante")): rosso sul più.")),
            BuildStep(title: main ? L("Altoparlanti") : L("Altoparlante"), text: L("Metti la guarnizione, collega i cavi e avvita a croce, poco per volta. Non appoggiare mai l'avvitatore sul cono.")),
            BuildStep(title: L("Prima accensione"), text: L("Volume basso e un brano che conosci. Passa la mano sui giunti: se senti aria, sigilla. Poi alza piano, nelle prime ore senza esagerare.")),
        ]
    }
}
