import SwiftUI

// Le cose da fare nelle stanze da visitare: partono dalla scheda della visita o da Scopri.

extension Store {
    /// Il nome interno della stanza o del decennio in cui sei.
    var hall: String? { guard visiting, mystery == nil else { return nil }; return Decade.find(name)?.rawValue ?? Ready.allCases.first { name.hasPrefix($0.name) }?.rawValue }
    /// Entra e comincia subito.
    func start(_ c: Cosa, at: String) {
        if hall != at { if let r = Ready(rawValue: at) { visit(r) } else if let d = Decade(rawValue: at) { visit(d) } }; scopri = false; panel = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in guard let self, self.hall == at else { return }; withAnimation(.sala) { self.begin(c) } }
    }
    func begin(_ c: Cosa) {
        guard let at = hall else { return }; vinyl = nil; task = nil
        switch c.fa {
        case .gioco(let g): game = g
        case .disco(let m): if m == .vinile { task = c } else { finish(c); startRite(m) }
        case .lato: vinyl = vinyl ?? Finto.wall(at).first; finish(c); startRite(.vinile, .gira)
        case .spazzola: finish(c); startRite(.vinile, .pulisci)
        case .film(let s): finish(c); sit(true); film.play(s, project)
        case .banco: finish(c); bench = .monta
        case .cavi: guard let f = project.room.furniture.first(where: { !project.pluggable($0).isEmpty }) else { return }; finish(c); openRack(f.id, back: true); startPatch(f, game: false)
        case .accendi: guard let f = project.room.furniture.first(where: { !$0.sleepers.isEmpty }) else { return }; finish(c); openRack(f.id); powerUp(fresh: true)
        case .vesti, .palloncino, .microfono, .scaffale: task = c; dressed = 0
        }
    }
    func finish(_ c: Cosa) { guard let at = hall else { return }; Notebook.shared.edit { $0.feats.insert("cosa.\(at).\(c.id)") } }
    /// Finito un gioco sull'oggetto, si torna nella stanza: qualche volta con il seguito.
    func after(_ g: Gioco) {
        if let at = hall, let c = Cosa.list(at).first(where: { $0.fa == .gioco(g) }) { finish(c) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, self.visiting else { return }
            switch g { case .matita: self.startRite(.cassetta); case .vhs: self.sit(true); self.film.play(.esplosione, self.project); case .popcorn: self.sit(true); self.film.play(.elicottero, self.project); default: break }
        }
    }
}
extension Color { init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) } }
/// Le righe con le cose da fare qui.
struct ThingsList: View {
    let at: String
    @Environment(Store.self) private var store
    var body: some View {
        let done = Notebook.shared.book.feats, l = Cosa.list(at)
        Plaque {
            ForEach(l) { c in
                let ok = done.contains("cosa.\(at).\(c.id)")
                Button { withAnimation(.sala) { store.begin(c) } } label: {
                    HStack(spacing: 13) {
                        Image(systemName: c.icon).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 40, height: 40).background(Theme.form, in: .circle)
                        VStack(alignment: .leading, spacing: 1) { Text(c.title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(c.say).font(.subheadline).foregroundStyle(Theme.soft) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4); Image(systemName: ok ? "checkmark" : "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(ok ? Theme.good : Theme.soft)
                    }.padding(.vertical, 10).contentShape(.rect).overlay(alignment: .bottom) { if c.id != l.last?.id { Theme.line.frame(height: 1).padding(.leading, 53) } }
                }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityAddTraits(ok ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}
/// La copertina di un disco inventato: due colori e una forma, disegnata da noi.
struct FakeSleeve: View {
    let d: Finto
    var body: some View {
        let a = Color(hex: d.a), b = Color(hex: d.b)
        Canvas { c, s in
            c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(a)); let w = s.width
            switch d.id % 5 {
            case 0: for k in 0..<5 { let r = w * (0.33 - Double(k) * 0.065); c.stroke(Path(ellipseIn: CGRect(x: w * 0.5 - r, y: w * 0.64 - r, width: r * 2, height: r * 2)), with: .color(b), lineWidth: w * 0.028) }
            case 1: for k in 0..<3 { c.fill(Path(CGRect(x: w * (0.12 + Double(k) * 0.27), y: w * (0.30 + Double(k) * 0.14), width: w * 0.2, height: w)), with: .color(b)) }
            case 2: c.fill(Path(ellipseIn: CGRect(x: w * 0.38, y: w * 0.34, width: w * 0.5, height: w * 0.5)), with: .color(b)); c.fill(Path(CGRect(x: 0, y: w * 0.66, width: w, height: w * 0.34)), with: .color(a))
            case 3: for k in 0..<7 { var p = Path(); p.move(to: CGPoint(x: 0, y: w * (0.42 + Double(k) * 0.08))); p.addCurve(to: CGPoint(x: w, y: w * (0.36 + Double(k) * 0.08)), control1: CGPoint(x: w * 0.3, y: w * (0.22 + Double(k) * 0.08)), control2: CGPoint(x: w * 0.7, y: w * (0.62 + Double(k) * 0.08))); c.stroke(p, with: .color(b), lineWidth: w * 0.018) }
            default: var p = Path(); p.move(to: CGPoint(x: w * 0.1, y: w * 0.92)); p.addLine(to: CGPoint(x: w * 0.55, y: w * 0.32)); p.addLine(to: CGPoint(x: w * 0.92, y: w * 0.92)); p.closeSubpath(); c.fill(p, with: .color(b))
            }
        }.overlay(alignment: .topLeading) { VStack(alignment: .leading, spacing: 0) { Text(verbatim: d.title).font(.footnote.weight(.bold)); Text(verbatim: d.who).font(.caption2.weight(.medium)) }.foregroundStyle(b).lineLimit(1).minimumScaleFactor(0.6).padding(9) }.aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 6, style: .continuous)).dynamicTypeSize(.large)
    }
}
/// La scheda mentre fai una cosa che cambia la stanza.
struct TaskCard: View {
    let task: Cosa
    @Environment(Store.self) private var store
    @State private var was = 0.0
    /// L'eco del loft ancora vuoto.
    private static let bare = Ready.loft.project.room.reverb
    var body: some View {
        let r = store.project.room
        Group {
            switch task.fa {
            case .disco: shelf
            case .palloncino: balloon(r)
            case .vesti: dress(r)
            case .microfono: mic
            default: shop
            }
        }
    }
    private func head(_ t: String, _ s: String) -> some View { VStack(alignment: .leading, spacing: 3) { Text(t).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); Text(s).font(.body).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
    private func leave(_ t: String = L("Finito")) -> some View { BigButton(title: t, main: false) { withAnimation(.sala) { store.task = nil } } }
    private func secs(_ v: Double) -> String { L("\(num(v, v < 1 ? 2 : 1)) secondi") }
    private var shelf: some View {
        let l = Finto.wall(store.hall ?? "")
        return Card { head(task.title, L("Tocca una copertina. Poi lo metti sul piatto tu.")); Lane(edge: Theme.rim) { ForEach(l) { d in Button { store.vinyl = d; store.finish(task); withAnimation(.sala) { store.task = nil; store.startRite(.vinile) } } label: { VStack(alignment: .leading, spacing: 5) { FakeSleeve(d: d).frame(width: 132); Text(verbatim: "\(d.year)").font(.footnote).foregroundStyle(Theme.soft) } }.buttonStyle(Press()).accessibilityLabel(Text(verbatim: "\(d.title), \(d.who), \(d.year)")) } }; Text(L("Dischi inventati: nell'app non c'è musica, si sente solo la puntina.")).font(.footnote).foregroundStyle(Theme.soft).padding(.horizontal, 4) } foot: { leave(L("Indietro")) }
    }
    private func balloon(_ r: Room) -> some View {
        let t = r.reverb
        return Card {
            head(store.dressed == 0 ? L("Scoppialo") : t < 0.2 ? L("Un colpo secco, e basta") : t < 0.6 ? L("Un'eco corta") : t < 1.5 ? L("Un'eco che si sente") : L("Non finisce più"), store.dressed == 0 ? L("Tocca il palloncino, meglio con le cuffie.") : L("Qui il suono si spegne in \(secs(t)). In un salotto arredato ci mette circa mezzo secondo."))
            Button { store.dressed += 1; store.finish(task); Rumori.shared.burst(r); DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation(.spring(duration: 0.5)) { was = 0 } }; was = 1 } label: { Balloon(gone: was > 0) }.buttonStyle(.plain).disabled(was > 0).frame(maxWidth: .infinity).accessibilityLabel(Text(L("Scoppia il palloncino"))).sensoryFeedback(.impact(weight: .heavy), trigger: store.dressed)
        } foot: { leave() }.onDisappear { Rumori.shared.hush() }
    }
    private func dress(_ r: Room) -> some View {
        let n = store.dressed, names = [L("Tira le tende"), L("Srotola il tappeto grande"), L("Srotola il secondo tappeto")], start = TaskCard.bare
        return Card {
            head(n < Project.dressing ? L("Il loft rimbomba") : L("Adesso si parla"), n == 0 ? L("Mattoni, vetro e legno: niente ferma il suono.") : L("L'eco era di \(secs(start)), adesso è di \(secs(r.reverb))."))
            GeometryReader { g in Capsule().fill(Theme.pill).overlay(alignment: .leading) { Capsule().fill(Theme.ink).frame(width: g.size.width * min(1, r.reverb / max(0.1, start))) } }.frame(height: 10).padding(.horizontal, 4)
            Small(title: L("Scoppia un palloncino"), icon: "balloon") { Rumori.shared.burst(r) }.padding(.horizontal, 4)
        } foot: { if n < Project.dressing { BigButton(title: names[n]) { withAnimation(.sala) { store.edit { $0.dress(n) }; store.dressed = n + 1 }; if n + 1 == Project.dressing { store.finish(task) } } } else { leave() } }.onDisappear { Rumori.shared.hush() }
    }
    private var mic: some View {
        Card {
            head(L("Porta in giro il microfono"), L("Il microfono è dove ti siedi. Spostalo e guarda i bassi cambiare: qui la stanza è curata, a casa tua cambia molto di più."))
            CurveView().frame(minHeight: 110)
            HStack(spacing: 10) { step("arrow.left", L("A sinistra"), -0.25, 0); step("arrow.up", L("Verso le casse"), 0, -0.25); step("arrow.down", L("Indietro"), 0, 0.25); step("arrow.right", L("A destra"), 0.25, 0) }.frame(maxWidth: .infinity)
        } foot: { leave() }
    }
    private func step(_ icon: String, _ t: String, _ x: Double, _ y: Double) -> some View {
        RoundKey(icon: icon, name: t) { store.edit("microfono") { p in let b = p.room.poly, q = Pt(x: p.ear.x + x, y: p.ear.y + y); guard q.x > (b.map(\.x).min() ?? 0) + 0.4, q.x < (b.map(\.x).max() ?? 0) - 0.4, q.y > 1.4, q.y < (b.map(\.y).max() ?? 0) - 0.4 else { return }; p.ear = q }; store.finish(task) }
    }
    private var shop: some View {
        let l = Project.shelf, now = store.project.speaker.id
        return Card {
            head(L("Prova le casse in negozio"), L("Tocca una coppia: il commesso la mette al posto dell'altra. Il voto vale per questa sala, non per casa tua."))
            Plaque { ForEach(l) { m in Button { store.edit { $0.fit(m); $0.speakerFinish = Dress.natural(m); $0.tidy() }; store.finish(task); Rumori.shared.thump() } label: { HStack(spacing: 13) { Portrait(m: m).frame(width: 48, height: 54); VStack(alignment: .leading, spacing: 1) { Text(Ld(m.name)).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(Ld(m.brand)).font(.subheadline).foregroundStyle(Theme.soft) }; Spacer(); if m.id == now { if let s = store.score { Text("\(s.total)").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.ink).contentTransition(.numericText()) } else { ProgressView().controlSize(.small) } } }.padding(.vertical, 7).contentShape(.rect).overlay(alignment: .bottom) { if m.id != l.last?.id { Theme.line.frame(height: 1).padding(.leading, 61) } } }.buttonStyle(.plain).accessibilityAddTraits(m.id == now ? .isSelected : []) } }
        } foot: { leave() }
    }
}
/// Il palloncino: si gonfia, si tocca, scoppia.
struct Balloon: View {
    let gone: Bool
    @State private var sway = false
    var body: some View {
        ZStack {
            ForEach(0..<9, id: \.self) { k in let a = Double(k) / 9 * 2 * .pi; Capsule().fill(Color(hex: 0xE0402E)).frame(width: 7, height: 18).rotationEffect(.radians(a + 1.57)).offset(x: cos(a) * (gone ? 74 : 20), y: sin(a) * (gone ? 60 : 20)).opacity(gone ? 0 : 0.001) }.animation(.easeOut(duration: 0.4), value: gone)
            VStack(spacing: 0) {
                Ellipse().fill(RadialGradient(colors: [Color(hex: 0xFF8A72), Color(hex: 0xE0402E), Color(hex: 0xB62A1E)], center: UnitPoint(x: 0.35, y: 0.28), startRadius: 2, endRadius: 82)).frame(width: 96, height: 116)
                Image(systemName: "triangle.fill").font(.caption2).foregroundStyle(Color(hex: 0xB62A1E)).offset(y: -3)
            }.rotationEffect(.degrees(sway ? 3 : -3), anchor: .bottom).opacity(gone ? 0 : 1).scaleEffect(gone ? 0.2 : 1)
        }.frame(height: 136).onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { sway = true } }
    }
}
