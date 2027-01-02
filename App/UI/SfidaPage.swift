import SwiftUI
import SceneKit

extension Figurine {
    /// La figura di una cosa in vendita: il modello 3D che poi vedi nella stanza, o la sua immagine.
    static func goods(_ a: Articolo) -> UIImage? {
        switch a.cosa {
        case .casse(let m), .sub(let m): return Portrait.photo(m.full)
        case .ampli(let m): return Portrait.photo(m.full)
        case .deck(let d): return deck(d, nil)
        case .unit(let u): return unit(u)
        case .rack(let c): return cabinet(c)
        case .bluetooth: return Cover.image("telefono")
        case .tende: return Cover.image("tende")
        case .mobile(let k, let made, let w, let d, let h): return image("merce " + a.id, wide: max(w, d), high: h, el: 0.3) { var f = Furniture(kind: k, x: 0, y: 0); f.w = w; f.d = d; f.h = h; f.made = made; return Objects3D.furniture(f) }
        case .tappeto(let made, let w, let d): return image("merce " + a.id, wide: max(w, d), high: 0.1, el: 0.75) { var f = Furniture(kind: .tappeto, x: 0, y: 0); f.w = w; f.d = d; f.made = made.map { "sc_" + $0 }; return Objects3D.furniture(f) }
        case .pannello(let k): return image("merce " + a.id, wide: k.size.w, high: k.size.h, el: 0.15) { let n = Objects3D.pad(AcousticPanel(kind: k, wall: 0)), g = SCNNode(), b = n.boundingBox; n.position = SCNVector3(-(b.min.x + b.max.x) / 2, -b.min.y, -(b.min.z + b.max.z) / 2); g.addChildNode(n); return g }
        case .cavo, .stativi: return nil
        }
    }
}
extension Articolo {
    var icon: String { switch cosa { case .cavo: "cable.connector"; case .stativi: "table.furniture"; case .casse, .sub: "hifispeaker"; case .ampli: "amplifier"; case .tappeto, .tende, .mobile, .rack: "sofa"; default: "square.grid.2x2" } }
    /// Due righe di fatti, quelli che servono per scegliere.
    var facts: String {
        switch cosa {
        case .casse(let m): return [m.form == "f" ? L("Da terra") : L("Da appoggiare"), L("scende a \(num(m.f3, 0)) Hz"), m.active ? L("ampli già dentro") : m.ohm.map { L("\(num($0, 0)) ohm") }].compactMap { $0 }.joined(separator: " · ")
        case .sub(let m): return L("Scende a \(num(m.f3, 0)) Hz")
        case .ampli(let m): return m.kind.name + " · " + L("\(num(m.w8, 0)) W per canale") + (Gara.network(m) ? " · " + L("musica di rete") : "")
        case .mobile(_, _, let w, let d, _), .tappeto(_, let w, let d): return L("\(num(w, 2)) × \(num(d, 2)) m")
        case .rack(let c): return L("\(num(c.size.w, 2)) m di larghezza")
        default: return say
        }
    }
}
/// La figura arriva un attimo dopo: la lista non si ferma mentre si disegna.
private struct Shot: View {
    let a: Articolo; var side = 72.0
    @State private var pic: UIImage?
    var body: some View {
        ZStack { RoundedRectangle(cornerRadius: Theme.small, style: .continuous).fill(Theme.pill); if let pic { Image(uiImage: pic).resizable().scaledToFit().padding(5).transition(.opacity) } else { Image(systemName: a.icon).font(.title2.weight(.light)).foregroundStyle(Theme.soft) } }
            .frame(width: side, height: side).task(id: a.id) { await Task.yield(); guard !Task.isCancelled else { return }; withAnimation(.easeOut(duration: 0.2)) { pic = Figurine.goods(a) } }.accessibilityHidden(true)
    }
}
private func chip(_ t: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
    Button { withAnimation(.sala, f) } label: { Text(t).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(on ? Theme.onInk : Theme.ink).padding(.horizontal, 15).frame(minHeight: 40).background(Capsule().fill(on ? Theme.touch : Theme.quiet)).contentShape(.capsule) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
}
private func euro(_ n: Int) -> String { n.formatted(.number.grouping(.automatic)) + " €" }

/// Da spendere meno: si sceglie chi compra e quanti soldi ci sono, poi si entra nella stanza vuota.
struct SfidaPage: View {
    @Environment(Store.self) private var store
    @State private var chi = Chi.studente
    @State private var budget: Int? = 1000
    @State private var saved: Gara?
    @State private var week = Gara.weekly()
    private func art(_ c: Chi) -> String { switch c { case .studente: "monolocale"; case .famiglia: "loft"; case .audiofilo: "jazz"; case .vicini: "mansarda" } }
    private func sum(_ b: Int?) -> String { b.map(euro) ?? L("Senza limite") }
    var body: some View {
        PicturePage {
            Text(L("Una stanza vuota, un cliente, dei soldi. Scegli tutto tu: casse, ampli, cavi, mobili, pannelli e dove metterli.")).font(.body).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
            if let g = saved { Block(title: L("Lasciata a metà")) { Plaque { Line(title: g.chi.title, value: L("\(euro(g.spent)) spesi"), icon: "arrow.uturn.forward", last: true) { store.start(g, again: true) } } } }
            Block(title: L("La stanza della settimana"), say: L("Uguale per tutti fino a domenica")) {
                Button { store.start(week) } label: { PictureTile(title: week.chi.title, detail: sum(week.budget) + " · " + size(week.project.room), done: Notebook.shared.book.feats.contains("settimana.\(week.seed)"), ratio: 1.9) { Plate(name: art(week.chi)) } }.buttonStyle(Press())
            }
            Block(title: L("Chi compra")) { Lane { ForEach(Chi.allCases) { c in Button { withAnimation(.sala) { chi = c; if let b = budget, b < c.least { budget = c.least } } } label: { PictureTile(title: c.title, detail: c.say, done: chi == c) { Plate(name: art(c)) }.frame(width: 210) }.buttonStyle(Press()).accessibilityAddTraits(chi == c ? .isSelected : []) } } }
            Block(title: L("Quanto può spendere")) { Lane { ForEach(Gara.fasce.filter { ($0 ?? 99999) >= chi.least }, id: \.self) { b in chip(sum(b), budget == b) { budget = b } } } }
            Plaque { NavigationLink { FiveHundredPage().navigationTitle(L("500 € da spendere bene")) } label: { HStack(spacing: 14) { Image(systemName: "bolt").frame(width: 28); Text(L("Versione veloce: 500 € in un minuto")).font(.body.weight(.semibold)).multilineTextAlignment(.leading); Spacer(); Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.soft) }.foregroundStyle(Theme.ink).frame(minHeight: 56).contentShape(.rect) }.buttonStyle(.plain) }
            Text(L("Prezzi indicativi: quelli visti in negozi italiani e gli altri stimati. I pezzi fuori produzione si trovano solo usati.")).font(.footnote).foregroundStyle(Theme.soft)
        }.foot { BigButton(title: L("Dammi la stanza"), icon: "key") { store.start(Gara(seed: Int.random(in: 1...900_000), chi: chi, budget: budget)) }.frame(maxWidth: 620) }
            .sensoryFeedback(.selection, trigger: chi).sensoryFeedback(.selection, trigger: budget).onAppear { saved = Gara.load() }
    }
    private func size(_ r: Room) -> String { let b = r.bounds; return L("\(num(b.x1 - b.x0, 2)) × \(num(b.y1 - b.y0, 2)) m") }
}

