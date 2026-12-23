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
        world.childNodes.forEach { $0.removeFromParentNode() }; moving = []; let long = max(b.w, max(b.h, b.d)), k = 2 / long, W = b.w * k, H = b.h * k, D = b.d * k, t = b.t * k, m = Objects3D.paint(f), inner = Surf.textured(.wood, 0xD8B98E, 0.6, scale: 0.8), e = 0.75
        step = nil; func part(_ n: SCNNode, _ x: Double, _ y: Double, _ z: Double, _ d: SIMD3<Double>, _ order: Int) { n.position = SCNVector3(x, y, z); world.addChildNode(n); moving.append((n, n.position, d, order)) }
        func board(_ a: Double, _ h: Double, _ d: Double, _ mm: SCNMaterial) -> SCNNode { let n = SCNNode(); n.addChildNode(.box(a, h, d, 0.012, mm, 0, 0, 0)); return n }
        let dia = (w.sd / .pi).squareRoot() * 2 * 1.1 / 100, cone = SCNNode(), band = b.kind == .passabanda
        let dr = Objects3D.driver(min(dia, min(b.w, b.h) / 100 * 0.93 / 1.13), nil, Brand(cone: 0x3A3C41)), sc = Float(k * 100); dr.scale = SCNVector3(sc, sc, sc); cone.addChildNode(dr); let mag = dia * k * 100 * 0.3; let motor = SCNNode.rod(mag, mag * 0.75, Surf.pbr(0x2A2B2F, 0.35, metal: 0.6), 0, 0, -mag * 1.25); motor.eulerAngles.x = .pi / 2; cone.addChildNode(motor)
        let plan = Build.drawings(b, w, main: tw), spot = plan[0].cuts.first { $0.id == "cono" }, low: Double = ((spot?.y ?? b.h / 2) - b.h / 2) * k, sunk = b.sink > 0 ? 0.004 : 0
        let hollow = SCNMaterial(); hollow.lightingModel = .constant; hollow.diffuse.contents = UIColor(hex: 0x1A1714)
        /// I fori si vedono smontando: scuri dalle due parti del pannello, svasatura più chiara.
        func punch(_ n: SCNNode, _ d: Build.Drawing) { for c in d.cuts { let x: Double = (c.x - d.w / 2) * k, y: Double = (c.y - d.h / 2) * k; for s in c.deep > 0 ? [1.0] : [-1.0, 1] { let z: Double = s * (t / 2 + (c.deep > 0 ? 0.0012 : 0.002)); if c.round { let q = SCNNode(Mesh.lathe([(c.w / 2 * k, 0), (0.0001, 0)], c.deep > 0 ? Surf.pbr(0x8A6A48, 0.8) : hollow), x, y, z); q.eulerAngles.x = .pi / 2; n.addChildNode(q) } else { n.addChildNode(.box(c.w * k, c.h * k, 0.002, 0.0005, hollow, x, y, z)) } } } }
        // Il frontale ha i buchi veri: il cono si vede scendere dentro.
        let through = plan[0].cuts.filter { $0.deep == 0 }.map { c -> Mesh.Hole in let r = c.id == "cono" ? min(c.w / 2, min(dia, min(b.w, b.h) / 100 * 0.93 / 1.13) * 54.5) : c.w / 2; return Mesh.Hole(x: (c.x - b.w / 2) * k, y: c.y * k, a: r * k, b: (c.round ? r : c.h / 2) * k, square: !c.round) }.sorted { $0.y < $1.y }, clean = through.count < 2 || W <= H * 1.25 && zip(through, through.dropFirst()).allSatisfy { $0.y + $0.b <= $1.y - $1.b }
        let front = SCNNode(), slab = Mesh.shell(W, H, t, 0.012, clean ? through : [], Objects3D.paint(f), Objects3D.paint(f)); slab.position.y = Float(-H / 2); front.addChildNode(slab); if !clean { punch(front, plan[0]) }
        if !band { part(cone, 0, low, D / 2 + 0.003 - sunk, SIMD3(0, 0, e * 1.7), 6) }
        if tw { let q = Objects3D.driver(0.027, .dome, Brand()); q.scale = SCNVector3(sc, sc, sc); let g = SCNNode(); g.addChildNode(q); part(g, 0, ((plan[0].cuts.first { $0.id == "tweeter" }?.y ?? b.h * 0.83) - b.h / 2) * k, D / 2 + 0.003, SIMD3(0, 0, e * 1.7), 6) }
        part(front, 0, 0, D / 2 - t / 2, SIMD3(0, 0, e), 4); let rearBoard = board(W, H, t, m), kit = plan[1].cuts[0], kx: Double = (kit.x - b.w / 2) * k, ky: Double = (kit.y - b.h / 2) * k; punch(rearBoard, plan[1]); part(rearBoard, 0, 0, -D / 2 + t / 2, SIMD3(0, 0, -e), 3)
        let plate = SCNNode(), dark = Surf.pbr(0x1D1E21, 0.45), gold = Surf.pbr(0xDDB45C, 0.24, metal: 0.95)
        switch b.back {
        case .vaschetta:
            let r = kit.w / 2 * k; let cup = SCNNode(Mesh.lathe([(r * 1.25, 0.004), (r * 1.25, 0.012), (r * 0.98, 0.014), (r * 0.9, -0.03), (0.0001, -0.03)], dark)); cup.eulerAngles.x = -.pi / 2; plate.addChildNode(cup)
            for (sx, c) in [(-1.0, UInt32(0xC0392B)), (1, 0x222222)] { let post = SCNNode.rod(r * 0.2, r * 0.5, gold, sx * r * 0.38, 0, 0.012), cap = SCNNode.rod(r * 0.26, r * 0.3, Surf.pbr(c, 0.4), sx * r * 0.38, 0, -r * 0.24); post.eulerAngles.x = .pi / 2; cap.eulerAngles.x = .pi / 2; plate.add(post, cap) }
        case .piastra:
            let a = kit.w * k * 1.1, h = kit.h * k * 1.1; plate.add(.box(a, h, 0.014, 0.006, dark, 0, 0, -0.007), .box(a * 0.86, h * 0.86, 6 * k, 0.01, Surf.pbr(0x55585E, 0.5), 0, 0, 3 * k + t))
            for i in 0..<9 { plate.addChildNode(.box(a * 0.028, h * 0.5, 0.03, 0.002, Surf.pbr(0x3A3C41, 0.35, metal: 0.7), a * (Double(i) - 4) * 0.075, h * 0.17, -0.026)) }
            for i in 0..<3 { let n = SCNNode.rod(a * 0.055, 0.04, Surf.pbr(0xB9BDC3, 0.25, metal: 0.9), a * (Double(i) - 1) * 0.24, -h * 0.26, -0.03); n.eulerAngles.x = .pi / 2; plate.addChildNode(n) }
        case .passante: let n = SCNNode.rod(1.1 * k, 2 * k, dark, 0, 0, -k); n.eulerAngles.x = .pi / 2; plate.addChildNode(n)
        }
        part(plate, kx, ky, -D / 2 - 0.002, SIMD3(0, 0, -e * 1.5), 5)
        for s in [-1.0, 1] { let flank = board(t, H - 0.002, D - 2 * t, m); if b.joint == .fresata { for y in Build.braceHeights(b, w, main: tw) { flank.addChildNode(.box(0.003, t, D - 2 * t, 0.0005, Surf.pbr(0x6B4F33, 0.85), -s * (t / 2 + 0.0005), (y - b.h / 2) * k, 0)) } }; part(flank, s * (W / 2 - t / 2), 0, 0, SIMD3(s * e, 0, 0), 1); part(board(W - 2 * t, t, D - 2 * t, m), 0, s * (H / 2 - t / 2), 0, SIMD3(0, s * e, 0), s < 0 ? 1 : 2) }
        if band { let z = -D / 2 + t + (D - 2 * t) * b.rear; part(board(W - 2 * t, H - 2 * t, t, inner), 0, 0, z, SIMD3(0, 0, 0), 2); part(cone, 0, 0, z + t / 2, SIMD3(0, 0, e * 0.35), 2) }
        for y in Build.braceHeights(b, w, main: tw) { // cornice: quattro listelli, con la finestra per l'aria
            let g = SCNNode(), a = W - 2 * t, d = D - 2 * t, l = min(a, d) * 0.18
            g.add(.box(a, t, l, 0.008, inner, 0, 0, d / 2 - l / 2), .box(a, t, l, 0.008, inner, 0, 0, -d / 2 + l / 2), .box(l, t, d - 2 * l, 0.008, inner, a / 2 - l / 2, 0, 0), .box(l, t, d - 2 * l, 0.008, inner, -a / 2 + l / 2, 0, 0)); part(g, 0, (y - b.h / 2) * k, 0, SIMD3(0, 0, 0), 2)
        }
        if b.kind == .reflex || band {
            let pl = Build.portPlan(b), black = Surf.pbr(0x1B1C1F, 0.42)
            if b.slotted {
                let L = min(max(5, pl.length), b.d - 2 * b.t - b.slot - 1) * k, g = SCNNode(); g.addChildNode(.box(W - 2 * t, t, L, 0.012, inner, 0, 0, 0)); part(g, 0, -H / 2 + t + b.slot * k + t / 2, D / 2 - t - L / 2, SIMD3(0, 0, e * 0.4), 4)
            } else {
                let r = b.port / 2 * k, n = max(1, b.ports), s1 = max(r, pl.straight * k), bend = pl.elbow ? max(0, (pl.length - pl.straight) * k) : 0
                for i in 0..<n {
                    // Bocca svasata fuori e dentro: l'aria gira senza soffiare.
                    let g = SCNNode(), tube = SCNNode(Mesh.lathe([(r * 1.42, 0.004), (r * 1.4, 0.014), (r * 1.18, 0.008), (r * 1.05, -r * 0.18), (r, -r * 0.5), (r, -s1 + (pl.elbow ? 0 : r * 0.4))] + (pl.elbow ? [] : [(r * 1.06, -s1 + r * 0.12), (r * 1.3, -s1)]), black)); tube.eulerAngles.x = .pi / 2; g.addChildNode(tube)
                    let hole = SCNMaterial(); hole.lightingModel = .constant; hole.diffuse.contents = UIColor(hex: 0x0B0B0C); let h = SCNNode(Mesh.lathe([(r * 0.99, -s1 * 0.8), (0.0001, -s1 * 0.8)], hole)); h.eulerAngles.x = .pi / 2; g.addChildNode(h)
                    if pl.elbow {
                        let c = r * 1.5, path: [SIMD3<Double>] = (0...10).map { let a = Double($0) / 10 * .pi / 2; return SIMD3(0, c - c * cos(a), -s1 - c * sin(a)) } + [SIMD3(0, c + max(0.02, bend - c), -s1 - c)]; g.addChildNode(SCNNode(Mesh.tube(path, r * 1.02, black, sides: 36))); let end = SCNNode(Mesh.lathe([(r * 1.02, -r * 0.3), (r * 1.08, -r * 0.08), (r * 1.3, 0.004)], black), 0, c + max(0.02, bend - c), -s1 - c); g.addChildNode(end)
                    }
                    part(g, (Double(i) - Double(n - 1) / 2) * r * 2.8, ((plan[0].cuts.first { $0.id == "tubo0" }?.y ?? b.h / 2) - b.h / 2) * k, D / 2 + 0.002, SIMD3(0, 0, e * 1.35), 4)
                }
            }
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
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> BoxView { let v = BoxView(); v.topInset = 100; v.setInset(inset, side: side, animated: false); return v }
    func updateUIView(_ v: BoxView, context: Context) { v.night(scheme == .dark); v.show(box, woofer, finish, tweeter: tweeter, open: open, step: step); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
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
            Section { NavigationLink { TemplatesPage(sub: sub) } label: { IconRow(title: "Parti da un progetto pronto", detail: "Già calcolato, poi lo cambi", icon: "star.fill", color: .yellow) } }
            Section {
                NavigationLink { SpeakerStep(sub: sub) } label: { IconRow(title: "Altoparlante", detail: w.name, icon: "1.circle.fill") }
                NavigationLink { BoxStep(sub: sub) } label: { IconRow(title: "Cassa", detail: "\(b.kind.name) da \(num(b.litres, 0)) litri", icon: "2.circle.fill", color: .orange) }
                if !sub { NavigationLink { CrossoverForm() } label: { IconRow(title: "Crossover", detail: "\(num(p.passive.fc, 0)) Hz", icon: "3.circle.fill", color: .green) } }
                NavigationLink { CutPanel(sub: sub) } label: { IconRow(title: "Tagli e fori", detail: "\(b.wood.name), \(num(b.t * 10, 0)) mm", icon: sub ? "3.circle.fill" : "4.circle.fill", color: .purple) }
                NavigationLink { AssemblyPage(sub: sub) } label: { IconRow(title: "Montaggio", detail: done == 0 ? "Passo per passo" : "Passo \(done + 1) di 8", icon: sub ? "4.circle.fill" : "5.circle.fill", color: .teal) }
            }
            Section { NavigationLink { ResultStep(sub: sub) } label: { IconRow(title: "Come suona", detail: "Quanto forte e quanto in basso", icon: "waveform", color: .gray) } }
            Section { if used { Label(p.car == nil ? "È nella stanza" : "È in auto", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } else { MainButton(title: p.car == nil ? "Mettilo nella stanza" : "Mettilo in auto", icon: "square.and.arrow.down") { use() } } }
        }
    }
    private var done: Int { store.shop == .sub ? store.project.stepSub : store.project.stepMain }
    private func fact(_ v: String, _ t: String) -> some View { VStack(spacing: 2) { Text(v).font(.title3.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7); Text(t).font(.footnote).foregroundStyle(Color.secondary) }.frame(maxWidth: .infinity) }
    private var used: Bool { let p = store.project; if let c = p.car { return store.shop == .sub ? c.sub && p.subModel == nil : c.frontW == p.mainWoofer }; return store.shop == .sub ? p.subModel == nil && !p.subs.isEmpty : p.speaker == p.mainLook }
    private func use() { let sub = store.shop == .sub; store.edit { p in if p.car != nil { if sub { p.car?.sub = true; p.subModel = nil } else { p.car?.frontW = p.mainWoofer; p.car?.front = p.mainWoofer.name }; return }; if sub { p.subModel = nil; if p.subs.isEmpty { p.subs.append(Sub(x: p.room.bounds.x1, y: p.room.bounds.y0)) } } else { p.speaker = p.mainLook }; p.tidy() } }
}
struct TemplatesPage: View {
    let sub: Bool
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Page(title: "Progetti pronti") {
            Section { ForEach(Template.all.filter { $0.sub == sub }) { t in
                Button { withAnimation { store.edit { p in _ = t.apply(&p, Drivers.all) } }; dismiss() } label: { VStack(alignment: .leading, spacing: 3) { HStack { Text(t.name).font(.headline); Spacer(); Text("\(t.kind.name), \(num(t.litres, 0)) l").font(.subheadline).foregroundStyle(Color.secondary) }; Text(t.info).font(.subheadline).foregroundStyle(Color.secondary) }.foregroundStyle(Color.primary).padding(.vertical, 4).contentShape(.rect) }.buttonStyle(.plain)
            } } footer: { Text("Sostituisce quello che hai in Costruisci, la stanza non cambia. Misure calcolate dall'app: prima di tagliare fai una prova a secco.") }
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
            Section { MainButton(title: "Calcola le misure giuste", icon: "ruler") { withAnimation { store.edit { $0[keyPath: bk] = Build.auto(b, w, main: !sub) } } } }
            let bad = Build.problems(b, w, main: !sub); if !bad.isEmpty { Section { ForEach(bad, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } } }
            Section { NavigationLink { BackStep(sub: sub) } label: { LabeledContent("Retro e ampli", value: b.back.name) } }
            Section("Misure esterne") { row("Larghezza", "cm", \.w, 12...150); row("Altezza", "cm", \.h, 12...200); row("Profondità", "cm", \.d, 12...150); row("Litri occupati dentro", "l", \.loss, 0...80) }
            if b.kind == .reflex || b.kind == .passabanda {
                let pl = Build.portPlan(b), v = (b.watt * w.re).squareRoot(), air = (0...30).map { Enclosure.at(w, b, 12 * pow(8, Double($0) / 30), volts: v).air }.max() ?? 0
                Section {
                    Picker("Condotto", selection: store.bind(bk.appending(path: \.slotted))) { Text("Tubo").tag(false); Text("Feritoia").tag(true) }.pickerStyle(.segmented)
                    row("Accordo", "Hz", \.fb, 12...120)
                    if b.slotted { row("Altezza feritoia", "cm", \.slot, 1...15) } else { row("Diametro", "cm", \.port, 3...25); Stepper("Tubi: \(b.ports)", value: store.bind(bk.appending(path: \.ports)), in: 1...4) }
                    LabeledContent("Lunghezza") { Text(pl.length > 1 ? "\(num(pl.length)) cm" : "troppo stretto").foregroundStyle(pl.length > 1 ? Color.secondary : Color.orange) }
                    LabeledContent("Dentro la cassa") { Text(!pl.fits ? "Non ci sta" : pl.elbow ? "Col gomito: \(num(pl.straight, 0)) + \(num(pl.length - pl.straight, 0)) cm" : "Dritto").foregroundStyle(pl.fits ? Color.secondary : Color.orange) }
                    LabeledContent("Aria al massimo") { Text("\(num(air, 0)) m/s").foregroundStyle(air > 20 ? Color.orange : Color.secondary) }
                    if b.kind == .passabanda { SliderRow(label: "Volume dietro il cono", text: "\(num(b.rear * 100, 0)) %", value: store.bind(bk.appending(path: \.rear)), range: 0.2...0.8, step: 0.05) }
                } header: { Text("Reflex") } footer: { Text(air > 20 ? "Sopra i 20 m/s il tubo soffia: fallo più largo, mettine due o usa la feritoia." : "Svasato ai due capi: l'aria gira senza soffiare. Taglialo 2 cm più lungo e accorcialo provando.") }
            }
            if b.kind == .tromba {
                Section { row("Gola", "cm²", \.throat, 20...3000); row("Bocca", "cm²", \.mouth, 200...20000); row("Lunghezza", "m", \.horn, 0.3...8); NavigationLink("Sezione ogni tratto") { Page(title: "Sezione") { Section { ForEach(Build.profile(b), id: \.0) { q in LabeledContent("A \(num(q.0, 2)) m", value: "\(num(q.1, 0)) cm²") } } } } } header: { Text("Tromba") } footer: { Text("Guida bene da circa \(num(Build.hornLimit(b), 0)) Hz in su. Le misure sopra sono della camera dietro il cono.") }
            }
        }
    }
    private func row(_ t: String, _ u: String, _ k: WritableKeyPath<Box, Double>, _ r: ClosedRange<Double>) -> some View { NumberRow(label: t, unit: u, value: store.number(bk.appending(path: k), r), digits: 1, range: r) }
}
/// Retro della cassa e potenza che serve davvero.
struct BackStep: View {
    let sub: Bool
    @Environment(Store.self) private var store
    private var bk: WritableKeyPath<Project, Box> { sub ? \.box : \.mainBox }
    var body: some View {
        let b = store.shopBox, w = store.shopWoofer, need = Reach.useful(w, b), ohm = w.re < 3 ? 2 : w.re < 5 ? 4 : 8
        Page(title: "Retro e ampli") {
            Section { Picker("Retro", selection: store.bind(bk.appending(path: \.back))) { ForEach(Back.allCases) { Text($0.name).tag($0) } }; LabeledContent("Foro", value: b.back.round ? "\(num(b.back.cut.w * 10, 0)) mm" : "\(num(b.back.cut.w * 10, 0)) × \(num(b.back.cut.h * 10, 0)) mm") } footer: { Text(b.back.info + " Il foro cambia da un modello all'altro: misura il tuo prima di tagliare.") }
            Section {
                NumberRow(label: "Watt dell'ampli", unit: "W", value: store.number(bk.appending(path: \.watt), 1...5000), digits: 0, range: 1...5000)
                LabeledContent("Carico", value: "\(ohm) Ω"); LabeledContent("Il cono regge", value: "\(num(w.pe, 0)) W"); if sub { LabeledContent("Ne sfrutta") { Text("\(num(need, 0)) W").foregroundStyle(b.watt > need * 1.5 ? Color.orange : Color.green) } }
            } header: { Text("Ampli") } footer: { if sub { Text(b.watt > need * 1.5 ? "Oltre \(num(need, 0)) W il cono è già a fine corsa: spendere di più non lo fa suonare più forte in basso." : b.watt < need * 0.6 ? "Con \(num(need, 0)) W suonerebbe più forte." : "Potenza giusta per questa cassa.") } }
        }
    }
}
/// Quanto regge davvero spinto in basso, da solo e nella tua stanza.
struct ReachStep: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, b = p.box, w = p.woofer, g: (Double) -> Double = p.car.map { c in { c.boost($0) } } ?? Chooser.roomGain(p, store.solution), here = p.car != nil || (store.solution != nil && !p.subs.isEmpty), alone = Reach.table(w, b), in2 = Reach.table(w, b, room: g), c = Reach.closed(w, b), push = Reach.boost(w, b)
        Page(title: "Quanto fa col DSP") {
            Section {
                HStack { Text("Piatto fino a").frame(maxWidth: .infinity, alignment: .leading); Text("A 1 metro").frame(width: 82, alignment: .trailing); if here { Text(p.car == nil ? "Da te" : "In auto").frame(width: 66, alignment: .trailing) } }.font(.footnote).foregroundStyle(Color.secondary)
                ForEach(alone.indices, id: \.self) { i in HStack { VStack(alignment: .leading, spacing: 1) { Text("\(num(alone[i].hz, 0)) Hz").fontWeight(.medium); Text(alone[i].limit == "corsa" ? "limite: corsa" : alone[i].limit == "tubo" ? "limite: tubo" : "limite: ampli").font(.footnote).foregroundStyle(Color.secondary) }.frame(maxWidth: .infinity, alignment: .leading); Text("\(num(alone[i].db, 0)) dB").monospacedDigit().frame(width: 82, alignment: .trailing); if here { Text("\(num(in2[i].db, 0)) dB").monospacedDigit().fontWeight(.semibold).foregroundStyle(in2[i].db >= 100 ? Color.green : in2[i].db >= 90 ? Color.primary : Color.orange).frame(width: 66, alignment: .trailing) } } }
            } footer: { Text("Volume massimo restando piatto fino a quella frequenza, con \(num(b.watt, 0)) W. Per i film a volume alto servono circa 105 dB, per la musica in camera ne bastano 90.") }
            if b.kind == .chiusa {
                Section {
                    Toggle("Spingilo in basso", isOn: Binding(get: { b.reach > 0 }, set: { v in withAnimation { store.edit { $0.box.reach = v ? min(20, max(10, (c.f * 0.6).rounded())) : 0 } } }))
                    if b.reach > 0 { SliderRow(label: "Fino a", text: "\(num(b.reach, 0)) Hz", value: store.bind(\.box.reach), range: 10...max(20, c.f.rounded()), step: 1); LabeledContent("Spinta massima", value: "\(num(push)) dB"); LabeledContent("Watt in più in fondo", value: "\(num(pow(10, push / 10), 0)) volte"); ReachCurve(woofer: w, box: b).frame(height: 140) }
                } header: { Text("Filtro") } footer: { Text(b.reach > 0 ? "Grigio com'è, blu col DSP. È già nella curva della stanza e nei filtri per miniDSP e CamillaDSP." : "Da sola scende fino a \(num(c.f, 0)) Hz circa. Il DSP la allunga, ma ogni 3 dB raddoppia i watt.") }
            } else { Section { Text("Sotto l'accordo, \(num(b.fb, 0)) Hz, il cono gira a vuoto: qui il DSP non deve spingere ma tagliare. La protezione è già tra i filtri.").foregroundStyle(Color.secondary) } }
            Section {} footer: { Text("I filtri da mandare all'impianto sono in Suono, Correggi col DSP.") }
        }
    }
}
struct ReachCurve: View {
    var woofer: Woofer, box: Box
    var body: some View {
        Canvas { x, s in
            let l = 28.0, W: Double = Double(s.width) - l, H: Double = Double(s.height) - 20; func X(_ f: Double) -> Double { l + W * log(f / 10) / log(20) }; func Y(_ d: Double) -> Double { let q: Double = (6 - max(-30, min(6, d))) / 36; return 4 + (H - 4) * q }
            for d in [0.0, -10, -20] { var p = Path(); p.move(to: CGPoint(x: l, y: Y(d))); p.addLine(to: CGPoint(x: Double(s.width), y: Y(d))); x.stroke(p, with: .color(.primary.opacity(0.08))); x.draw(Text(num(d, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: l - 6, y: Y(d)), anchor: .trailing) }
            for f in [20.0, 40, 80] { x.draw(Text(num(f, 0)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: X(f), y: Double(s.height)), anchor: .bottom) }
            for on in [false, true] { var p = Path(); for i in 0...100 { let f = 10 * pow(20, Double(i) / 100), r = Audio.response(woofer, box, f), v = dB((on ? r * Reach.gain(woofer, box, f) : r).abs), q = CGPoint(x: X(f), y: Y(v)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; x.stroke(p, with: .color(on ? .blue : .gray), style: StrokeStyle(lineWidth: on ? 2.8 : 1.8, lineCap: .round, lineJoin: .round)) }
        }.accessibilityLabel(Text("Risposta prima e dopo il DSP"))
    }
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
            if sub { Section { NavigationLink { ReachStep() } label: { IconRow(title: "Quanto fa col DSP", detail: b.reach > 0 && b.kind == .chiusa ? "Spinto fino a \(num(b.reach, 0)) Hz" : "Volume vero a 16, 20 e 30 Hz", icon: "slider.vertical.3", color: .green) } } }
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
            if vent { LabeledContent("Lunghezza del tubo") { Text(L > 1 ? "\(num(L)) cm" : "Tubo troppo stretto").foregroundStyle(Build.portPlan(b).fits ? Color.secondary : Color.orange) }; LabeledContent("Aria nel tubo") { Text("\(num(air, 0)) m/s").foregroundStyle(air > 20 ? Color.orange : Color.secondary) } }
            NumberRow(label: "Potenza dell'ampli", unit: "W", value: store.number(bk.appending(path: \.watt), 1...5000), digits: 0, range: 1...5000)
        } footer: {
            let warn = [x > w.xmax ? "Il cono esce dalla sua corsa: meno potenza, cassa più piccola o filtro in basso." : nil, vent && air > 20 ? "Il tubo soffia: fallo più largo o mettine due." : nil, vent && !Build.portPlan(b).fits ? "Il condotto non ci sta: guarda la pagina Cassa." : nil].compactMap { $0 }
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
                Picker("Rinforzi", selection: store.bind(bk.appending(path: \.joint))) { ForEach(Joint.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                Toggle("Cono a filo", isOn: Binding(get: { box.sink > 0 }, set: { v in store.edit { $0[keyPath: bk].sink = v ? 0.6 : 0 } }))
            } footer: { Text(box.wood.info + (box.joint == .fresata ? " Le fresate da 6 mm tengono i rinforzi in posizione e raddoppiano la presa della colla." : "")) }
            let bad = Build.problems(box, sub ? store.project.woofer : store.project.mainWoofer, main: !sub); if !bad.isEmpty { Section { ForEach(bad, id: \.self) { Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } } header: { Text("Prima di tagliare") } }
            Section { ForEach(plans) { d in VStack(alignment: .leading, spacing: 8) { Text(d.name).font(.subheadline.weight(.semibold)); DrawingView(drawing: d); ForEach(d.cuts) { c in Text(line(c)).font(.footnote).foregroundStyle(Color.secondary) } }.padding(.vertical, 4) } } header: { Text("Fori e fresate") } footer: { Text(box.hole > 0 ? "Foro preso dalla scheda dell'altoparlante. Distanze dal bordo sinistro e dal basso, guardando il pannello da fuori." : "Foro stimato dal cono: misura il tuo altoparlante prima di tagliare. Distanze dal bordo sinistro e dal basso.") }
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
        .navigationTitle("Tagli e fori").navigationBarTitleDisplayMode(.inline)
    }
    private var plans: [Build.Drawing] { let w: Woofer = sub ? store.project.woofer : store.project.mainWoofer; return Build.drawings(box, w, main: !sub) }
    private func line(_ c: Build.Cut) -> String {
        let size: String = c.round ? "Ø \(num(c.w)) cm" : "\(num(c.w)) × \(num(c.h)) cm"
        let deep: String = c.deep > 0 ? ", profonda \(num(c.deep * 10, 0)) mm" : ""
        return "\(c.note): \(size), centro a \(num(c.x)) e \(num(c.y)) cm\(deep)"
    }
    private func text(_ ps: [Build.Piece], _ sheets: Int, _ n: Int) -> String {
        var o: [String] = ["DISTINTA DI TAGLIO", "\(box.wood.name), \(num(box.t * 10)) mm, \(sheets) fogli da \(num(sw, 0)) × \(num(sh, 0)) cm", ""]
        for p in ps { o.append("\(p.n * n) × \(p.name): \(num(p.w)) × \(num(p.h)) cm") }
        o += ["", "Fori, distanze da sinistra e dal basso:"]
        for d in plans { for c in d.cuts { o.append("\(d.name), \(line(c))") } }
        o += ["", "Per ogni cassa:"]
        for e in Build.extras(box) { o.append("\(e.0): \(e.1)") }
        return o.joined(separator: "\n")
    }
}
/// Pannello quotato.
struct DrawingView: View {
    var drawing: Build.Drawing
    var body: some View {
        Canvas { x, s in
            let d = drawing, k: Double = min((Double(s.width) - 60) / d.w, (Double(s.height) - 24) / d.h), ox: Double = (Double(s.width) - d.w * k) / 2, oy = 2.0, blue = Color.blue
            let board = CGRect(x: ox, y: oy, width: d.w * k, height: d.h * k); x.fill(Path(roundedRect: board, cornerRadius: 3), with: .color(Color(uiColor: UIColor(hex: 0xEFE3D0)))); x.stroke(Path(roundedRect: board, cornerRadius: 3), with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
            for c in d.cuts {
                let r = CGRect(x: ox + (c.x - c.w / 2) * k, y: oy + (d.h - c.y - c.h / 2) * k, width: c.w * k, height: c.h * k), p = c.round ? Path(ellipseIn: r) : Path(roundedRect: r, cornerRadius: 1.5)
                x.fill(p, with: .color(c.deep > 0 ? Color.orange.opacity(0.25) : Theme.cell)); x.stroke(p, with: .color(c.deep > 0 ? .orange : blue), style: StrokeStyle(lineWidth: 1.5, dash: c.deep > 0 ? [4, 3] : []))
                if c.round, c.deep == 0 { let m = CGPoint(x: r.midX, y: r.midY); for (a, b) in [(6.0, 0.0), (0, 6)] { var q = Path(); q.move(to: CGPoint(x: Double(m.x) - a, y: Double(m.y) - b)); q.addLine(to: CGPoint(x: Double(m.x) + a, y: Double(m.y) + b)); x.stroke(q, with: .color(blue), lineWidth: 1) } }
                if c.deep == 0, r.width > 46, r.height > 30 { x.draw(Text(c.round ? "Ø \(num(c.w))" : "\(num(c.w)) × \(num(c.h))").font(.caption.weight(.semibold)).foregroundStyle(Color.blue), at: CGPoint(x: Double(r.midX), y: Double(r.midY) + 14)) }
            }
            x.draw(Text(num(d.w)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: ox + d.w * k / 2, y: Double(s.height)), anchor: .bottom); x.draw(Text(num(d.h)).font(.caption).foregroundStyle(.secondary), at: CGPoint(x: ox + d.w * k + 8, y: oy + d.h * k / 2), anchor: .leading)
        }
        .frame(height: min(230, max(110, 220 * drawing.h / drawing.w))).accessibilityLabel(Text("Disegno del pannello \(drawing.name)"))
    }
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
                if r.width > 44, r.height > 26 { x.draw(Text("\(num(q.w, 0)) × \(num(q.h, 0))").font(.caption2.weight(.semibold)).foregroundStyle(Color.black.opacity(0.8)), at: CGPoint(x: r.midX, y: r.midY)) }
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
    private func use() { guard let w = driver.woofer else { return }; store.edit { p in let old = sub ? p.box : p.mainBox; var b = pick?.box ?? old; b.hole = driver.hole ?? 0; b.rim = driver.out ?? 0; b.depth = driver.depth ?? 0; b.back = old.back; b.joint = old.joint; b.wood = old.wood; b.braces = old.braces; b.reach = 0; b = pick == nil ? Build.auto(b, w, main: !sub) : Build.fit(b, w, main: !sub, litres: b.litres)
            if sub { p.woofer = w; p.box = b } else { p.mainWoofer = w; p.mainBox = b }; p.tidy() }; done = true }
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
