import SwiftUI

/// Scopri: il banco, le stanze col difetto, il negozio e le lezioni.
struct DiscoverPage: View {
    /// Pagina intera della grafica nuova, con le stanze davanti; senza, il pannello di prima.
    var whole = false
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var width
    private var wide: Bool { width != .compact }
    @State private var section = 0
    private var categories: [String] {
        [L("Visita"), L("Sogna"), L("Officina"), L("Costruisci"), L("Sfide"), L("Impara")]
    }
    private var index: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Scopri")).font(.largeTitle.bold()).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 94), spacing: 8)], spacing: 8) {
                ForEach(categories.indices, id: \.self) { i in
                    Button { section = i } label: {
                        Text(categories[i]).font(.subheadline.weight(.semibold))
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .foregroundStyle(i == section ? Theme.onInk : Theme.ink)
                            .background(i == section ? Theme.ink : Theme.cell, in: .rect(cornerRadius: 16))
                    }.buttonStyle(Press()).accessibilityAddTraits(section == i ? .isSelected : [])
                }
            }
        }
    }
    var body: some View {
        let done = Notebook.shared.book.feats
        func work(_ o: Officina, _ r: Double) -> some View { Button { store.panel = nil; store.bench = o } label: { PictureTile(title: o.title, detail: o.say, done: done.contains("officina." + o.rawValue), ratio: r) { Plate(name: o.rawValue) } }.buttonStyle(Press()) }
        return PicturePage {
            index
            if section == 0 { rooms(done) }
            if section == 1 {
                Plaque {
                    Line(title: L("Impianto dei sogni"), value: "", icon: "sparkles") { go(.dream) }
                    Line(title: L("Impianti pronti"), value: "", icon: "hifispeaker.2", last: true) { go(.explore) }
                }
            }
            if section == 2 {
            Block(title: L("Con le mani")) { VStack(spacing: 18) { work(.monta, 1.6); HStack(alignment: .top, spacing: 14) { work(.smonta, 1.32); work(.restauro, 1.32) }; Tiles { ForEach(Mano.allCases) { m in Button { store.panel = nil; store.mano = m } label: { PictureTile(title: m.title, done: done.contains("mani." + m.rawValue)) { Plate(name: "l_" + m.rawValue) } }.buttonStyle(Press()) } } } }
            }
            if section == 3 {
                Plaque {
                    Line(title: L("Una cassa"), value: "", icon: "hifispeaker") { store.openShop(.casse) }
                    Line(title: L("Un subwoofer"), value: "", icon: "dot.square") { store.openShop(.sub) }
                    Line(title: Mano.pannello.title, value: "", icon: "square.dashed", last: true) { store.panel = nil; store.mano = .pannello }
                }
            }
            if section == 4 {
                if !store.dreaming { Plaque { Line(title: L("Oggi"), value: "", icon: "sun.max", last: true) { go(.today) } } }
            Block(title: L("Indovina il difetto"), say: L("Una stanza suona male per una cosa sola. Trovala.")) { Lane { ForEach(Caso.allCases) { c in Button { store.panel = nil; store.play(c) } label: { PictureTile(title: c.name, detail: c.hint, done: done.contains("difetto." + c.rawValue)) { Plate(name: "c_" + c.rawValue) }.frame(width: 210) }.buttonStyle(Press()) } } }
            Block(title: L("Da spendere meno"), say: L("Una stanza vuota, un cliente e dei soldi: decidi tutto tu")) { Button { go(.fivehundred) } label: { shop }.buttonStyle(Press()).accessibilityLabel(Text(L("Da spendere meno"))) }
            Block(title: L("Traguardi")) { Medals(goals: Notebook.shared.book.goals) }
            }
            if section == 5 {
            Block(title: L("Lezioni"), say: L("Tocca e trascina: si capisce provando.")) { Tiles { ForEach(Lesson.allCases) { l in Lesson.Link(whole: whole, lesson: l) { PictureTile(title: l.title, done: done.contains("lezione." + l.rawValue), ratio: 1.42) { cover(l) } }.buttonStyle(Press()) } } }
            }
        }
    }
    private func go(_ p: Panel) { if whole { store.back = nil }; store.panel = p }
    /// Una stanza grande davanti, diversa ogni giorno, poi tutte le altre.
    @ViewBuilder private func rooms(_ done: Set<String>) -> some View {
        let all = Ready.allCases.filter { !Ready.labs.contains($0) }, day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0, one = CommandLine.arguments.contains("-shot") ? .jazz : all.isEmpty ? .jazz : all[day % all.count]
        VStack(alignment: .leading, spacing: 14) {
            Button { store.visit(one) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    Color.clear.aspectRatio(wide ? 2.1 : 1.12, contentMode: .fit).overlay { Plate(name: one.rawValue) }.clipShape(.rect(cornerRadius: Theme.round, style: .continuous))
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) { Text(one.name).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink); Text(one.say).font(.subheadline).foregroundStyle(Theme.soft) }.multilineTextAlignment(.leading)
                        Spacer(minLength: 0); Text(L("Entra")).font(.body.weight(.semibold)).foregroundStyle(Theme.onInk).padding(.horizontal, 24).frame(minHeight: 46).background(Theme.touch, in: .capsule)
                    }.padding(.horizontal, 2)
                }.contentShape(.rect)
            }.buttonStyle(Press()).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        }
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Cose da fare")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
            Lane { ForEach(Cosa.showcase, id: \.at) { q in let l = Cosa.list(q.at); if l.indices.contains(q.n) { let c = l[q.n]; Button { withAnimation(.sala) { store.start(c, at: q.at) } } label: { PictureTile(title: c.title, detail: Ready(rawValue: q.at)?.name ?? Decade(rawValue: q.at)?.name ?? "", done: done.contains("cosa.\(q.at).\(c.id)")) { Plate(name: q.at) }.frame(width: 210) }.buttonStyle(Press()) } } }
        }
        shelf(L("Altre stanze"), .explore) { ForEach(Ready.allCases.filter { $0 != one }) { r in Button { store.visit(r) } label: { PictureTile(title: r.name, detail: r.say, done: done.contains("stanza." + r.rawValue)) { Plate(name: r.rawValue) }.frame(width: 190) }.buttonStyle(Press()) } }
        shelf(L("Museo dell'hi-fi"), .museum) { ForEach(Decade.allCases) { d in Button { store.visit(d) } label: { PictureTile(title: d.name, detail: d.say, done: done.contains("museo." + d.rawValue)) { Plate(name: d.rawValue) }.frame(width: 190) }.buttonStyle(Press()) } }
        Block(title: L("Studi famosi"), say: L("Misure stimate da foto e articoli")) { Plaque { ForEach(Famous.allCases) { f in Line(title: f.name, value: "", icon: f.icon, last: f == Famous.allCases.last) { withAnimation { store.open(f) } } } } }
    }
    private func shelf<C: View>(_ t: String, _ p: Panel, @ViewBuilder _ c: @escaping () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { go(p) } label: { HStack(spacing: 5) { Text(t).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.soft) }.contentShape(.rect) }.buttonStyle(.plain)
            Lane { c() }
        }
    }
    private func cover(_ l: Lesson) -> some View { let dark = scheme == .dark; return Canvas { c, s in LessonArt(lesson: l, a: l == .valvola ? 0.8 : l == .bassi ? 0.62 : 0.35, pick: 1, t: 0.31, dark: dark).draw(c, s) }.padding(8).background(LessonArt.stage(dark)) }
    private var shop: some View {
        let l = ["R1700BT", "piatto", "tappeto"].map { Merce.find($0) }
        return HStack(spacing: 6) { ForEach(Array(l.enumerated()), id: \.offset) { i, m in if i > 0 { Image(systemName: "plus").font(.footnote.weight(.bold)).foregroundStyle(Theme.soft) }; if let p = m.picture { Image(uiImage: p).resizable().scaledToFit().frame(maxWidth: .infinity) } } }.padding(16).frame(maxWidth: .infinity).frame(height: 128).background(Theme.cell, in: .rect(cornerRadius: Theme.mid, style: .continuous))
    }
}
extension Lesson {
    /// Nella pagina intera la lezione si apre sopra, col suo pulsante in basso; nel pannello è una pagina dentro l'altra.
    struct Link<C: View>: View {
        var whole: Bool, lesson: Lesson
        @ViewBuilder var label: () -> C
        @Environment(Store.self) private var store
        var body: some View { if whole { Button { store.back = nil; store.panel = .lesson(lesson) } label: { label() } } else { NavigationLink { LessonPage(lesson: lesson) } label: { label() } } }
    }
}
struct LessonPage: View {
    @State var lesson: Lesson
    @State private var a = 0.5
    @State private var b = 0.5
    @State private var pick = 0
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Page(title: lesson.title) {
            Section {
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still)) { t in Canvas { c, s in LessonArt(lesson: lesson, a: a, pick: pick, t: still ? 0.31 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600), dark: scheme == .dark).draw(c, s) } }
                    .aspectRatio(LessonArt.W / LessonArt.H, contentMode: .fit).frame(maxWidth: 560).padding(10).background(LessonArt.stage(scheme == .dark), in: .rect(cornerRadius: Theme.round, style: .continuous)).contentShape(.rect)
                    .overlay { if lesson == .bassi { GeometryReader { g in Color.clear.contentShape(.rect).gesture(DragGesture(minimumDistance: 0).onChanged { let k = (g.size.width - 20) / LessonArt.W; a = min(1, max(0, ($0.location.x - 10 - 26 * k) / max(1, (LessonArt.W - 52) * k))) }) } } }
                    .accessibilityElement().accessibilityLabel(Text(lesson.say))
                Text(lesson.say).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            }.listRowSeparator(.hidden)
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack { Text(ask).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink); Spacer(); Text(value).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft) }
                    if lesson == .bassi || lesson == .puntina { Picker(ask, selection: $pick) { ForEach(0..<3, id: \.self) { Text(names[$0]).tag($0) } }.pickerStyle(.segmented).labelsHidden() }
                    if lesson != .puntina { Slider(value: $a).tint(Theme.blue).accessibilityLabel(Text(ask)).accessibilityValue(Text(value)) }
                    Text(result).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true).contentTransition(.opacity).animation(.sala, value: result)
                }.padding(.vertical, 4)
            }
        }.foot { MainButton(title: lesson.next?.title ?? L("Finito"), icon: lesson.next == nil ? "checkmark" : "arrow.right") { if let n = lesson.next { withAnimation(.sala) { lesson = n; a = 0.5; pick = 0 } } else { dismiss() } } }.sensoryFeedback(.selection, trigger: result).onAppear { seen() }.onChange(of: lesson) { seen() }
    }
    private func seen() { Notebook.shared.edit { $0.feats.insert("lezione." + lesson.rawValue) } }
    private var hz: Double { lesson == .onda ? 30 * pow(200, a) : 40 * pow(250, a) }
    private var grid: Double { -3 + a * 2.4 }
    private var names: [String] { lesson == .bassi ? [L("Bassa"), L("Media"), L("Alta")] : [L("Sinistra"), L("Tutte e due"), L("Destra")] }
    private var ask: String { switch lesson { case .onda: L("Cambia la nota"); case .bassi: L("Spostati nella stanza"); case .cassa: L("Cambia la nota"); case .valvola: L("Apri il rubinetto"); case .puntina: L("Chi suona?") } }
    private var value: String { switch lesson { case .onda, .cassa: "\(num(hz, 0)) Hz"; case .bassi: "\(num(Physics.mode(pick + 1, 4), 0)) Hz"; case .valvola: "\(num(grid, 1)) V"; case .puntina: "" } }
    private var result: String {
        switch lesson {
        case .onda: let m = Physics.length(hz); return L("Quest'onda è lunga \(m >= 1 ? num(m, 1) + " m" : num(m * 100, 0) + " cm"): \(Physics.like(m)).")
        case .bassi: let v = Physics.swell(pick + 1, a); return v > 0.8 ? L("Qui rimbomba: la nota si gonfia.") : v < 0.25 ? L("Qui la nota sparisce.") : L("Qui la nota è giusta.")
        case .cassa: let w = Physics.woofer(hz); return w > 0.9 ? L("Lavora il cono grande, e più scendi più si muove.") : w < 0.1 ? L("Lavora solo quello piccolo, con movimenti che non vedi.") : L("Qui se la dividono: il filtro passa la nota dall'uno all'altro.")
        case .valvola: let t = Physics.triode(grid); return t.mA < 0.35 ? L("Rubinetto quasi chiuso: passa pochissima corrente.") : L("Passano \(num(t.mA, 1)) mA. Un volt sulla griglia ne sposta circa \(num(abs(Physics.triode(grid + 0.1).volts - Physics.triode(grid - 0.1).volts) / 0.2, 0)) all'uscita.")
        case .puntina: return pick == 1 ? L("Stessa musica a destra e a sinistra: la puntina va solo di lato.") : pick == 0 ? L("Lavora una parete sola: la puntina va in diagonale.") : L("Lavora l'altra parete: diagonale dalla parte opposta.")
        }
    }
}