/// Nella stanza del cliente: soldi, richieste, cosa manca, e alla fine il risultato.
struct GaraCard: View {
    @Environment(Store.self) private var store
    var body: some View { if let g = store.gara { if store.struck, let e = g.event { news(g, e) } else if let r = store.esito { result(g, r) } else { work(g) } } }
    private func money(_ g: Gara) -> some View {
        let l = g.left
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(l.map(euro) ?? euro(g.spent)).font(.title.weight(.bold)).foregroundStyle((l ?? 0) < 0 ? Theme.bad : Theme.ink).contentTransition(.numericText()); Text(l == nil ? L("spesi") : L("rimasti su \(euro(g.cap ?? 0))")).font(.subheadline).foregroundStyle(Theme.soft); Spacer(minLength: 0) }.monospacedDigit()
            if let c = g.cap { GeometryReader { q in Capsule().fill(Theme.pill).overlay(alignment: .leading) { Capsule().fill((l ?? 0) < 0 ? Theme.bad : Theme.touch).frame(width: q.size.width * min(1, max(0, Double(g.spent) / Double(max(1, c))))) } }.frame(height: 8) }
        }.accessibilityElement(children: .combine)
    }
    private func wishes(_ g: Gara, _ mark: Int? = nil) -> some View {
        VStack(alignment: .leading, spacing: 7) { ForEach(g.wants, id: \.self) { w in let ok = g.met(w, mark: mark); HStack(spacing: 10) { Image(systemName: ok == true ? "checkmark.circle.fill" : ok == false && mark != nil ? "xmark.circle" : "circle").foregroundStyle(ok == true ? Theme.good : ok == false && mark != nil ? Theme.bad : Theme.soft).contentTransition(.symbolEffect(.replace)); Text(w.say).font(.subheadline).foregroundStyle(Theme.ink) }.accessibilityElement(children: .combine).accessibilityValue(Text(ok == true ? L("Fatto") : L("Da fare"))) } }
    }
    private func work(_ g: Gara) -> some View {
        let no = g.missing
        return Card { Text(g.chi.title).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); money(g); wishes(g); if let no, !g.buys.isEmpty { Text(no).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.near).fixedSize(horizontal: false, vertical: true) } } foot: {
            VStack(spacing: 8) {
                if no == nil { BigButton(title: store.weighing ? L("Suona…") : L("Prova l'impianto"), icon: "play.fill", busy: store.weighing) { store.weigh() } }
                HStack(spacing: 10) { BigButton(title: L("Negozio"), icon: "cart", main: no != nil) { store.market = true }; BigButton(title: L("Sposta"), icon: "hand.draw", main: false) { withAnimation(.sala) { store.selected = nil; store.arranging = true } } }
                out
            }
        }
    }
    private var out: some View { Button(L("Torna a casa")) { withAnimation { store.home() } }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).frame(minHeight: 40) }
    private func news(_ g: Gara, _ e: Imprevisto) -> some View {
        Card { VStack(alignment: .leading, spacing: 6) { Text(L("Imprevisto")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.near); Text(e.title).font(.title2.weight(.bold)).foregroundStyle(Theme.ink); Text(e.say(abs(g.swing))).font(.body).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true); money(g) } foot: { BigButton(title: L("Va bene, sistemo")) { withAnimation(.sala) { store.struck = false } } }.sensoryFeedback(.warning, trigger: e)
    }
    private func result(_ g: Gara, _ r: Gara.Esito) -> some View {
        let found = store.rivale
        return Card {
            HStack(alignment: .firstTextBaseline, spacing: 12) { Text("\(r.mark)").font(.system(size: 52, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.ink); VStack(alignment: .leading, spacing: 2) { Text(r.happy == r.of ? L("Il cliente è contento") : L("\(r.happy) richieste su \(r.of)")).font(.body.weight(.semibold)).foregroundStyle(r.happy == r.of ? Theme.good : Theme.near); Text(r.left.map { L("\(euro(r.spent)) spesi, \(euro($0)) rimasti") } ?? L("\(euro(r.spent)) spesi")).font(.subheadline).foregroundStyle(Theme.soft) } }.accessibilityElement(children: .combine)
            if r.happy < r.of { wishes(g, r.mark) }
            if let f = g.rival, let m = f.mark { Text(r.mark > m ? L("Hai battuto il tuo amico, che era a \(m).") : r.mark == m ? L("Pari col tuo amico: \(m).") : L("Il tuo amico è a \(m). Riprova.")).font(.body.weight(.semibold)).foregroundStyle(Theme.ink) }
            if let w = r.worth.first, w.points >= 1 { VStack(alignment: .leading, spacing: 7) { Text(L("Dove i soldi hanno reso")).font(.body.weight(.bold)).foregroundStyle(Theme.ink); ForEach(r.worth.prefix(4)) { v in let n = Int(v.points.rounded()); HStack { Text(v.name).lineLimit(1); Spacer(minLength: 8); Text(n > 0 ? "+\(n)" : "\(n)").fontWeight(.semibold).foregroundStyle(n > 0 ? Theme.good : n < 0 ? Theme.bad : Theme.soft); Text(euro(v.euro)).foregroundStyle(Theme.soft).frame(minWidth: 70, alignment: .trailing) }.font(.subheadline).monospacedDigit().foregroundStyle(Theme.ink) } } }
            VStack(alignment: .leading, spacing: 6) {
                if let b = found { Text(b.mark <= r.mark ? L("Hai fatto meglio di me: io arrivo a \(b.mark).") : L("Io arrivo a \(b.mark) con \(euro(b.gara.spent)).")).font(.body.weight(.bold)).foregroundStyle(Theme.ink); if b.mark > r.mark { Text(b.gara.buys.compactMap { $0.item?.label }.joined(separator: ", ")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }
                else if store.seeking { HStack(spacing: 10) { ProgressView(); Text(L("Cerco la spesa migliore tra tutto il catalogo…")).font(.subheadline).foregroundStyle(Theme.soft) } }
            }
        } foot: {
            VStack(spacing: 8) {
                HStack(spacing: 10) { BigButton(title: L("Miglioralo"), icon: "arrow.clockwise") { withAnimation(.sala) { store.esito = nil } }; ShareLink(item: GaraFile(), preview: SharePreview(L("Fai meglio di me: \(r.mark)"))) { Image(systemName: "square.and.arrow.up").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: Theme.tall, height: Theme.tall).background(Theme.ink.opacity(0.07), in: .circle) }.accessibilityLabel(Text(L("Sfida un amico"))) }
                out
            }
        }.sensoryFeedback(.success, trigger: r)
    }
}
/// Il file della sfida: la stanza vuota e il voto da battere.
struct GaraFile: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .sala) { (_: GaraFile) in guard let u = await MainActor.run(body: { Store.shared.dare() }) else { throw CocoaError(.fileWriteUnknown) }; return SentTransferredFile(u) }
    }
}

