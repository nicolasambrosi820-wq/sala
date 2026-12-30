import PhotosUI
import SwiftUI

// Oggi: un disco da mettere su, un ricordo, la sfida della settimana, un gioco e il riassunto del mese.

extension Store {
    /// Mette su un disco della collezione, col dito.
    func listen(_ r: Record) {
        let p = project; Notebook.shared.edit { $0.play(r.id, with: p.pieces, tubes: p.amp.model?.kind == .valvole) }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(); media = r.kind; startRite(r.kind)
    }
}
struct TodayPage: View {
    @Environment(Store.self) private var store
    private var notes: Notebook { .shared }
    var body: some View {
        let b = notes.book
        PanelForm {
            if let r = b.daily() { Section { hero(r) } header: { Text(L("Il disco di oggi")) } }
            else { Section { MoreRow(title: L("Comincia la collezione"), detail: L("Con qualche disco, qui ne trovi uno al giorno"), icon: "opticaldisc") { store.open(.records) } } }
            if let m = b.memory() { Section { Button { store.listen(m.record) } label: { row(m.record, m.title) }.buttonStyle(.plain) } }
            if let g = b.weekly() { Section { GoalRow(goal: g) } header: { Text(L("La sfida della settimana")) } }
            Section {
                NavigationLink { QuizPage() } label: { IconRow(title: L("Indovina il disco"), detail: L("Da un pezzetto di copertina"), icon: "questionmark.square") }
                if b.recap() != nil { NavigationLink { RecapPage() } label: { IconRow(title: L("Il tuo mese"), detail: L("Da guardare e condividere"), icon: "calendar") } }
                NavigationLink { ListeningPage() } label: { IconRow(title: L("I tuoi ascolti"), detail: L("Diario e traguardi"), icon: "clock") }
            }
        }
    }
    private func hero(_ r: Record) -> some View {
        VStack(spacing: 14) {
            Sleeve(record: r).frame(width: 200 * r.kind.shape, height: 200).clipShape(.rect(cornerRadius: 6)).shadow(color: .black.opacity(0.22), radius: 12, y: 7).padding(.top, 8).accessibilityHidden(true)
            VStack(spacing: 2) { Text(r.name).font(.title3.weight(.bold)).foregroundStyle(Theme.ink); if !r.artist.isEmpty { Text(r.artist).font(.subheadline).foregroundStyle(Theme.soft) } }.multilineTextAlignment(.center)
            BigButton(title: L("Mettilo su"), icon: r.kind.icon) { store.listen(r) }
        }.frame(maxWidth: .infinity).padding(.vertical, 6)
    }
    private func row(_ r: Record, _ t: String) -> some View {
        HStack(spacing: 13) {
            Sleeve(record: r, small: true).frame(width: 52 * r.kind.shape, height: 52).clipShape(.rect(cornerRadius: 4))
            VStack(alignment: .leading, spacing: 1) { Text(t).font(.subheadline).foregroundStyle(Theme.soft); Text(r.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); if !r.artist.isEmpty { Text(r.artist).font(.subheadline).foregroundStyle(Theme.soft) } }
            Spacer(minLength: 6); Image(systemName: "play.circle").font(.title3).foregroundStyle(Theme.blue)
        }.contentShape(.rect).accessibilityElement(children: .combine)
    }
}

