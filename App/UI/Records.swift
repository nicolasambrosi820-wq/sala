import PhotosUI
import SwiftUI

/// La collezione: vinili, CD e cassette. Si guarda nella foto dei dorsi o si sfoglia per copertine, e quello scelto si mette su.
struct RecordsPage: View {
    @Environment(Store.self) private var store
    let close: () -> Void
    private enum Lens { case one, all }
    @State private var at = 0.0
    @State private var from: Double?
    @State private var picks: [PhotosPickerItem] = []
    @State private var wide: PhotosPickerItem?
    @State private var gallery = false
    @State private var shelf = false
    @State private var lens: Lens?
    @State private var busy = false
    @State private var open: Record?
    @State private var scan: SpineScan?
    @State private var covers = false
    @State private var whole = false
    @State private var crate3D = false
    private var notes: Notebook { .shared }
    private var media: Media { store.media }
    private var list: [Record] { notes.book.pick(media, "", .nuovi).reversed() }
    private var walls: [Wall] { notes.book.walls.filter { $0.media == media } }
    private var now: Int { max(0, min(list.count - 1, Int(at.rounded()))) }
    private var photo: Bool { !walls.isEmpty && !covers }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Picker(L("Collezione"), selection: Binding(get: { media }, set: { store.media = $0; at = 0 })) { ForEach(Media.allCases) { Text($0.name).tag($0) } }.pickerStyle(.segmented)
                if !list.isEmpty {
                    Menu {
                        Button(L("Scaffale in 3D"), systemImage: "books.vertical") { crate3D = true }
                        if !walls.isEmpty { Button(covers ? L("Guarda la foto") : L("Guarda le copertine"), systemImage: covers ? "photo" : "square.stack") { withAnimation(.sala) { covers.toggle() } } }
                        Button(L("Elenco"), systemImage: "list.bullet") { whole = true }
                    } label: { RoundFace(icon: "square.grid.2x2") }.buttonStyle(.plain).accessibilityLabel(Text(L("Come guardarla")))
                }
            }.padding(.horizontal, 20).padding(.top, 6)
            if list.isEmpty, walls.isEmpty { empty } else {
                if photo { WallView(walls: walls, list: list, now: list.indices.contains(now) ? list[now].id : nil) { id in if let k = list.firstIndex(where: { $0.id == id }) { withAnimation(.snappy(duration: 0.2)) { at = Double(k) } } }.frame(maxHeight: .infinity).padding(.vertical, 14) }
                else { crate.frame(maxHeight: .infinity) }
                if list.indices.contains(now) { foot(list[now]) } else { adder { Text(L("Aggiungi")).font(.body.weight(.semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: 50).key(true).contentShape(.rect) }.padding(.horizontal, 20).padding(.bottom, 18) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.form).overlay { if busy { ProgressView().controlSize(.large).padding(26).glassEffect(.regular, in: .rect(cornerRadius: Theme.mid)) } }
        .sensoryFeedback(.selection, trigger: now).onChange(of: picks) { _, n in load(n) }.onChange(of: wide) { _, n in if let n { read(n) } }
        .onAppear { store.panelNeed = 0; if let k = list.firstIndex(where: { $0.id == notes.book.on ?? notes.book.playing }) { at = Double(k) } }
        .photosPicker(isPresented: $gallery, selection: $picks, maxSelectionCount: 20, matching: .images).photosPicker(isPresented: $shelf, selection: $wide, matching: .images)
        .fullScreenCover(isPresented: Binding(get: { lens != nil }, set: { if !$0 { lens = nil } })) { Snap { i in let all = lens == .all; lens = nil; if let i { if all { read(i) } else { take([i]) } } }.ignoresSafeArea() }
        .sheet(item: $open) { r in RecordEditor(record: r).presentationDetents([.large]) }
        .sheet(item: $scan) { s in ScanSheet(scan: s, media: media).presentationDetents([.large]) }
        .sheet(isPresented: $whole) { ListSheet(media: media) { r in whole = false; if let k = list.firstIndex(where: { $0.id == r.id }) { at = Double(k) } }.presentationDetents([.large]) }
        .fullScreenCover(isPresented: $crate3D) { CrateRoom(media: media, start: now) { r in DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { play(r) } }.environment(store) }
        .task { if CommandLine.arguments.contains("parete") { rehearse() }; if CommandLine.arguments.contains("scaffale") || CommandLine.arguments.contains("scaffale_fuori") { try? await Task.sleep(for: .seconds(1.5)); crate3D = true } }
    }
    private func foot(_ r: Record) -> some View {
        let on = media == .vinile && notes.book.playing == r.id
        return VStack(spacing: 0) {
            HStack(spacing: 6) { Text(r.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7); if r.loved == true { Image(systemName: "heart.fill").font(.subheadline).foregroundStyle(Theme.blue).accessibilityLabel(Text(L("Preferito"))) } }
            Text(sub(r)).font(.subheadline).foregroundStyle(r.dusty >= notes.book.washAfter ? Theme.near : Theme.soft).lineLimit(1).padding(.top, 3).padding(.bottom, 16)
            HStack(spacing: 10) {
                BigButton(title: on ? L("Guardalo girare") : media == .vinile ? L("Metti sul piatto") : media == .cd ? L("Metti nel lettore") : L("Metti nella piastra"), icon: on ? "play.fill" : media.icon) { if on { store.startEvening() } else { play(r) } }
                RoundKey(icon: "pencil", name: L("Modifica")) { open = r }; adder { RoundFace(icon: "plus") }.accessibilityLabel(Text(L("Aggiungi")))
            }
        }.padding(.horizontal, 20).padding(.bottom, 18).contentTransition(.opacity).animation(.sala, value: now)
    }
    private func sub(_ r: Record) -> String {
        if let t = r.lent, !t.isEmpty { return L("In prestito a \(t)") }; if r.dusty >= notes.book.washAfter { return L("È ora di pulirlo") }
        let p = r.plays == 0 ? L("Mai ascoltato") : r.plays == 1 ? L("1 ascolto") : L("\(r.plays) ascolti"); return r.artist.isEmpty ? p : r.artist + " · " + p
    }
    private var empty: some View {
        VStack(spacing: 14) {
            Spacer(); Image(systemName: media.icon).font(.system(size: 54, weight: .light)).foregroundStyle(Theme.blue)
            Text(media == .vinile ? L("La tua libreria di dischi") : media == .cd ? L("I tuoi CD") : L("Le tue cassette")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
            Text(L("Fotografali tutti in fila: leggo i titoli dai dorsi. Poi tocchi un dorso nella foto e lo metti su.")).foregroundStyle(Theme.soft).multilineTextAlignment(.center); Spacer()
            Button { if Snap.can { lens = .all } else { shelf = true } } label: { Label(L("Fotografa la collezione"), systemImage: "camera").font(.body.weight(.semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: 50).key(true).contentShape(.rect) }.buttonStyle(.plain)
            adder { Text(L("Altri modi")).font(.body.weight(.medium)).foregroundStyle(Theme.blue).frame(minHeight: 44).contentShape(.rect) }; Text(L("Le foto restano su questo telefono.")).font(.footnote).foregroundStyle(Theme.soft)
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
        .accessibilityElement(children: .ignore).accessibilityLabel(Text(media.name)).accessibilityValue(Text(list.indices.contains(now) ? list[now].name + ", " + list[now].artist : "")).accessibilityAdjustableAction { d in withAnimation { at = Double(max(0, min(list.count - 1, now + (d == .increment ? 1 : -1)))) } }
    }
    private func cover(_ r: Record, _ side: Double) -> some View { Sleeve(record: r).frame(width: side * r.kind.shape, height: side).clipShape(.rect(cornerRadius: 5)).overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.12), lineWidth: 0.7) }.shadow(color: .black.opacity(0.28), radius: 14, y: 9) }
    private func adder<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        Menu {
            Section(L("Tutti insieme")) { if Snap.can { Button(L("Fotografa la collezione"), systemImage: "camera") { lens = .all } }; Button(L("Dalle tue foto"), systemImage: "photo") { shelf = true } }
            Section(L("Uno per volta")) { if Snap.can { Button(L("Fotografa una copertina"), systemImage: "camera.viewfinder") { lens = .one } }; Button(L("Copertine dalle tue foto"), systemImage: "photo.on.rectangle") { gallery = true }; Button(L("Senza foto"), systemImage: "square.and.pencil") { blank() } }
        } label: { face() }.buttonStyle(.plain)
    }
    private func add(_ r: Record) { var r = r; r.media = media == .vinile ? nil : media; notes.edit { $0.records.append(r) } }
    private func blank() { let r = Record(hue: [0x7A4E31, 0x22344C, 0x6B2F45, 0x2C5A4A].randomElement() ?? 0x7A4E31); add(r); at = Double(list.count - 1); open = notes.book.records.last }
    private func load(_ n: [PhotosPickerItem]) { guard !n.isEmpty else { return }; busy = true; Task { var o: [UIImage] = []; for i in n { if let d = try? await i.loadTransferable(type: Data.self), let u = UIImage(data: d) { o.append(u) } }; picks = []; take(o) } }
    private func take(_ l: [UIImage]) {
        let tape = media == .cassetta; busy = true; Task { let q = await Task.detached(priority: .userInitiated) { l.map { i -> (UIImage, UInt32) in let s = tape ? i : Notebook.square(i); return (s, Notebook.tone(s)) } }.value; var last: Record?
            for (i, h) in q { guard let n = notes.keep(i, side: 700) else { continue }; add(Record(cover: n, hue: h)); last = notes.book.records.last }
            busy = false; if let last { covers = true; withAnimation { at = Double(max(0, list.count - 1)) }; if q.count == 1 { try? await Task.sleep(for: .milliseconds(500)); open = last } } }
    }
    private func read(_ n: PhotosPickerItem) { busy = true; Task { let i = (try? await n.loadTransferable(type: Data.self)).flatMap { UIImage(data: $0) }; wide = nil; if let i { read(i) } else { busy = false } } }
    /// Legge i dorsi. La finestra col risultato si apre anche se non ha letto niente: la foto si può tenere lo stesso.
    private func read(_ i: UIImage) { busy = true; Task { let s = await Task.detached(priority: .userInitiated) { Reader.scan(i) }.value; busy = false; scan = s } }
    private func play(_ r: Record) {
        let p = store.project; notes.edit { $0.play(r.id, with: p.pieces, tubes: p.amp.model?.kind == .valvole) }; UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        store.startRite(media)
    }
    /// Solo nelle prove: una parete di dorsi inventati, letta davvero.
    private func rehearse() { let i = Reader.sample(); if CommandLine.arguments.contains("letta") { read(i) } else { let s = Reader.scan(i); ScanSheet.keep(s, s.finds, .vinile) } }
}

