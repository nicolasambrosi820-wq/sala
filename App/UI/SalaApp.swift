import SwiftUI
import UniformTypeIdentifiers

extension UTType { static let sala = UTType(exportedAs: "com.nicolasambrosi.sala.progetto") }

/// Il file si scrive solo quando lo mandi davvero.
struct ProjectFile: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .sala) { (_: ProjectFile) in
            guard let u = await MainActor.run(body: { Store.shared.export() }) else { throw CocoaError(.fileWriteUnknown) }
            return SentTransferredFile(u)
        }
    }
}

@main struct SalaApp: App {
    @State private var store = Store.shared
    var body: some Scene { WindowGroup { HomeView().environment(store).onOpenURL { store.receive($0) }.tint(.blue).environment(\.locale, Locale(identifier: "it_IT")) } }
}

enum Panel: Hashable { case room, system, improve, build, wall(Int), furniture(UUID), item(Item) }

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.scenePhase) private var phase
    private var panel: Panel? { store.panel }
    /// Ultimo pannello aperto: mentre si chiude non deve cambiare contenuto.
    @State private var shown = Panel.room
    @State private var naming = false
    @State private var importing = false
    @State private var deleting = false
    @State private var title = ""
    @State private var welcome = !UserDefaults.standard.bool(forKey: "benvenuto") && !CommandLine.arguments.contains("-demo")
    @State private var start: WelcomeView.Start?
    private var compact: Bool { width == .compact }
    private var building: Bool { panel == .build }
    private var auto: Bool { store.project.car != nil }
    private var step: GuideStep? { store.project.nextStep(measured: !store.takes.isEmpty) }

    var body: some View {
        ZStack(alignment: .trailing) {
        GeometryReader { g in
            let sheet: Double = Double(g.size.height) * 0.48 + 20, side = Double(g.safeAreaInsets.trailing) + (floats ? 396 : 0), low: Double = compact && panel != nil ? sheet : !showsCard ? 100 : step != nil && store.selected == nil ? 262 : 190, p = store.project
            ZStack {
                Theme.back.ignoresSafeArea()
                Group { if auto { CarStage(inset: low, side: side) } else { RoomStage(inset: low, side: side) } }.ignoresSafeArea().opacity(building ? 0 : 1).allowsHitTesting(!building).id(store.current)
                if building {
                    Group {
                        if store.board { BoardStage(passive: p.passive, inset: low, side: side) }
                        else { BoxStage(box: store.shopBox, woofer: store.shopWoofer, finish: store.shop == .sub ? p.subFinish : p.speakerFinish, tweeter: store.shop == .casse, open: store.open ? 1 : 0, step: store.step, inset: low, side: side) }
                    }
                    .ignoresSafeArea().transition(.opacity)
                }
                VStack(spacing: 0) {
                    bar; Spacer(minLength: 0)
                    if !(compact && panel != nil) { controls.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                .padding(.trailing, floats ? 396 : 0)
            }
            .animation(.smooth(duration: 0.35), value: panel).animation(.smooth(duration: 0.3), value: store.board)
        }
        .ignoresSafeArea(.keyboard)
            // Su iPad il pannello galleggia sopra la stanza, che resta a tutto schermo.
            if floats, let p = panel { PanelView(panel: p, close: close).frame(width: 384).clipShape(.rect(cornerRadius: 30)).glassEffect(.regular, in: .rect(cornerRadius: 30)).padding(.trailing, 12).padding(.vertical, 8).transition(.move(edge: .trailing).combined(with: .opacity)) }
        }
        .animation(.smooth(duration: 0.35), value: panel)
        .inspector(isPresented: Binding(get: { compact && panel != nil }, set: { if !$0 { close() } })) {
            PanelView(panel: panel ?? shown, close: close)
                .inspectorColumnWidth(min: 340, ideal: 380, max: 440)
                .presentationDetents([.fraction(0.48), .large]).presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.48))).presentationDragIndicator(.visible).presentationContentInteraction(.scrolls)
        }
        .sensoryFeedback(.selection, trigger: store.selected).sensoryFeedback(.selection, trigger: store.part)
        .sensoryFeedback(.impact(weight: .light), trigger: panel)
        .onChange(of: panel) { _, n in if let n { shown = n } }
        .onChange(of: phase) { _, n in if n != .active { store.flush() } }
        .alert("Nome del progetto", isPresented: $naming) { TextField("Nome", text: $title); Button("Annulla", role: .cancel) {}; Button("Salva") { store.rename(title) } }
        .alert("Eliminare \(store.name)?", isPresented: $deleting) { Button("Annulla", role: .cancel) {}; Button("Elimina", role: .destructive) { withAnimation { store.deleteCurrent() } } } message: { Text("Non si può recuperare.") }
        .alert("Non riesco ad aprirlo", isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) { Button("Ok") {} } message: { Text(store.problem ?? "") }
        .fullScreenCover(isPresented: Binding(get: { store.photo }, set: { store.photo = $0; if !$0 { store.photoNew = false } })) { PhotoRoomView().environment(store) }
        // La scelta si esegue a schermata chiusa: due schermate insieme si danno fastidio.
        .fullScreenCover(isPresented: $welcome, onDismiss: begin) { WelcomeView { s in start = s; UserDefaults.standard.set(true, forKey: "benvenuto"); welcome = false } }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.sala, .json]) { r in if case .success(let u) = r { store.receive(u) } }
        .onAppear(perform: shot)
    }
    /// Con il pannello aperto restano solo i nomi: la curva è già lì.
    private var floats: Bool { !compact && panel != nil }
    private var showsCard: Bool { if case .item = panel { return false }; return !store.seat && panel == nil || (!building && store.selected != nil && store.selected != .ear) }
    private func begin() { let s = start; start = nil; switch s { case .room: store.panel = .room; case .photo: store.photo = true; case .build: store.openShop(.sub); case .car: store.newCar(); case nil: break } }
    private func close() { if case .item = store.panel { store.selected = nil }; store.panel = nil; store.open = false; store.clearHeat() }

    private var bar: some View {
        HStack(spacing: 12) {
            // Sempre al suo posto: se va e viene si stacca dal vetro.
            projects
            HStack(spacing: 12) {
                if !store.undoStack.isEmpty { Button("Annulla", systemImage: "arrow.uturn.backward") { withAnimation { store.undo() } }.transition(.opacity).sensoryFeedback(.impact(weight: .light), trigger: store.undoStack.count) }
                Spacer()
                if building { if !store.board { Button(store.open ? "Chiudi la cassa" : "Smonta", systemImage: store.open ? "cube.fill" : "square.3.layers.3d") { store.open.toggle() }.sensoryFeedback(.impact(weight: .medium), trigger: store.open) } }
                else if !auto {
                    Button(store.seat ? "Esci dal divano" : "Vista dal divano", systemImage: store.seat ? "cube" : "sofa") { store.sit(!store.seat) }.contentTransition(.symbolEffect(.replace)).sensoryFeedback(.impact(weight: .light), trigger: store.seat)
                    if !store.seat { Button(store.top ? "Vista 3D" : "Vista dall'alto", systemImage: store.top ? "cube" : "square.dashed") { store.top.toggle() }.contentTransition(.symbolEffect(.replace)) }
                }
            }
            .labelStyle(.iconOnly).font(.title3).buttonBorderShape(.circle)
        }
        .buttonStyle(.glass).controlSize(.large)
        .padding(.horizontal, 16).padding(.top, 4).animation(.snappy, value: store.undoStack.isEmpty)
    }
    /// Tutto quello che riguarda i progetti sta dietro il nome.
    private var projects: some View {
        Menu {
            Section { ForEach(store.entries) { e in Button(e.name, systemImage: e.id == store.current ? "checkmark" : e.car ? "car" : "cube") { withAnimation { store.openProject(e.id) } } } }
            Section { Button("Nuova stanza", systemImage: "plus") { withAnimation { store.newProject() } }; Button("Nuova auto", systemImage: "car") { withAnimation { store.newCar() } }; Button("Nuova stanza da una foto", systemImage: "photo") { store.photoNew = true; store.photo = true }; Button("Duplica", systemImage: "plus.square.on.square") { store.duplicate() }; Button("Rinomina", systemImage: "pencil") { title = store.name; naming = true } }
            Section { ShareLink("Condividi", item: ProjectFile(), preview: SharePreview(store.name)); Button("Apri un file", systemImage: "folder") { importing = true } }
            if store.entries.count > 1 { Button("Elimina", systemImage: "trash", role: .destructive) { deleting = true } }
        } label: { HStack(spacing: 6) { Text(store.name).font(.headline).lineLimit(1); Image(systemName: "chevron.down").font(.footnote.weight(.semibold)) }.foregroundStyle(Color.primary).frame(maxWidth: 180) }
            .buttonBorderShape(.capsule).fixedSize()
    }
    private var controls: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 10) {
                if showsCard, store.selected == nil, let s = step { guide(s).plate(.rect(cornerRadius: 26)).transition(.opacity) }
                if showsCard { Group { if let i = store.selected, i != .ear { selection(i) } else { sound } }
                    .plate(.rect(cornerRadius: 26)).transition(.opacity) }
                HStack(spacing: 0) {
                    dock(auto ? "Auto" : "Stanza", auto ? "car.side" : "square.split.bottomrightquarter", .room)
                    dock("Impianto", "hifispeaker.2", .system)
                    dock("Suono", "waveform", .improve)
                    dock("Officina", "hammer", .build)
                }
                .padding(6).plate(.capsule).frame(maxWidth: 420)
            }
        }
        .frame(maxWidth: 440).padding(.horizontal, 14).padding(.bottom, 6).animation(.snappy(duration: 0.28), value: store.selected).animation(.snappy(duration: 0.28), value: panel)
    }
    /// Il prossimo passo per chi comincia. La x lo salta.
    private func guide(_ s: GuideStep) -> some View {
        HStack(spacing: 12) {
            Button { go(s) } label: { HStack(spacing: 13) { Image(systemName: s.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white).frame(width: 38, height: 38).background(Circle().fill(Color.blue)); VStack(alignment: .leading, spacing: 1) { Text(s.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary).lineLimit(1).minimumScaleFactor(0.8); Text("\(s.n) di \(Project.guide.count). \(s.detail)").font(.footnote).foregroundStyle(Color.secondary).lineLimit(1).minimumScaleFactor(0.8) }; Spacer(minLength: 0) }.contentShape(.rect) }.buttonStyle(.plain)
            tool("Salta", "xmark") { withAnimation { store.mark(s.id) } }
        }.padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 8)
    }
    private func go(_ s: GuideStep) {
        switch s.id { case "stanza": store.panel = .room; case "casse": store.panel = .system; case "posto": store.top = true; case "consigli": store.panel = .improve; store.compare(); default: store.panel = .improve }
    }
    /// La curva è il tasto per migliorare i bassi.
    private var sound: some View {
        Button { store.panel = .improve } label: {
            HStack(spacing: 12) { Group { if auto { CarCurveView() } else { CurveView() } }; Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary) }.padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 13).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityHint(Text("Apre i consigli per migliorare"))
    }
    private func dock(_ t: String, _ icon: String, _ p: Panel) -> some View {
        let on = panel == p
        return Button { if on { close() } else { store.clearHeat(); store.selected = nil; store.panel = p; if p == .build { store.sit(false) } } } label: {
            VStack(spacing: 4) { Image(systemName: icon).font(.system(size: 20, weight: .medium)).frame(height: 24); Text(t).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8) }
                .frame(maxWidth: .infinity, minHeight: 50).foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary)).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
    private func selection(_ i: Item) -> some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 2) { Text(name(i)).font(.headline).lineLimit(1).minimumScaleFactor(0.75); Text(place(i)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8) }
            Spacer(minLength: 6)
            if case .furniture(let id) = i {
                tool("Ruota", "rotate.right") { store.edit { p in if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { p.room.furniture[k].turns = (p.room.furniture[k].turns + 1) % 4; p.tidy() } } }
                tool("Modifica", "slider.horizontal.3") { store.furnitureOpen = id; store.panel = .furniture(id) }
                tool("Elimina", "trash") { store.selected = nil; store.edit { $0.room.furniture.removeAll { $0.id == id } } }
            } else if case .sub(let n) = i {
                seat(i); tool("Ruota", "rotate.right") { store.edit { p in guard p.subs.indices.contains(n) else { return }; p.subs[n].turns = (p.subs[n].turns + 1) % 4; p.tidy() } }
                tool("Modifica", "slider.horizontal.3") { store.panel = .system }
            } else { seat(i); tool("Modifica", "slider.horizontal.3") { store.panel = .system } }
            tool("Chiudi", "xmark") { store.selected = nil }
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
    }
    /// Dove appoggiare la cassa. Quello che non ci sta resta visibile ma spento.
    @ViewBuilder private func seat(_ i: Item) -> some View {
        let p = store.project, near = p.room.furniture.filter { $0.kind.flat }
        if p.restKey(i) != nil, !near.isEmpty {
            Menu {
                Button("A terra", systemImage: "arrow.down.to.line") { withAnimation { store.edit { $0.seat(i, nil) } } }
                ForEach(near) { f in
                    Section(f.kind.name) {
                        ForEach(p.seats(i, on: f), id: \.name) { s in Button(s.name) { withAnimation { store.edit { $0.seat(i, s.rest) } } }.disabled(!s.fits) }
                        if f.kind == .libreria, !p.seats(i, on: f).contains(where: { $0.fits && $0.rest.level == 0 }) { Button("Adatta la libreria e mettila dentro", systemImage: "wand.and.sparkles") { withAnimation { store.edit { $0.adapt(f.id, to: i) } } } }
                    }
                }
            } label: { Image(systemName: "square.stack.3d.down.right").font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text("Dove appoggiarla"))
        }
    }
    private func tool(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(t)) }
    private func name(_ i: Item) -> String { switch i { case .speaker: store.project.speaker.full; case .sub(let n): store.project.subs.count > 1 ? "Sub \(n + 1)" : store.project.subModel?.full ?? "Il tuo sub"; case .furniture(let id): store.project.room.furniture.first { $0.id == id }?.kind.name ?? ""; case .extra(let c): Channel(rawValue: c)?.name ?? ""; case .ear: "Tu" } }
    /// Distanza dai due muri più vicini: è quello che serve per metterla giù davvero.
    private func place(_ i: Item) -> String {
        if case .extra(let c) = i, let e = store.project.extras.first(where: { $0.id == c }) { let t = store.project.target(e.ch); return "\(num(store.project.measured(e), 0))°, ideale \(num(t.lo, 0))-\(num(t.hi, 0))°" }
        if let f = store.project.support(i), let k = store.project.restKey(i), let r = store.project.rests[k] { return "\(f.kind.name), " + (store.project.seats(i, on: f).first { $0.rest == r }?.name.lowercased() ?? "") }
        guard let p = store.project.position(i) else { return "" }; let r = store.project.room, d = r.poly.indices.map { Sim.segment(p.x, p.y, r.poly[$0], r.poly[r.next($0)]) }.sorted()
        return "Dai muri \(num(d[0], 2)) e \(num(d.count > 1 ? d[1] : d[0], 2)) m"
    }
    private func shot() {
        guard let k = CommandLine.arguments.firstIndex(of: "-shot"), CommandLine.arguments.count > k + 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            switch CommandLine.arguments[k + 1] {
            case "room": store.panel = .room
            case "system": store.edit { $0.apply(.s714) }; store.panel = .system
            case "atmos": store.use(.s724)
            case "build": store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.open = true }
            case "main": store.openShop(.casse)
            case "shelf": store.edit { p in let id = UUID(); p.room.furniture.removeAll { $0.kind == .mobileTV }; p.add(.libreria, id: id); p.adapt(id, to: .sub(0)); p.add(.tv); p.add(.pianta); p.add(.comodino); p.room.openings = [Opening(wall: 1, s: 0.7), Opening(kind: .finestra, wall: 0, s: 2.9, w: 1.2, h: 1.2, z: 0.9)]; p.room.wallColor = 0xDCE5DF; p.tidy() }
            case "long", "longfix":
                store.edit { p in p.room.poly = [Pt(x: 0, y: 0), Pt(x: 4.36, y: 0), Pt(x: 4.36, y: 2.2), Pt(x: 5, y: 2.2), Pt(x: 5, y: 4.1), Pt(x: 4.3, y: 4.1), Pt(x: 4.3, y: 7.15), Pt(x: 0, y: 7.15)]; p.room.walls = p.room.poly.map { _ in .muro }; p.room.ceiling.high = 2.7; p.subs = []; p.tidy() }
                if CommandLine.arguments[k + 1] == "longfix" { store.panel = .room }
            case "size": store.selected = store.project.room.furniture.first.map { .furniture($0.id) }; if let f = store.project.room.furniture.first { store.panel = .furniture(f.id) }
            case "choose": store.openShop(.sub)
            case "car", "carpick": store.edit { var c = Car(); if let s = CarSpec.byID["Volkswagen Golf VII"] { c.pick(s) }; $0.car = c; $0.box = Build.sized(Box(), litres: 30) }; if CommandLine.arguments[k + 1] == "carpick" { store.panel = .room }
            case "cardoors": store.edit { $0.car = Car(kind: .suv); $0.box = Build.sized(Box(), litres: 30) }; store.panel = .improve
            case "reflex": store.edit { p in _ = Template.all[1].apply(&p, Drivers.all) }; store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.open = true }
            case "film": store.edit { $0.phantom = true; $0.apply(.s51) }; store.panel = .system
            case "welcome": welcome = true
            case "cut": store.openShop(.sub)
            case "photo": store.photo = true
            case "steps": store.openShop(.sub); store.edit { $0.stepSub = 4 }; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.step = 4 }
            case "xo": store.openShop(.casse); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.board = true }
            case "onda", "nota", "alti", "rimbalzi": store.sightMode = SightMode(rawValue: CommandLine.arguments[k + 1]) ?? .colpo; if store.sightMode == .colpo { store.sightMode = .colpo }; store.see(true)
            case "improve": store.panel = .improve; DispatchQueue.main.asyncAfter(deadline: .now() + 4) { store.compare() }
            case "select": store.selected = .sub(0)
            case "attic": store.edit { $0.room.poly = RoomShape.elle.points(5, 4); $0.room.walls = [.mattone, .vetro, .muro, .legno, .tenda, .muro]; $0.room.ceiling.kind = .slope; $0.speakerFinish = .legno; $0.room.furniture.append(Furniture(kind: .divano, x: 1.2, y: 3)); $0.room.furniture.append(Furniture(kind: .libreria, x: 4.5, y: 0.2)); $0.tidy() }
            default: break
            }
        }
    }
}

