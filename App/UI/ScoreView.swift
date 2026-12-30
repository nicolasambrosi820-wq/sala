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
                    HStack(alignment: .firstTextBaseline, spacing: 3) { Text("\(s.total)").font(.title.weight(.bold)).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink); Text(L("su 100")).font(.footnote).foregroundStyle(Theme.soft).lineLimit(1) }
                    ScoreBar(value: s.total).frame(height: 6)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                }.frame(minHeight: 40).contentShape(.rect)
            }.buttonStyle(.plain).animation(.sala, value: s.total).accessibilityLabel(Text(L("Punteggio \(s.total) su 100, \(s.name)")))
        }
    }
}
struct ScoreBar: View {
    var value: Int
    var body: some View { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Color.primary.opacity(0.1)); Capsule().fill(value < 45 ? Theme.ember : Theme.touch).frame(width: max(6, g.size.width * CGFloat(value) / 100)) } }.accessibilityHidden(true) }
}
/// Da dove viene il numero, e le mosse che lo fanno salire davvero.
/// Un capitolo chiuso: si apre solo per chi lo cerca.
struct Fold<C: View>: View {
    var title: String
    @ViewBuilder var content: () -> C
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { withAnimation(.sala) { open.toggle() } } label: { HStack { Text(title).font(.title3.weight(.bold)); Spacer(); Image(systemName: "chevron.down").font(.body.weight(.semibold)).foregroundStyle(Theme.soft).rotationEffect(.degrees(open ? 180 : 0)) }.foregroundStyle(Theme.ink).frame(minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityValue(Text(open ? L("Aperto") : L("Chiuso")))
            if open { content().transition(.opacity) }
        }
    }
}
struct ScorePage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    var body: some View {
        if let s = store.score {
            let up = store.fixes.map { store.project.climbs($0, from: s) }, amp = store.project.stronger(s)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) { Text("\(s.total)").font(.system(size: 76, weight: .bold)).tracking(-2).monospacedDigit().contentTransition(.numericText()); VStack(alignment: .leading, spacing: 0) { Text(L("su 100")).font(.title3); Text("± \(Trust.margin(store.project))").font(.title3.weight(.semibold)).monospacedDigit() }.foregroundStyle(Theme.soft) }.accessibilityElement(children: .combine)
                        ScoreBar(value: s.total).frame(height: 8); Text(s.name).font(.title3.weight(.semibold)).padding(.top, 4); Text(trust).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true); Text(L("Conta la stanza, dove stanno le casse, i bassi e quanto le casse reggono il volume. Marca e prezzo no.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                    }.foregroundStyle(Theme.ink).animation(.sala, value: s.total)
                    if !s.faults.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(L("Cosa toglie punti")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.bottom, 4)
                            ForEach(s.faults.prefix(4), id: \.part.id) { l in
                                HStack(alignment: .firstTextBaseline, spacing: 14) {
                                    Text("−\(max(1, Int(l.points.rounded())))").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.ink).frame(width: 46, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(l.part.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                                        Text(l.part.say).font(.subheadline).foregroundStyle(Theme.soft)
                                        Text(l.part.todo).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink)
                                    }.fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }.padding(.vertical, 10).overlay(alignment: .bottom) { Theme.line.frame(height: 1) }.accessibilityElement(children: .combine)
                            }
                        }
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("Come salire")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.bottom, 4)
                        if let up {
                            ForEach(up, id: \.fix.id) { u in climb(u.gain, u.fix.act.isEmpty ? u.fix.name : u.fix.act, u.fix.buy ? L("Da comprare") : L("Gratis")) { close(); withAnimation { store.pick(u.fix) } } }
                            if let amp { climb(amp.gain, L("Un ampli da circa \(amp.watt) W"), L("Il tuo non basta per queste casse a questa distanza")) { store.panel = .pickAmp } }
                            if up.isEmpty, amp == nil { Text(s.total < 80 ? L("Spostando le cose non si guadagna altro. Resta quello che leggi qui sopra.") : L("Con quello che hai è già messo al meglio.")).font(.subheadline).foregroundStyle(Theme.soft).padding(.vertical, 10) }
                        } else { HStack(spacing: 10) { ProgressView(); Text(L("Provo ogni mossa nella tua stanza")).font(.subheadline).foregroundStyle(Theme.soft) }.padding(.vertical, 14) }
                    }
                    ExamList(toMove: { close(); store.go(.better) })
                    Fold(title: L("Da cosa è fatto")) {
                        ForEach(s.parts) { p in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack { Text(p.name).font(.body.weight(.semibold)); Spacer(); Text("\(p.points)").font(.body.weight(.semibold)).monospacedDigit() }.foregroundStyle(Theme.ink)
                                ScoreBar(value: p.points).frame(height: 5); Text(p.say).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true)
                            }.accessibilityElement(children: .combine)
                        }
                    }
                    if store.project.amp.model == nil, !store.project.speaker.active { Text(L("Scegli il tuo ampli per contare anche la potenza.")).font(.footnote).foregroundStyle(Theme.soft) }
                }.padding(.horizontal, Theme.rim).padding(.top, 8).padding(.bottom, 32).frame(maxWidth: .infinity, alignment: .leading)
            }.scrollIndicators(.hidden).background(Theme.form).onAppear { store.panelNeed = 0 }
        } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
    /// Quanto crederci, e la cosa che lo rende più sicuro.
    private var trust: String {
        let d = store.project.done; return L("Se quello che hai scritto è un po' sbagliato, nove volte su dieci il voto resta in questo margine. ") + (!d.contains("casse") ? L("Scegli le tue casse per stringerlo.") : !d.contains("stanza") ? L("Scrivi le misure della stanza per stringerlo.") : !d.contains("posto") ? L("Metti casse e divano dove sono davvero per stringerlo.") : L("Hai già dato tutto quello che serve."))
    }
    private func climb(_ g: Int, _ t: String, _ say: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 14) {
                Text("+\(g)").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.good).frame(width: 46, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) { Text(t.hasSuffix(".") ? String(t.dropLast()) : t).font(.body.weight(.medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading); Text(say).font(.footnote).foregroundStyle(Theme.soft).multilineTextAlignment(.leading) }
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
            }.padding(.vertical, 10).frame(minHeight: 58).contentShape(.rect).overlay(alignment: .bottom) { Theme.line.frame(height: 1) }
        }.buttonStyle(.plain)
    }
}