// MARK: La foto dei dorsi
struct WallView: View {
    let walls: [Wall], list: [Record], now: UUID?
    let pick: (UUID) -> Void
    @State private var drop: Wall?
    private var notes: Notebook { .shared }
    var body: some View {
        GeometryReader { g in
            ScrollViewReader { r in
                ScrollView(.horizontal) {
                    HStack(spacing: 14) { ForEach(walls) { w in if let i = notes.image(w.photo) { face(w, i, g.size) } } }.padding(.horizontal, 20)
                }.scrollIndicators(.hidden).frame(height: g.size.height)
                    .onChange(of: now) { _, n in if let n { withAnimation(.sala) { r.scrollTo(n, anchor: .center) } } }
            }
        }
        .confirmationDialog(L("Tolgo la foto? I dischi restano in elenco."), isPresented: Binding(get: { drop != nil }, set: { if !$0 { drop = nil } }), titleVisibility: .visible) { Button(L("Togli la foto"), role: .destructive) { if let w = drop { withAnimation { notes.remove(w) } }; drop = nil } }
    }
    private func face(_ w: Wall, _ i: UIImage, _ z: CGSize) -> some View {
        // Una foto larga si scorre, una alta si vede intera.
        let k = i.size.width / max(1, i.size.height), h = max(80, min(z.height, k < 1 ? (z.width - 40) / k : z.height)), W = h * k, mine = list.filter { $0.wall == w.id }
        return Image(uiImage: i).resizable().frame(width: W, height: h).overlay(alignment: .topLeading) {
            ForEach(mine) { r in if let b = r.spot, b.count == 4 { let on = r.id == now
                RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.blue, lineWidth: on ? 3 : 0).background(on ? Theme.blue.opacity(0.16) : .clear, in: .rect(cornerRadius: 5)).frame(width: max(14, b[2] * W + 8), height: max(14, b[3] * h + 8)).id(r.id).offset(x: b[0] * W - 4, y: b[1] * h - 4).allowsHitTesting(false).accessibilityElement().accessibilityLabel(Text(r.name + ", " + r.artist)).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton).accessibilityAction { pick(r.id) } } }
        }
        .clipShape(.rect(cornerRadius: Theme.mid)).contentShape(.rect)
        .onTapGesture(coordinateSpace: .local) { p in
            // Il dorso sotto il dito, o il più vicino: sono sottili.
            func far(_ r: Record) -> Double { guard let b = r.spot, b.count == 4 else { return .infinity }; let x = Double(p.x), y = Double(p.y), dx = max(0, b[0] * W - x, x - (b[0] + b[2]) * W), dy = max(0, b[1] * h - y, y - (b[1] + b[3]) * h); return hypot(dx, dy * 0.5) }
            if let r = mine.min(by: { far($0) < far($1) }), far(r) < 60 { pick(r.id) }
        }
        .contextMenu { Button(L("Togli la foto"), systemImage: "trash", role: .destructive) { drop = w } }.accessibilityLabel(Text(L("Foto della collezione"))).accessibilityElement(children: .contain)
    }
}
/// Quello che il telefono ha letto in una foto.
struct SpineScan: Identifiable { let id = UUID(); var photo: UIImage, finds: [Find]
    struct Find: Identifiable { let id = UUID(); var title: String, artist: String, box: [Double], strip: UIImage?, hue: UInt32, on = true } }
