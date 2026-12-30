import SwiftUI

/// Il museo: una sala per decennio, in fila come in un corridoio.
struct MuseumPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let seen = Notebook.shared.book.feats
        PicturePage {
            Tiles(least: 300) { ForEach(Decade.allCases) { d in Button { store.visit(d) } label: { PictureTile(title: d.name, detail: d.say, done: seen.contains("museo." + d.rawValue), ratio: 1.6) { Plate(name: d.rawValue) } }.buttonStyle(Press()) } }
            Text(L("Le stanze e le date sono di allora, gli apparecchi sono di oggi e gli somigliano.")).font(.footnote).foregroundStyle(Theme.soft)
        }
    }
}
/// Dentro la stanza col difetto: tre mosse, e il motore dice quale valeva.
struct MysteryCard: View {
    let at: Caso
    @Environment(Store.self) private var store
    private var next: Caso? { let l = Caso.allCases; return l.firstIndex(of: at).flatMap { l.indices.contains($0 + 1) ? l[$0 + 1] : nil } }
    var body: some View {
        let m = store.marks, n = store.guess, won = n == 0
        Card {
            VStack(alignment: .leading, spacing: 4) {
                Text(n == nil ? L("Cosa sposti?") : won ? L("Era quello") : L("Non era quello")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                if let m, let n { Jump(from: m.now, to: m.then[n]) }
                Text(n.map { at.moves[$0].why } ?? at.hint).font(.body).foregroundStyle(Theme.soft)
            }.fixedSize(horizontal: false, vertical: true)
        } foot: {
            VStack(spacing: 8) {
                if n == nil { ForEach(at.order, id: \.self) { k in BigButton(title: at.moves[k].name, main: false) { withAnimation(.sala) { store.attempt(k) } } } }
                else if !won { BigButton(title: L("Rimetti com'era e riprova"), icon: "arrow.uturn.backward") { withAnimation(.sala) { store.attempt(nil) } } }
                else if let next { BigButton(title: L("Prossima stanza"), icon: "arrow.right") { withAnimation { store.play(next) } } }
                if n == nil || won { Button(L("Torna a casa")) { withAnimation { store.home() } }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue).frame(minHeight: 36) }
            }.sensoryFeedback(trigger: n) { _, k in k == nil ? nil : k == 0 ? .success : .warning }
        }
    }
}
extension Merce {
    /// La figura del prodotto. Giradischi, telefono, tappeto e tende sono disegni nostri, non quel modello preciso.
    var picture: UIImage? { switch id { case "telefono", "piatto", "lp120", "tappeto", "tende": Cover.image(id); default: Portrait.photo(name) } }
}
/// Cinquecento euro e un cliente. Alla fine si confronta con la spesa migliore, provate tutte dal motore.
struct FiveHundredPage: View {
    @State private var cart = Spesa(who: .dischi)
    @State private var result: (mine: Int, top: Int, best: Spesa)?
    @State private var busy = false
    var body: some View {
        ScrollViewReader { go in
            PicturePage {
                Block(title: L("Chi compra")) { Lane { ForEach(Cliente.allCases) { w in client(w) } } }
                ForEach(Merce.Kind.allCases, id: \.self) { k in Block(title: title(k)) { Lane { ForEach(Merce.all.filter { $0.kind == k }) { m in Button { withAnimation(.snappy(duration: 0.2)) { cart.toggle(m); result = nil } } label: { ProductTile(name: m.name, note: m.price == 0 ? L("Gratis") : "\(m.price) €", image: m.picture, on: cart.picks.contains(m.id)) }.buttonStyle(Press()) } } } }
                if let r = result { outcome(r).id("esito") }
                Text(L("Prezzi visti in negozi italiani a dicembre 2026 e arrotondati, tappeto e tende a spanne. Cambiano spesso.")).font(.footnote).foregroundStyle(Theme.soft)
            }
            .safeAreaInset(edge: .bottom) { till }
            .onChange(of: result?.mine) { _, n in if n != nil { withAnimation(.sala) { go.scrollTo("esito", anchor: .bottom) } } }
            .onAppear { if CommandLine.arguments.contains("budget_fatto") { cart.picks = ["R1700BT", "piatto", "tappeto"]; run() } else if CommandLine.arguments.contains("-shot") { cart.picks = ["R1280DB", "piatto"] } }
        }.sensoryFeedback(.selection, trigger: cart.picks)
    }
    private func client(_ w: Cliente) -> some View {
        let on = cart.who == w
        return Button { withAnimation(.snappy(duration: 0.2)) { cart = Spesa(who: w); result = nil } } label: {
            VStack(alignment: .leading, spacing: 4) { Text(w.title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(w.say).font(.subheadline).foregroundStyle(Theme.soft) }.multilineTextAlignment(.leading).padding(16).frame(width: 232, alignment: .topLeading).frame(minHeight: 112, alignment: .topLeading)
                .background(Theme.cell, in: .rect(cornerRadius: Theme.mid, style: .continuous)).overlay { RoundedRectangle(cornerRadius: Theme.mid, style: .continuous).strokeBorder(on ? Theme.blue : Theme.line.opacity(0.6), lineWidth: on ? 3 : 1) }
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
    }
    /// La cassa del negozio: quanto hai speso, cosa manca, e il pulsante. Resta sempre in vista.
    private var till: some View {
        let over = cart.sum > Spesa.cap
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) { Text("\(cart.sum) €").font(.title.weight(.bold)).foregroundStyle(over ? Theme.bad : Theme.ink).contentTransition(.numericText()); Text(L("su \(Spesa.cap) €")).foregroundStyle(Theme.soft); Spacer(); if let s = cart.missing ?? cart.waste { Text(s).font(.subheadline).foregroundStyle(Theme.near).multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.85) } }.monospacedDigit()
            GeometryReader { g in Capsule().fill(Theme.pill).overlay(alignment: .leading) { Capsule().fill(over ? Theme.bad : Theme.blue).frame(width: g.size.width * min(1, Double(cart.sum) / Double(Spesa.cap))) } }.frame(height: 8)
            BigButton(title: busy ? L("Le provo tutte…") : L("Prova l'impianto"), icon: "play.fill", busy: busy) { run() }.disabled(busy || cart.missing != nil).opacity(cart.missing == nil ? 1 : 0.45)
        }.padding(16).glassEffect(.regular, in: .rect(cornerRadius: Theme.round)).padding(.horizontal, 12).padding(.bottom, 8).frame(maxWidth: 620).frame(maxWidth: .infinity)
    }
    private func outcome(_ r: (mine: Int, top: Int, best: Spesa)) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(r.mine >= r.top - 1 ? L("Meglio di così non si può: \(r.mine)") : L("Il tuo fa \(r.mine), si arriva a \(r.top)")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
            if r.mine < r.top - 1 { Text(L("La spesa migliore costa \(r.best.sum) €")).font(.subheadline).foregroundStyle(Theme.soft); Lane { ForEach(r.best.items) { m in ProductTile(name: m.name, note: "\(m.price) €", image: m.picture, side: 96) } } }
            Text(L("Nel voto contano casse, posto e stanza. Tappeto e tende spesso valgono più di una cassa più cara.")).font(.subheadline).foregroundStyle(Theme.soft)
        }
    }
    private func title(_ k: Merce.Kind) -> String { switch k { case .casse: L("Casse"); case .ampli: L("Amplificatore"); case .sorgente: L("Da dove esce la musica"); case .stanza: L("Per la stanza") } }
    private func run() {
        busy = true; let c = cart
        Task {
            let r = await Task.detached(priority: .userInitiated) { Deep.run { () -> (Double, Double, Spesa) in let a = c.mark, b = Spesa.best(c.who); return (a, b?.1 ?? a, b?.0 ?? c) } }.value
            busy = false; guard cart == c else { return }; withAnimation(.sala) { result = (Int(r.0.rounded()), Int(r.1.rounded()), r.2) }; if r.0 >= r.1 - 1 { Notebook.shared.edit { $0.feats.insert("budget." + c.who.rawValue) } }
        }
    }
}
/// La cartolina del retro: i tuoi cavi in ordine.
struct CableCard: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { (_: CableCard) in
            guard let d = await MainActor.run(body: { CableCard.draw(Store.shared)?.pngData() }) else { throw CocoaError(.fileWriteUnknown) }; return d
        }.suggestedFileName("Sala-cavi.png")
    }
    @MainActor static func draw(_ store: Store) -> UIImage? {
        guard let shot = store.backShot?() else { return nil }; let W = 1080.0, H = 1350.0, dark = UITraitCollection.current.userInterfaceStyle == .dark, back = Theme.stage(dark), ink = UIColor(hex: dark ? 0xF4F5F7 : 0x111214), soft = UIColor(hex: dark ? 0xA0A5AE : 0x5F646C), n = store.project.wires.count
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: f).image { x in
            back.setFill(); x.fill(CGRect(x: 0, y: 0, width: W, height: H)); let k = min(W / shot.size.width, 980 / shot.size.height), w = shot.size.width * k, h = shot.size.height * k; shot.draw(in: CGRect(x: (W - w) / 2, y: 40 + (980 - h) / 2, width: w, height: h))
            func put(_ t: String, _ size: Double, _ weight: UIFont.Weight, _ c: UIColor, _ y: Double, _ left: Double = 72) { (t as NSString).draw(at: CGPoint(x: left, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: c]) }
            put(L("Collegato da me"), 64, .bold, ink, 1080); put(n == 1 ? L("1 cavo, al posto giusto") : L("\(n) cavi, tutti al posto giusto"), 38, .regular, soft, 1164); put("Sala", 30, .bold, ink, 1278); put("@sala.la.app", 30, .regular, soft, 1278, 146)
        }
    }
}
