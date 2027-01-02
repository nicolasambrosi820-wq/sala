import SwiftUI

// La nuova Migliora: sopra la stanza con segnato dove va la cosa, sotto una mossa sola, quanto vale e cosa sentirai. Le altre sono in fondo.

extension View {
    /// Il foglio della grafica nuova: chiaro, tondo in alto, posato sulla stanza. Nella colonna dell'iPad riempie tutto.
    func foglio(_ flat: Bool) -> some View {
        scrollIndicators(.hidden).background(Theme.form).clipShape(.rect(topLeadingRadius: flat ? 0 : Theme.round, topTrailingRadius: flat ? 0 : Theme.round, style: .continuous)).shadow(color: .black.opacity(flat ? 0 : 0.08), radius: 16, y: -3)
    }
}
/// Una riga di fatti: a sinistra cosa, a destra quanto.
struct Fact<V: View>: View {
    var title: String, last = false
    @ViewBuilder var value: () -> V
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) { Text(title).font(.body).foregroundStyle(Theme.soft); Spacer(minLength: 8); value().font(.body.weight(.semibold)).foregroundStyle(Theme.ink).multilineTextAlignment(.trailing) }
            .padding(.vertical, 13).frame(minHeight: 50).overlay(alignment: .bottom) { if !last { Theme.line.frame(height: 1) } }.accessibilityElement(children: .combine)
    }
}
struct Plaque<C: View>: View {
    @ViewBuilder var content: () -> C
    var body: some View { VStack(spacing: 0) { content() }.padding(.horizontal, 16).frame(maxWidth: .infinity).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous)) }
}