struct ScanSheet: View {
    @State var scan: SpineScan
    let media: Media
    @Environment(\.dismiss) private var dismiss
    private var count: Int { scan.finds.filter(\.on).count }
    var body: some View {
        NavigationStack {
            Form {
                if scan.finds.isEmpty { Section { VStack(alignment: .leading, spacing: 6) { Text(L("Non leggo i titoli")).font(.body.weight(.semibold)); Text(L("Avvicinati, tieni i dorsi dritti e fai più luce. Meglio due foto di mezza parete che una da lontano.")).foregroundStyle(Theme.soft) } } }
                else {
                    Section {
                        ForEach($scan.finds) { $f in
                            HStack(spacing: 12) {
                                Button { f.on.toggle() } label: { Image(systemName: f.on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(f.on ? Theme.blue : Theme.soft).frame(minWidth: 32, minHeight: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(f.title)).accessibilityAddTraits(f.on ? .isSelected : [])
                                VStack(alignment: .leading, spacing: 4) {
                                    if let i = f.strip { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 26, alignment: .leading).clipShape(.rect(cornerRadius: 4)).accessibilityHidden(true) }
                                    TextField(L("Titolo"), text: $f.title).font(.body.weight(.semibold)); TextField(L("Artista"), text: $f.artist).font(.subheadline).foregroundStyle(Theme.soft)
                                }.opacity(f.on ? 1 : 0.45)
                            }
                        }
                    } header: { Text(L("Ho letto questi")) } footer: { Text(L("Letti da questo telefono, senza internet. Qualche dorso può essere sbagliato: correggilo o toglilo.")).font(.footnote) }
                }
            }
            .safeAreaInset(edge: .bottom) { BigButton(title: count == 0 ? L("Tieni solo la foto") : count == 1 ? L("Aggiungi 1 titolo") : L("Aggiungi \(count) titoli"), icon: count == 0 ? "photo" : "plus") { Self.keep(scan, scan.finds.filter(\.on), media); dismiss() }.padding(.horizontal, 20).padding(.vertical, 12).background(.bar) }
            .navigationTitle(L("La tua collezione")).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Annulla")) { dismiss() } } }
        }
    }
    static func keep(_ s: SpineScan, _ l: [SpineScan.Find], _ m: Media) {
        let n = Notebook.shared; guard let photo = n.keep(s.photo, side: 2600) else { return }; let w = Wall(photo: photo, media: m)
        n.edit { b in b.walls.append(w); for f in l { var r = Record(title: f.title, artist: f.artist, hue: f.hue); r.media = m == .vinile ? nil : m; r.wall = w.id; r.spot = f.box; b.records.append(r) } }
    }
}

// MARK: L'elenco
struct ListSheet: View {
    let media: Media
    let pick: (Record) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var words = ""
    @State private var order = Order.artista
    @State private var loved = false
    private var notes: Notebook { .shared }
    var body: some View {
        let b = notes.book, l = b.pick(media, words, order, loved: loved)
        NavigationStack {
            List {
                if words.isEmpty, !loved {
                    Section {
                        Button { if let r = b.surprise(media, roll: .random(in: 0..<1)) { pick(r) } } label: { IconRow(title: L("Scegli tu"), detail: L("Uno che non senti da un po'"), icon: "dice") }.buttonStyle(.plain)
                        NavigationLink { ListeningPage() } label: { IconRow(title: L("I tuoi ascolti"), detail: b.listened < 1 ? L("Il diario parte dal primo disco") : L("\(num(b.listened, 0)) ore finora"), icon: "chart.bar") }
                    }
                }
                Section {
                    ForEach(l) { r in
                        Button { pick(r) } label: {
                            HStack(spacing: 12) {
                                Sleeve(record: r, small: true).frame(width: 44 * r.kind.shape, height: 44).clipShape(.rect(cornerRadius: 5))
                                VStack(alignment: .leading, spacing: 1) { Text(r.name).font(.body.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(1); let t = (r.lent ?? "").isEmpty ? r.artist : L("In prestito a \(r.lent ?? "")"); if !t.isEmpty { Text(t).font(.subheadline).foregroundStyle(Theme.soft).lineLimit(1) } }
                                Spacer(minLength: 0); if r.loved == true { Image(systemName: "heart.fill").font(.footnote).foregroundStyle(Theme.blue) }
                            }.contentShape(.rect)
                        }.buttonStyle(.plain)
                        .swipeActions(edge: .leading) { Button(L("Preferito"), systemImage: r.loved == true ? "heart.slash" : "heart") { notes.edit { x in if let k = x.records.firstIndex(where: { $0.id == r.id }) { x.records[k].loved = r.loved == true ? nil : true } } }.tint(Theme.blue) }
                    }
                    if l.isEmpty { Text(loved && words.isEmpty ? L("Nessun preferito. Scorri un disco verso destra per aggiungerlo.") : L("Nessun disco con queste parole.")).foregroundStyle(Theme.soft) }
                } header: { Text(l.count == 1 ? L("1 titolo") : L("\(l.count) titoli")) }
            }
            .searchable(text: $words, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(L("Titolo, artista, anno")))
            .navigationTitle(media.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Menu { Picker(L("In ordine di"), selection: $order) { ForEach(Order.allCases) { Text($0.name).tag($0) } }; Toggle(L("Solo i preferiti"), systemImage: "heart", isOn: $loved); ShareLink(item: b.list) { Label(L("Manda l'elenco"), systemImage: "square.and.arrow.up") } } label: { Image(systemName: "arrow.up.arrow.down") }.accessibilityLabel(Text(L("Ordina e filtra"))) }
                ToolbarItem(placement: .confirmationAction) { Button(L("Fatto")) { dismiss() } }
            }
        }
    }
}
struct ListeningPage: View {
    private var notes: Notebook { .shared }
    var body: some View {
        let b = notes.book, names = Dictionary(b.records.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), top = b.records.filter { $0.plays > 0 }.sorted { $0.plays > $1.plays }.prefix(5), last = b.diary.suffix(60).reversed()
        Form {
            Section(L("Traguardi")) { Medals(goals: b.goals) }
            Section { LabeledContent(L("In collezione"), value: "\(b.records.count)"); LabeledContent(L("Ascolti"), value: "\(b.records.reduce(0) { $0 + $1.plays })"); LabeledContent(L("Ore di musica"), value: num(b.listened, 0)) }
            if !top.isEmpty { Section(L("I più ascoltati")) { ForEach(Array(top)) { r in LabeledContent { Text("\(r.plays)").monospacedDigit() } label: { Text(r.name); if !r.artist.isEmpty { Text(r.artist) } } } } }
            Section { ForEach(Array(last)) { s in if let r = names[s.record] { LabeledContent { Text(s.at.formatted(date: .abbreviated, time: .shortened)).font(.footnote) } label: { Text(r.name) } } }; if last.isEmpty { Text(L("Metti su un disco: qui trovi quando lo hai ascoltato.")).foregroundStyle(Theme.soft) } } header: { Text(L("Diario")) }
        }.navigationTitle(L("I tuoi ascolti")).navigationBarTitleDisplayMode(.inline)
    }
}
/// La copertina, o una semplice disegnata se la foto non c'è.
struct Sleeve: View {
    let record: Record
    var small = false
    var body: some View {
        if let i = Notebook.shared.image(record.cover) { Image(uiImage: i).resizable().scaledToFill() }
        else { ZStack(alignment: .topLeading) { Color(uiColor: UIColor(hex: record.hue)); if !small { VStack(alignment: .leading, spacing: 4) { Text(record.name).font(.title3.weight(.bold)); Text(record.artist).font(.subheadline).opacity(0.8) }.foregroundStyle(record.hue.light ? .black : .white).padding(16) } } }
    }
}
private extension UInt32 { var light: Bool { let r = Double((self >> 16) & 255), g = Double((self >> 8) & 255), b = Double(self & 255); let y: Double = r * 0.3 + g * 0.59 + b * 0.11; return y > 165 } }
struct RoundFace: View { var icon: String; var body: some View { Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 48, height: 48).background(Theme.ink.opacity(0.07), in: .circle).contentShape(.circle) } }
struct RecordEditor: View {
    @State var record: Record
    @Environment(\.dismiss) private var dismiss
    @FocusState private var typing: Bool
    private var notes: Notebook { .shared }
    private var vinyl: Bool { record.kind == .vinile }
    private var heading: String { switch record.kind { case .vinile: L("Disco"); case .cd: L("CD"); case .cassetta: L("Cassetta") } }
    var body: some View {
        NavigationStack {
            Form { picture; names; mine; length; Section { Button(L("Togli dalla libreria"), systemImage: "trash", role: .destructive) { notes.remove(record); dismiss() } } }
                .navigationTitle(heading).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Fatto"), action: save) } }
                .onAppear { if record.title.isEmpty { typing = true } }
        }
    }
    private func save() { let r = record; notes.edit { b in if let k = b.records.firstIndex(where: { $0.id == r.id }) { b.records[k] = r } }; dismiss() }
    @Environment(Store.self) private var store
    private func brush() { let i = record.id; notes.edit { $0.playing = i; $0.on = i }; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { store.startRite(.vinile, .pulisci) } }
    private var picture: some View { let wide: Double = 190 * record.kind.shape; return Section { Sleeve(record: record).frame(width: wide, height: 190).clipShape(.rect(cornerRadius: 6)).shadow(color: .black.opacity(0.2), radius: 10, y: 5).frame(maxWidth: .infinity) }.listRowBackground(Color.clear) }
    private var year: Binding<String> { Binding<String>(get: { record.year.map(String.init) ?? "" }, set: { record.year = Int($0.filter(\.isNumber).prefix(4)) }) }
    private var names: some View { Section { TextField(L("Titolo"), text: $record.title).focused($typing); TextField(L("Artista"), text: $record.artist); TextField(L("Anno"), text: year).keyboardType(.numberPad) } }
    private var loved: Binding<Bool> { Binding<Bool>(get: { record.loved == true }, set: { record.loved = $0 ? true : nil }) }
    private var mine: some View { Section { Toggle(L("Preferito"), isOn: loved); TextField(L("In prestito a"), text: text(\.lent)); TextField(L("Note"), text: text(\.note), axis: .vertical).lineLimit(1...5) } }
    private var length: some View {
        Section {
            Stepper(L("Dura \(num(record.minutes, 0)) minuti"), value: $record.minutes, in: 10...120, step: 5)
            if vinyl, record.dusty > 0 { Button(L("Puliscilo con la spazzola"), systemImage: "paintbrush") { save(); brush() }; Button(L("L'ho pulito"), systemImage: "drop") { withAnimation { record.dusty = 0 } } }
        } footer: { if vinyl { Text(L("I minuti servono a contare le ore della puntina.")).font(.footnote) } }
    }
    private func text(_ k: WritableKeyPath<Record, String?>) -> Binding<String> { Binding(get: { record[keyPath: k] ?? "" }, set: { record[keyPath: k] = $0.isEmpty ? nil : $0 }) }
}
struct GoalRow: View {
    let goal: Goal
    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: goal.icon).font(.body).foregroundStyle(goal.done ? Theme.blue : Theme.soft).frame(width: 28)
            VStack(alignment: .leading, spacing: 5) { Text(goal.title).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true); if !goal.done { ProgressView(value: Double(min(goal.have, goal.want)), total: Double(goal.want)).tint(Theme.blue) } }
            Spacer(minLength: 6); if goal.done { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(Theme.blue) } else { Text("\(goal.have)/\(goal.want)").font(.footnote).monospacedDigit().foregroundStyle(Theme.soft) }
        }.accessibilityElement(children: .combine)
    }
}