/// Si vede un pezzetto di copertina: a ogni errore si allarga.
struct QuizPage: View {
    @State private var quiz: Taccuino.Quiz?
    @State private var wrong: Set<UUID> = []
    @State private var done = false
    @State private var streak = 0
    var body: some View {
        Page(title: L("Indovina il disco")) {
            if let q = quiz {
                Section { picture(q) }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                Section { ForEach(q.options) { r in choice(r, q) } }
                if done {  }
            } else { ContentUnavailableView(L("Servono quattro dischi"), systemImage: "questionmark.square", description: Text(L("Almeno uno con la foto della copertina."))) }
        }.foot { if quiz != nil, done { MainButton(title: L("Un altro"), icon: "arrow.right") { withAnimation(.sala) { next() } } } }.onAppear { if quiz == nil { next() } }.sensoryFeedback(.success, trigger: streak) { a, b in b > a }.sensoryFeedback(.error, trigger: wrong.count) { a, b in b > a }
    }
    private func next() { let seed: UInt64 = CommandLine.arguments.contains("-shot") ? 5 : UInt64.random(in: 1...UInt64.max); quiz = Notebook.shared.book.quiz(seed); wrong = []; done = false }
    private func picture(_ q: Taccuino.Quiz) -> some View {
        let zoom: Double = done ? 1 : max(1.6, 6 - Double(wrong.count) * 1.8), side = 250.0
        return VStack(spacing: 10) {
            Sleeve(record: q.answer, small: true).frame(width: side, height: side).scaleEffect(zoom, anchor: UnitPoint(x: q.x, y: q.y)).frame(width: side, height: side).clipShape(.rect(cornerRadius: Theme.small)).accessibilityLabel(Text(L("Un pezzo di copertina")))
            if streak > 1 { Text(L("\(streak) di fila")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.blue) }
        }.frame(maxWidth: .infinity).padding(.vertical, 8)
    }
    private func choice(_ r: Record, _ q: Taccuino.Quiz) -> some View {
        let right = done && r.id == q.answer.id, bad = wrong.contains(r.id)
        return Button { pick(r, q) } label: {
            HStack { VStack(alignment: .leading, spacing: 1) { Text(r.name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); if !r.artist.isEmpty { Text(r.artist).font(.subheadline).foregroundStyle(Theme.soft) } }; Spacer(); if right { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good) } else if bad { Image(systemName: "xmark").foregroundStyle(Theme.soft) } }.opacity(bad ? 0.45 : 1).contentShape(.rect)
        }.buttonStyle(.plain).disabled(done || bad)
    }
    private func pick(_ r: Record, _ q: Taccuino.Quiz) { withAnimation(.sala) { if r.id == q.answer.id { done = true; streak = wrong.isEmpty ? streak + 1 : 0 } else { wrong.insert(r.id); streak = 0 } } }
}

struct RecapPage: View {
    @State private var image: UIImage?
    var body: some View {
        Page(title: L("Il tuo mese")) {
            if let r = Notebook.shared.book.recap() {
                Section { RecapCard(recap: r).clipShape(.rect(cornerRadius: Theme.mid)).frame(maxWidth: .infinity) }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                if let image { let i = Image(uiImage: image); Section { ShareLink(item: i, preview: SharePreview(L("Il tuo mese"), image: i)) { Label(L("Condividi"), systemImage: "square.and.arrow.up") } } }
            }
        }.task { if let r = Notebook.shared.book.recap() { let k = ImageRenderer(content: RecapCard(recap: r).frame(width: 360)); k.scale = 3; image = k.uiImage } }
    }
}
/// Il foglio del mese, uguale sullo schermo e nell'immagine da mandare.
struct RecapCard: View {
    let recap: Taccuino.Recap
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(recap.month.formatted(.dateTime.month(.wide).year().locale(Lingua.locale))).font(.system(size: 28, weight: .bold))
            if let t = recap.top { HStack(spacing: 16) { Sleeve(record: t, small: true).frame(width: 118 * t.kind.shape, height: 118).clipShape(.rect(cornerRadius: 6)); VStack(alignment: .leading, spacing: 3) { Text(L("Il più ascoltato")).font(.system(size: 14)).opacity(0.65); Text(t.name).font(.system(size: 20, weight: .semibold)).lineLimit(3); if !t.artist.isEmpty { Text(t.artist).font(.system(size: 15)).opacity(0.75) } } } }
            HStack(alignment: .top) { cell("\(recap.plays)", L("dischi messi su")); cell("\(recap.days)", L("giorni con la musica")); cell(num(recap.hours, 0), L("ore, contate dai dischi")) }
            if let a = recap.artist { Text(L("Artista del mese: \(a)")).font(.system(size: 15)).opacity(0.85) }
            Text("Sala").font(.system(size: 13, weight: .semibold)).opacity(0.5)
        }.foregroundStyle(.white).padding(24).frame(maxWidth: .infinity, alignment: .leading).background(LinearGradient(colors: [Color(uiColor: UIColor(hex: 0x24364F)), Color(uiColor: UIColor(hex: 0x121A27))], startPoint: .top, endPoint: .bottom))
    }
    private func cell(_ n: String, _ t: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(n).font(.system(size: 30, weight: .bold)); Text(t).font(.system(size: 12)).opacity(0.65).fixedSize(horizontal: false, vertical: true) }.frame(maxWidth: .infinity, alignment: .leading) }
}