struct MoveSheet: View {
    @Environment(Store.self) private var store
    @State private var rest: [Other] = []
    @State private var why = false
    private struct Other: Identifiable { var fix: Project.Fix, up: Int; var id: String { fix.id } }
    /// Cambia quando cambiano le mosse trovate, la mossa scelta o il voto: solo allora si rifanno i conti.
    private var stamp: String { (store.fixes ?? []).map { "\($0.id)\($0.flat)" }.joined() + "\(store.best?.id ?? "")\(store.score?.total ?? 0)" }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if store.moving { doing }
                else if store.curve == nil { wait(L("Calcolo come suonano i bassi dove ti siedi.")) }
                else if let q = store.best { move(q) }
                else if store.fixes == nil { seeking }
                else { calm }
                if !store.moving, !rest.isEmpty { others }
                more
            }.padding(.horizontal, 16).padding(.top, 24).padding(.bottom, 104).frame(maxWidth: 700).frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(CommandLine.arguments.contains("miglioragiu") ? .bottom : .top).foglio(store.wide)
        .task(id: stamp) {
            let now = store.score?.total ?? 0, one = store.best?.id
            let l = ranked(store.fixes ?? []).filter { $0.id != one && $0.id != "tutto" }.map { Other(fix: $0, up: Score($0).total - now) }.filter { $0.up > 0 }
            withAnimation(.sala) { rest = l }
        }
        .sensoryFeedback(.success, trigger: store.gained) { _, n in n != nil }
    }

    // MARK: La mossa
    @ViewBuilder private func move(_ q: Project.Fix) -> some View {
        let steps = q.project.steps(from: store.project), one = steps.count == 1 && steps[0].knobs == nil ? steps[0] : nil, a = store.score, b = Score(q)
        head(q.buy ? L("Prossima mossa, da comprare") : L("Prossima mossa"), one?.what ?? store.move(q), one?.how ?? (steps.isEmpty ? q.say : steps.size))
        if one == nil, !steps.isEmpty { Todos(steps: steps, note: nil, skip: q.id == "dsp" ? { withAnimation { store.cannot(q) } } : nil).padding(16).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous)) }
        Plaque {
            Fact(title: L("Voto"), last: b.total <= (a?.total ?? 0) && q.hear.isEmpty) {
                if b.total > (a?.total ?? 0) { Text("\(a?.total ?? 0) ") + Text(L("poi")).foregroundColor(Theme.soft).fontWeight(.regular) + Text(" \(b.total)").foregroundColor(Theme.good) } else { Text("\(a?.total ?? 0)") }
            }
            if !q.hear.isEmpty { Fact(title: L("Cosa sentirai"), last: b.total <= (a?.total ?? 0)) { Text(q.hear) } }
            if b.total > (a?.total ?? 0) { Fact(title: L("Quanto è sicuro"), last: true) { Text(Project.Fix.sure(b.exact - (a?.exact ?? 0)).capitalizedFirst) } }
        }.monospacedDigit()
        BigButton(title: q.buy ? L("Provalo nella stanza") : L("Fatto"), icon: nil) { withAnimation { store.finish(q) } }
        HStack(spacing: 0) {
            Small(title: L("Senti la differenza"), icon: "headphones") { open(.listen) }; Spacer(minLength: 12)
            Small(title: L("Non posso farla"), icon: "xmark") { withAnimation { store.cannot(q) } }
        }.padding(.horizontal, 8)
        if let w = store.why(q.id) {
            Plaque {
                Button { withAnimation(.sala) { why.toggle() } } label: { HStack { Text(L("Perché questa mossa")).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Spacer(); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft).rotationEffect(.degrees(why ? 180 : 0)) }.frame(minHeight: 52).contentShape(.rect) }.buttonStyle(.plain)
                if why { VStack(alignment: .leading, spacing: 12) { Text(w + store.uneven(q)).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true); NoteStrip() }.padding(.bottom, 16).transition(.opacity) }
            }
        }
    }
    private func head(_ top: String, _ title: String, _ how: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let g = store.gained, !store.moving { Text(g).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.good) } else { Text(top).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.soft) }
            Text(title).font(.title2.weight(.bold)).tracking(-0.4).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            if !how.isEmpty { Text(how).font(.body).foregroundStyle(Theme.soft) }
        }.fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8)
    }
    /// Una mossa già disegnata nella stanza, da copiare in quella vera.
    @ViewBuilder private var doing: some View {
        head(L("Da fare adesso"), L("Fai così"), "")
        Todos(steps: store.project.plan, note: nil).padding(16).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous))
        BigButton(title: L("Fatto"), icon: "checkmark") { withAnimation { store.finish() } }
        HStack(spacing: 0) { if FloorView.can { Small(title: L("Vedilo sul tuo pavimento"), icon: "arkit") { store.floor = true } }; Spacer(minLength: 12); Small(title: L("Annulla la mossa"), icon: "arrow.uturn.backward") { withAnimation { store.dropPlan(); store.undo() } } }.padding(.horizontal, 8)
    }
    private func wait(_ t: String) -> some View { HStack(spacing: 14) { ProgressView(); Text(t).font(.body).foregroundStyle(Theme.soft) }.padding(.horizontal, 8).frame(minHeight: 60) }
    private var seeking: some View {
        VStack(alignment: .leading, spacing: 10) {
            head(L("Prossima mossa"), L("Cerco la mossa migliore"), "")
            HStack(spacing: 10) { ProgressView(); TimelineView(.periodic(from: .now, by: 0.3)) { _ in Text(store.tried > 0 ? L("Posizioni provate: \(store.tried)") : L("Comincio a provare")).monospacedDigit().contentTransition(.numericText()) }.foregroundStyle(Theme.soft) }.padding(.horizontal, 8)
        }
    }
    /// Niente da spostare: si dice se va bene davvero, o cosa resta e perché.
    @ViewBuilder private var calm: some View {
        head(L("Prossima mossa"), store.refused ? L("Hai scartato le mosse che contano di più") : store.stuck == nil ? L("Non c'è niente da spostare") : L("Spostare non basta"), store.refused ? "" : store.stuck ?? store.spot ?? "")
        if store.refused { BigButton(title: L("Rivedi le mosse")) { withAnimation { store.reconsider() } } }
        else if store.measured == nil { BigButton(title: L("Misura la stanza"), icon: "mic.fill") { open(.measure) } }
        else { BigButton(title: L("Prova altri posti per le casse"), busy: store.placing) { store.bestPlace() } }
    }

    // MARK: Le altre
    private var others: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(L("Altre mosse")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.horizontal, 8).padding(.top, 6).accessibilityAddTraits(.isHeader)
            Plaque {
                ForEach(rest.prefix(6)) { o in
                    Button { withAnimation(.sala) { why = false; store.pick(o.fix) } } label: {
                        HStack(spacing: 13) {
                            VStack(alignment: .leading, spacing: 1) { Text(store.move(o.fix)).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(o.fix.buy ? L("Da comprare") : L("Gratis")).font(.subheadline).foregroundStyle(Theme.soft) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4); Text("+\(o.up)").font(.body.weight(.bold)).monospacedDigit().foregroundStyle(Theme.good).accessibilityLabel(Text(L("Voto più alto di \(o.up)")))
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                        }.padding(.vertical, 11).contentShape(.rect).overlay(alignment: .bottom) { if o.id != rest.prefix(6).last?.id { Theme.line.frame(height: 1) } }
                    }.buttonStyle(.plain)
                }
            }
            Text(L("Una per volta: i punti sono quelli di ogni mossa fatta da sola.")).font(.footnote).foregroundStyle(Theme.soft).padding(.horizontal, 8)
        }
    }
    private var more: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(L("La tua stanza")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.horizontal, 8).padding(.top, 6).accessibilityAddTraits(.isHeader)
            Plaque {
                Line(title: L("Tutto quello che pesa sul voto"), value: "", icon: "chart.bar") { open(.score) }
                if FloorView.can, !store.moving, store.best != nil { Line(title: L("Vedilo sul tuo pavimento"), value: "", icon: "arkit") { store.floor = true } }
                Line(title: L("Prova altri posti per le casse"), value: "", icon: "scope") { store.bestPlace() }
                Line(title: L("Cose da fare"), value: "", icon: "checklist", last: true) { open(.todo) }
            }
            Plaque {
                Line(title: L("Misura la stanza"), value: "", icon: "mic") { open(.measure) }
                Line(title: L("Vedi il suono"), value: "", icon: "waveform") { open(.sound) }
                Line(title: L("Ascolta prima e dopo"), value: "", icon: "headphones") { open(.listen) }
                Line(title: L("Curva, equalizzatore, pannelli"), value: "", icon: "slider.horizontal.3") { open(.improve) }
                Line(title: L("Prima di comprare"), value: "", icon: "cart") { open(.spot(.buy)) }
                Line(title: L("Tutti gli strumenti"), value: "", icon: "wrench.and.screwdriver", last: true) { open(.more) }
            }
        }
    }
    private func open(_ p: Panel) { store.back = nil; store.panel = p }
}
extension String { var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() } }
