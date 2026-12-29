import SwiftUI

/// Il museo: si sceglie il decennio e si entra.
struct MuseumPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        PanelForm { Section { ForEach(Decade.allCases) { d in MoreRow(title: d.name, detail: d.say, icon: Notebook.shared.book.feats.contains("museo." + d.rawValue) ? "checkmark.circle" : "clock") { store.visit(d) } } } footer: { Text(L("Le stanze e le date sono di allora, gli apparecchi sono di oggi e gli somigliano.")).font(.footnote).foregroundStyle(Theme.soft) } }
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
                Text(n.map { at.moves[$0].why } ?? at.hint).font(.subheadline).foregroundStyle(Theme.soft)
                if let m, let n { Text(L("Voto: da \(m.now) a \(m.then[n])")).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink).contentTransition(.numericText()) }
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
/// Cinquecento euro e un cliente. Alla fine si confronta con la spesa migliore, provate tutte dal motore.
struct FiveHundredPage: View {
    @State private var cart = Spesa(who: .dischi)
    @State private var result: (mine: Int, top: Int, best: Spesa)?
    @State private var busy = false
    var body: some View {
        PanelForm {
            Section { Picker(L("Chi compra"), selection: Binding(get: { cart.who }, set: { w in cart = Spesa(who: w); result = nil })) { ForEach(Cliente.allCases) { Text($0.title).tag($0) } }; Text(cart.who.say).font(.subheadline).foregroundStyle(Theme.soft) }
            ForEach(Merce.Kind.allCases, id: \.self) { k in Section(title(k)) { ForEach(Merce.all.filter { $0.kind == k }) { row($0) } } }
            Section {
                HStack { Text(L("In tutto")).fontWeight(.semibold); Spacer(); Text("\(cart.sum) € / \(Spesa.cap) €").fontWeight(.semibold).monospacedDigit().foregroundStyle(cart.sum > Spesa.cap ? Theme.bad : Theme.ink) }
                if let s = cart.missing ?? cart.waste { Text(s).font(.subheadline).foregroundStyle(Theme.near) }
                if let r = result {
                    VStack(alignment: .leading, spacing: 4) { Text(r.mine >= r.top - 1 ? L("Meglio di così non si può: \(r.mine)") : L("Il tuo fa \(r.mine), si arriva a \(r.top)")).font(.title3.weight(.bold)); if r.mine < r.top - 1 { Text(L("Con \(r.best.sum) €: \(r.best.items.map(\.name).joined(separator: ", ")).")).font(.subheadline).foregroundStyle(Theme.soft) }; Text(L("Nel voto contano casse, posto e stanza. Tappeto e tende spesso valgono più di una cassa più cara.")).font(.footnote).foregroundStyle(Theme.soft) }
                } else { MainButton(title: busy ? L("Le provo tutte…") : L("Prova l'impianto"), icon: "play.fill", busy: busy) { run() }.disabled(busy || cart.missing != nil) }
            } footer: { Text(L("Prezzi visti in negozi italiani a dicembre 2026 e arrotondati, tappeto e tende a spanne. Cambiano spesso.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func title(_ k: Merce.Kind) -> String { switch k { case .casse: L("Casse"); case .ampli: L("Amplificatore"); case .sorgente: L("Da dove esce la musica"); case .stanza: L("Per la stanza") } }
    private func row(_ m: Merce) -> some View {
        let on = cart.picks.contains(m.id)
        return Button { withAnimation(.snappy(duration: 0.2)) { cart.toggle(m); result = nil } } label: { HStack { Text(m.name).foregroundStyle(Theme.ink); Spacer(); Text("\(m.price) €").monospacedDigit().foregroundStyle(Theme.soft); Image(systemName: on ? "checkmark.circle.fill" : "circle").foregroundStyle(on ? Theme.blue : Theme.soft) }.contentShape(.rect) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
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