// MARK: Quadri e copertine
/// Cosa c'è dentro la cornice: un disegno, una tua foto, o la copertina di un disco.
struct FaceRows: View {
    let id: UUID
    @Environment(Store.self) private var store
    @State private var pick: PhotosPickerItem?
    private var index: Int? { store.project.room.furniture.firstIndex { $0.id == id } }
    private var face: String { index.flatMap { store.project.room.furniture[$0].face } ?? "" }
    var body: some View {
        let covers = Notebook.shared.book.records.filter { $0.cover != nil }
        Section {
            PhotosPicker(selection: $pick, matching: .images) { row(L("Una tua foto"), "photo", face.hasPrefix("foto:")) }.buttonStyle(.plain)
            Button { put("disco", square: true) } label: { row(L("Il disco che stai ascoltando"), "record.circle", face == "disco") }.buttonStyle(.plain)
            if !covers.isEmpty { Menu { ForEach(covers.suffix(40).reversed()) { r in Button(r.name) { put("disco:" + r.id.uuidString, square: true) } } } label: { row(L("Una copertina a scelta"), "square.stack", face.hasPrefix("disco:")) }.buttonStyle(.plain) }
            Button { put(nil, square: false) } label: { row(L("Un disegno"), "paintpalette", face.isEmpty) }.buttonStyle(.plain)
        } header: { Text(L("Nella cornice")) } footer: { Text(L("Le tue foto restano su questo telefono: se mandi la stanza a qualcuno, vede un disegno.")).font(.footnote).foregroundStyle(Theme.soft) }
        .onChange(of: pick) { _, n in if let n { load(n) } }
        Section { HStack(spacing: 10) { size(L("Copertina"), 0.36, 0.36); size("50 × 70", 0.5, 0.7); size("70 × 100", 0.7, 1.0) } } header: { Text(L("Formato")) }
    }
    private func row(_ t: String, _ i: String, _ on: Bool) -> some View { HStack { IconRow(title: t, detail: "", icon: i); Spacer(); if on { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.blue) } }.contentShape(.rect) }
    private func size(_ t: String, _ w: Double, _ h: Double) -> some View { Button { shape(w, h) } label: { Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 44).background(Theme.ink.opacity(0.06), in: .capsule).contentShape(.capsule) }.buttonStyle(.plain) }
    private func shape(_ w: Double, _ h: Double) { withAnimation(.sala) { store.edit { p in guard let k = p.room.furniture.firstIndex(where: { $0.id == id }) else { return }; p.room.furniture[k].w = w; p.room.furniture[k].h = h; p.tidy() } } }
    private func put(_ f: String?, square: Bool) {
        let old = face; withAnimation(.sala) { store.edit { p in guard let k = p.room.furniture.firstIndex(where: { $0.id == id }) else { return }; p.room.furniture[k].face = f; if square { let s = min(p.room.furniture[k].w, p.room.furniture[k].h); p.room.furniture[k].w = s; p.room.furniture[k].h = s; p.tidy() } } }
        // La foto di prima si butta, se nessun altro quadro la usa.
        if old.hasPrefix("foto:"), old != f, !store.project.room.furniture.contains(where: { $0.face == old }) { Notebook.shared.drop(String(old.dropFirst(5))) }
    }
    private func load(_ n: PhotosPickerItem) { Task { let i = (try? await n.loadTransferable(type: Data.self)).flatMap { UIImage(data: $0) }; pick = nil; if let i, let f = Notebook.shared.keep(i) { put("foto:" + f, square: false) } } }
}
extension Furniture {
    /// Quello che cambia da solo dentro un mobile: la copertina in mostra, la piantina, la foto nella cornice.
    var liveKey: String {
        let b = Notebook.shared.book; var s = face ?? ""; if face == "disco" || racks.contains(.mostra) { let r = b.records.first { $0.id == b.on }; s += "\(r?.id.uuidString ?? "")\(r?.cover ?? "")" }; if racks.contains(.piantina) { s += "p\(b.sprout())" }; return s
    }
}
extension Objects3D {
    static func fill(_ i: UIImage, _ z: CGSize) -> UIImage {
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let k = max(z.width / max(1, i.size.width), z.height / max(1, i.size.height)), w = i.size.width * k, h = i.size.height * k
        return UIGraphicsImageRenderer(size: z, format: f).image { _ in i.draw(in: CGRect(x: (z.width - w) / 2, y: (z.height - h) / 2, width: w, height: h)) }
    }
    /// La copertina di un disco, o il suo colore col titolo se la foto non c'è.
    static func sleeve(_ r: Record?) -> UIImage {
        let z = CGSize(width: 512, height: 512); if let i = Notebook.shared.image(r?.cover) { return fill(i, z) }; let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: z, format: f).image { x in
            UIColor(hex: r?.hue ?? 0x22344C).setFill(); x.fill(CGRect(origin: .zero, size: z)); let g = x.cgContext; for k in 0..<5 { UIColor(white: 1, alpha: 0.05 + 0.03 * Double(k)).setFill(); let d = 380.0 - Double(k) * 70; g.fillEllipse(in: CGRect(x: 256 - d / 2, y: 290 - d / 2, width: d, height: d)) }
            if let r { (r.name as NSString).draw(in: CGRect(x: 34, y: 30, width: 444, height: 120), withAttributes: [.font: UIFont.systemFont(ofSize: 40, weight: .bold), .foregroundColor: UIColor.white]) }
        }
    }
    /// Cosa si vede nella cornice.
    static func poster(_ f: Furniture) -> UIImage {
        let W = 512.0, z = CGSize(width: W, height: max(160, W * f.h / max(0.2, f.w))), b = Notebook.shared.book; guard let t = f.face else { return art(f) }
        if t.hasPrefix("foto:"), let i = Notebook.shared.image(String(t.dropFirst(5))) { return fill(i, z) }
        if t == "disco" { return fill(sleeve(b.records.first { $0.id == b.on }), z) }; if t.hasPrefix("disco:"), let r = b.records.first(where: { $0.id.uuidString == t.dropFirst(6) }) { return fill(sleeve(r), z) }; return art(f)
    }
}