struct RoomStage: UIViewRepresentable {
    var inset: Double, side: Double
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    final class Memo { var heat: Double?; var ready = false }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> RoomView {
        let v = RoomView(), s = store; v.topInset = 100
        v.onGrab = { s.beginDrag($0) }; v.onDrag = { s.dragging($0, to: $1) }; v.onDrop = { s.endDrag() }; v.onLeaveTop = { s.top = false }
        v.onTapHit = { h in
            // Mentre guardi il suono o il film un tocco per sbaglio non deve chiudere tutto.
            if s.film.show != nil || s.sight != nil { if case .item(let i) = h { s.selected = i }; return }
            switch h { case .item(let i):
                switch i { case .speaker, .sub, .extra: s.selected = i; s.panel = .item(i)
                case .ear, .furniture: if case .item = s.panel { s.panel = nil }; s.selected = s.selected == i ? nil : i }
            case .wall(let k): s.selected = nil; s.panel = .wall(k)
            case .floor, .nothing: s.selected = nil; if case .item = s.panel { s.panel = nil } } }
        v.setInset(inset, side: side, animated: false); return v
    }
    func updateUIView(_ v: RoomView, context c: Context) {
        let m = c.coordinator; v.setInset(inset, side: side, animated: m.ready)
        v.show(store.project, selected: store.selected, top: store.top, night: scheme == .dark, animated: m.ready); v.seat(store.project, store.seat, animated: m.ready); m.ready = true
        v.film(store.film.show, store.project)
        v.sound(store.sight, store.project)
        if m.heat != store.heat?.bestFlat { m.heat = store.heat?.bestFlat; v.heat(store.heat, store.solution) }
    }
}
struct BoardStage: UIViewRepresentable {
    var passive: Passive, inset: Double, side: Double
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> BoardView { let v = BoardView(), s = store; v.topInset = 100; v.setInset(inset, side: side, animated: false); v.onPart = { s.part = $0 }; return v }
    func updateUIView(_ v: BoardView, context: Context) { v.night(scheme == .dark); v.show(passive, selected: store.part); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
}
