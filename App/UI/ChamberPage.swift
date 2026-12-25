import SwiftUI

/// Di quanto è girata la cassa e alzato il microfono, in gradi.
struct Lab: Equatable { var side = 0.0, up = 0.0 }

/// La cassa costruita, misurata senza stanza.
struct ChamberPage: View {
    @Environment(Store.self) private var store
    @State private var tall = false
    @State private var report: Chamber.Report?
    @State private var kept: [Double]?
    private var chamber: Chamber {
        let p = store.project, t = Drivers.all.first { $0.name == p.tweeter }, r = t?.sd.map { max(0.006, min(0.03, ($0 / 1e4 / Double.pi).squareRoot())) }
        return Chamber(box: p.mainBox, woofer: p.mainWoofer, passive: p.passive, dome: r ?? 0.0152, tweeterFs: max(300, min(2500, t?.fs ?? 900)))
    }
    var body: some View {
        let c = chamber, a = store.lab ?? Lab(), r = report
        Page(title: L("Camera anecoica")) {
            Section {
                if let r { ToneCurve(front: r.front, now: a == Lab() ? nil : c.curve(a.side, a.up, zero: r.zero), kept: kept).frame(height: 190) } else { ProgressView().frame(maxWidth: .infinity, minHeight: 190) }
                Picker(L("Movimento"), selection: $tall) { Text(L("Di lato")).tag(false); Text(L("Su e giù")).tag(true) }.pickerStyle(.segmented).onChange(of: tall) { _, _ in store.lab = Lab() }
                if tall { SliderRow(label: L("Alza il microfono"), text: "\(num(a.up, 0))°", value: Binding(get: { a.up }, set: { store.lab = Lab(up: $0) }), range: -30...30, step: 1) }
                else { SliderRow(label: L("Gira la cassa"), text: "\(num(a.side, 0))°", value: Binding(get: { a.side }, set: { store.lab = Lab(side: $0) }), range: 0...90, step: 1) }
                if let r { Button(kept == nil ? L("Tieni questa curva per confronto") : L("Togli il confronto")) { kept = kept == nil ? r.front : nil } }
            } footer: { Text(L("Nero davanti, arancio dalla posizione scelta\(kept == nil ? "" : L(", tratteggiata quella di prima")). Microfono a 2 metri, senza stanza.")).font(.system(size: 14)).foregroundStyle(Theme.soft) }
            if let r {
                Section(L("In numeri")) {
                    LabeledContent(L("Davanti, 200 Hz – 10 kHz"), value: "± \(num(r.ripple, 1)) dB")
                    LabeledContent(L("Scende fino a (−6 dB)"), value: "\(num(r.low, 0)) Hz")
                    LabeledContent(L("Di lato tiene fino a"), value: "\(r.wide)°")
                    LabeledContent(L("Su o giù di 15°, al taglio"), value: r.dip(c.passive.fc) < 0.5 ? L("non cala") : "−\(num(r.dip(c.passive.fc), 0)) dB")
                }
                Section(L("Cosa cambierei")) { ForEach(advice(c, r), id: \.self) { Text($0) } }
                Section { Spread(side: r.side).frame(height: 170) } header: { Text(L("Dove va il suono")) } footer: { Text(L("In orizzontale le frequenze, in verticale i gradi di lato. Più è scuro, meno suono arriva: una cassa buona si scurisce piano, senza macchie.")).font(.system(size: 14)).foregroundStyle(Theme.soft) }
            }
            Section(L("Prova a cambiare")) {
                NumberRow(label: L("Taglio"), unit: "Hz", value: store.number(\.passive.fc, 300...8000), digits: 0, range: 300...8000, quick: [1800, 2200, 2600, 3000])
                Picker(L("Pendenza"), selection: store.bind(\.passive.slope)) { ForEach(Slope.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
            }
            Section { if let u = URL(string: "https://www.spinorama.org") { Link(destination: u) { IconRow(title: L("Misure di casse vere"), detail: L("Su spinorama.org, si apre nel browser"), icon: "safari") } } } footer: { Text(L("Le curve della tua cassa sono calcolate, non misurate: altoparlanti ideali, della stessa forza, sul mobile che hai disegnato. Quella vera va misurata con un microfono.")).font(.system(size: 14)).foregroundStyle(Theme.soft) }
        }
        .onAppear { store.open = false; store.step = nil; store.lab = store.lab ?? Lab() }.onDisappear { store.lab = nil }
        .task(id: chamber) { let k = chamber; let r = await Task.detached(priority: .userInitiated) { k.measure() }.value; if !Task.isCancelled { report = r } }
    }
    private func advice(_ c: Chamber, _ r: Chamber.Report) -> [String] {
        var o: [String] = []; let fc = c.passive.fc
        if fc > c.handover * 1.25 { o.append(L("Il woofer è largo: sopra \(num((c.handover / 50).rounded() * 50, 0)) Hz stringe il suono. Taglia più in basso, se il tweeter lo regge.")) }
        if fc < c.tweeterFs * 2 { o.append(L("Il taglio è troppo basso per il tweeter: resta sopra \(num((c.tweeterFs * 2 / 50).rounded() * 50, 0)) Hz o rischi di rovinarlo.")) }
        if r.dip(fc) > 6 { o.append(L("Tieni il tweeter all'altezza delle orecchie: alzandoti o abbassandoti il suono al taglio cala molto.")) }
        o.append(L("Sotto circa \(num((c.step / 10).rounded() * 10, 0)) Hz il suono gira dietro la cassa e davanti ne arriva meno. Vicino al muro una parte torna, altrimenti si compensa nel crossover."))
        return o
    }
}

/// Curva di risposta da 25 Hz a 20 kHz.
struct ToneCurve: View {
    var front: [Double], now: [Double]?, kept: [Double]?
    var body: some View {
        Canvas { x, s in
            let l = 30.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b
            func X(_ f: Double) -> Double { l + W * log(f / 25) / log(800) }
            func Y(_ d: Double) -> Double { let t: Double = (10 - d) / 40; return 6 + (H - 6) * t }
            for d in [10.0, 0, -10, -20, -30] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(d))); x.stroke(p, with: .color(.primary.opacity(d == 0 ? 0.22 : 0.08))); x.draw(Text("\(Int(d))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for (f, t) in [(50.0, "50"), (200, "200"), (1000, "1k"), (5000, "5k")] { x.draw(Text(t).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }; x.draw(Text("20 kHz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
            var c = x; c.clip(to: Path(CGRect(x: l, y: 0, width: W, height: H + 1)))
            func line(_ v: [Double], _ col: Color, _ w: Double, _ dash: [CGFloat] = []) { var p = Path(); for (i, d) in v.enumerated() { let q = CGPoint(x: X(Chamber.freqs[i]), y: Y(d)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; c.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round, dash: dash)) }
            if let kept { line(kept, Theme.soft, 1.8, [5, 4]) }; line(front, Theme.ink, now == nil ? 2.8 : 1.8); if let now { line(now, Theme.ember, 2.8) }
        }
        .accessibilityLabel(Text(L("Quanto suona la cassa a ogni frequenza")))
    }
}
/// Quanto suono arriva a ogni angolo di lato, rispetto a davanti.
struct Spread: View {
    var side: [[Double]]
    var body: some View {
        Canvas { x, s in
            let l = 34.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b, n = Chamber.freqs.count, h: Double = H / Double(max(1, side.count)); guard let on = side.first else { return }
            for (j, v) in side.enumerated() { for i in 0..<n { let d: Double = max(0, min(1, (on[i] - v[i]) / 18)), u: Double = W / Double(n); x.fill(Path(CGRect(x: l + Double(i) * u, y: Double(j) * h, width: u + 0.6, height: h + 0.6)), with: .color(Color(red: 0.96 - 0.80 * d, green: 0.62 - 0.52 * d, blue: 0.34 - 0.22 * d))) } }
            for (k, t) in [(0, "0°"), (6, "30°"), (12, "60°"), (18, "90°")] { x.draw(Text(t).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: (Double(k) + 0.5) * h), anchor: k == 0 ? .topTrailing : k == 18 ? .bottomTrailing : .trailing) }
            for (f, t) in [(50.0, "50"), (200, "200"), (1000, "1k"), (5000, "5k")] { x.draw(Text(t).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l + W * log(f / 25) / log(800), y: Double(s.height)), anchor: .bottom) }; x.draw(Text("20 kHz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
        }
        .accessibilityLabel(Text(L("Mappa di quanto suono arriva di lato")))
    }
}
