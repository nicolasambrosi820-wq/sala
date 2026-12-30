import SwiftUI

// Le due schede del gemello digitale: come sono fatte le cose che hai, e quanto sei disposto a cambiare.

/// Una riga da toccare con la spunta su quella di adesso.
struct ChoiceRow: View {
    var title: String, on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true); Spacer(minLength: 8)
                if on { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.blue) }
            }.padding(.horizontal, 16).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 48).background(Theme.ink.opacity(on ? 0.1 : 0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect(cornerRadius: Theme.mid))
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
/// Una domanda per volta su quello che c'è nella stanza. Finite, si passa a cosa si può cambiare.
struct TwinCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let l = store.project.queries
        Group { if let q = l.first {
            Sheetlet(title: q.title, say: q.say + " " + (l.count == 1 ? L("È l'ultima domanda.") : L("Ne restano \(l.count)."))) {
                VStack(spacing: 8) { ForEach(q.answers) { a in ChoiceRow(title: a.name, on: a.on) { answer(q, a.id) } } }
            } foot: {
                HStack(spacing: 10) { RoundKey(icon: "chevron.left", name: L("Indietro")) { back() }; BigButton(title: L("Non lo so"), main: false) { answer(q, nil) }; BigButton(title: L("Salta tutte"), main: false) { store.ask(6) } }
            }.id(q.id).transition(.swap)
        } else {
            Sheetlet(title: L("Ora è la tua stanza"), say: L("So come sono fatte le cose che contano. Se dopo la misuri col telefono, il conto diventa ancora più preciso.")) {} foot: {
                HStack(spacing: 10) { RoundKey(icon: "chevron.left", name: L("Indietro")) { back() }; BigButton(title: L("Avanti")) { store.ask(6) } }
            }
        } }
        .onChange(of: l.first?.id, initial: true) { _, _ in store.asked = l.first }.onDisappear { store.asked = nil }
    }
    private func answer(_ q: Query, _ k: Int?) { withAnimation { store.edit { $0.reply(q, k) } } }
    private func back() { var p = store.project; if p.unreply() { withAnimation { store.edit { $0 = p } } } else { store.ask(4) } }
}
/// Quanto vuoi cambiare: da qui in poi l'app propone solo mosse che faresti davvero.
struct ReachCard: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = store.project, r = p.reach ?? 2
        Sheetlet(title: L("Quanto vuoi cambiare la stanza?"), say: L("Ti propongo solo mosse che faresti davvero.")) {
            VStack(spacing: 8) {
                ChoiceRow(title: L("Sposto solo quello che ho"), on: r == 0) { set(0) }
                ChoiceRow(title: L("Anche qualche pannello"), on: r == 1) { set(1) }
                ChoiceRow(title: L("Tutto, basta che suoni meglio"), on: r == 2) { set(nil) }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Cosa deve restare dov'è?")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                HStack(spacing: 8) { chip("casse", L("Le casse")); chip("divano", L("Il divano")); if !p.subs.isEmpty { chip("sub", L("Il sub")) } }
            }
        } foot: {
            HStack(spacing: 10) { RoundKey(icon: "chevron.left", name: L("Indietro")) { store.ask(5) }; BigButton(title: L("Cerca le mosse")) { store.mark("limiti"); store.ask(nil) } }
        }
    }
    private func set(_ k: Int?) { withAnimation { store.edit("limiti") { $0.reach = k } } }
    private func chip(_ k: String, _ t: String) -> some View {
        let on = store.project.keeps(k)
        return Button { withAnimation { store.edit("limiti") { $0.keep(k, !on) } } } label: {
            HStack(spacing: 6) { if on { Image(systemName: "lock.fill").font(.footnote) }; Text(t).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }.foregroundStyle(on ? Theme.onInk : Theme.ink).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44).background(on ? Theme.blue : Theme.ink.opacity(0.05), in: .capsule).contentShape(.capsule)
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
