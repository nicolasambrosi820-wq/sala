import SwiftUI

extension Store {
    var score: Score? { guard project.car == nil, let c = curve else { return nil }; return Score(project, c) }
}
/// Il punteggio in una riga: numero, barra e parola. Si tocca per capire come salire.
struct ScoreLine: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let s = store.score {
            Button { store.panel = .score } label: {
                HStack(spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) { Text("\(s.total)").font(.system(size: 22, weight: .bold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink); Text(L("su 100")).font(.system(size: 14)).foregroundStyle(Theme.soft).lineLimit(1) }
                    ScoreBar(value: s.total).frame(height: 6)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.soft)
                }.frame(minHeight: 40).contentShape(.rect)
            }.buttonStyle(.plain).animation(.smooth, value: s.total).accessibilityLabel(Text(L("Punteggio \(s.total) su 100, \(s.name)")))
        }
    }
}
struct ScoreBar: View {
    var value: Int
    var body: some View { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Color.primary.opacity(0.1)); Capsule().fill(value < 45 ? Theme.ember : Theme.ink).frame(width: max(6, g.size.width * CGFloat(value) / 100)) } }.accessibilityHidden(true) }
}
/// Da dove viene il numero, e le mosse che lo fanno salire davvero.
struct ScorePage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    var body: some View {
        if let s = store.score {
            let up = store.fixes.map { store.project.climbs($0, from: s) }, amp = store.project.stronger(s)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) { Text("\(s.total)").font(.system(size: 76, weight: .bold)).tracking(-2).monospacedDigit().contentTransition(.numericText()); Text(L("su 100")).font(.system(size: 20)).foregroundStyle(Theme.soft) }
                        ScoreBar(value: s.total).frame(height: 8); Text(s.name).font(.system(size: 20, weight: .semibold)).padding(.top, 4); Text(L("Conta la stanza, dove stanno le casse, i bassi e quanto le casse reggono il volume. Marca e prezzo no.")).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                    }.foregroundStyle(Theme.ink).animation(.smooth, value: s.total)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("Come salire")).font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.ink).padding(.bottom, 4)
                        if let up {
                            ForEach(up, id: \.fix.id) { u in climb(u.gain, u.fix.act.isEmpty ? u.fix.name : u.fix.act, u.fix.buy ? L("Da comprare") : L("Gratis")) { withAnimation { store.use(u.fix) }; close() } }
                            if let amp { climb(amp.gain, L("Un ampli da circa \(amp.watt) W"), L("Il tuo non basta per queste casse a questa distanza")) { store.panel = .pickAmp } }
                            if up.isEmpty, amp == nil { Text(L("Con quello che hai è già messo al meglio.")).font(.system(size: 16)).foregroundStyle(Theme.soft).padding(.vertical, 10) }
                        } else { HStack(spacing: 10) { ProgressView(); Text(L("Provo ogni mossa nella tua stanza")).font(.system(size: 16)).foregroundStyle(Theme.soft) }.padding(.vertical, 14) }
                    }
                    ExamList(toMove: { close(); store.go(.better) })
                    VStack(alignment: .leading, spacing: 16) {
                        Text(L("Da cosa è fatto")).font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.ink)
                        ForEach(s.parts) { p in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack { Text(p.name).font(.system(size: 17, weight: .semibold)); Spacer(); Text("\(p.points)").font(.system(size: 17, weight: .semibold)).monospacedDigit() }.foregroundStyle(Theme.ink)
                                ScoreBar(value: p.points).frame(height: 5); Text(p.say).font(.system(size: 15)).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                            }.accessibilityElement(children: .combine)
                        }
                    }
                    ShareLink(item: Postcard(), preview: SharePreview(store.name)) { HStack(spacing: 8) { Image(systemName: "square.and.arrow.up"); Text(L("Condividi un'immagine")) }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 54).background(RoundedRectangle(cornerRadius: 14).fill(Theme.quiet)).contentShape(.rect) }.buttonStyle(.plain)
                    if store.project.amp.model == nil, !store.project.speaker.active { Text(L("Scegli il tuo ampli per contare anche la potenza.")).font(.system(size: 14)).foregroundStyle(Theme.soft) }
                    Button { store.panel = .todo } label: { HStack(spacing: 10) { Image(systemName: "checklist").font(.system(size: 18)); Text(L("Cose da fare")).font(.system(size: 17, weight: .medium)); Spacer(); Text(store.trust.name).font(.system(size: 15)).foregroundStyle(Theme.soft); Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.soft) }.foregroundStyle(Theme.ink).frame(minHeight: 50).contentShape(.rect) }.buttonStyle(.plain)
                }.padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 32).frame(maxWidth: .infinity, alignment: .leading)
            }.scrollIndicators(.hidden).background(Theme.form)
        } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
    private func climb(_ g: Int, _ t: String, _ say: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 14) {
                Text("+\(g)").font(.system(size: 20, weight: .bold)).monospacedDigit().foregroundStyle(Theme.ember).frame(width: 46, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) { Text(t.hasSuffix(".") ? String(t.dropLast()) : t).font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading); Text(say).font(.system(size: 14)).foregroundStyle(Theme.soft).multilineTextAlignment(.leading) }
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.soft)
            }.padding(.vertical, 10).frame(minHeight: 58).contentShape(.rect).overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
        }.buttonStyle(.plain)
    }
}
