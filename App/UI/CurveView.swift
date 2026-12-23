import SwiftUI

/// Curva dei bassi. Compatta sopra la barra, completa nei pannelli.
struct CurveView: View {
    var full = false
    @Environment(Store.self) private var store
    @State private var cursor: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: full ? 8 : 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(full ? .headline : .subheadline.weight(.semibold)).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 8)
                if store.busy { ProgressView().controlSize(.mini) } else if let c = store.curve, cursor == nil { Text("\(num(c.flat)) dB").font(.subheadline).monospacedDigit().foregroundStyle(tone(c.flat)).lineLimit(1) }
            }
            chart.frame(height: full ? 150 : 46)
            if full, store.referenceCurve != nil || store.measured != nil { legend }
        }
        .animation(.snappy(duration: 0.25), value: store.curve?.flat)
        .accessibilityElement(children: .ignore).accessibilityLabel(Text("Curva dei bassi")).accessibilityValue(Text(title))
    }
    private var title: String {
        guard let c = store.curve else { return "Calcolo i bassi…" }
        if let k = cursor { let d = soft(c.sum)[k] - c.mean; return "\(num(Sim.freqs[k])) Hz: \(d >= 0 ? "+" : "")\(num(d)) dB" }
        // Senza sub il calo sotto il limite delle casse non è un difetto della stanza.
        if store.project.subs.isEmpty, store.project.speaker.f3 > 35, c.flat >= 4.5 { return "Mancano i bassi sotto \(num(store.project.speaker.f3, 0)) Hz" }
        return "Bassi " + verdict(c.flat)
    }
    /// Media su 1/8 d'ottava: toglie i denti di sega che non si sentono.
    private func soft(_ d: [Double], _ n: Int = 3) -> [Double] { var o = d; for _ in 0..<n { let q = o; for i in 1..<(q.count - 1) { o[i] = (q[i - 1] + 2 * q[i] + q[i + 1]) / 4 } }; return o }
    private var legend: some View { HStack(spacing: 14) { if store.measured != nil { Label("Misura", systemImage: "circle.fill").foregroundStyle(.orange); Label(store.project.eqOn ? "Calcolo, già corretto" : "Calcolo", systemImage: "circle.fill").foregroundStyle(.blue) }; if let r = store.referenceCurve { Label("A, \(num(r.flat)) dB", systemImage: "circle.fill").foregroundStyle(.gray) } }.font(.footnote).labelStyle(Dot()) }
    private struct Dot: LabelStyle { func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 5) { c.icon.font(.system(size: 7)); c.title } } }
    private func verdict(_ v: Double) -> String { v < 3 ? "molto regolari" : v < 4.5 ? "regolari" : v < 6.5 ? "da sistemare" : "irregolari" }
    private func tone(_ v: Double) -> Color { v < 3 ? .green : v < 4.5 ? .secondary : .orange }
    private var chart: some View {
        GeometryReader { g in
            Canvas { x, s in draw(&x, s) }
                .contentShape(.rect).allowsHitTesting(full)
                .gesture(LongPressGesture(minimumDuration: 0.12).sequenced(before: DragGesture(minimumDistance: 0)).onChanged { q in guard case .second(true, let d) = q, let v = d else { return }; let l = 28.0, t = (v.location.x - l) / max(1, g.size.width - l); cursor = max(0, min(Sim.nf - 1, Int((t * Double(Sim.nf - 1)).rounded()))) }.onEnded { _ in cursor = nil })
        }
        .sensoryFeedback(.selection, trigger: cursor)
    }
    private func draw(_ x: inout GraphicsContext, _ s: CGSize) {
        guard let c = store.curve else { return }
        let l: Double = full ? 28 : 0, b: Double = full ? 20 : 0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b
        func X(_ f: Double) -> Double { l + W * log(f / 16) / log(200 / 16.0) }
        // La scala si allarga da sola: la linea non deve mai sbattere sul bordo.
        let all = soft(c.sum).map { $0 - c.mean }, top: Double = max(16, (all.max() ?? 0) + 3), low: Double = min(-22, max(-40, (all.min() ?? 0) - 2))
        func Y(_ d: Double) -> Double { let t: Double = (top - min(top, max(low, d))) / (top - low); return H * t }
        func path(_ f: [Double], _ d: [Double], _ m: Double) -> Path { var p = Path(); for i in f.indices where f[i] <= 200 { let q = CGPoint(x: X(f[i]), y: Y(d[i] - m)); if p.isEmpty { p.move(to: q) } else { p.addLine(to: q) } }; return p }
        x.fill(Path(roundedRect: CGRect(x: l, y: Y(3), width: W, height: Y(-3) - Y(3)), cornerRadius: 5), with: .color(.blue.opacity(0.09)))
        if full {
            for d in [-10.0, 0, 10] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: s.width, y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text("\(Int(d))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for f in [20.0, 30, 50, 80] { x.draw(Text("\(Int(f))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: s.height), anchor: .bottom) }
            x.draw(Text("200 Hz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
        }
        if let r = store.referenceCurve { x.stroke(path(Sim.freqs, soft(r.sum), r.mean), with: .color(.gray), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round, dash: [5, 4])) }
        if let raw = store.measured { let m = soft(raw, 1), shift = Audio.level(Audio.mf, m) - Audio.level(Sim.freqs, c.sum); x.stroke(path(Audio.mf, m, c.mean + shift), with: .color(.orange), style: StrokeStyle(lineWidth: 2, lineJoin: .round)) }
        let shown = soft(c.sum), line = path(Sim.freqs, shown, c.mean); var area = line; area.addLine(to: CGPoint(x: s.width, y: H)); area.addLine(to: CGPoint(x: l, y: H)); area.closeSubpath()
        x.fill(area, with: .linearGradient(Gradient(colors: [.blue.opacity(0.22), .blue.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H)))
        x.stroke(line, with: .color(.blue), style: StrokeStyle(lineWidth: full ? 2.8 : 2.4, lineCap: .round, lineJoin: .round))
        if let k = cursor { let p = CGPoint(x: X(Sim.freqs[k]), y: Y(shown[k] - c.mean)); var v = Path(); v.move(to: CGPoint(x: p.x, y: 0)); v.addLine(to: CGPoint(x: p.x, y: H)); x.stroke(v, with: .color(.primary.opacity(0.35))); x.fill(Path(ellipseIn: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12)), with: .color(.white)); x.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)), with: .color(.blue)) }
    }
}
func num(_ v: Double, _ d: Int = 1) -> String { v.formatted(.number.precision(.fractionLength(0...d)).locale(Locale(identifier: "it_IT"))) }

struct FilterCurve: View {
    var passive: Passive
    var body: some View {
        Canvas { x, s in
            let l = 28.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b
            func X(_ f: Double) -> Double { l + W * log(f / 100) / log(200) }
            x.clip(to: Path(CGRect(x: 0, y: 0, width: s.width, height: s.height))); var y = x; y.clip(to: Path(CGRect(x: l, y: 0, width: W, height: H)))
            func Y(_ d: Double) -> Double { let t: Double = (3 - max(-70, d)) / 43; return 6 + (H - 6) * t }
            for d in [0.0, -20, -40] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: s.width, y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text("\(Int(d))").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for (f, t) in [(100.0, "100"), (1000, "1k"), (10000, "10k")] { x.draw(Text(t).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: s.height), anchor: f == 100 ? .bottomLeading : .bottom) }
            for (h, c) in [(false, Color.blue), (true, Color.orange)] { let ps = Audio.parts(passive, high: h); var p = Path(); for i in 0...140 { let f = 100 * pow(200, Double(i) / 140), q = CGPoint(x: X(f), y: Y(dB(Audio.ladder(ps, passive.ohm, f)))); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; y.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)) }
        }
        .accessibilityLabel(Text("Curva del crossover: blu woofer, arancio tweeter"))
    }
}
