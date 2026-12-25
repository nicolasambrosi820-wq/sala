import PhotosUI
import SwiftUI
import Vision

/// Dalla foto alla stanza: quattro angoli, un'altezza, e i mobili toccati sul pavimento.
struct PhotoRoomView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    enum Stage { case pick, corners, sizes, things }
    @State private var stage = Stage.pick
    @State private var item: PhotosPickerItem?
    @State private var image: UIImage?
    @State private var focal: Double?
    @State private var corners: [Pt] = []
    @State private var drag: Int?
    @State private var height = 2.7
    @State private var width = 0.0
    @State private var depth = 0.0
    @State private var solved: PhotoRoom?
    @State private var wallColor: UInt32?
    @State private var floorColor: UInt32?
    @State private var found: [FurnitureKind] = []
    @State private var kind: FurnitureKind?
    @State private var first: Pt?
    @State private var things: [Furniture] = []
    @State private var problem: String?
    @State private var busy = false
    @State private var smart = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(L("Indietro"), systemImage: "chevron.left") { back() }.labelStyle(.iconOnly).font(.system(size: 20, weight: .medium)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).opacity(stage == .pick ? 0 : 1).disabled(stage == .pick).buttonStyle(.plain)
                Spacer(); Text(L("Stanza da una foto")).font(.headline); Spacer()
                Button(L("Chiudi"), systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).font(.system(size: 20, weight: .medium)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            if let img = image, stage != .pick { photo(img) } else { start }
            card
        }
        .background(Theme.back)
        .fullScreenCover(isPresented: $smart) { AIRoomView { smart = false; dismiss() }.environment(store) }
        .onChange(of: item) { _, n in if let n { load(n) } }
        .animation(.smooth(duration: 0.3), value: stage).sensoryFeedback(.selection, trigger: drag).sensoryFeedback(.impact(weight: .light), trigger: things.count)
    }
    private var start: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 0)
            Image(systemName: "camera.viewfinder").font(.system(size: 64, weight: .medium)).foregroundStyle(Theme.ink)
            VStack(alignment: .leading, spacing: 12) {
                Label(L("Mettiti contro la parete opposta, al centro"), systemImage: "1.circle.fill"); Label(L("Inquadra tutta la parete di fronte, con pavimento e soffitto"), systemImage: "2.circle.fill"); Label(L("Usa l'obiettivo normale o il grandangolo, senza ritagliare la foto"), systemImage: "3.circle.fill")
            }
            .frame(maxWidth: 420)
            Spacer(minLength: 0)
        }
        .padding(24).frame(maxWidth: .infinity)
    }
    private func photo(_ img: UIImage) -> some View {
        GeometryReader { g in
            let W = Double(img.size.width), H = Double(img.size.height), gw = Double(g.size.width), gh = Double(g.size.height), k: Double = min(gw / W, gh / H), ox: Double = (gw - W * k) / 2, oy: Double = (gh - H * k) / 2
            let at: (Pt) -> CGPoint = { CGPoint(x: ox + $0.x * k, y: oy + $0.y * k) }
            ZStack(alignment: .topLeading) {
                Image(uiImage: img).resizable().frame(width: W * k, height: H * k).position(x: ox + W * k / 2, y: oy + H * k / 2)
                if stage == .corners, corners.count == 4 {
                    Path { p in p.addLines(corners.map(at)); p.closeSubpath() }.fill(Theme.ember.opacity(0.14)); Path { p in p.addLines(corners.map(at)); p.closeSubpath() }.stroke(Theme.ember, lineWidth: 2.5)
                    ForEach(0..<4, id: \.self) { i in
                        Circle().fill(Color.white).stroke(Theme.ember, lineWidth: 3).frame(width: 22, height: 22).frame(width: 54, height: 54).contentShape(.circle).position(at(corners[i])).accessibilityLabel(Text(L("Angolo \(i + 1)")))
                            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("foto")).onChanged { v in drag = i; let px = (Double(v.location.x) - ox) / k, py = (Double(v.location.y) - oy) / k; corners[i] = Pt(x: min(W, max(0, px)), y: min(H, max(0, py))) }.onEnded { _ in drag = nil })
                    }
                    if let d = drag { loupe(img, corners[d]).position(x: ox + corners[d].x * k < gw / 2 ? gw - 76 : 76, y: 76) }
                }
                if stage == .things {
                    ForEach(things) { f in outline(f, at) }
                    if let p = first { Circle().fill(Theme.ember).frame(width: 14, height: 14).position(at(p)) }
                }
            }
            .contentShape(.rect).coordinateSpace(.named("foto"))
            .onTapGesture(coordinateSpace: .named("foto")) { p in if stage == .things { let px = (Double(p.x) - ox) / k, py = (Double(p.y) - oy) / k; tap(Pt(x: px, y: py)) } }
        }
        .padding(.horizontal, 8)
    }
    /// Lente: il dito copre l'angolo, qui si vede.
    private func loupe(_ img: UIImage, _ p: Pt) -> some View {
        let z = 132.0 / (Double(max(img.size.width, img.size.height)) * 0.07), W = Double(img.size.width) * z, H = Double(img.size.height) * z
        return ZStack { Image(uiImage: img).resizable().frame(width: W, height: H).offset(x: W / 2 - p.x * z, y: H / 2 - p.y * z); Rectangle().fill(Theme.ember).frame(width: 1.5, height: 132); Rectangle().fill(Theme.ember).frame(width: 132, height: 1.5) }
            .frame(width: 132, height: 132).clipShape(.circle).overlay { Circle().stroke(Color.white, lineWidth: 4) }.shadow(color: Color.black.opacity(0.25), radius: 8).allowsHitTesting(false)
    }
    private func outline(_ f: Furniture, _ at: (Pt) -> CGPoint) -> some View {
        let (a, b) = f.turns % 2 == 1 ? (f.d / 2, f.w / 2) : (f.w / 2, f.d / 2), q = [Pt(x: f.x - a, y: f.y - b), Pt(x: f.x + a, y: f.y - b), Pt(x: f.x + a, y: f.y + b), Pt(x: f.x - a, y: f.y + b)].compactMap { solved?.project($0.x, $0.y, f.z) }.map(at)
        return ZStack { if q.count == 4 { Path { p in p.addLines(q); p.closeSubpath() }.fill(Color.green.opacity(0.35)); Path { p in p.addLines(q); p.closeSubpath() }.stroke(Color.green, lineWidth: 2.5) } }.allowsHitTesting(false)
    }
    private var card: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch stage {
            case .pick:
                if let p = problem { Text(p).foregroundStyle(Color.orange) }
                PhotosPicker(selection: $item, matching: .images) { HStack(spacing: 9) { if busy { ProgressView().tint(Theme.onInk) } else { Image(systemName: "photo") }; Text(L("Scegli la foto")) }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: 54).background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink)).contentShape(.rect) }.buttonStyle(.plain).disabled(busy)
                Button { smart = true } label: { HStack(spacing: 8) { Image(systemName: "sparkles"); Text(L("Fallo fare a un'IA, con più foto")); Text("beta").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ember) }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, minHeight: 54).background(RoundedRectangle(cornerRadius: 14).fill(Theme.quiet)).contentShape(.rect) }.buttonStyle(.plain)
            case .corners:
                Text(L("Trascina i punti sui 4 angoli della parete di fondo")).font(.headline)
                Text(problem ?? L("Due in alto dove tocca il soffitto, due in basso dove tocca il pavimento. Se un mobile copre l'angolo, metti il punto dove sarebbe.")).font(.subheadline).foregroundStyle(problem == nil ? Color.secondary : Color.orange)
                go(L("Avanti"), "arrow.right") { measure() }
            case .sizes:
                Text(L("Controlla le misure")).font(.headline)
                field(L("Altezza del soffitto"), $height) { solve(); }
                field(L("Larghezza della parete"), $width) {}
                field(L("Profondità"), $depth) {}
                Text(L("Scrivi l'altezza vera: le altre si ricalcolano da quella. La profondità è la distanza da cui hai scattato, più lo spazio dietro di te.")).font(.subheadline).foregroundStyle(Color.secondary)
                go(L("Aggiungi i mobili"), "sofa") { stage = .things }
            case .things:
                Text(kind == nil ? L("Che mobile vedi?") : first == nil ? L("\(kind!.name): tocca l'angolo davanti in basso a sinistra") : L("Ora quello a destra")).font(.headline)
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(order) { k in Button { kind = kind == k ? nil : k; first = nil } label: { Label(k.name, systemImage: k.icon).font(.subheadline.weight(.medium)).padding(.horizontal, 13).frame(height: 38).foregroundStyle(kind == k ? Color.white : Color.primary).background(Capsule().fill(kind == k ? Theme.ember : Theme.cell)) }.buttonStyle(.plain) } } }.scrollIndicators(.hidden)
                if let p = problem { Text(p).font(.subheadline).foregroundStyle(Color.orange) } else if !found.isEmpty, things.isEmpty { Text(L("Per primi quelli che mi sembra di riconoscere nella foto.")).font(.subheadline).foregroundStyle(Color.secondary) }
                HStack(spacing: 12) { if !things.isEmpty { Button(L("Togli l'ultimo"), systemImage: "arrow.uturn.backward") { things.removeLast() }.buttonStyle(.plain) }; go(L("Crea la stanza"), "checkmark") { finish() } }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 16).frame(maxWidth: 560)
    }
    private func go(_ t: String, _ i: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { HStack(spacing: 9) { Text(t); Image(systemName: i) }.font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.onInk).frame(maxWidth: .infinity, minHeight: 54).background(RoundedRectangle(cornerRadius: 14).fill(Theme.ink)).contentShape(.rect) }.buttonStyle(.plain) }
    private func field(_ t: String, _ v: Binding<Double>, _ then: @escaping () -> Void) -> some View { NumberRow(label: t, unit: "m", value: Binding(get: { v.wrappedValue }, set: { v.wrappedValue = min(15, max(1.5, $0)); then() }), range: 1.5...15, quick: t.hasPrefix("Altezza") ? [2.4, 2.7, 3, 3.3] : []) }
    private var order: [FurnitureKind] { found + FurnitureKind.allCases.filter { !found.contains($0) } }

    private func back() { problem = nil; first = nil; switch stage { case .pick: dismiss(); case .corners: stage = .pick; item = nil; case .sizes: stage = .corners; case .things: stage = .sizes } }
    private func load(_ n: PhotosPickerItem) {
        busy = true; problem = nil
        Task { @MainActor in
            let d = try? await n.loadTransferable(type: Data.self); busy = false; item = nil
            guard let d, let raw = UIImage(data: d) else { problem = L("Non riesco ad aprire questa foto. Provane un'altra."); return }
            // Dritta e non più grande del necessario.
            let long = max(raw.size.width, raw.size.height), k = min(1, 2400 / long), s = CGSize(width: (raw.size.width * k).rounded(), height: (raw.size.height * k).rounded()), f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
            let img = UIGraphicsImageRenderer(size: s, format: f).image { _ in raw.draw(in: CGRect(origin: .zero, size: s)) }
            let W = Double(s.width), H = Double(s.height); image = img; focal = Self.focal(d).map { $0 * hypot(W, H) }; things = []; found = []
            corners = [Pt(x: W * 0.25, y: H * 0.25), Pt(x: W * 0.75, y: H * 0.25), Pt(x: W * 0.75, y: H * 0.7), Pt(x: W * 0.25, y: H * 0.7)]; stage = .corners; look(img)
        }
    }
    /// Lunghezza focale come frazione della diagonale, dai dati della foto.
    private static func focal(_ d: Data) -> Double? {
        guard let s = CGImageSourceCreateWithData(d as CFData, nil), let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let e = p[kCGImagePropertyExifDictionary] as? [CFString: Any], let f = (e[kCGImagePropertyExifFocalLenIn35mmFilm] as? NSNumber)?.doubleValue, f > 5 else { return nil }; return f / 43.27
    }
    /// Riconosce i mobili più comuni sul telefono, senza mandare la foto a nessuno.
    private func look(_ img: UIImage) {
        guard let c = img.cgImage else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let q = VNClassifyImageRequest(); try? VNImageRequestHandler(cgImage: c, options: [:]).perform([q]); let names = (q.results ?? []).filter { $0.confidence > 0.12 }.map { $0.identifier.lowercased() }
            let map: [(String, FurnitureKind)] = [("bed", .lettoDoppio), ("sofa", .divano), ("couch", .divano), ("armchair", .poltrona), ("bookshelf", .libreria), ("bookcase", .libreria), ("shelf", .libreria), ("wardrobe", .armadio), ("closet", .armadio), ("desk", .scrivania), ("table", .tavolo), ("television", .tv), ("monitor", .tv), ("houseplant", .pianta), ("plant", .pianta), ("rug", .tappeto), ("carpet", .tappeto), ("nightstand", .comodino), ("chair", .sedia), ("ottoman", .pouf), ("stove", .stufa), ("fireplace", .stufa)]
            var o: [FurnitureKind] = []; for (w, k) in map where !o.contains(k) && names.contains(where: { $0.split(separator: "_").contains(Substring(w)) }) { o.append(k) }
            DispatchQueue.main.async { found = o }
        }
    }
    private func solve() {
        guard let img = image else { return }; let W = Double(img.size.width), H = Double(img.size.height)
        guard let r = PhotoRoom(corners: corners, size: (W, H), focal: focal, height: height) else { solved = nil; return }
        solved = r; width = (r.width * 100).rounded() / 100; depth = ((r.camera.y + 0.3) * 20).rounded() / 20
    }
    private func measure() {
        solve(); guard solved != nil, let img = image else { problem = L("Con questi punti la prospettiva non torna. Controlla che formino la parete e riprova."); return }; problem = nil
        let c = corners, mid = Pt(x: (c[2].x + c[3].x) / 2, y: (c[2].y + c[3].y) / 2), H = Double(img.size.height)
        wallColor = Self.color(img, c.map { Pt(x: $0.x * 0.7 + (c[0].x + c[1].x) / 2 * 0.3, y: $0.y * 0.45 + c[0].y * 0.55) })
        floorColor = Self.color(img, [Pt(x: c[3].x, y: mid.y + (H - mid.y) * 0.25), Pt(x: c[2].x, y: mid.y + (H - mid.y) * 0.25), Pt(x: c[2].x, y: H * 0.97), Pt(x: c[3].x, y: H * 0.97)]); stage = .sizes
    }
    /// Colore di mezzo di una zona: la mediana ignora quadri e mobili.
    private static func color(_ img: UIImage, _ q: [Pt]) -> UInt32? {
        guard let c = img.cgImage else { return nil }; let n = 24; var px = [UInt8](repeating: 0, count: n * n * 4)
        let x0 = q.map(\.x).min()!, x1 = q.map(\.x).max()!, y0 = q.map(\.y).min()!, y1 = q.map(\.y).max()!; guard x1 - x0 > 8, y1 - y0 > 8, let cut = c.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)) else { return nil }
        guard let g = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }; g.draw(cut, in: CGRect(x: 0, y: 0, width: n, height: n))
        var v: [(sum: Int, r: Int, g: Int, b: Int)] = []; for i in 0..<(n * n) { let r = Int(px[i * 4]), g = Int(px[i * 4 + 1]), b = Int(px[i * 4 + 2]); v.append((r + g + b, r, g, b)) }
        v.sort { $0.sum < $1.sum }; let m = v[n * n * 6 / 10], top = Double(max(1, max(m.r, max(m.g, m.b))))
        // Le foto in interni sono scure: si schiarisce tenendo la tinta.
        let up: Double = min(1.5, 235 / top), k: Double = 1 + (up - 1) * 0.6; func s(_ a: Int) -> UInt32 { UInt32(min(255.0, Double(a) * k)) }
        let r: UInt32 = s(m.r) << 16, g2: UInt32 = s(m.g) << 8; return r | g2 | s(m.b)
    }
    private func tap(_ p: Pt) {
        guard let k = kind, let r = solved else { problem = L("Scegli prima il mobile qui sotto."); return }; problem = nil
        if k == .tv { // la TV sta sul muro: due tocchi sui suoi angoli in basso
            guard let a = first else { first = p; return }; first = nil; guard let u = r.wall(a), let v = r.wall(p), abs(u.x - v.x) > 0.2 else { problem = L("Tocca i due angoli in basso della TV sulla parete di fondo."); return }
            var f = Furniture(kind: .tv, x: (u.x + v.x) / 2, y: 0.04); f.w = min(3, abs(u.x - v.x)); f.h = f.w * 0.577; f.z = max(0.1, (u.y + v.y) / 2); things.append(f); kind = nil; return
        }
        guard r.floor(p) != nil else { problem = L("Tocca dove il mobile appoggia sul pavimento."); return }
        guard let a = first, let u = r.floor(a) else { first = p; return }; first = nil; guard let v = r.floor(p), hypot(u.x - v.x, u.y - v.y) > 0.15 else { problem = L("I due punti sono troppo vicini."); return }
        things.append(r.furniture(k, u, v)); kind = nil
    }
    private func finish() {
        guard let r = solved else { return }; let kx = width / r.width
        if store.photoNew { store.photoNew = false; store.newProject() }
        store.edit { p in
            p.room.poly = RoomShape.rettangolo.points(max(1.5, width), max(1.5, depth)); p.room.walls = [.muro, .muro, .muro, .muro]; p.room.ceiling = Ceiling(kind: .flat, high: height, low: min(1.6, height)); p.room.panels = []; p.room.openings = []; p.room.wallColor = wallColor; p.room.floorColor = floorColor; p.rests = [:]
            p.room.furniture = things.map { f in var g = f; g.x *= kx; return g }
            // Impianto davanti alla parete fotografata, tu verso il fondo.
            let w = max(1.5, width), d = max(1.5, depth); p.speakers = [Pt(x: w * 0.2, y: 0.35), Pt(x: w * 0.8, y: 0.35)]; p.ear = Pt(x: w / 2, y: d * 0.68); for i in p.subs.indices { p.subs[i] = Sub(x: i % 2 == 0 ? w : 0, y: i < 2 ? 0 : d) }
            p.tidy(); if !p.extras.isEmpty { p.arrange(); p.tidy() }
        }
        store.selected = nil; store.panel = nil; dismiss()
    }
}
