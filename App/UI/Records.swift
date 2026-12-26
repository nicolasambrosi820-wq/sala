import PhotosUI
import SwiftUI

/// La libreria dei dischi: si sfoglia col dito come in negozio, e quello davanti si mette sul piatto.
struct RecordsPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    @State private var at = 0.0
    @State private var from: Double?
    @State private var picks: [PhotosPickerItem] = []
    @State private var camera = false
    @State private var busy = false
    @State private var open: Record?
    @AccessibilityFocusState private var spoken: Bool
    private var notes: Notebook { .shared }
    private var list: [Record] { notes.book.records }
    private var now: Int { max(0, min(list.count - 1, Int(at.rounded()))) }
    var body: some View {
        VStack(spacing: 0) {
            if list.isEmpty { empty } else {
                crate.frame(maxHeight: .infinity)
                let r = list[now], on = notes.book.playing == r.id
                VStack(spacing: 3) { Text(r.name).font(.title2.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7); Text(sub(r)).font(.subheadline).foregroundStyle(r.dusty >= notes.book.washAfter ? Theme.near : Theme.soft).lineLimit(1) }.padding(.horizontal, 24).padding(.bottom, 16).contentTransition(.opacity).animation(.sala, value: now)
                HStack(spacing: 10) {
                    BigButton(title: on ? L("Guardalo girare") : L("Metti sul piatto"), icon: on ? "play.fill" : "record.circle") { if on { store.startEvening() } else { play(r) } }
                    RoundKey(icon: "pencil", name: L("Modifica")) { open = r }; adder { RoundFace(icon: "plus") }.accessibilityLabel(Text(L("Aggiungi un disco")))
                }.padding(.horizontal, 20).padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.form).overlay { if busy { ProgressView().controlSize(.large).padding(26).glassEffect(.regular, in: .rect(cornerRadius: 20)) } }
        .sensoryFeedback(.selection, trigger: now).onChange(of: picks) { _, n in load(n) }.onAppear { store.panelNeed = 0; if let k = list.firstIndex(where: { $0.id == notes.book.playing }) { at = Double(k) } }
        .fullScreenCover(isPresented: $camera) { Snap { i in camera = false; if let i { take([i]) } }.ignoresSafeArea() }
        .sheet(item: $open) { r in RecordEditor(record: r).presentationDetents([.large]) }
    }
    private func sub(_ r: Record) -> String { if r.dusty >= notes.book.washAfter { return L("È ora di pulirlo") }; let p = r.plays == 0 ? L("Mai ascoltato") : r.plays == 1 ? L("1 ascolto") : L("\(r.plays) ascolti"); return r.artist.isEmpty ? p : r.artist + " · " + p }
    private var empty: some View {
        VStack(spacing: 14) {
            Spacer(); Image(systemName: "opticaldisc").font(.system(size: 54, weight: .light)).foregroundStyle(Theme.blue)
            Text(L("La tua libreria di dischi")).font(.title2.weight(.bold)).foregroundStyle(Theme.ink); Text(L("Fotografa le copertine: le raddrizzo io. Poi le sfogli come in negozio e scegli cosa mettere sul piatto.")).foregroundStyle(Theme.soft).multilineTextAlignment(.center); Spacer()
            adder { Text(L("Aggiungi il primo disco")).font(.body.weight(.semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: 50).key(true).contentShape(.rect) }; Text(L("Le foto restano su questo telefono.")).font(.footnote).foregroundStyle(Theme.soft)
        }.padding(.horizontal, 28).padding(.bottom, 20)
    }
    /// Le copertine in fila: quella davanti è dritta, le altre girate di lato.
    private var crate: some View {
        GeometryReader { g in
            let side: Double = min(Double(g.size.width) * 0.62, Double(g.size.height) * 0.72, 420), near = list.indices.filter { abs(Double($0) - at) < 6 }
            ZStack {
                ForEach(near, id: \.self) { k in
                    let d: Double = Double(k) - at, c: Double = max(-1, min(1, d)), x: Double = c * side * 0.62 + (d - c) * side * 0.2
                    cover(list[k], side).rotation3DEffect(.degrees(-c * 62), axis: (x: 0, y: 1, z: 0), perspective: 0.55).scaleEffect(1 - abs(c) * 0.14).offset(x: x).zIndex(-abs(d)).brightness(-abs(c) * 0.06)
                        .onTapGesture { if k == now { open = list[k] } else { withAnimation(.smooth(duration: 0.4)) { at = Double(k) } } }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 4).onChanged { v in if from == nil { from = at }; let t: Double = (from ?? at) - Double(v.translation.width) / (side * 0.42); at = max(-0.4, min(Double(list.count) - 0.6, t)) }.onEnded { v in
                let push: Double = Double(v.predictedEndTranslation.width - v.translation.width) / (side * 0.42), t: Double = max(0, min(Double(list.count - 1), (at - max(-6, min(6, push))).rounded())); from = nil; withAnimation(.smooth(duration: 0.45)) { at = t } })
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(L("Dischi"))).accessibilityValue(Text(list.indices.contains(now) ? list[now].name + ", " + list[now].artist : "")).accessibilityAdjustableAction { d in withAnimation { at = Double(max(0, min(list.count - 1, now + (d == .increment ? 1 : -1)))) } }
    }
    private func cover(_ r: Record, _ side: Double) -> some View { Sleeve(record: r).frame(width: side, height: side).clipShape(.rect(cornerRadius: 5)).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.12), lineWidth: 0.7) }.shadow(color: .black.opacity(0.28), radius: 14, y: 9) }
    @ViewBuilder private func adder<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        if Snap.can { Menu { Button(L("Fotografa una copertina"), systemImage: "camera") { camera = true }; PhotosPicker(selection: $picks, maxSelectionCount: 20, matching: .images) { Label(L("Scegli dalle tue foto"), systemImage: "photo.on.rectangle") }; Button(L("Senza foto"), systemImage: "square.and.pencil") { blank() } } label: { face() }.buttonStyle(.plain) }
        else { PhotosPicker(selection: $picks, maxSelectionCount: 20, matching: .images) { face() }.buttonStyle(.plain) }
    }
    private func blank() { let r = Record(hue: [0x7A4E31, 0x22344C, 0x6B2F45, 0x2C5A4A].randomElement() ?? 0x7A4E31); notes.edit { $0.records.append(r) }; at = Double(list.count - 1); open = r }
    private func load(_ n: [PhotosPickerItem]) { guard !n.isEmpty else { return }; busy = true; Task { var o: [UIImage] = []; for i in n { if let d = try? await i.loadTransferable(type: Data.self), let u = UIImage(data: d) { o.append(u) } }; picks = []; take(o) } }
    private func take(_ l: [UIImage]) {
        busy = true; Task { let q = await Task.detached(priority: .userInitiated) { l.map { i -> (UIImage, UInt32) in let s = Notebook.square(i); return (s, Notebook.tone(s)) } }.value; var last: Record?
            for (i, h) in q { guard let n = notes.keep(i, side: 700) else { continue }; let r = Record(cover: n, hue: h); notes.edit { $0.records.append(r) }; last = r }
            busy = false; if let last { withAnimation { at = Double(max(0, list.count - 1)) }; if q.count == 1 { try? await Task.sleep(for: .milliseconds(500)); open = last } } }
    }
    private func play(_ r: Record) { let p = store.project; notes.edit { $0.play(r.id, with: p.pieces, tubes: p.amp.model?.kind == .valvole) }; UIImpactFeedbackGenerator(style: .medium).impactOccurred(); if !p.hasDeck { store.edit { $0.bringDeck() } }; store.startEvening() }
}
/// La copertina, o una semplice disegnata se la foto non c'è.
struct Sleeve: View {
    let record: Record
    var body: some View {
        if let i = Notebook.shared.image(record.cover) { Image(uiImage: i).resizable().scaledToFill() }
        else { ZStack(alignment: .topLeading) { Color(uiColor: UIColor(hex: record.hue)); VStack(alignment: .leading, spacing: 4) { Text(record.name).font(.title3.weight(.bold)); Text(record.artist).font(.subheadline).opacity(0.8) }.foregroundStyle(.white).padding(16) } }
    }
}
struct RoundFace: View { var icon: String; var body: some View { Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 48, height: 48).background(Theme.ink.opacity(0.07), in: .circle).contentShape(.circle) } }
struct RecordEditor: View {
    @State var record: Record
    @Environment(\.dismiss) private var dismiss
    @FocusState private var typing: Bool
    private var notes: Notebook { .shared }
    var body: some View {
        NavigationStack {
            Form {
                Section { Sleeve(record: record).frame(width: 190, height: 190).clipShape(.rect(cornerRadius: 6)).shadow(color: .black.opacity(0.2), radius: 10, y: 5).frame(maxWidth: .infinity) }.listRowBackground(Color.clear)
                Section { TextField(L("Titolo"), text: $record.title).focused($typing); TextField(L("Artista"), text: $record.artist) }
                Section { Stepper(L("Dura \(num(record.minutes, 0)) minuti"), value: $record.minutes, in: 10...120, step: 5); if record.dusty > 0 { Button(L("L'ho pulito"), systemImage: "drop") { withAnimation { record.dusty = 0 } } } } footer: { Text(L("I minuti servono a contare le ore della puntina.")).font(.footnote) }
                Section { Button(L("Togli dalla libreria"), systemImage: "trash", role: .destructive) { notes.remove(record); dismiss() } }
            }
            .navigationTitle(L("Disco")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Fatto")) { notes.edit { b in if let k = b.records.firstIndex(where: { $0.id == record.id }) { b.records[k] = record } }; dismiss() } } }
            .onAppear { if record.title.isEmpty { typing = true } }
        }
    }
}