/// Il negozio: tutto il catalogo, non solo i consigliati.
struct Market: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var dept: Articolo.Reparto? = .casse
    @State private var query = ""
    @State private var second = false
    @State private var fits = true
    @State private var cheap = true
    @State private var open: String?
    @State private var dove = Dove.lati
    @State private var no: String?
    private func usedSale(_ a: Articolo) -> Bool {
        second && ![.cavi, .mobili, .stanza].contains(a.reparto)
    }
    private func price(_ g: Gara, _ a: Articolo) -> Int? { g.price(a, used: usedSale(a)) }
    private func goods(_ g: Gara) -> [Articolo] {
        let w = query.split(separator: " ").map(String.init), cap = g.left
        return Articolo.all.filter { a in
            guard w.isEmpty ? a.reparto == dept : w.allSatisfy({ a.label.localizedCaseInsensitiveContains($0) }), let p = price(g, a) else { return false }
            // Quello che hai già di quel tipo torna indietro: si conta anche quel prezzo.
            return !fits || cap == nil || p <= cap! + back(g, a)
        }.sorted { let p = (price(g, $0) ?? 0, $0.id), q = (price(g, $1) ?? 0, $1.id); return cheap ? p < q : p > q }
    }
    private func back(_ g: Gara, _ a: Articolo) -> Int { g.tradeIn(a) }
    var body: some View {
        if let g = store.gara {
            VStack(spacing: 0) {
                HStack(spacing: 12) { VStack(alignment: .leading, spacing: 1) { Text(g.left.map(euro) ?? euro(g.spent)).font(.title2.weight(.bold)).foregroundStyle(Theme.ink).contentTransition(.numericText()); Text(g.left == nil ? L("spesi") : L("da spendere")).font(.footnote).foregroundStyle(Theme.soft) }.monospacedDigit().accessibilityElement(children: .combine); Spacer(); CloseKey { dismiss() } }.padding(.horizontal, Theme.rim).padding(.vertical, 10)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) { Image(systemName: "magnifyingglass").foregroundStyle(Theme.soft); TextField(L("Cerca in tutto il negozio"), text: $query).font(.body).autocorrectionDisabled(); if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).frame(width: 36, height: 36).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(L("Cancella"))) } }.padding(.horizontal, 14).frame(height: 50).background(Theme.cell, in: .rect(cornerRadius: Theme.mid, style: .continuous))
                        Lane { if !g.buys.isEmpty { chip(L("Comprati (\(g.buys.count))"), dept == nil && query.isEmpty) { dept = nil; query = "" } }; ForEach(Articolo.Reparto.allCases) { r in chip(r.name, dept == r && query.isEmpty) { dept = r; query = ""; open = nil; if [.cavi, .mobili, .stanza].contains(r) { second = false } } } }
                        if dept == nil, query.isEmpty, !g.buys.isEmpty { bought(g) } else { shelf(g) }
                    }.padding(.horizontal, Theme.rim).padding(.bottom, 30).frame(maxWidth: 760).frame(maxWidth: .infinity)
                }.scrollDismissesKeyboard(.immediately)
                .onChange(of: g.buys.count) { _, count in if count == 0 && dept == nil { dept = .casse; open = nil } }
            }.background(Theme.form.ignoresSafeArea()).sensoryFeedback(.success, trigger: g.buys.count).animation(.sala, value: g.spent)
                .alert(no ?? "", isPresented: Binding(get: { no != nil }, set: { if !$0 { no = nil } })) { Button(L("Va bene")) { no = nil } }
                .onAppear { if let k = CommandLine.arguments.firstIndex(of: "-reparto"), CommandLine.arguments.indices.contains(k + 1) { dept = Articolo.Reparto(rawValue: CommandLine.arguments[k + 1]) } }
        }
    }
    @ViewBuilder private func shelf(_ g: Gara) -> some View {
        let l = goods(g), old = !query.isEmpty || (dept.map { ![.cavi, .mobili, .stanza].contains($0) } ?? true)
        HStack(spacing: 8) { if old { chip(second ? L("Usato") : L("Nuovo"), second) { second.toggle(); open = nil } }; if g.left != nil { chip(L("Ci sto dentro"), fits) { fits.toggle() } }; chip(cheap ? L("Dal meno caro") : L("Dal più caro"), false) { cheap.toggle() } }.minimumScaleFactor(0.8).lineLimit(1)
        if second, old { Text(L("Costa meno, ma una cosa su tre ha un guasto che scopri a casa. Se la rendi, riprendi quattro quinti.")).font(.footnote).foregroundStyle(Theme.soft) }
        if l.isEmpty { Text(fits ? L("Con questi soldi non c'è niente qui.") : L("Qui non c'è niente.")).foregroundStyle(Theme.soft).padding(.vertical, 20) }
        LazyVStack(spacing: 0) { ForEach(l) { a in row(g, a, last: a.id == l.last?.id) } }.padding(.horizontal, 14).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous))
    }
    private func row(_ g: Gara, _ a: Articolo, last: Bool) -> some View {
        let p = price(g, a) ?? 0, mine = g.buys.contains { $0.art == a.id }, on = open == a.id
        return VStack(spacing: 0) {
            Button { withAnimation(.sala) { open = on ? nil : a.id; if case .pannello(let k) = a.cosa { dove = Dove.all(k)[0] } } } label: {
                HStack(spacing: 12) {
                    Shot(a: a); VStack(alignment: .leading, spacing: 2) { Text(a.label).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(a.facts).font(.footnote).foregroundStyle(Theme.soft) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4); VStack(alignment: .trailing, spacing: 2) { Text(euro(p)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink); if mine { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good) } else if usedSale(a), p < a.price { Text(euro(a.price)).font(.footnote).strikethrough().foregroundStyle(Theme.soft) } }
                }.padding(.vertical, 9).contentShape(.rect)
            }.buttonStyle(.plain)
            if on {
                VStack(alignment: .leading, spacing: 10) {
                    if !a.say.isEmpty, a.say != a.facts { Text(a.say).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                    if a.fonte != .visto { Text(a.fonte == .fuori ? L("Fuori produzione: prezzo indicativo dell'usato.") : L("Prezzo stimato.")).font(.footnote).foregroundStyle(Theme.soft) }
                    if case .pannello(let k) = a.cosa { Picker(L("Dove li metti"), selection: $dove) { ForEach(Dove.all(k)) { Text($0.name).tag($0) } }.pickerStyle(.menu).tint(Theme.ink) }
                    BigButton(title: a.reparto == .casse || a.reparto == .ampli ? L("Compra e metti nella stanza") : L("Compra"), icon: "cart.badge.plus") { take(a) }
                }.padding(.bottom, 14).transition(.opacity)
            }
            if !last { Theme.line.frame(height: 1).padding(.leading, 84) }
        }
    }
    private func take(_ a: Articolo) {
        var d: Dove?; if case .pannello = a.cosa { d = dove }; let u = usedSale(a)
        if let r = store.spend({ $0.buy(a, used: u, dove: d) }) { no = Gara.say(r) } else { withAnimation(.sala) { open = nil }; if store.gara?.buys.last?.broken == true { withAnimation(.sala) { dept = nil; query = "" } } }
    }
    private func bought(_ g: Gara) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(g.buys.reversed()) { b in if let a = b.item {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) { Shot(a: a); VStack(alignment: .leading, spacing: 2) { Text(a.label).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(b.used ? L("Usato, \(euro(b.paid))") : euro(b.paid)).font(.subheadline).monospacedDigit().foregroundStyle(Theme.soft); if let d = b.dove.flatMap(Dove.init) { Text(d.name).font(.footnote).foregroundStyle(Theme.soft) } }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 4); Button { _ = store.spend { $0.giveBack(b.id); return nil } } label: { Text(L("Rendi")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 14).frame(minHeight: 40).background(Theme.ink.opacity(0.07), in: .capsule) }.buttonStyle(.plain) }
                    if let f = b.guasto { if b.broken {
                        VStack(alignment: .leading, spacing: 4) { Text(f.title).font(.body.weight(.semibold)).foregroundStyle(Theme.bad); Text(f.say).font(.subheadline).foregroundStyle(Theme.soft) }.fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) { BigButton(title: L("Lo fai tu, \(f.hand) €")) { mend(b, true) }; BigButton(title: L("Laboratorio, \(f.shop) €"), main: false) { mend(b, false) } }
                    } else { Label(L("Riparato"), systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.good) } }
                }.padding(14).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous))
            } }
            if g.lost > 0 { Text(L("Persi con resi e riparazioni: \(euro(g.lost))")).font(.subheadline).foregroundStyle(Theme.soft) }
        }
    }
    private func mend(_ b: Acquisto, _ hand: Bool) { var ok = false; _ = store.spend { ok = $0.fix(b.id, hand: hand); return nil }; if !ok { no = Gara.say(.soldi) } }
}
