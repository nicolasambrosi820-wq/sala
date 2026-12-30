import SwiftUI

// Le pagine da guardare: figure grandi, poche parole. Le figure sono scatti di questa app o i suoi stessi modelli, mai foto prese in giro.

enum Cover {
    private static let kept = NSCache<NSString, UIImage>()
    static func image(_ n: String) -> UIImage? {
        if let i = kept.object(forKey: n as NSString) { return i }
        guard let u = Bundle.main.url(forResource: "v_" + n, withExtension: "webp"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) else { return nil }; kept.setObject(i, forKey: n as NSString); return i
    }
}
/// Come `PanelForm`, ma con le figure al posto delle righe.
struct PicturePage<C: View>: View {
    @Environment(\.horizontalSizeClass) private var width
    @State private var own = 0.0
    @ViewBuilder var content: () -> C
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 28) { content() }.padding(.horizontal, Theme.rim).padding(.top, 8).padding(.bottom, 28).frame(maxWidth: 900).frame(maxWidth: .infinity) }
            .defaultScrollAnchor(CommandLine.arguments.contains("scoprigiu") ? .bottom : .top)
            .onScrollGeometryChange(for: Double.self) { Double($0.contentSize.height + $0.contentInsets.top) } action: { _, n in own = n; Store.shared.panelNeed = n }.onAppear { if own > 0 { Store.shared.panelNeed = own } }
            .background(width != .compact ? Color.clear : Theme.form).containerBackground(.clear, for: .navigation)
    }
}
/// Un titolo e quello che ci sta sotto.
struct Block<C: View>: View {
    var title: String, say = ""
    @ViewBuilder var content: () -> C
    var body: some View { VStack(alignment: .leading, spacing: 12) { VStack(alignment: .leading, spacing: 3) { Text(title).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader); if !say.isEmpty { Text(say).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) } }; content() } }
}
/// Le figure in colonne: due sul telefono, di più dove c'è posto.
struct Tiles<C: View>: View {
    var least = 150.0
    @ViewBuilder var content: () -> C
    var body: some View { LazyVGrid(columns: [GridItem(.adaptive(minimum: least), spacing: 14, alignment: .top)], alignment: .leading, spacing: 20) { content() } }
}
/// Una figura col suo nome. Si tocca tutta.
struct PictureTile<A: View>: View {
    var title: String, detail = "", done = false, ratio = 1.32
    @ViewBuilder var art: () -> A
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear.aspectRatio(ratio, contentMode: .fit).overlay { art() }.clipShape(.rect(cornerRadius: Theme.mid, style: .continuous))
                .overlay(alignment: .topTrailing) { if done { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(Theme.onInk).frame(width: 26, height: 26).background(Theme.blue, in: .circle).padding(9) } }
            VStack(alignment: .leading, spacing: 2) { Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); if !detail.isEmpty { Text(detail).font(.subheadline).foregroundStyle(Theme.soft) } }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 3)
        }.contentShape(.rect).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
}
/// Una copertina che riempie il suo riquadro.
struct Plate: View {
    var name: String
    var body: some View { if let i = Cover.image(name) { Image(uiImage: i).resizable().scaledToFill() } else { ZStack { Theme.quiet; Image(systemName: "photo").font(.title3).foregroundStyle(Theme.soft) } } }
}
struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.97 : 1).animation(.snappy(duration: 0.18), value: c.isPressed) } }
/// Un prodotto: la sua figura, il nome, e se è scelto.
struct ProductTile: View {
    var name: String, note = "", image: UIImage?, icon = "hifispeaker", on = false, side = 118.0
    var body: some View {
        VStack(spacing: 7) {
            ZStack { RoundedRectangle(cornerRadius: Theme.mid, style: .continuous).fill(Theme.cell); if let image { Image(uiImage: image).resizable().scaledToFit().padding(12) } else { Image(systemName: icon).font(.system(size: 34, weight: .light)).foregroundStyle(Theme.soft) } }
                .frame(width: side, height: side).overlay { RoundedRectangle(cornerRadius: Theme.mid, style: .continuous).strokeBorder(on ? Theme.blue : Theme.line.opacity(0.6), lineWidth: on ? 3 : 1) }
                .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(Theme.onInk).frame(width: 22, height: 22).background(Theme.blue, in: .circle).padding(8) } }
            VStack(spacing: 1) { Text(name).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(2).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true); if !note.isEmpty { Text(note).font(.footnote).monospacedDigit().foregroundStyle(Theme.soft) } }
        }.frame(width: side).contentShape(.rect).accessibilityElement(children: .combine).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}
/// Una fila che scorre di lato fino al bordo dello schermo.
struct Lane<C: View>: View {
    var edge = Theme.rim
    @ViewBuilder var content: () -> C
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { HStack(alignment: .top, spacing: 12) { content() }.padding(.horizontal, edge).padding(.vertical, 3) }.padding(.horizontal, -edge) }
}
/// I voti prima e dopo, grandi.
struct Jump: View {
    var from: Int, to: Int
    var body: some View { HStack(spacing: 12) { Text("\(from)").foregroundStyle(Theme.soft); Image(systemName: "arrow.right").font(.title3.weight(.semibold)).foregroundStyle(Theme.soft); Text("\(to)").foregroundStyle(to > from + 2 ? Theme.good : to < from - 2 ? Theme.bad : Theme.ink).contentTransition(.numericText()) }.font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit().accessibilityElement().accessibilityLabel(Text(L("Voto: da \(from) a \(to)"))) }
}
/// I traguardi come medaglie: l'anello si riempie, poi la medaglia si colora.
struct Medals: View {
    let goals: [Goal]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10, alignment: .top)], spacing: 18) {
            ForEach(goals.filter(\.done) + goals.filter { !$0.done }) { g in
                VStack(spacing: 8) {
                    ZStack {
                        Circle().fill(g.done ? AnyShapeStyle(LinearGradient(colors: [Color(uiColor: UIColor(hex: 0xF3D48A)), Color(uiColor: UIColor(hex: 0xB98533))], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Theme.pill))
                        if g.done { Circle().strokeBorder(Color.white.opacity(0.45), lineWidth: 1.5).padding(5) } else { Circle().trim(from: 0, to: Double(min(g.have, g.want)) / Double(max(1, g.want))).stroke(Theme.blue, style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90)).padding(2) }
                        Image(systemName: g.icon).font(.title3.weight(.medium)).foregroundStyle(g.done ? Color(uiColor: UIColor(hex: 0x4A3210)) : Theme.soft)
                    }.frame(width: 72, height: 72)
                    Text(g.title).font(.footnote.weight(g.done ? .semibold : .regular)).foregroundStyle(g.done ? Theme.ink : Theme.soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    if !g.done, g.want > 1 { Text("\(g.have)/\(g.want)").font(.footnote).monospacedDigit().foregroundStyle(Theme.soft) }
                }.accessibilityElement(children: .combine).accessibilityValue(Text(g.done ? L("Fatto") : "\(g.have)/\(g.want)"))
            }
        }.padding(.vertical, 8)
    }
}
