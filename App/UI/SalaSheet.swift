import SwiftUI

// La nuova Sala: sopra la stanza in 3D, sotto il voto, quattro cose da fare, la prossima mossa e il tuo impianto.

/// Quanto dello schermo resta alla stanza, contando dal bordo di sopra, e da dove la guardi: da fuori come un plastico, o in piedi in fondo.
enum Scena { static let share = 0.52, dentro = false }

struct SalaSheet: View {
    @Environment(\.salaTourStop) private var tourStop
    @Environment(Store.self) private var store
    /// Il voto più alto fra le mosse trovate. Si conta una volta sola, quando le mosse cambiano.
    @State private var reach: Int?
    private var ready: Bool { store.fixes != nil }
    private var found: String { (store.fixes ?? []).map { "\($0.id)\($0.flat)" }.joined() + "\(store.score?.total ?? 0)" }
    var body: some View {
        ScrollViewReader { reader in
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                verdict.padding(.horizontal, 24).id(SalaTourStop.room)
                keys.padding(.horizontal, 16).id(SalaTourStop.controls).tourTarget(.controls)
                next.padding(.horizontal, 16)
                gear
                list(L("La stanza"), [Voice(L("Misure"), size, "ruler", .room), Voice(L("Porte e finestre"), store.project.room.openings.isEmpty ? L("Nessuna") : "\(store.project.room.openings.count)", "door.left.hand.closed", .doors), Voice(L("Mobili"), "\(store.project.room.furniture.count)", "sofa", .things)])
                build
                list(L("Altro"), [Voice(L("Cose da fare"), "", "checklist", .todo), Voice(L("Prima di comprare"), "", "cart", .spot(.buy)), Voice(L("Stanze da visitare"), "", "safari", .explore), Voice(L("Storia della stanza"), "", "clock.arrow.circlepath", .story)])
            }.padding(.top, 22).padding(.bottom, 104).frame(maxWidth: 760).frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(CommandLine.arguments.contains("salagiu") ? .bottom : .top).foglio(store.wide)
        .onChange(of: tourStop, initial: true) { old, step in
            guard old != nil || step != nil else { return }
            if step == .system || step == .controls, let step {
                reader.scrollTo(step, anchor: .center)
            } else {
                reader.scrollTo(SalaTourStop.room, anchor: .top)
            }
        }
        }
        .task(id: found) { let now = store.score?.total ?? 0, top = (store.fixes ?? []).map { Score($0).total }.max() ?? 0; withAnimation(.sala) { reach = top > now + 2 ? top : nil } }
    }

    // MARK: Il voto
    private var verdict: some View {
        Button { store.back = nil; store.panel = .score } label: {
            HStack(spacing: 14) {
                if let s = store.score, let c = store.curve {
                    Text("\(s.total)").font(.system(size: 60, weight: .bold)).tracking(-2.5).monospacedDigit().contentTransition(.numericText()).foregroundStyle(Theme.ink).fixedSize()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.project.wrong == .covered ? store.project.wrong?.title ?? "" : s.total >= 90 ? L("Suona molto bene") : store.sound(c).plain).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(2).minimumScaleFactor(0.8)
                        if let g = store.gained { Text(g).font(.subheadline.weight(.medium)).foregroundStyle(Theme.good).lineLimit(2) }
                        else { Text(store.sample ? L("Con casse d'esempio") : reach.map { L("su 100, puoi arrivare a \($0)") } ?? L("su 100")).font(.subheadline).foregroundStyle(Theme.soft) }
                    }.multilineTextAlignment(.leading)
                } else { ProgressView().frame(width: 60, height: 60); Text(L("Calcolo come suonano i bassi dove ti siedi.")).font(.subheadline).foregroundStyle(Theme.soft).multilineTextAlignment(.leading) }
                Spacer(minLength: 0)
            }.frame(minHeight: 60).contentShape(.rect)
        }.buttonStyle(.plain).disabled(store.score == nil).accessibilityHint(Text(L("Il voto"))).sensoryFeedback(.success, trigger: store.gained) { _, n in n != nil }
    }

    // MARK: I quattro tasti
    private var keys: some View {
        HStack(alignment: .top, spacing: 0) {
            key(L("Misura"), "mic") { open(.measure) }
            key(L("Ascolta"), "headphones") { open(.listen) }
            key(L("Onde"), "dot.radiowaves.left.and.right") { open(.sound) }
            key(L("Arreda"), "sofa") { withAnimation(.sala) { store.selected = nil; store.arranging = true; store.top = true } }
        }
    }
    private func key(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title3.weight(.medium)).foregroundStyle(Theme.ink).frame(width: 56, height: 56).background(Theme.cell, in: .circle)
                Text(t).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity).contentShape(.rect)
        }.buttonStyle(Press())
    }

    // MARK: La prossima mossa
    @ViewBuilder private var next: some View {
        if let s = store.project.plan.first(where: { !$0.done }) { card(L("Da fare adesso"), s.what, s.how, s.id, nil) }
        else if let q = store.best {
            let steps = q.project.steps(from: store.project), up = Score(q).total - (store.score?.total ?? 0)
            card(q.buy ? L("Prossima mossa, da comprare") : L("Prossima mossa"), store.move(q), steps.count > 1 ? steps.size : steps.first?.how ?? q.hear, steps.first?.id ?? q.id, up > 0 ? up : nil)
        }
        else if !ready { card(L("Prossima mossa"), L("Cerco la mossa migliore"), store.tried > 0 ? L("Posizioni provate: \(store.tried)") : L("Un attimo"), "cerca", nil) }
        else { card(L("Prossima mossa"), store.refused ? L("Hai scartato le mosse che contano di più") : L("Non c'è niente da spostare"), store.measured == nil ? L("Misura la stanza per esserne sicuro") : "", "fatto", nil) }
    }
    private func card(_ top: String, _ title: String, _ how: String, _ id: String, _ up: Int?) -> some View {
        Button { withAnimation(.sala) { store.go(.better) } } label: {
            HStack(spacing: 13) {
                thumb(id)
                VStack(alignment: .leading, spacing: 1) {
                    Text(top).font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
                    Text(title).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                    if !how.isEmpty { Text(how).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(2) }
                }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let up { Text("+\(up)").font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(Theme.good).accessibilityLabel(Text(L("Voto più alto di \(up)"))) }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.soft)
            }.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous)).contentShape(.rect)
        }.buttonStyle(Press()).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
    @ViewBuilder private func thumb(_ id: String) -> some View {
        let p = store.project, pic = id.hasPrefix("cass") || id == "altezza" || id == "assetto" ? Portrait.photo(p.speaker.full) : id.hasPrefix("sub") ? p.subModel.flatMap { Portrait.photo($0.full) } : nil
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.form)
            if let pic { Image(uiImage: pic).resizable().scaledToFit().padding(5) }
            else if id == "cerca" { ProgressView() }
            else { Image(systemName: id == "fatto" ? "checkmark" : id == "posto" || id == "siediti" ? "sofa" : id == "eq" || id == "dsp" ? "slider.vertical.3" : id == "regola" ? "dial.medium" : id.hasPrefix("cass") ? "hifispeaker" : id.hasPrefix("sub") ? "dot.square" : "square.grid.2x2").font(.title3).foregroundStyle(Theme.ink) }
        }.frame(width: 62, height: 62).accessibilityHidden(true)
    }

    // MARK: L'impianto
    private var gear: some View {
        VStack(alignment: .leading, spacing: 11) {
            Button { open(.gear) } label: { HStack(spacing: 5) { Text(L("Il tuo impianto")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.soft) }.contentShape(.rect) }.buttonStyle(.plain).padding(.horizontal, 24)
                .id(SalaTourStop.system).tourTarget(.system)
            Lane(edge: 0) {
                ForEach(store.project.pieces) { g in Button { open(.piece(g.kind)) } label: { tile(g) }.buttonStyle(Press()) }
                if store.project.amp.model == nil, !store.project.speaker.active { Button { open(.pickAmp) } label: { blank(L("Aggiungi l'ampli")) }.buttonStyle(Press()) }
            }.contentMargins(.horizontal, 16, for: .scrollContent)
        }
    }
    private func tile(_ g: GearPiece) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.mid, style: .continuous).fill(Theme.cell)
                if let i = Portrait.photo(g.name) { Image(uiImage: i).resizable().scaledToFit().padding(14) } else { Image(systemName: g.kind.icon).font(.system(size: 34, weight: .light)).foregroundStyle(Theme.soft) }
            }.frame(width: 134, height: 118)
            VStack(alignment: .leading, spacing: 1) { Text(g.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1); Text(g.kind.name).font(.footnote).foregroundStyle(Theme.soft) }.padding(.horizontal, 2)
        }.frame(width: 134, alignment: .leading).contentShape(.rect).accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
    }
    private func blank(_ t: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            RoundedRectangle(cornerRadius: Theme.mid, style: .continuous).fill(Theme.ink.opacity(0.05)).frame(width: 134, height: 118).overlay { Image(systemName: "plus").font(.title2.weight(.medium)).foregroundStyle(Theme.ink) }
            Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 2)
        }.frame(width: 134, alignment: .leading).contentShape(.rect)
    }

    // MARK: Il resto
    private struct Voice: Identifiable { var id: String, now: String, icon: String, to: Panel; init(_ a: String, _ b: String, _ c: String, _ d: Panel) { id = a; now = b; icon = c; to = d } }
    private var size: String { let b = store.project.room.bounds; return Units.area(b.x1 - b.x0, b.y1 - b.y0) }
    private func list(_ t: String, _ l: [Voice]) -> some View {
        block(t) { ForEach(l) { v in Line(title: v.id, value: v.now, icon: v.icon, last: v.id == l.last?.id) { open(v.to) } } }
    }
    private var build: some View {
        block(L("Costruisci")) {
            Line(title: L("Una cassa"), value: "", icon: "hifispeaker") { withAnimation(.sala) { store.openShop(.casse) } }
            Line(title: L("Un subwoofer"), value: "", icon: "dot.square", last: true) { withAnimation(.sala) { store.openShop(.sub) } }
        }
    }
    private func block<C: View>(_ t: String, @ViewBuilder _ c: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(t).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).padding(.horizontal, 8).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { c() }.padding(.horizontal, 16).padding(.vertical, 5).background(Theme.cell, in: .rect(cornerRadius: 22, style: .continuous))
        }.padding(.horizontal, 16)
    }
    private func open(_ p: Panel) { store.back = nil; store.panel = p }
}

/// Le tre voci della nuova grafica: la tua sala, come migliorarla, cosa scoprire.
struct Dock: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 0) {
            item("Sala", "cube", store.tab == .better && store.sala && !store.scopri) { store.go(.better); store.sala = true }.tourTarget(.room)
            item(L("Migliora"), "slider.vertical.3", store.tab == .better && !store.sala && !store.scopri) { store.go(.better) }.tourTarget(.improve)
            item(L("Scopri"), "safari", store.scopri) { store.panel = nil; store.back = nil; store.scopri = true }.tourTarget(.discover)
        }.padding(.vertical, 5).dynamicTypeSize(...DynamicTypeSize.xLarge).glassEffect(.regular, in: .capsule)
    }
    private func item(_ t: String, _ icon: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { withAnimation(.sala) { f() } } label: { VStack(spacing: 4) { Image(systemName: icon).font(.title3.weight(on ? .semibold : .regular)).frame(height: 24); Text(t).font(.caption.weight(on ? .semibold : .medium)) }.foregroundStyle(on ? Theme.ink : Theme.soft).frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