// MARK: Pannelli fai da te
struct RecipesPage: View {
    @Environment(Store.self) private var store
    var body: some View {
        let r = store.project.room, l = r.recipes, hard = r.panels.count - r.panels.compactMap(\.recipe).count, before = r.bare.reverb, now = r.reverb
        Page(title: L("Costruiscili da te")) {
            Section { LabeledContent(L("Eco senza pannelli"), value: "\(num(before)) s"); LabeledContent(L("Eco con questi"), value: "\(num(now)) s") } footer: { Text(L("Calcolata a 500 Hz. Bene tra 0,3 e 0,5 secondi.")).font(.footnote).foregroundStyle(Theme.soft) }
            Section(L("La spesa")) {
                let wood = l.reduce(0) { $0 + $1.wood }, slabs = l.reduce(0) { $0 + $1.slabs }, cloth = l.filter { $0.slats == 0 }.reduce(0) { $0 + $1.cloth }, felt = l.filter { $0.slats > 0 }.reduce(0) { $0 + $1.cloth }, slats = l.reduce(0) { $0 + $1.slats }, screws = l.reduce(0) { $0 + $1.screws }
                if wood > 0 { LabeledContent(L("Assi di legno da 2 cm"), value: "\(num((wood * 1.1).rounded(.up), 0)) m") }
                if slabs > 0 { LabeledContent(L("Lana di roccia, lastre 60 × 120 × 5 cm"), value: "\(Int((slabs - 0.02).rounded(.up)))") }
                if cloth > 0 { LabeledContent(L("Stoffa che lascia passare l'aria"), value: "\(num(cloth, 1)) m²") }
                if slats > 0 { LabeledContent(L("Listelli da 2,7 cm"), value: "\(slats)"); LabeledContent(L("Feltro"), value: "\(num(felt, 1)) m²") }
                if screws > 0 { LabeledContent(L("Viti"), value: "\(screws)") }
            }
            Section(L("Uno per uno")) { ForEach(l) { q in VStack(alignment: .leading, spacing: 4) { Text(q.name + ", " + q.measure).font(.body.weight(.semibold)).foregroundStyle(Theme.ink); Text(how(q)).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }.padding(.vertical, 2) } }
            Section {} footer: { Text((hard > 0 ? L("Diffusori, colonne e pannelli accordati qui non ci sono: vanno fatti al millimetro, conviene comprarli.") + "\n\n" : "") + L("Lana da 40 a 60 kg al metro cubo. Tagliala con guanti, mascherina e occhiali, e chiudila bene nella stoffa. Prova la stoffa: se ci soffi attraverso, va bene.")).font(.footnote).foregroundStyle(Theme.soft) }
        }
    }
    private func how(_ q: PadRecipe) -> String {
        if q.slats > 0 { return L("\(q.slats) listelli lunghi \(cm(q.slat)) cm, uno ogni 4 cm, avvitati sul feltro.") }
        var n: [Int: Int] = [:]; for p in q.planks { n[Int((p * 100).rounded()), default: 0] += 1 }; let cut = n.sorted { $0.key > $1.key }.map { "\($0.value) × \($0.key) cm" }.joined(separator: ", ")
        return q.plank == 5 ? L("Telaio davanti: \(cut). Dietro, la lana tagliata a triangoli e impilata fino in cima.") : L("Telaio con assi larghe \(num(q.plank, 0)) cm: \(cut). Dentro la lana, sopra la stoffa tesa e graffettata dietro.")
    }
    private func cm(_ v: Double) -> String { "\(Int((v * 100).rounded()))" }
}
