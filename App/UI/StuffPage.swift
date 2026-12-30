import SwiftUI

/// Una forma disegnata com'è: si riconosce prima di leggerla.
struct ShapeKey: View {
    var shape: RoomShape
    let action: () -> Void
    private var line: Path { Path { p in let q = shape.points(40, 32); p.addLines(q.map { CGPoint(x: $0.x, y: $0.y) }); p.closeSubpath() } }
    var body: some View {
        Button { withAnimation { action() } } label: {
            VStack(spacing: 6) {
                line.fill(Theme.blue.opacity(0.14)).overlay { line.stroke(Theme.blue, style: StrokeStyle(lineWidth: 2, lineJoin: .round)) }.frame(width: 40, height: 32)
                Text(shape.name).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(1).fixedSize()
            }.padding(.horizontal, 12).frame(minWidth: 84, minHeight: 74).background(Theme.ink.opacity(0.05), in: .rect(cornerRadius: Theme.mid)).contentShape(.rect)
        }.buttonStyle(.plain)
    }
}
/// La riga che apre l'elenco preciso per una superficie.
struct StuffRow: View {
    var side: Face
    @Environment(Store.self) private var store
    var body: some View {
        NavigationLink { StuffPage(side: side) } label: { IconRow(title: L("Di che tipo, di preciso"), detail: store.project.room.stuff(side)?.name ?? L("Se lo sai, il conto migliora"), icon: "square.stack.3d.up") }
    }
}
struct StuffPage: View {
    var side: Face
    @Environment(Store.self) private var store
    var body: some View {
        let r = store.project.room
        StuffList(group: side.group, like: r.mat(side), now: r.stuff(side)) { s in store.edit { $0.room.set(side, s) } }
    }
}
struct StuffList: View {
    var group: Character, like: Mat?, now: Stuff?
    let pick: (Stuff?) -> Void
    @State private var words = ""
    var body: some View {
        PanelForm {
            if words.isEmpty { Section { line(L("Non lo so"), "", now == nil) { pick(nil) } } }
            Section { ForEach(Stuffs.pick(group, like: like, words)) { s in line(s.name, s.proof, now == s) { pick(s) } } }
        }.navigationTitle(L("Di che tipo, di preciso")).navigationBarTitleDisplayMode(.inline).searchable(text: $words, prompt: Text(L("Cerca un materiale")))
    }
    private func line(_ t: String, _ d: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) { Text(t).foregroundStyle(Color.primary); if !d.isEmpty { Text(d).font(.subheadline).foregroundStyle(Theme.soft) } }.fixedSize(horizontal: false, vertical: true); Spacer(minLength: 0)
                if on { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.ink) }
            }.contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
