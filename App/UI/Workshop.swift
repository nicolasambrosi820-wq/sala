import SceneKit
import SwiftUI

enum Shop: String, CaseIterable, Identifiable { case sub, casse; var id: String { rawValue }; var name: String { rawValue.capitalized } }

/// Catalogo di altoparlanti incluso nell'app.
enum Drivers {
    static let all: [Driver] = { guard let u = Bundle.main.url(forResource: "drivers", withExtension: "json"), let d = try? Data(contentsOf: u) else { return [] }; return (try? JSONDecoder().decode([Driver].self, from: d)) ?? [] }()
    static let brands = Array(Set(all.map(\.brand))).sorted()
    static let credit = "Dati di driver-base (github.com/JonathanDCohen/driver-base), licenza CC BY 4.0, presi dai siti dei produttori. Prima di comprare controlla la scheda."
}

/// Cassa smontabile in 3D.
final class BoxView: StageView {
    private var sig = "", open = 0.0, moving: [(SCNNode, SCNVector3, SIMD3<Double>, Int)] = [], step: Int?, framed = false, size = CGSize.zero, R = 1.0
    func show(_ b: Box, _ w: Woofer, _ f: Finish, tweeter: Bool, open o: Double, step s2: Int?) {
        let s = "\(b)\(w.sd)\(f)\(tweeter)"
        if s != sig { let first = sig.isEmpty; sig = s; build(b, w, f, tweeter); open = -1; if !first, framed { frame(animated: true) } }
        if let k = s2 { assemble(k); return }; if step != nil { step = nil; moving.forEach { $0.0.opacity = 1 }; open = -2 }
        guard o != open else { return }; let jump = open < 0; open = o
        SCNTransaction.begin(); SCNTransaction.animationDuration = jump ? 0 : 0.55; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        for m in moving { m.0.position = place(m, o) }
        SCNTransaction.commit()
    }
    private func place(_ m: (SCNNode, SCNVector3, SIMD3<Double>, Int), _ o: Double) -> SCNVector3 { SCNVector3(Double(m.1.x) + m.2.x * o, Double(m.1.y) + m.2.y * o, Double(m.1.z) + m.2.z * o) }
    /// I pezzi del passo entrano al loro posto, quelli dopo non si vedono ancora.
    private func assemble(_ k: Int) {
        guard step != k else { return }; step = k; open = -2
        SCNTransaction.begin(); SCNTransaction.disableActions = true
        for m in moving { let now = m.3 == k && k > 0; m.0.position = place(m, k == 0 || now ? 1 : 0); m.0.opacity = k == 0 || m.3 < k ? 1 : 0; if now { m.0.opacity = 0.01 } }
        SCNTransaction.commit(); SCNTransaction.flush(); guard k > 0 else { return }
        SCNTransaction.begin(); SCNTransaction.animationDuration = 1.1; SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        for m in moving where m.3 == k { m.0.position = place(m, 0); m.0.opacity = 1 }
        SCNTransaction.commit()
    }
    func frame(animated: Bool) { limits = 1...40; go(az: 0.6, el: 0.36, dist: fit(R), target: SIMD3(0, 0, 0), animated: animated) }
    override func layoutSubviews() { super.layoutSubviews(); if bounds.height > 60, bounds.size != size, !sig.isEmpty { size = bounds.size; let first = !framed; framed = true; frame(animated: !first) } }
    /// Tutto è scalato perché il lato più lungo misuri 2: luci e ombre restano uguali per ogni misura.
    private func build(_ b: Box, _ w: Woofer, _ f: Finish, _ tw: Bool) {
        world.childNodes.forEach { $0.removeFromParentNode() }; moving = []; let long = max(b.w, max(b.h, b.d)), k = 2 / long, W = b.w * k, H = b.h * k, D = b.d * k, t = b.t * k, m = Surf.finish(f), inner = Surf.textured(.wood, 0xD8B98E, 0.6, scale: 0.8), e = 0.75
        step = nil; func part(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double, _ d: SIMD3<Double>, _ order: Int) { n.position = SCNVector3(x, y, z); world.addChildNode(n); moving.append((n, n.position, d, order)) }
        func board(_ a: Double, _ h: Double, _ d: Double, _ mm: SCNMaterial) -> SCNNode { let n = SCNNode(); n.addChildNode(.box(a, h, d, 0.012, mm, 0, 0, 0)); return n }
        let front = board(W, H, t, m), dia = (w.sd / .pi).squareRoot() * 2 * 1.1 / 100, cone = SCNNode(), band = b.kind == .passabanda
        let dr = Objects3D.driver(min(dia, min(b.w, b.h) / 100 * 0.93 / 1.13), tweeter: false, .dark), sc = Float(k * 100); dr.scale = SCNVector3(sc, sc, sc); cone.addChildNode(dr); let mag = dia * k * 100 * 0.3; let motor = SCNNode.rod(mag, mag * 0.75, Surf.pbr(0x2A2B2F, 0.35, metal: 0.6), 0, 0, -mag * 1.25); motor.eulerAngles.x = .pi / 2; cone.addChildNode(motor)
        let low = b.kind == .chiusa && !tw ? 0.0 : tw ? -H * 0.12 : H * 0.12
        if !band { part(cone, 0, low, D / 2 + 0.003, SIMD3(0, 0, e * 1.7), 6) }
        if tw { let q = Objects3D.driver(0.027, tweeter: true, .dark); q.scale = SCNVector3(sc, sc, sc); let g = SCNNode(); g.addChildNode(q); part(g, 0, H * 0.33, D / 2 + 0.003, SIMD3(0, 0, e * 1.7), 6) }
        part(front, 0, 0, D / 2 - t / 2, SIMD3(0, 0, e), 4); part(board(W, H, t, m), 0, 0, -D / 2 + t / 2, SIMD3(0, 0, -e), 3)
        for s in [-1.0, 1] { part(board(t, H - 0.002, D - 2 * t, m), s * (W / 2 - t / 2), 0, 0, SIMD3(s * e, 0, 0), 1); part(board(W - 2 * t, t, D - 2 * t, m), 0, s * (H / 2 - t / 2), 0, SIMD3(0, s * e, 0), s < 0 ? 1 : 2) }
        if band { let z = -D / 2 + t + (D - 2 * t) * b.rear; part(board(W - 2 * t, H - 2 * t, t, inner), 0, 0, z, SIMD3(0, 0, 0), 2); part(cone, 0, 0, z + t / 2, SIMD3(0, 0, e * 0.35), 2) }
        for i in 0..<b.braces { // cornice: quattro listelli
            let y = H * (Double(i + 1) / Double(b.braces + 1) - 0.5) * (b.braces == 1 && !tw ? 0.9 : 1) - (b.braces == 1 ? H * 0.22 : 0), g = SCNNode(), a = W - 2 * t, d = D - 2 * t, l = min(a, d) * 0.18
            g.add(.box(a, t, l, 0.008, inner, 0, 0, d / 2 - l / 2), .box(a, t, l, 0.008, inner, 0, 0, -d / 2 + l / 2), .box(l, t, d - 2 * l, 0.008, inner, a / 2 - l / 2, 0, 0), .box(l, t, d - 2 * l, 0.008, inner, -a / 2 + l / 2, 0, 0)); part(g, 0, max(-H / 2 + 2.5 * t, y), 0, SIMD3(0, 0, 0), 2)
        }
        if b.kind == .reflex || band {
            let r = b.port / 2 * k, L = max(0.05, min(Audio.portLength(b) * k, D * 1.6)), black = Surf.pbr(0x1B1C1F, 0.45), n = max(1, b.ports)
            for i in 0..<n { let g = SCNNode(), tube = SCNNode(Mesh.lathe([(r * 1.22, 0.012), (r, 0), (r, -L)], black)); tube.eulerAngles.x = .pi / 2; g.addChildNode(tube); let hole = SCNMaterial(); hole.lightingModel = .constant; hole.diffuse.contents = UIColor(hex: 0x0B0B0C); let h = SCNNode(Mesh.lathe([(r * 0.99, -L * 0.6), (0.0001, -L * 0.6)], hole)); h.eulerAngles.x = .pi / 2; g.addChildNode(h); part(g, (Double(i) - Double(n - 1) / 2) * r * 2.8, band ? 0 : -H / 2 + r + 2 * t, D / 2 + 0.006, SIMD3(0, 0, e * 1.35), 4) }
        }
        R = hypot(W, hypot(H, D)) / 2 + e * 0.55
        if b.kind == .tromba { // la tromba distesa, vista com'è prima di piegarla
            let pr = Build.profile(b, steps: 30), q = pr.map { (($0.1 / .pi).squareRoot() * k, $0.0 * 100 * k) }, n = SCNNode(Mesh.lathe(q, Surf.finish(f))); n.eulerAngles.x = .pi / 2; part(n, 0, low, D / 2, SIMD3(0, 0, e), 7); R = max(R, (b.horn * 100 * k + D) / 2 * 1.05)
            for i in moving.indices { moving[i].1.z -= Float(b.horn * 100 * k / 2) }
        }
        aimSun(SIMD3(0, 0, 0), R * 1.5); scene?.rootNode.childNode(withName: "terra", recursively: false)?.isHidden = true
        let sh = Objects3D.blob(W, D, 0.5, 0.3); sh.position = SCNVector3(0, -H / 2 - 0.01, 0); world.addChildNode(sh)
    }
}
struct BoxStage: UIViewRepresentable {
    var box: Box, woofer: Woofer, finish: Finish, tweeter: Bool, open: Double, step: Int?, inset: Double, side: Double
    func makeUIView(context: Context) -> BoxView { let v = BoxView(); v.topInset = 100; v.setInset(inset, side: side, animated: false); return v }
    func updateUIView(_ v: BoxView, context: Context) { v.show(box, woofer, finish, tweeter: tweeter, open: open, step: step); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
}

struct BuildPanel: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var st = store
        let sub = store.shop == .sub, b = store.shopBox, w = store.shopWoofer, p = store.project
        PanelForm {
            Section { Picker("Cosa costruisci", selection: $st.shop) { ForEach(Shop.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented).listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear) }
            Section {
                HStack(spacing: 0) { fact("\(num(Audio.f3(w, b), 0)) Hz", "scende a"); fact("\(num(b.litres, 0)) l", "volume"); fact("\(num(Enclosure.maxSPL(w, b, sub ? 30 : 60, watt: b.watt).db, 0)) dB", "a \(sub ? 30 : 60) Hz") }.padding(.vertical, 6)
            }
            Section { NavigationLink { TemplatesPage(sub: sub) } label: { IconRow(title: "Progetti pronti", detail: "Parti da uno già calcolato", icon: "star.fill", color: .yellow) } }
            Section {
                NavigationLink { SpeakerStep(sub: sub) } label: { IconRow(title: "Altoparlante", detail: w.name, icon: "1.circle.fill") }
                NavigationLink { BoxStep(sub: sub) } label: { IconRow(title: "Cassa", detail: "\(b.kind.name), \(num(b.w)) × \(num(b.h)) × \(num(b.d)) cm", icon: "2.circle.fill", color: .orange) }
                if !sub { NavigationLink { CrossoverForm() } label: { IconRow(title: "Crossover", detail: "\(num(p.passive.fc, 0)) Hz, \(p.passive.slope.name)", icon: "3.circle.fill", color: .green) } }
                NavigationLink { CutPanel(sub: sub) } label: { IconRow(title: "Legno e tagli", detail: "\(b.wood.name), \(num(b.t * 10, 0)) mm", icon: sub ? "3.circle.fill" : "4.circle.fill", color: .purple) }
                NavigationLink { AssemblyPage(sub: sub) } label: { IconRow(title: "Montaggio", detail: done == 0 ? "Passo per passo" : "Passo \(done + 1) di 8", icon: sub ? "4.circle.fill" : "5.circle.fill", color: .teal) }
                NavigationLink { ResultStep(sub: sub) } label: { IconRow(title: "Come suona", detail: "Grafici e limiti", icon: "waveform", color: .gray) }
            }
            Section { if used { Label("È nella stanza", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } else { MainButton(title: "Mettilo nella stanza", icon: "square.and.arrow.down") { use() } } }
        }
    }
    private var done: Int { store.shop == .sub ? store.project.stepSub : store.project.stepMain }
    private func fact(_ v: String, _ t: String) -> some View { VStack(spacing: 2) { Text(v).font(.title3.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7); Text(t).font(.footnote).foregroundStyle(Color.secondary) }.frame(maxWidth: .infinity) }
    private var used: Bool { let p = store.project; return store.shop == .sub ? p.subModel == nil && !p.subs.isEmpty : p.speaker == p.mainLook }
    private func use() { let sub = store.shop == .sub; store.edit { p in if sub { p.subModel = nil; if p.subs.isEmpty { p.subs.append(Sub(x: p.room.bounds.x1, y: p.room.bounds.y0)) } } else { p.speaker = p.mainLook }; p.tidy() } }
}
struct TemplatesPage: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Page(title: "Progetti pronti") {
            Section { ForEach(Template.all.filter { $0.sub == sub }) { t in
                Button { withAnimation { store.edit { p in _ = t.apply(&p, Drivers.all) } }; dismiss() } label: { VStack(alignment: .leading, spacing: 3) { HStack { Text(t.name).font(.headline); Spacer(); Text("\(t.kind.name), \(num(t.litres, 0)) l").font(.subheadline).foregroundStyle(Color.secondary) }; Text(t.info).font(.subheadline).foregroundStyle(Color.secondary) }.foregroundStyle(Color.primary).padding(.vertical, 4).contentShape(.rect) }.buttonStyle(.plain)
            } } footer: { Text("Sostituisce quello che hai in Officina, la stanza non cambia. Misure calcolate dall'app: prima di tagliare fai una prova a secco.") }
            Section("Per ispirarti") {
                link("Paul Carmody, piani gratuiti", "https://www.sites.google.com/site/undefinition/diy2"); link("Trombe per bassi, raccolta diyAudio", "https://www.diyaudio.com/archive/oldwiki/index.php@page=Bass+Horn+projects+online.html"); link("Galleria di progetti Parts Express", "https://projectgallery.parts-express.com/category/speaker-projects")
            }
        }
    }
    @ViewBuilder private func link(_ t: String, _ u: String) -> some View { if let u = URL(string: u) { Link(destination: u) { Label(t, systemImage: "safari") } } }
}
struct AssemblyPage: View {
    let sub: Bool
    @Environment(Store.self) private var store
    private var key: WritableKeyPath<Project, Int> { sub ? \.stepSub : \.stepMain }
    var body: some View {
        let all = Build.steps(store.shopBox, main: !sub), k = min(all.count - 1, max(0, store.project[keyPath: key]))
        Page(title: "Montaggio") {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 5) { ForEach(all.indices, id: \.self) { i in Capsule().fill(i <= k ? Color.blue : Color.primary.opacity(0.1)).frame(height: 5) } }
                    Text("Passo \(k + 1) di \(all.count)").font(.subheadline).foregroundStyle(Color.secondary)
                    Text(all[k].title).font(.title3.weight(.semibold)); Text(all[k].text)
                }
                .padding(.vertical, 6)
            }
            Section {
                HStack(spacing: 12) {
                    Button { go(k - 1) } label: { Label("Indietro", systemImage: "chevron.left").frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glass).disabled(k == 0)
                    Button { go(k + 1) } label: { Label(k == all.count - 1 ? "Finito" : "Fatto", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 34) }.buttonStyle(.glassProminent).disabled(k == all.count - 1)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)).listRowBackground(Color.clear)
            } footer: { Text("Il passo resta salvato nel progetto.") }
        }
        .onAppear { store.step = k }.onDisappear { store.step = nil }.sensoryFeedback(.impact(weight: .medium), trigger: k)
    }
    private func go(_ i: Int) { guard i >= 0, i < 8 else { return }; withAnimation { store.edit("passo") { $0[keyPath: key] = i } }; store.step = i }
}
struct SpeakerStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    var body: some View {
        let w = store.shopWoofer
        Page(title: "Altoparlante") {
            Section { LabeledContent("In uso") { Text(w.name).lineLimit(1) }; NavigationLink("Parametri") { WooferPanel(key: sub ? \.woofer : \.mainWoofer) } }
            Section {
                NavigationLink { ChooserPanel(sub: sub) } label: { IconRow(title: "Consigliami il migliore", detail: "In base alla tua stanza", icon: "wand.and.sparkles") }
                NavigationLink { DriverList(sub: sub) } label: { IconRow(title: "Catalogo", detail: "\(Drivers.all.count) altoparlanti", icon: "magnifyingglass", color: .gray) }
                if !sub { NavigationLink { TweeterList() } label: { IconRow(title: "Tweeter", detail: store.project.tweeter, icon: "circle.circle", color: .orange) } }
            }
        }
    }
}
struct BoxStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer
        Page(title: "Cassa") {
            Section {
                Picker("Tipo", selection: store.bind(bk.appending(path: \.kind))) { ForEach(BoxKind.allCases) { Text($0.name).tag($0) } }.pickerStyle(.menu)
                BuildCurve(woofer: w, box: b, graph: .risposta, top: sub ? 200 : 1000).frame(height: 130)
            } footer: { Text(b.kind.info) }
            Section { MainButton(title: "Calcola le misure giuste", icon: "ruler") { withAnimation { store.edit { $0[keyPath: bk] = Build.auto(b, w) } } } }
            Section("Misure esterne") { row("Larghezza", "cm", \.w, 12...150); row("Altezza", "cm", \.h, 12...200); row("Profondità", "cm", \.d, 12...150); row("Litri occupati dentro", "l", \.loss, 0...80) }
            if b.kind == .reflex || b.kind == .passabanda { Section("Tubo") { row("Accordo", "Hz", \.fb, 12...120); row("Diametro", "cm", \.port, 3...25); Stepper("Tubi: \(b.ports)", value: store.bind(bk.appending(path: \.ports)), in: 1...4); LabeledContent("Lunghezza", value: Audio.portLength(b) > 1 ? "\(num(Audio.portLength(b))) cm" : "troppo stretto"); if b.kind == .passabanda { SliderRow(label: "Volume dietro il cono", text: "\(num(b.rear * 100, 0)) %", value: store.bind(bk.appending(path: \.rear)), range: 0.2...0.8, step: 0.05) } } }
            if b.kind == .tromba {
                Section { row("Gola", "cm²", \.throat, 20...3000); row("Bocca", "cm²", \.mouth, 200...20000); row("Lunghezza", "m", \.horn, 0.3...8); NavigationLink("Sezione ogni tratto") { Page(title: "Sezione") { Section { ForEach(Build.profile(b), id: \.0) { q in LabeledContent("A \(num(q.0, 2)) m", value: "\(num(q.1, 0)) cm²") } } } } } header: { Text("Tromba") } footer: { Text("Guida bene da circa \(num(Build.hornLimit(b), 0)) Hz in su. Le misure sopra sono della camera dietro il cono.") }
            }
        }
    }
    private func row(_ t: String, _ u: String, _ k: WritableKeyPath<Box, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: u, value: store.number(bk.appending(path: k), r), digits: 1, range: r) }
}
struct ResultStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @State private var graph = Graph.risposta
    init(sub: Bool) { self.sub = sub }
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer
        Page(title: "Come suona") {
            Section {
                Picker("Grafico", selection: $graph) { ForEach(Graph.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                BuildCurve(woofer: w, box: b, graph: graph, top: sub ? 200 : 1000).frame(height: 165)
            } footer: { Text(graph.info) }
            results(b, w)
        }
    }
    @ViewBuilder private func results(_ b: Box, _ w: Woofer) -> some View {
        let lo = sub ? 15.0 : 40.0, fs = (0...60).map { lo * pow(10, Double($0) / 60) }, v = (b.watt * w.re).squareRoot(), pts = fs.map { Enclosure.at(w, b, $0, volts: v) }, x = pts.map(\.mm).max() ?? 0, air = pts.map(\.air).max() ?? 0, L = Audio.portLength(b), vent = b.kind == .reflex || b.kind == .passabanda, ref = sub ? 30.0 : 60, top = Enclosure.maxSPL(w, b, ref, watt: b.watt)
        Section {
            LabeledContent("Scende fino a", value: "\(num(Audio.f3(w, b), 0)) Hz")
            LabeledContent("Volume utile", value: "\(num(b.litres, 0)) litri")
            LabeledContent("Livello a \(num(ref, 0)) Hz, a 1 m", value: "\(num(top.db, 0)) dB")
            LabeledContent("Si ferma per", value: top.limit == "corsa" ? "corsa del cono" : top.limit == "tubo" ? "aria nel tubo" : "potenza")
            LabeledContent("Corsa massima") { Text("\(num(x)) di \(num(w.xmax)) mm").foregroundStyle(x > w.xmax ? Color.orange : Color.secondary) }
            if vent { LabeledContent("Lunghezza del tubo") { Text(L > 1 ? "\(num(L)) cm" : "Tubo troppo stretto").foregroundStyle(L > 1 && L < b.d - 2 * b.t - b.port ? Color.secondary : Color.orange) }; LabeledContent("Aria nel tubo") { Text("\(num(air, 0)) m/s").foregroundStyle(air > 20 ? Color.orange : Color.secondary) } }
            NumberRow(label: "Potenza dell'ampli", unit: "W", value: store.number(bk.appending(path: \.watt), 1...5000), digits: 0, range: 1...5000)
        } footer: {
            let warn = [x > w.xmax ? "Il cono esce dalla sua corsa: meno potenza, cassa più piccola o filtro in basso." : nil, vent && air > 20 ? "Il tubo soffia: fallo più largo o mettine due." : nil, vent && L >= b.d - 2 * b.t - b.port ? "Il tubo non ci sta dritto: serve un gomito o un diametro più piccolo." : nil].compactMap { $0 }
            if !warn.isEmpty { Text(warn.joined(separator: " ")).foregroundStyle(Color.orange) }
        }
    }
}
enum Graph: String, CaseIterable, Identifiable {
    case risposta, massimo, corsa, impedenza
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var info: String { switch self { case .risposta: "Quanto suona a ogni frequenza, senza la stanza."; case .massimo: "Il livello più alto prima di superare corsa, potenza o aria nel tubo, a 1 metro sul pavimento."; case .corsa: "Quanto si muove il cono alla potenza scelta. La riga arancio è il suo limite."; case .impedenza: "Il carico che vede l'amplificatore, in ohm." } }
}
struct BuildCurve: View {
    var woofer: Woofer, box: Box, graph: Graph, top: Double
    var body: some View {
        let n = 120, v = (box.watt * woofer.re).squareRoot(), fs = (0...n).map { 10 * pow(top / 10, Double($0) / Double(n)) }
        let y: [Double] = fs.map { f in switch graph { case .risposta: dB(Audio.response(woofer, box, f).abs); case .massimo: Enclosure.maxSPL(woofer, box, f, watt: box.watt).db; case .corsa: Enclosure.at(woofer, box, f, volts: v).mm; case .impedenza: Enclosure.at(woofer, box, f, volts: 1).ohm } }
        let peak = y.max() ?? 1, r: (Double, Double, Double) = graph == .risposta ? (-24, max(6, (peak / 6).rounded(.up) * 6), 6) : graph == .massimo ? ((peak / 10).rounded(.up) * 10 - 40, (peak / 10).rounded(.up) * 10, 10) : graph == .corsa ? (0, max(woofer.xmax * 1.25, peak * 1.05), nice(max(woofer.xmax * 1.25, peak))) : (0, peak * 1.08, nice(peak))
        Canvas { x, s in
            let l = 32.0, b = 20.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - b
            func X(_ f: Double) -> Double { l + W * log(f / 10) / log(top / 10) }
            func Y(_ d: Double) -> Double { let t: Double = (r.1 - d) / (r.1 - r.0); return 6 + (H - 6) * t }
            var q = r.0; while q <= r.1 + 0.001 { var p = Path(); p.move(to: CGPoint(x: l, y: Y(q))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(q))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text(num(q, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(q)), anchor: .trailing); q += r.2 }
            for f in top > 300 ? [20.0, 50, 100, 300] : [20.0, 40, 80] { x.draw(Text(num(f, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }; x.draw(Text("\(num(top, 0)) Hz").font(.caption).foregroundStyle(.secondary), at: CGPoint(x: s.width, y: s.height), anchor: .bottomTrailing)
            if graph == .corsa { var p = Path(); p.move(to: CGPoint(x: l, y: Y(woofer.xmax))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(woofer.xmax))); x.stroke(p, with: .color(.orange), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
            var c = x; c.clip(to: Path(CGRect(x: l, y: 0, width: W, height: H + 1))); var p = Path(); for i in fs.indices { let z = CGPoint(x: X(fs[i]), y: Y(y[i])); if i == 0 { p.move(to: z) } else { p.addLine(to: z) } }; c.stroke(p, with: .color(.blue), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
        }
        .accessibilityLabel(Text(graph.info))
    }
    private func nice(_ m: Double) -> Double { let e = pow(10, floor(log10(max(0.1, m / 4)))), k = m / 4 / e; return (k < 1.5 ? 1 : k < 3.5 ? 2 : k < 7.5 ? 5 : 10) * e }
}

struct CutPanel: View {
    let sub: Bool
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    private var box: Box { store.project[keyPath: bk] }
    init(sub: Bool) { self.sub = sub }
    @Environment(Store.self) private var store
    @State private var price = 0.0
    @State private var sw = 250.0
    @State private var sh = 125.0
    var body: some View {
        let n = sub ? max(1, store.project.subs.count) : 2, ps = Build.pieces(box), l = Build.layout(ps, copies: n, sheet: (sw, sh))
        PanelForm {
            Section {
                Picker("Legno", selection: store.bind(bk.appending(path: \.wood))) { ForEach(Wood.allCases) { Text($0.name).tag($0) } }
                Picker("Spessore", selection: store.bind(bk.appending(path: \.t))) { ForEach([1.2, 1.5, 1.8, 1.9, 2.2, 2.5, 3.0], id: \.self) { Text("\(num($0 * 10, 0)) mm").tag($0) } }
                Stepper("Rinforzi: \(box.braces)", value: store.bind(bk.appending(path: \.braces)), in: 0...4)
            } footer: { Text(box.wood.info) }
            Section { ForEach(ps) { p in LabeledContent("\(p.n * n) × \(p.name)", value: "\(num(p.w)) × \(num(p.h)) cm") } } header: { Text("Pezzi per \(n) \(n == 1 ? "cassa" : "casse")") } footer: { Text(box.kind == .tromba ? "Solo la camera dietro il cono. Le pieghe della tromba vanno disegnate sullo spazio che hai, seguendo la tabella delle sezioni." : "Misure con fronte e retro a tutta larghezza. Il foro si prende dalla scheda dell'altoparlante.") }
            Section {
                ForEach(l.sheets.indices, id: \.self) { i in VStack(alignment: .leading, spacing: 8) { Text("Foglio \(i + 1)").font(.subheadline.weight(.semibold)); SheetView(spots: l.sheets[i], w: sw, h: sh) }.padding(.vertical, 4) }
                if !l.tooBig.isEmpty { Label("Non entra nel foglio: \(l.tooBig.joined(separator: ", "))", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                NumberRow(label: "Lato lungo", unit: "cm", value: $sw, digits: 0, range: 50...400, quick: [122, 244, 250, 280]); NumberRow(label: "Lato corto", unit: "cm", value: $sh, digits: 0, range: 30...250, quick: [61, 122, 125, 207])
            } header: { Text("Come tagliare") } footer: { Text("Conta 4 mm di lama per ogni taglio.") }
            Section("Spesa e peso") {
                NumberRow(label: "Prezzo di un foglio", unit: "€", value: $price, zero: "Da scrivere"); if price > 0 { LabeledContent("Legno", value: "\(num(price * Double(l.sheets.count), 2)) €") }
                LabeledContent("Peso del legno, per cassa", value: "\(num(Build.weight(box))) kg")
            }
            Section("Altro materiale, per cassa") { ForEach(Build.extras(box), id: \.0) { e in LabeledContent(e.0, value: e.1) } }
            Section { ShareLink("Condividi la distinta", item: text(ps, l.sheets.count, n)) }
        }
        .navigationTitle("Legno e tagli").navigationBarTitleDisplayMode(.inline)
    }
    private func text(_ ps: [Build.Piece], _ sheets: Int, _ n: Int) -> String { "DISTINTA DI TAGLIO\n\(box.wood.name), \(num(box.t * 10)) mm, \(sheets) fogli da \(num(sw, 0)) × \(num(sh, 0)) cm\n\n" + ps.map { "\($0.n * n) × \($0.name): \(num($0.w)) × \(num($0.h)) cm" }.joined(separator: "\n") + "\n\nPer ogni cassa:\n" + Build.extras(box).map { "\($0.0): \($0.1)" }.joined(separator: "\n") }
}
struct SheetView: View {
    var spots: [Build.Spot], w: Double, h: Double
    var body: some View {
        Canvas { x, s in
            let k = Double(s.width) / w, c: [Color] = [.blue, .orange, .green, .purple, .teal, .pink]; let names = spots.reduce(into: [String]()) { if !$0.contains($1.piece) { $0.append($1.piece) } }
            x.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w * k, height: h * k), cornerRadius: 4), with: .color(Color(uiColor: UIColor(hex: 0xEFE3D0))))
            for q in spots {
                let r = CGRect(x: q.x * k + 0.5, y: q.y * k + 0.5, width: q.w * k - 1, height: q.h * k - 1), col = c[(names.firstIndex(of: q.piece) ?? 0) % c.count]
                x.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(col.opacity(0.28))); x.stroke(Path(roundedRect: r, cornerRadius: 3), with: .color(col), lineWidth: 1)
                if r.width > 44, r.height > 26 { x.draw(Text("\(num(q.w, 0)) × \(num(q.h, 0))").font(.caption2.weight(.semibold)), at: CGPoint(x: r.midX, y: r.midY)) }
            }
        }
        .aspectRatio(w / max(1, h), contentMode: .fit).accessibilityLabel(Text("Disposizione dei pezzi sul foglio"))
    }
}

struct ChooserPanel: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @State private var wish = Wish()
    @State private var picks: [Pick]?
    @State private var busy = false
    @State private var ready = false
    var body: some View {
        PanelForm {
            Section {
                NumberRow(label: "Litri al massimo", unit: "l", value: $wish.litres, digits: 0, range: 3...400)
                SliderRow(label: "Deve scendere a", text: "\(num(wish.low, 0)) Hz", value: $wish.low, range: sub ? 15...60 : 35...120, step: 1)
                SliderRow(label: "Diametro massimo", text: "\(num(wish.maxInch)) pollici", value: $wish.maxInch, range: 4...21, step: 0.5)
                NumberRow(label: "Potenza dell'ampli", unit: "W", value: $wish.amp, digits: 0, range: 5...3000)
                Picker("Cassa", selection: $wish.kind) { Text("La migliore").tag(BoxKind?.none); Text("Chiusa").tag(BoxKind?.some(.chiusa)); Text("Reflex").tag(BoxKind?.some(.reflex)) }
                Picker("Marca", selection: $wish.brand) { Text("Tutte").tag(String?.none); ForEach(Drivers.brands, id: \.self) { Text($0).tag(String?.some($0)) } }
                NumberRow(label: "Prezzo massimo", unit: "€", value: Binding(get: { wish.budget ?? 0 }, set: { wish.budget = $0 > 0 ? $0 : nil }), digits: 0, zero: "Libero")
            } header: { Text("Cosa cerchi") } footer: { Text("I prezzi cambiano ogni giorno, quindi non sono inclusi: li scrivi tu nella scheda di ogni altoparlante e il filtro usa quelli.") }
            Section { MainButton(title: busy ? "Li provo tutti" : "Trova i migliori", icon: "wand.and.sparkles", busy: busy, action: run) }
            if let r = picks {
                Section { if r.isEmpty { Text("Nessuno ci riesce. Dai più litri o alza la frequenza.").foregroundStyle(.secondary) }; ForEach(r) { q in NavigationLink { DriverDetail(driver: q.driver, sub: sub, pick: q) } label: { PickRow(pick: q, price: store.project.prices[q.driver.id]) } } } header: { Text("Consigliati, dal migliore") } footer: { Text("Per ognuno ho provato casse diverse e calcolato quanto forte suona nel tuo punto d'ascolto. " + Drivers.credit) }
            }
        }
        .navigationTitle("Consigliami").navigationBarTitleDisplayMode(.inline)
        .onAppear { guard !ready else { return }; ready = true; wish.sub = sub; if !sub { wish.litres = 15; wish.low = 50; wish.maxInch = 7; wish.amp = 80 } }
        .onChange(of: wish) { _, _ in picks = nil }
    }
    private func run() { busy = true; let w = wish, p = store.project, s = store.solution; DispatchQueue.global(qos: .userInitiated).async { let r = Chooser.pick(Drivers.all, w, prices: p.prices, gain: Chooser.roomGain(p, s)); DispatchQueue.main.async { busy = false; withAnimation { picks = r } } } }
}
struct PickRow: View {
    var pick: Pick, price: Double?
    var body: some View { VStack(alignment: .leading, spacing: 3) { HStack { Text(pick.driver.name).fontWeight(.medium).lineLimit(1); Spacer(); if let c = price { Text("\(num(c, 0)) €").foregroundStyle(.secondary) } }; Text("\(num(pick.driver.inches)) pollici, \(pick.box.kind.name.lowercased()) da \(num(pick.box.litres, 0)) l").font(.subheadline).foregroundStyle(.secondary); Text("Scende a \(num(pick.f3, 0)) Hz, \(num(pick.db, 0)) dB dove ascolti").font(.subheadline).foregroundStyle(.secondary) }.padding(.vertical, 2) }
}
struct DriverDetail: View {
    let driver: Driver, sub: Bool
    var pick: Pick?
    @Environment(Store.self) private var store
    @State private var done = false
    var body: some View {
        let d = driver
        PanelForm {
            if let q = pick, let w = d.woofer { Section { BuildCurve(woofer: w, box: q.box, graph: .risposta, top: sub ? 200 : 1000).frame(height: 150); LabeledContent("Cassa", value: "\(q.box.kind.name), \(num(q.box.litres, 0)) litri"); LabeledContent("Scende fino a", value: "\(num(q.f3, 0)) Hz"); if q.box.kind == .reflex { LabeledContent("Accordo", value: "\(num(q.box.fb, 0)) Hz") }; LabeledContent("Livello dove ascolti", value: "\(num(q.db, 0)) dB") } header: { Text("Nella tua stanza") } }
            Section { if d.woofer != nil { Button(done ? "In uso" : "Usa questo altoparlante", systemImage: done ? "checkmark" : "plus") { use() }.fontWeight(.semibold) } else { Text("Il produttore non pubblica tutti i parametri: non si può simulare.").foregroundStyle(.secondary) } }
            Section("Prezzo") {
                NumberRow(label: "Quanto costa", unit: "€", value: Binding(get: { store.project.prices[d.id] ?? 0 }, set: { v in store.edit("prezzo") { $0.prices[d.id] = v > 0 ? v : nil } }), zero: "Da scrivere")
                if let u = search { Link(destination: u) { Label("Cerca il prezzo", systemImage: "cart") } }
                if let u = d.url.flatMap(URL.init(string:)) { Link(destination: u) { Label("Scheda del produttore", systemImage: "doc.text") } }
            }
            Section { ForEach(rows, id: \.0) { r in LabeledContent(r.0, value: r.1) } } header: { Text("Dati") } footer: { Text(Drivers.credit) }
        }
        .navigationTitle(d.model).navigationBarTitleDisplayMode(.inline)
    }
    private var search: URL? { var c = URLComponents(string: "https://www.google.com/search"); c?.queryItems = [URLQueryItem(name: "q", value: driver.name + " prezzo"), URLQueryItem(name: "tbm", value: "shop")]; return c?.url }
    private var rows: [(String, String)] {
        let d = driver, v: [(String, Double?, String, Int)] = [("Diametro", d.mm > 0 ? d.inches : nil, "pollici", 1), ("Impedenza", d.ohm, "Ω", 0), ("Fs", d.fs, "Hz", 1), ("Qts", d.qts, "", 2), ("Vas", d.vas, "l", 1), ("Sd", d.sd, "cm²", 0), ("Xmax", d.xmax, "mm", 1), ("Potenza AES", d.pe, "W", 0), ("Sensibilità", d.sens, "dB", 1), ("Arriva fino a", d.hi, "Hz", 0), ("Foro", d.hole, "mm", 0), ("Diametro esterno", d.out, "mm", 0), ("Profondità", d.depth, "mm", 0), ("Peso", d.kg, "kg", 1)]
        return v.compactMap { r in r.1.map { (r.0, num($0, r.3) + (r.2.isEmpty ? "" : " " + r.2)) } }
    }
    private func use() { guard let w = driver.woofer else { return }; store.edit { p in if sub { p.woofer = w; p.box = pick?.box ?? Build.auto(p.box, w) } else { p.mainWoofer = w; p.mainBox = pick?.box ?? Build.auto(p.mainBox, w) }; p.tidy() }; done = true }
}
struct DriverList: View {
    let sub: Bool
    @State private var query = ""
    @State private var brand: String?
    @State private var full = true
    var body: some View {
        let words = query.lowercased().split(separator: " "), r = Drivers.all.filter { d in (brand == nil || d.brand == brand) && (!full || d.woofer != nil) && (words.isEmpty || { let n = d.name.lowercased(); return words.allSatisfy { n.contains($0) } }()) }
        PanelForm {
            Section { Picker("Marca", selection: $brand) { Text("Tutte").tag(String?.none); ForEach(Drivers.brands, id: \.self) { Text($0).tag(String?.some($0)) } }; Toggle("Solo quelli che si possono simulare", isOn: $full) }
            Section { ForEach(r) { d in NavigationLink { DriverDetail(driver: d, sub: sub) } label: { VStack(alignment: .leading, spacing: 2) { Text(d.name).lineLimit(1); Text(line(d)).font(.subheadline).foregroundStyle(.secondary) } } } } header: { Text("\(r.count) altoparlanti") } footer: { Text(Drivers.credit) }
        }
        .searchable(text: $query, prompt: "Marca o modello").navigationTitle("Catalogo").navigationBarTitleDisplayMode(.inline)
    }
    private func line(_ d: Driver) -> String { ([d.mm > 0 ? "\(num(d.inches)) pollici" : nil, d.ohm.map { "\(num($0, 0)) Ω" }, d.fs.map { "Fs \(num($0, 0)) Hz" }, d.sens.map { "\(num($0, 0)) dB" }] as [String?]).compactMap { $0 }.joined(separator: ", ") }
}
struct TweeterList: View {
    @Environment(Store.self) private var store
    @State private var query = ""
    var body: some View {
        let r = Drivers.all.filter { $0.kind == "tweeter" && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
        PanelForm { Section { ForEach(r) { d in Button { store.edit { $0.tweeter = d.name } } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(d.name).foregroundStyle(Color.primary); Text((["\(num(d.mm, 0)) mm", d.sens.map { "\(num($0, 0)) dB" }, d.lo.map { "da \(num($0, 0)) Hz" }] as [String?]).compactMap { $0 }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Color.secondary) }; Spacer(); if store.project.tweeter == d.name { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.blue) } }.contentShape(.rect) }.buttonStyle(.plain) } } footer: { Text("Sceglilo con una sensibilità uguale o un po' più alta del woofer. " + Drivers.credit) } }
            .searchable(text: $query, prompt: "Marca o modello").navigationTitle("Tweeter").navigationBarTitleDisplayMode(.inline)
    }
}
