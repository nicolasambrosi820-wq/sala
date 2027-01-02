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
    var body: some Scene { WindowGroup { Turned { HomeView() }.environment(store).onOpenURL { store.receive($0) }.tint(Theme.touch).toggleStyle(SwitchToggleStyle(tint: Theme.good)).dynamicTypeSize(...DynamicTypeSize.accessibility1).environment(\.locale, Lingua.locale) } }
}

/// Solo per le foto di prova: il simulatore non si gira, quindi si gira l'app.
struct Turned<C: View>: View {
    @ViewBuilder var content: () -> C
    var body: some View { if CommandLine.arguments.contains("orizzontale") { GeometryReader { g in content().frame(width: g.size.height, height: g.size.width).rotationEffect(.degrees(-90)).position(x: g.size.width / 2, y: g.size.height / 2) }.ignoresSafeArea() } else { content() } }
}

enum Panel: Hashable { case pad(UUID), room, system, improve, wall(Int), furniture(UUID), listen, measure, score, templates, step(Craft), trust, sound, pickSpeaker, pickSub, pickAmp, pickSurround, speakers, sub, amp, format, todo, manage, settings, story, more, gear, doors, things, piece(GearPiece.Kind), decks, units(Gear), cabinet(UUID), shelf(UUID, Int), records, mood, dream, explore, today, quiz, recap, recipes, clip, spot(Spot), discover, museum, fivehundred, goals, lesson(Lesson) }
/// Le pagine per scegliere e regolare, che si aprono anche da sole.
enum Spot: Hashable { case buy, budget, results, duel, arm, guide, reliable, wall, pads, materials }

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.scenePhase) private var phase
    /// Solo per le foto di prova: la relazione come immagine.
    @State private var paper: UIImage?
    private var panel: Panel? { store.panel }
    /// Ultimo pannello aperto: mentre si chiude non deve cambiare contenuto.
    @State private var shown = Panel.room
    @State private var cardHeight = 360.0
    @State private var lying = false
    /// La scheda si vede subito; la stanza 3D, che chiede più tempo, arriva un attimo dopo al posto della sagoma.
    /// Il progetto montato in 3D, e quello che ha finito di prepararsi e si può mostrare.
    @State private var staged: String?
    @State private var lit: String?
    @State private var high = 1000.0
    /// Su iPhone la scheda si abbassa e la stanza prende tutto lo schermo.
    @State private var fold = false
    /// La grafica nuova, su iPhone e iPad. Le auto hanno il foglio nuovo ma le loro tre voci.
    private var nuova: Bool { store.nuova && !auto }
    /// La stanza sopra e il foglio grande sotto: Sala o Migliora. Su iPad sdraiato il foglio è la colonna a destra.
    private var sala: Bool { nuova && store.tab == .better && !fold && panel != .sound && !asking && !racking && !store.visiting && !store.arranging && !store.top && focus == nil && !store.seat && !store.evening && store.sight == nil && store.film.show == nil && !bare }
    /// Scopri copre la stanza.
    private var scopri: Bool { nuova && store.scopri }
    private var folds: Bool { (compact || nuova && !wide) && showsCard && !sala && !store.arranging && !asking && !racking }
    @AppStorage("sala.tour.pending") private var tourPending = false
    @State private var welcome = !UserDefaults.standard.bool(forKey: "benvenuto") && !CommandLine.arguments.contains("-demo")
    /// Altezza del pannello: quella di quello che contiene, mai più di mezzo schermo.
    @State private var need = 0.0
    @State private var detent = PresentationDetent.height(400)
    @State private var start: WelcomeView.Start?
    private var compact: Bool { width == .compact }
    /// iPad in orizzontale: la stanza a sinistra, tutto il resto in una colonna a destra.
    private var wide: Bool { !compact && lying }
    private var column: Double { 430 }
    private var building: Bool { store.tab == .build }
    private var auto: Bool { store.project.car != nil }
    /// Il rack aperto da vicino.
    private var racking: Bool { store.rack != nil && !building }
    /// La serata e la stanza di sera sono sempre scure, anche col telefono chiaro.
    private var night: Bool { _ = store.hour; return !auto && !building && (store.evening || store.project.air.sky == .sera) }
    /// Solo la stanza, senza scritte: serve a rifare l'immagine della prima schermata.
    private let bare = CommandLine.arguments.contains("vetrina")

    var body: some View {
        watched.modifier(SalaTour(ready: canTour, pending: $tourPending)).modifier(Doors())
        // La scelta si esegue a schermata chiusa: due schermate insieme si danno fastidio.
        .fullScreenCover(isPresented: $welcome, onDismiss: begin) { WelcomeView { s in start = s; if !UserDefaults.standard.bool(forKey: "benvenuto") { tourPending = true }; UserDefaults.standard.set(true, forKey: "benvenuto"); welcome = false } }
        .fileImporter(isPresented: Binding(get: { store.loading }, set: { store.loading = $0 }), allowedContentTypes: [.sala, .json]) { r in if case .success(let u) = r { store.receive(u) } }
        // Un file aperto da un messaggio al primo avvio: il benvenuto si toglie da solo.
        .onChange(of: store.asked?.id) { _, n in if n != nil, welcome { tourPending = true; UserDefaults.standard.set(true, forKey: "benvenuto"); welcome = false } }
        .overlay { if store.evening { EveningVeil().transition(.opacity) } }.preferredColorScheme(night ? .dark : nil)
        .overlay(alignment: .top) { if CommandLine.arguments.contains("scatti") { Hitches() } }
        .overlay { if let paper { Image(uiImage: paper).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray) } }
        .onAppear(perform: shot)
    }
    private var base: some View {
        ZStack(alignment: .trailing) {
        GeometryReader { g in scene(g) }
        .ignoresSafeArea(.keyboard)
            // Su iPad il pannello galleggia sopra la stanza, che resta a tutto schermo.
            if floats, let p = panel { PanelView(panel: p, close: close).frame(height: dock).frame(maxWidth: .infinity).background(Theme.form).clipShape(.rect(cornerRadius: Theme.round)).overlay { RoundedRectangle(cornerRadius: Theme.round).strokeBorder(Theme.line, lineWidth: 1) }.padding(.horizontal, 10).padding(.bottom, 6).frame(maxHeight: .infinity, alignment: .bottom).transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
    }
    private var watched: some View {
        base
        .animation(.sala, value: panel)
        .inspector(isPresented: Binding(get: { compact && panel != nil }, set: { if !$0 { close() } })) {
            PanelView(panel: panel ?? shown, close: close)
                .inspectorColumnWidth(min: 340, ideal: 380, max: 440)
                .presentationDetents(detents, selection: $detent).presentationBackgroundInteraction(.enabled(upThrough: .height(half))).presentationDragIndicator(.visible).presentationContentInteraction(.scrolls)
        }
        .sensoryFeedback(.selection, trigger: store.selected).sensoryFeedback(.selection, trigger: store.part)
        .sensoryFeedback(.impact(weight: .light), trigger: panel)
        .onChange(of: panel) { _, n in Calm.hold(0.5); if let n { need = 0; store.panelNeed = 0; shown = n; settle(true) } }
        .onChange(of: store.panelNeed) { _, n in need = n; settle(false) }.onChange(of: high) { _, _ in settle(false) }
        .onChange(of: store.fresh) { _, _ in Task { try? await Task.sleep(for: .milliseconds(700)); welcome = true } }
        .onChange(of: phase) { _, n in if n != .active { store.flush() }; if n != .inactive { Folder.shared.run() } }
        .alert(L("Non riesco ad aprirlo"), isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) { Button("Ok") {} } message: { Text(store.problem ?? "") }
    }
    private func scene(_ g: GeometryProxy) -> some View {
            let side: Double = wide ? 0 : min(70, Double(g.safeAreaInsets.trailing)), low: Double = covered, p = store.project, full = Double(g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom), sheet = full * (1 - Scena.share)
            return ZStack {
                Theme.back.ignoresSafeArea()
                if staged == store.current || auto { Group { if auto { CarStage(inset: low, side: side) } else { RoomStage(inset: low, side: side, vista: sala && Scena.dentro, ready: { [id = store.current] in unveil(id) }).offset(y: sala && Scena.dentro ? -sheet / 2 : store.seat ? -max(0, low - 40) / 2 : 0) } }.ignoresSafeArea().padding(.trailing, wide ? column : 0).opacity(building || racking || scopri ? 0 : 1).allowsHitTesting(!building && !racking && !scopri).id(store.current).transition(.opacity) }
                // Finché la stanza non è pronta davvero, sopra c'è il suo disegno: i primi secondi non vanno a scatti.
                if lit != store.current, !auto { ZStack { Theme.back.ignoresSafeArea(); Sketch(room: store.project.room).frame(maxWidth: 420).padding(.top, 120).padding(.bottom, low + 20).padding(.trailing, wide ? column : 0) }.allowsHitTesting(false).transition(.opacity) }
                if building {
                    Group {
                        if store.board { BoardStage(passive: p.passive, inset: low, side: side) }
                        else { BoxStage(box: store.shopBox, woofer: store.shopWoofer, finish: store.shop == .sub ? p.subFinish : p.speakerFinish, tweeter: store.shop == .casse, open: store.open ? 1 : 0, step: store.step, air: store.air && !store.open && store.step == nil && store.lab == nil, lab: store.lab, inset: low, side: side) }
                    }
                    .ignoresSafeArea().padding(.trailing, wide ? column : 0).transition(.opacity)
                }
                if let id = store.rack, !building { RackStage(id: id, inset: low, side: side).ignoresSafeArea().padding(.trailing, wide ? column : 0).transition(.opacity) }
                // Da vicino la cassa può finire sotto il titolo: un velo dello sfondo lo tiene leggibile.
                if focus != nil || panel != nil && !sala { LinearGradient(colors: [Theme.back, Theme.back.opacity(0.92), Theme.back.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: panel == nil ? (Theme.fresh ? 56 : 74) : 132).frame(maxHeight: .infinity, alignment: .top).padding(.trailing, wide ? column : 0).ignoresSafeArea().allowsHitTesting(false).transition(.opacity) }
                lowSheet(sheet)
                front
                if wide, !store.evening { rail.frame(width: column).frame(maxWidth: .infinity, alignment: .trailing).transition(.opacity) }
                discover
            }
            .task(id: store.current) { await raise(store.current) }
            .task(id: phase) { while phase == .active, !Task.isCancelled { store.hour += 1; try? await Task.sleep(for: .seconds(300)) } }
            .animation(.sala, value: panel).animation(.sala, value: Rete.shared.going.isEmpty).animation(.sala, value: store.board).animation(.sala, value: store.rack).animation(.sala, value: store.evening).animation(.sala, value: sala).animation(.sala, value: scopri)
            .onAppear { flip(g.size) }.onChange(of: g.size) { _, n in flip(n) }
    }
    @ViewBuilder private func lowSheet(_ sheet: Double) -> some View {
                if sala, !wide { Group { if store.sala { SalaSheet() } else { MoveSheet() } }.transition(.swap).frame(height: sheet).frame(maxHeight: .infinity, alignment: .bottom).ignoresSafeArea(edges: .bottom).transition(.move(edge: .bottom).combined(with: .opacity)) }
    }
    @ViewBuilder private var discover: some View {
                if scopri, !bare { NavigationStack { DiscoverPage(whole: true).toolbarVisibility(.hidden, for: .navigationBar).safeAreaInset(edge: .bottom) { if panel == nil || !floats { Dock().frame(maxWidth: 560).padding(.horizontal, 20) } } }.background(Theme.form.ignoresSafeArea()).padding(.trailing, wide && panel != nil ? column : 0).transition(.opacity) }
    }
    private var front: some View {
                VStack(spacing: 0) {
                    bar; if !Rete.shared.going.isEmpty, !building { HStack(spacing: 9) { ProgressView().controlSize(.small); Text(L("Scarico il modello 3D")).font(.footnote.weight(.semibold)) }.foregroundStyle(Theme.ink).padding(.horizontal, 14).frame(height: 36).background(Theme.form, in: .capsule).padding(.top, 6).transition(.opacity) }; Spacer(minLength: 0)
                    if !wide, panel == nil { Group { if sala { Dock().frame(maxWidth: 560).padding(.horizontal, 20) } else if store.nuova { carta } else if Theme.fresh { glass } else { controls } }.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
                .padding(.trailing, wide ? column : 0).opacity(bare || store.evening || scopri ? 0 : 1).allowsHitTesting(!store.evening && !scopri)
    }
    /// Con il pannello aperto restano solo i nomi: la curva è già lì.
    /// Gli elenchi con le foto si aprono grandi.
    private var tall: Bool { switch panel ?? shown { case .measure, .more, .pickSpeaker, .pickSub, .pickAmp, .pickSurround, .records, .explore, .museum, .discover, .fivehundred, .goals, .lesson: true; default: false } }
    /// Su iPad in verticale il pannello sta in basso, largo quanto lo schermo: di fianco lasciava la stanza piccola in mezzo al vuoto.
    /// Quanto della stanza è coperto in basso.
    private var covered: Double {
        if bare || store.evening { return 0 }; if wide { return 28 }; if sala, !floats { return high * (1 - Scena.share) + 40 }
        if floats { return dock + 24 }; if compact, panel != nil { return lowest + 20 }; if !showsCard { return 96 }
        if focus != nil, !compact, !nuova { return 300 }; if store.arranging, !nuova, !asking || store.selected != nil { return 250 }
        if steady { return fold && folds ? 146 : max(framed + 24, cardHeight + 34) }; return cardHeight + 42
    }
    private var dock: Double { tall ? high * 0.62 : need > 0 ? min(high * 0.5, max(230, need + 8)) : high * 0.5 }
    /// iPhone: mezzo schermo al massimo, meno quando la pagina è corta. Le onde in 3D partono basse e non coprono mai la stanza.
    private var half: Double { let top = (high * 0.48).rounded(); return need > 0 ? min(top, max(200, need.rounded())) : top }
    private var waves: Bool { (panel ?? shown) == .sound }
    private var lowest: Double { waves && detent == .height(250) ? min(250, half) : half }
    private var detents: Set<PresentationDetent> { tall ? [.large] : waves ? (half > 290 ? [.height(250), .height(half)] : [.height(half)]) : [.height(half), .large] }
    /// Tiene il pannello su un'altezza che esiste ancora, quando il contenuto cambia.
    private func settle(_ first: Bool) { if tall { detent = .large } else if waves, half > 290, first || detent == .height(250) { detent = .height(250) } else if first || detent != .large { detent = .height(half) } }
    /// In Suono la stanza ha due inquadrature sole, scheda aperta o chiusa: non cambia grandezza quando il testo si allunga.
    private var framed: Double { min(high * 0.42, 330) }
    private var steady: Bool { store.tab == .better && !asking && !store.arranging && focus == nil }
    private var floats: Bool { !compact && !wide && panel != nil }
    private func flip(_ s: CGSize) { high = Double(s.height); lying = s.width > s.height * 1.05; store.wide = wide }
    /// La cassa in primo piano.
    private var focus: Item? { if store.arranging || asking { return nil }; switch store.selected { case .speaker, .sub, .extra: return store.selected; default: return nil } }
    /// Le domande sulla stanza. In Costruisci non servono: chi vuole solo fare una cassa ci arriva subito.
    private var asking: Bool { store.project.ask != nil && !auto && !building }
    private var showsCard: Bool { panel == nil && (!store.seat || store.film.show == nil) }
    /// Prima si leggono i modelli fuori dallo schermo, poi si monta la stanza, poi la si scopre.
    private func raise(_ id: String) async {
        guard !auto else { staged = id; lit = id; return }; if CommandLine.arguments.contains("prima") { staged = id; lit = id; return }
        Calm.hold(4); let p = store.project; await withTaskGroup(of: Void.self) { g in g.addTask { @MainActor in await Cotta.warm(p) }; g.addTask { try? await Task.sleep(for: .seconds(5)) }; await g.next(); g.cancelAll() }; guard !Task.isCancelled else { return }; staged = id; try? await Task.sleep(for: .seconds(8)); if !Task.isCancelled { unveil(id) }
    }
    private func unveil(_ id: String) { guard lit != id, id == store.current else { return }; Mark.note("velo"); withAnimation(.easeOut(duration: 0.4)) { lit = id }; Calm.free(); Calm.hold(0.8) }
    private var canTour: Bool {
        sala && store.sala && !scopri && panel == nil && !welcome && !store.loading && store.asked == nil && !store.photo && !store.scan && !store.floor && paper == nil && !CommandLine.arguments.contains("-demo")
    }
    private func begin() { let s = start; start = nil; switch s { case .room: store.ask(0); case .file: store.loading = true; case .build: store.openShop(.sub); case .car: store.newCar(); case .example: store.example(); case nil: break } }
    private func close() { store.panel = nil; store.back = nil; store.clearHeat() }

    private var bar: some View {
        HStack(spacing: 10) {
            if racking { round(L("Torna alla stanza"), "chevron.left") { withAnimation(.sala) { store.closeRack() } } } else if focus != nil, panel == nil { round(L("Torna alla stanza"), "chevron.left") { withAnimation(.sala) { store.selected = nil } } } else if building { VStack(alignment: .leading, spacing: 1) { Text(store.shop == .sub ? L("Il tuo sub") : (store.project.style ?? .scaffale).yours).font(.title.weight(.bold)).tracking(-0.5).foregroundStyle(Theme.ink); Text(L("\(num(store.shopBox.litres, 0)) litri, \(store.shopBox.wood == .betulla ? L("betulla") : store.shopBox.wood.name.lowercased()) \(num(store.shopBox.t * 10, 0)) mm")).font(.footnote).lineLimit(1).foregroundStyle(Theme.soft) }.transition(.identity) } else { projects.transition(.identity).opacity(store.seat && compact ? 0 : 1).allowsHitTesting(!(store.seat && compact)) }
            Spacer(minLength: 0)
            if !store.undoStack.isEmpty, store.arranging, focus == nil { round(L("Annulla l'ultima modifica"), "arrow.uturn.backward") { withAnimation { store.undo() } }.transition(.opacity).sensoryFeedback(.impact(weight: .light), trigger: store.undoStack.count) }
            if building { if !store.board { Button { store.open.toggle() } label: { named(store.open ? "cube.fill" : "square.3.layers.3d", store.open ? L("Rimonta") : L("Smonta")) }.buttonStyle(.plain).sensoryFeedback(.impact(weight: .medium), trigger: store.open) } }
            if store.seat { round(L("Esci dal divano"), "xmark") { store.sit(false) } } else if asking { if panel == nil { if store.canLeave { round(L("Chiudi"), "xmark") { withAnimation { store.leave() } } } else if store.project.ask == 0 { round(L("Costruisci"), "wrench.and.screwdriver") { withAnimation { store.go(.build) } } } } } else if focus == nil, !store.arranging, !racking, !store.visiting { if store.project.other != nil, !building { Button { withAnimation(.sala) { store.dream(!store.dreaming) } } label: { named(store.dreaming ? "house" : "sparkles", store.dreaming ? L("Il tuo") : L("Sogni")) }.buttonStyle(.plain) }; menu }
        }
        .padding(.leading, focus != nil ? 12 : sala || pill ? 16 : 24).padding(.trailing, 14).padding(.top, 6).animation(.sala, value: store.undoStack.isEmpty).animation(.sala, value: store.selected)
    }
    private func round(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { disc(icon) }.buttonStyle(.plain).accessibilityLabel(Text(t)) }
    /// Un'icona che da sola non si capisce porta scritto sotto cosa fa.
    private func named(_ icon: String, _ t: String) -> some View { VStack(spacing: 2) { Image(systemName: icon).font(.body.weight(.medium)).frame(height: 24); Text(t).font(.caption.weight(.medium)).lineLimit(1) }.foregroundStyle(Theme.ink).frame(minWidth: 52, minHeight: 44).padding(.horizontal, Theme.fresh ? 7 : 0).padding(.vertical, Theme.fresh ? 2 : 0).contentShape(.rect).glassEffect(Theme.fresh ? .regular.interactive() : .identity, in: .rect(cornerRadius: Theme.mid)).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityShowsLargeContentViewer() }
    /// Come nelle barre di iOS: qui le icone non crescono, ma tenendo premuto si vedono grandi.
    private func disc(_ icon: String) -> some View { Image(systemName: icon).font(.title3.weight(.medium)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).contentShape(.rect).glassEffect(Theme.fresh ? .regular.interactive() : .identity, in: .circle).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityShowsLargeContentViewer() }
    /// L'unico tasto in alto: come guardare la stanza, annullare, condividere, impostazioni.
    @ViewBuilder private var menu: some View {
        if !building {
            Menu {
                if !store.undoStack.isEmpty { Button(L("Annulla l'ultima modifica"), systemImage: "arrow.uturn.backward") { withAnimation { store.undo() } } }
                if !auto {
                    Section(L("Vista")) {
                        Button(L("In 3D"), systemImage: store.top ? "cube" : "checkmark") { withAnimation { store.top = false } }
                        Button(L("Dall'alto"), systemImage: store.top ? "checkmark" : "square.dashed") { store.panel = nil; withAnimation { store.top = true } }
                        Button(L("Dal divano"), systemImage: "sofa") { store.panel = nil; store.sit(true) }
                        if compact || nuova && !wide { Button(fold ? L("Mostra la scheda") : L("Solo la stanza"), systemImage: fold ? "rectangle.bottomthird.inset.filled" : "arrow.up.left.and.arrow.down.right") { withAnimation(.sala) { fold.toggle() } } }
                    }
                }
                Section {
                    Button(L("Condividi e gestisci"), systemImage: "square.and.arrow.up") { store.back = nil; store.panel = .manage }
                    if canTour { Button(L("Rivedi la guida"), systemImage: "questionmark.circle") { tourPending = true } }
                    Button(L("Impostazioni"), systemImage: "gearshape") { store.back = nil; store.panel = .settings }
                }
            } label: { disc("ellipsis") }.buttonStyle(.plain).accessibilityLabel(Text(L("Vista e impostazioni"))).accessibilityValue(Text(store.undoStack.isEmpty ? "" : L("Modificata")))
        }
    }
    /// Il nome della stanza, grande. Toccalo per passare a un'altra.
    /// Nella grafica nuova il nome della stanza sta sempre nella stessa pillola, anche mentre guardi le onde o arredi.
    private var pill: Bool { sala || nuova && !auto && !building && !asking && !store.visiting && !racking }
    private var projects: some View {
        let r = store.project.room.bounds
        return Menu {
            Section { ForEach(store.entries) { e in Button(e.name, systemImage: e.id == store.current ? "checkmark" : e.car ? "car" : "cube") { withAnimation { store.openProject(e.id) } } } }
            Section {
                Menu {
                    Button(L("Nuova stanza"), systemImage: "plus") { withAnimation { store.newProject() } }
                    Button(L("Carica il file di una stanza"), systemImage: "folder") { store.loading = true }
                    Button(L("Nuova auto"), systemImage: "car") { withAnimation { store.newCar() } }
                    Menu { Section(L("Misure stimate da foto e articoli")) { ForEach(Famous.allCases) { q in Button(q.name, systemImage: q.icon) { withAnimation { store.open(q) } } } } } label: { Label(L("Entra in uno studio famoso"), systemImage: "music.mic") }
                } label: { Label(L("Nuovo progetto"), systemImage: "plus") }
            }
        } label: {
            if pill { HStack(spacing: 6) { Text(store.name).font(.body.weight(.semibold)).lineLimit(1); Image(systemName: "chevron.down").font(.footnote.weight(.bold)) }.foregroundStyle(Theme.ink).padding(.horizontal, 16).frame(minHeight: 44).glassEffect(.regular.interactive(), in: .capsule).frame(maxWidth: 230, alignment: .leading) } else { VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) { Text(store.name).font(.title.weight(.bold)).tracking(-0.5).minimumScaleFactor(0.7).lineLimit(1); Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(Theme.soft) }.foregroundStyle(Theme.ink)
                if !auto { Text(store.dreaming ? L("Impianto dei sogni") : Units.area(r.x1 - r.x0, r.y1 - r.y0)).font(.footnote).monospacedDigit().foregroundStyle(store.dreaming ? Theme.blue : Theme.soft) }
            }.frame(maxWidth: 230, alignment: .leading).contentShape(.rect) }
        }.buttonStyle(.plain).disabled(asking || store.visiting).accessibilityLabel(Text(store.name)).accessibilityHint(Text(L("Cambia stanza o creane una")))
    }
    /// La colonna di destra: la scheda in alto, all'altezza del titolo, e i tre nomi in fondo.
    private var rail: some View {
        VStack(spacing: 0) {
            if let p = panel { PanelView(panel: p, close: close).background(Theme.form).transition(.opacity) }
            else if sala { ZStack(alignment: .bottom) { Group { if store.sala { SalaSheet() } else { MoveSheet() } }.transition(.swap); Dock().padding(.horizontal, 16).padding(.bottom, 4) }.transition(.opacity) }
            else {
                ScrollView { card }.scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).padding(.top, 4)
                if plain { tabs }
            }
        }
        .background((store.nuova ? Theme.form : Theme.back).ignoresSafeArea()).overlay(alignment: .leading) { Theme.line.frame(width: 1).ignoresSafeArea() }
        .animation(.sala, value: store.selected).animation(.sala, value: panel)
    }
    /// Le tre voci in basso ci sono sempre, tranne quando stai facendo una cosa sola.
    private var plain: Bool { !store.arranging && !asking && !racking && !store.visiting }
    @ViewBuilder private var tabs: some View { if nuova { Dock().padding(.horizontal, 16).padding(.bottom, 4) } else { tabs3 } }
    private var tabs3: some View {
        HStack(spacing: 0) { tab(auto ? L("Consigli") : L("Suono"), "speaker.wave.2", .better); tab(auto ? L("Auto") : L("Stanza"), auto ? "car.side" : "square.split.bottomrightquarter", .room); tab(L("Costruisci"), "wrench.and.screwdriver", .build) }
            .padding(.top, 7).frame(maxWidth: 560).frame(maxWidth: .infinity).overlay(alignment: .top) { Theme.line.frame(height: 1) }
    }
    @ViewBuilder private var card: some View {
        if showsCard {
            Group {
                if let id = store.rack, !building { RackCard(id: id) } else if let c = store.mystery, store.visiting { MysteryCard(at: c) } else if store.gara != nil, store.visiting, !store.arranging { GaraCard() } else if let t = store.task, store.visiting { TaskCard(task: t).id(t.id) } else if store.visiting, store.gara == nil { VisitCard() } else if asking, !(store.arranging && store.selected != nil) { SetupCard(at: store.project.ask ?? 0) } else if let i = focus { ItemCard(item: i) } else if store.arranging { arrange } else { switch store.tab { case .better: SoundCard(); case .room: if auto { CarCard() } else { RoomCard() }; case .build: BuildCard() } }
            }
            .frame(maxWidth: 560).frame(maxWidth: .infinity).transition(.swap)
        }
    }
    /// La parte bassa è piena, dello stesso colore dello sfondo: niente si legge attraverso la stanza.
    private var controls: some View {
        VStack(spacing: 0) {
            if folds { grip }
            if !(fold && folds) { card.environment(\.cardRoom, asking || store.arranging ? high * 0.68 : steady ? framed - (folds ? 24 : 0) - 58 : high * 0.62) }
            if plain { tabs }
        }
        .background(alignment: .top) { LinearGradient(colors: [Theme.back.opacity(0), Theme.back], startPoint: .top, endPoint: .bottom).frame(height: 34).offset(y: -34).allowsHitTesting(false) }
        .background { GeometryReader { g in Theme.back.ignoresSafeArea().onAppear { cardHeight = Double(g.size.height) }.onChange(of: Double(g.size.height)) { _, n in cardHeight = n } } }
        .animation(.sala, value: store.selected).animation(.sala, value: panel)
    }
    /// Il vestito nuovo: scheda e voci sono due lastre di vetro posate sulla stanza, che si vede fino in fondo.
    private var glass: some View {
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                VStack(spacing: 0) {
                    if fold, folds { grip } else { Color.clear.frame(height: 14) }
                    if !(fold && folds) { card.environment(\.cardRoom, asking || store.arranging ? high * 0.62 : high * 0.49) }
                }.clipShape(.rect(cornerRadius: Theme.round)).glassEffect(.regular, in: .rect(cornerRadius: Theme.round))
                if plain { voices }
            }
        }
        .frame(maxWidth: 560).padding(.horizontal, 12)
        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { cardHeight = $0 }
        .animation(.sala, value: store.selected).animation(.sala, value: panel)
    }
    private var voices: some View {
        HStack(spacing: 0) { tab(auto ? L("Consigli") : L("Suono"), "speaker.wave.2", .better); tab(auto ? L("Auto") : L("Stanza"), auto ? "car.side" : "square.split.bottomrightquarter", .room); tab(L("Costruisci"), "wrench.and.screwdriver", .build) }
            .padding(.vertical, 5).dynamicTypeSize(...DynamicTypeSize.xLarge).glassEffect(.regular, in: .capsule)
    }
    /// La grafica nuova: ogni scheda è un foglio chiaro da bordo a bordo, tondo in alto, con sotto le voci.
    private var carta: some View {
        VStack(spacing: 0) {
            if folds { grip } else { Color.clear.frame(height: 22) }
            if !(fold && folds) { card.environment(\.cardRoom, asking || store.arranging ? high * 0.62 : high * 0.52) }
            if plain { Group { if nuova { Dock() } else { voices } }.frame(maxWidth: 560).padding(.horizontal, 20) }
        }
        .frame(maxWidth: .infinity)
        .background { UnevenRoundedRectangle(topLeadingRadius: Theme.round, topTrailingRadius: Theme.round, style: .continuous).fill(Theme.form).shadow(color: .black.opacity(0.08), radius: 16, y: -3).ignoresSafeArea(edges: .bottom) }
        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { cardHeight = $0 }
        .animation(.sala, value: store.selected).animation(.sala, value: panel)
    }
    private var grip: some View {
        Button { withAnimation(.sala) { fold.toggle() } } label: { Capsule().fill(Theme.soft.opacity(0.4)).frame(width: 40, height: 5).frame(maxWidth: .infinity, minHeight: 24).contentShape(.rect) }
            .buttonStyle(.plain).simultaneousGesture(DragGesture(minimumDistance: 10).onEnded { v in withAnimation(.sala) { fold = v.translation.height > 0 } })
            .accessibilityLabel(Text(fold ? L("Mostra la scheda") : L("Abbassa la scheda")))
            .onChange(of: store.tab) { _, _ in fold = false }.onChange(of: store.sala) { _, _ in fold = false }.onChange(of: store.seat, initial: true) { was, on in if on || was != on { withAnimation(.sala) { fold = on } } }.onChange(of: focus) { _, n in if n != nil { fold = false } }
    }
    /// Mentre sposti: in alto cosa hai scelto, in mezzo cosa puoi farci, in basso sempre gli stessi due tasti.
    private var arrange: some View {
        Card {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.selected.map(name) ?? L("Tocca una cosa e trascinala.")).font(.title3.weight(.bold)).foregroundStyle(Theme.ink)
                Text(store.selected.map { $0 == .ear ? L("Trascina il pallino dove ti siedi") : place($0) } ?? (store.top ? L("Gira la stanza per tornare in 3D.") : L("Con un dito giri la stanza."))).font(.subheadline).foregroundStyle(Theme.soft).monospacedDigit()
            }.lineLimit(1).minimumScaleFactor(0.75)
            if let i = store.selected, i != .ear { Tools(seat: i, list: tools(i)) }
        } foot: {
            HStack(spacing: 10) {
                BigButton(title: asking ? L("Fatto") : L("Fine")) { withAnimation(.sala) { if asking { store.selected = nil } else { store.selected = nil; store.arranging = false; store.top = false; store.panel = nil; store.mark("posto") } } }
                if store.gara == nil { RoundKey(icon: "plus", name: L("Aggiungi un mobile")) { store.back = nil; store.panel = .things } }
            }
        }
    }
    private func tools(_ i: Item) -> [Tools.Tool] {
        let look = Tools.Tool(id: L("Dettagli"), icon: "slider.horizontal.3") { if case .extra = i { store.panel = .format } else { withAnimation(.sala) { store.arranging = false; store.top = false; store.selected = i } } }
        switch i {
        // Nella sfida si gira e si sposta; per togliere si rende al negozio.
        case .furniture(let id) where store.gara != nil: return [.init(id: L("Ruota"), icon: "rotate.right") { store.edit { $0.spin(id); $0.tidy() } }]
        case .sub(let n) where store.gara != nil: return [.init(id: L("Ruota"), icon: "rotate.right") { store.edit { p in guard p.subs.indices.contains(n) else { return }; p.subs[n].turns = (p.subs[n].turns + 1) % 4; p.subs[n].hand = true; p.tidy() } }]
        case .furniture(let id): return [.init(id: L("Ruota"), icon: "rotate.right") { store.edit { $0.spin(id); $0.tidy() } }, .init(id: L("Misure"), icon: "ruler") { store.furnitureOpen = id; store.panel = .furniture(id) }, .init(id: L("Togli"), icon: "trash") { withAnimation(.sala) { store.selected = nil; store.edit { $0.drop(furniture: id) } } }]
        case .sub(let n): return [.init(id: L("Ruota"), icon: "rotate.right") { store.edit { p in guard p.subs.indices.contains(n) else { return }; p.subs[n].turns = (p.subs[n].turns + 1) % 4; p.subs[n].hand = true; p.tidy() } }, look, .init(id: L("Togli"), icon: "trash") { withAnimation(.sala) { store.remove(sub: n) } }]
        case .ear: return []
        default: return store.gara != nil ? [] : [look]
        }
    }
    private func tab(_ t: String, _ icon: String, _ p: Tab) -> some View {
        let on = store.tab == p
        return Button { withAnimation(.sala) { store.go(p) } } label: { VStack(spacing: 4) { Image(systemName: icon).font(.title3.weight(on ? .semibold : .regular)).frame(height: 24); Text(t).font(.caption.weight(on ? .semibold : .medium)) }.foregroundStyle(on ? (Theme.fresh ? Theme.blue : Theme.ink) : Theme.soft).frame(maxWidth: .infinity, minHeight: 48).contentShape(.rect) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func name(_ i: Item) -> String { switch i { case .amp: store.project.amp.model?.label ?? L("Ampli"); case .speaker: store.project.speaker.label; case .sub(let n): store.project.subs.count > 1 ? L("Sub \(n + 1)") : store.project.subModel?.label ?? L("Il tuo sub"); case .furniture(let id): store.project.room.furniture.first { $0.id == id }?.kind.name ?? ""; case .extra(let c): Channel(rawValue: c)?.name ?? ""; case .ear: L("Dove ti siedi") } }
    /// Distanza dai due muri più vicini: è quello che serve per metterla giù davvero.
    private func place(_ i: Item) -> String {
        if case .extra(let c) = i, let e = store.project.extras.first(where: { $0.id == c }) { let t = store.project.target(e.ch); return L("\(num(store.project.measured(e), 0))°, ideale \(num(t.lo, 0))-\(num(t.hi, 0))°") }
        if let f = store.project.support(i), let k = store.project.restKey(i), let r = store.project.rests[k] { return "\(f.kind.name), " + (store.project.seats(i, on: f).first { $0.rest == r }?.name.lowercased() ?? "") }
        return store.project.tape(i)
    }
    /// Aspetta il consiglio, poi continua.
    private func found(_ f: @escaping (Project.Fix) -> Void) { if let q = store.best { f(q) } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { found(f) } } }
    private func shot() {
        // Il simulatore è lentissimo: per le foto basta il calcolo a maglie larghe.
        if CommandLine.arguments.contains("svelta") { Sim.detail = 0.5 }
        guard let k = CommandLine.arguments.firstIndex(of: "-shot"), CommandLine.arguments.count > k + 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            switch CommandLine.arguments[k + 1] {
            case "room": store.panel = .room
            case "system": store.edit { $0.apply(.s714) }; store.panel = .format
            case "atmos": store.use(.s724)
            case "arrange": store.arranging = true; DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.selected = store.project.room.furniture.first { $0.kind == .divano }.map { .furniture($0.id) } }
            case "componi": store.edit { p in p.pick(Amps.all.first { $0.name == "EVO 300" } ?? Amps.all[0]); p.bringDeck(); p.deck = "sl1200" }; store.go(.room); store.openRack()
            case "ripiano": store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "td1601"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.largo) } }; store.go(.room); store.openRack(); store.slot = 2
            case "cavi": store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "planar3" }; store.go(.room); store.openRack(back: true)
            case "ripiani": store.edit { $0.bringDeck() }; store.go(.room); if let f = store.project.rack { store.panel = .cabinet(f.id) }
            case "giradischi": store.edit { $0.bringDeck() }; store.go(.room); store.panel = .decks
            case "dac_veri", "dac_veri_notte", "dac_argento", "cd_vero": let what = CommandLine.arguments[k + 1]; store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "sl1200"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.finale, .cd, .dac, .giradischi, .pre, .streamer, .phono, .cuffie]; p.room.furniture[k].tones = what == "dac_argento" ? ["dac": 1, "streamer": 1, "cd": 1, "pre": 1, "finale": 1] : ["dac": 0, "streamer": 0, "cd": 0, "pre": 0, "finale": 0] }; p.units = what == "dac_argento" ? ["dac": "d90iii", "streamer": "cxn100", "cd": "cd6007", "phono": "fonomm"] : ["dac": "adi2", "streamer": "dmpa6", "cd": "cd6007", "phono": "fonomm"]; p.tidy() }; store.go(.room); if what == "cd_vero" { store.startRite(.cd) } else { store.openRack() }
            case "scegli_dac": store.go(.room); store.panel = .units(.dac)
            case "scegli_rete": store.go(.room); store.panel = .units(.streamer)
            case "dischi": store.go(.room); store.panel = .records
            case "parete": store.go(.room); store.panel = .records
            case "apparecchi", "apparecchi_notte": store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "sl1200"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.vinili, .pre, .cassette, .giradischi, .nastri, .spettro, .finale, .bobine] }; p.tidy() }; store.go(.room); store.openRack()
            case "belle": store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "td1601"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.compact, .tuner, .vu, .giradischi, .server, .eq, .orologio, .supporto]; p.room.furniture[k].tones = ["tuner": 2, "vu": 0] }; p.tidy() }; store.go(.room); store.openRack()
            case "doppio", "doppio_stanza", "doppio_dietro": let what = CommandLine.arguments[k + 1]
                store.edit { p in p.bringDeck(); if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.vinili, .vuoto, .ampli, .vuoto, .streamer, .pre, .giradischi, .vuoto] }; p.pick(Amps.all.first { $0.mono } ?? Amps.all[0]); p.tidy() }; store.go(.room); if what != "doppio_stanza" { store.openRack(back: what == "doppio_dietro") }
            case let x where x.hasPrefix("amp_"): let w = x.split(separator: "_").map(String.init), off = w.last == "off"
                store.edit { p in p.bringDeck(); if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.basso); p.room.furniture[k].gear = p.room.furniture[k].racks.indices.map { $0 == 0 ? .ampli : .vuoto } }; p.pick(Amps.all.first { $0.name.replacingOccurrences(of: " ", with: "") == w[1] } ?? Amps.all[0]); if off { p.power(.ampli, false) } }; store.go(.room); store.openRack()
            case "accendi", "accendi_tutto", "attacca", "attacca_male", "lato_b", "spazzola": let what = CommandLine.arguments[k + 1]
                store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); p.deck = "sl1200"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.vinili, .ampli, .cassette, .giradischi, .nastri, .spettro, .vu, .tuner] }; p.tidy() }; store.go(.room)
                if what == "lato_b" { store.startRite(.vinile, .gira) } else if what == "spazzola" { store.startRite(.vinile, .pulisci) } else { store.openRack(back: what.hasPrefix("attacca")); if what.hasPrefix("attacca"), let f = store.project.rack { store.wire = nil; var o = store.project.wired(f); if what == "attacca" { o["phono.bianco"] = nil; o["phono.rosso"] = nil; o["cassa1.meno"] = nil } else { let x = o["cassa0.piu"]; o["cassa0.piu"] = o["cassa0.meno"]; o["cassa0.meno"] = x }; store.patch = Patch(placed: o, tried: what != "attacca") } else { store.powerUp(fresh: what == "accendi"); if what == "accendi" { store.wake(.giradischi); store.wake(.cassette) } } }
            case "gesto_vinile", "gesto_cd", "gesto_cassetta": let m: Media = CommandLine.arguments[k + 1] == "gesto_cd" ? .cd : CommandLine.arguments[k + 1] == "gesto_cassetta" ? .cassetta : .vinile
                store.edit { p in p.bringDeck(); p.deck = "sl1200"; if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].change(.doppio); p.room.furniture[k].gear = [.vinili, .pre, .cassette, .giradischi, .nastri, .cd, .finale, .vuoto] }; p.tidy() }; store.go(.room); store.startRite(m)
            case "ripiano_scegli": store.edit { $0.bringDeck() }; store.go(.room); if let f = store.project.rack { store.panel = .shelf(f.id, 1) }
            case "scheda": store.go(.room); store.panel = .piece(.casse)
            case "cura": store.edit { $0.bringDeck() }; store.go(.room); Notebook.shared.edit { b in for g in store.project.pieces where g.kind == .giradischi { b.cards[g.id, default: Passport()].hours = 290 } }; store.panel = .piece(.giradischi)
            case "luci": store.go(.room); store.panel = .mood
            case "oggi": store.go(.room); store.panel = .today
            case "pioggia", "neve", "foglie", "tramonto": let w = CommandLine.arguments[k + 1]; store.go(.room); store.setMood { $0.out = Outside(rawValue: w); if w == "tramonto" { $0.sky = .tramonto } }; store.evening = w == "neve"
            case "poster": store.go(.room); let i = UUID(); store.edit { p in p.add(.quadro, id: i); if let n = p.room.furniture.firstIndex(where: { $0.id == i }) { p.room.furniture[n].face = "disco"; p.room.furniture[n].w = 0.6; p.room.furniture[n].h = 0.6 } }; store.panel = .furniture(i)
            case "mostra": store.go(.room); store.edit { p in p.bringDeck(); if let f = p.rack { p.put(.mostra, rack: f.id, at: f.racks.count - 1) } }; store.openRack()
            case "compra": store.go(.room); store.panel = .spot(.buy)
            case "budget": store.go(.room); store.panel = .spot(.budget)
            case "abbinamenti": store.go(.room); store.panel = .spot(.results)
            case "confronto": store.go(.room); store.panel = .spot(.duel)
            case "puntina": store.go(.room); store.panel = .spot(.arm)
            case "guida": store.go(.room); store.panel = .spot(.guide)
            case "affidabile": store.go(.room); store.panel = .spot(.reliable)
            case "muro": store.go(.room); store.edit { $0.room.walls = $0.room.walls.map { _ in .muro }; $0.room.knock = nil }; store.panel = .spot(.wall)
            case "pannelli": store.go(.room); if let s = Sim.solve(store.project) { store.edit { $0 = $0.treated(s) } }; store.panel = .spot(.pads)
            case "trattata": store.go(.room); if let s = Sim.solve(store.project) { store.edit { $0 = $0.treated(s) } }
            case "materiali": store.go(.room); store.edit { $0.room.knock = nil }; store.panel = .spot(.materials)
            case "tappeto": store.go(.room); if let f = store.project.room.furniture.first(where: { $0.kind == .divano }) { store.panel = .furniture(f.id) }
            case "ampli": store.edit { $0.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]) }; store.go(.room); store.panel = .amp
            case "fai_da_te": store.go(.room); store.edit { $0.addTraps(); $0.addReflections(); $0.addClouds() }; store.panel = .recipes
            case "cavo": store.go(.room); store.panel = .amp
            case "indovina": store.go(.room); store.panel = .quiz
            case "sub_angolo": store.go(.room); store.edit { p in p.room.furniture = p.room.furniture.filter { [.divano, .poltrona].contains($0.kind) }; let b = p.room.bounds; p.subs = [Sub(x: b.x0 + 0.3, y: b.y0 + 0.3)]; for i in p.room.poly.indices { p.room.panels.append(AcousticPanel(kind: .trappola, wall: i)) }; p.tidy() }
            case "cavi_veri", "cavi_vari": store.edit { p in p.pick(Amps.all.first { $0.name == "MODEL 30" } ?? Amps.all[0]); p.bringDeck(); if let k = p.room.furniture.firstIndex(where: { $0.kind == .rack }) { p.room.furniture[k].gear = [.vinili, .ampli, .cd, .giradischi] }; if CommandLine.arguments[k + 1] == "cavi_vari" { p.cords = ["phono": .argento, "cd": .blu, "cassa0": .rame, "cassa1": .rame, "sub": .bianco] }; p.tidy() }; store.go(.room); store.openRack(back: true); if CommandLine.arguments[k + 1] == "cavi_vari" { store.wire = nil }
            case "scaffale", "scaffale_fuori": store.go(.room); store.panel = .records
            case "video", "video_fatto": store.go(.room); store.panel = .clip
            case "mese": store.go(.room); store.panel = .recap
            case "tramonto": store.go(.room); store.setMood { $0.sky = .tramonto; $0.strip = 0xFFB45A }
            case "notte": store.go(.room); store.setMood { $0.sky = .sera; $0.strip = 0x7B5CFF }
            case "serata": store.edit { p in p.pick(Amps.all.first { $0.name == "EVO 300" } ?? Amps.all[0]); p.bringDeck(); p.deck = "sl1200"; p.add(.camino) }; store.go(.room); store.startEvening()
            case "sogno": store.go(.room); store.panel = .dream
            case "desideri": store.dream(true); store.edit { p in p.speaker = Catalog.all.first { $0.name == "Cornwall IV" } ?? p.speaker; p.speakerZ = 0; p.pick(Amps.all.first { $0.name == "MA252" } ?? Amps.all[0]); p.bringDeck(); p.deck = "td1601"; p.tidy() }; store.go(.room); store.panel = .dream
            case "esplora": store.go(.room); store.panel = .explore
            case "museo": store.go(.room); store.panel = .museum
            case "traguardi": store.go(.room); Notebook.shared.edit { $0.feats.formUnion(["cavi", "errore", "lezione.onda", "lezione.bassi", "officina.monta", "museo.a50", "museo.a70"]) }; store.panel = .goals
            case "budget500": store.go(.room); store.panel = .fivehundred
            case let q where q.hasPrefix("mani_"): store.go(.room); store.mano = Mano(rawValue: String(q.dropFirst(5)))
            case "sfida_stanza": store.start(Gara(seed: 11, chi: .famiglia, budget: 2500))
            case "sfida_negozio", "sfida_comprati", "sfida_esito":
                store.start(Gara(seed: 11, chi: .famiglia, budget: 2500)); func a(_ i: String) { if let q = Articolo.table[i] { _ = store.spend { $0.buy(q) } } }
                let name = CommandLine.arguments[k + 1]; if name != "sfida_negozio" { ["m.due", "x.stativi", "x.cavo15", "x.bluetooth", "x.persiano", "x.tendoni"].forEach(a); for n in ["Indiana Line Tesi 2", "Yamaha A-S201"] { if let q = Articolo.all.first(where: { $0.label.hasPrefix(n) }) { _ = store.spend { $0.buy(q) } } } }
                if name == "sfida_esito" { store.weigh(); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.struck = false; store.weigh() } } else if name == "sfida_negozio" { DispatchQueue.main.asyncAfter(deadline: .now() + 6) { store.market = true } }
            case let q where q.hasPrefix("museo_"): if let d = Decade(rawValue: String(q.dropFirst(6))) { store.visit(d) }
            case let q where q.hasPrefix("difetto_"): if let c = Caso(rawValue: String(q.dropFirst(8))) { store.play(c) }
            case "banco_monta", "banco_mezzo", "banco_acceso": store.go(.room); store.bench = .monta
            case "banco_smonta": store.go(.room); store.bench = .smonta
            case "banco_restauro": store.go(.room); store.bench = .restauro
            case "ospite", "ospitelista": // una cassa che arriva dentro il file della stanza, come dal file di un altro
                var p = store.project; if let m = Catalog.built.first(where: { $0.name == "La Scala AL5" }), let x = Bundle.main.url(forResource: Cotta.slug(m), withExtension: "cassa").flatMap({ try? Data(contentsOf: $0) }), let y = Bundle.main.url(forResource: "c_" + Cotta.slug(m), withExtension: "webp").flatMap({ try? Data(contentsOf: $0) }) {
                    let z = Bundle.main.url(forResource: Cotta.slug(m), withExtension: "webp").flatMap { try? Data(contentsOf: $0) }; p.speaker = m; p.speaker.brand = "Prova"; p.speaker.name = "Ospite"; p.speakerFinish = .bianco; p.speakerZ = 0; let u = URL.temporaryDirectory.appending(path: "ospite.sala")
                    if let j = try? JSONEncoder().encode(p), let o = try? JSONSerialization.jsonObject(with: j), let d = try? JSONSerialization.data(withJSONObject: ["name": "Stanza ricevuta", "project": o, "pieces": [Cotta.slug(p.speaker): ["mesh": x.base64EncodedString(), "skin": y.base64EncodedString(), "photo": (z ?? Data()).base64EncodedString()]]]) { try? d.write(to: u); store.receive(u) }
                }
                let what = CommandLine.arguments[k + 1]; DispatchQueue.main.asyncAfter(deadline: .now() + 5) { store.edit { $0.ask = nil }; if what == "ospitelista" { store.panel = .pickSpeaker } else { store.selected = .speaker(0) } }
            case "scopri", "scoprigiu": if nuova { store.scopri = true } else { store.go(.room); store.panel = .discover }
            case "cambia": store.panel = .pickSpeaker
            case let g where g.hasPrefix("gioco_"): store.game = Gioco(rawValue: String(g.dropFirst(6)))
            case let g where g.hasPrefix("fai_"): let q = g.split(separator: "_").map(String.init); if q.count > 2, let c = Cosa.list(q[1]).first(where: { $0.id == q[2] }) { store.start(c, at: q[1]) }
            case "lezione_onda", "lezione_bassi", "lezione_cassa", "lezione_valvola", "lezione_puntina": store.go(.room); if let l = Lesson(rawValue: String(CommandLine.arguments[k + 1].dropFirst(8))) { store.panel = .lesson(l) }
            case let q where q.hasPrefix("visita_"): if let r = Ready(rawValue: String(CommandLine.arguments[k + 1].dropFirst(7))) { store.visit(r) }
            case "rack": store.edit { p in p.add(.rack); if let m = Amps.all.first(where: { $0.name == "C 3050" }) { p.pick(m) } }; store.go(.room)
            case "card": store.selected = .speaker(0)
            case "divano": store.sit(true)
            case "cardr": store.selected = .speaker(1)
            case "sub": store.selected = .sub(0)
            case "kef", "jbl", "klipsch", "genelec": let n = ["kef": "R3 Meta", "jbl": "L100 Classic", "klipsch": "RP-600M", "genelec": "8030C"][CommandLine.arguments[k + 1]]; store.edit { $0.speaker = Catalog.all.first { $0.name == n } ?? $0.speaker; $0.speakerFinish = n == "RP-600M" ? .legno : n == "R3 Meta" ? .bianco : .nero; $0.tidy() }; store.selected = .speaker(0)
            case "catalog": store.panel = .pickSpeaker
            case "torri": store.edit { $0.speaker = Catalog.all.first { $0.name == "RP-8000F" } ?? $0.speaker; $0.speakerZ = 0; $0.speakerFinish = .legno; $0.tidy() }; store.selected = .speaker(0)
            case "gestisci": store.panel = .manage
            case "impostazioni": store.panel = .settings
            case "storia", "misurata": DispatchQueue.main.asyncAfter(deadline: .now() + 4) { store.rehearse(); store.panel = CommandLine.arguments[k + 1] == "storia" ? .story : .measure }
            case "subito": store.edit { $0 = .fresh }; store.quick()
            case "pdf": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { store.rehearse(); if let u = Report.make(store), let q = CGPDFDocument(u as CFURL)?.page(at: 1) { let r = q.getBoxRect(.mediaBox); paper = UIGraphicsImageRenderer(size: r.size).image { x in UIColor.white.setFill(); x.fill(r); x.cgContext.translateBy(x: 0, y: r.height); x.cgContext.scaleBy(x: 1, y: -1); x.cgContext.drawPDFPage(q) } } }
            case "altro": store.go(.better); store.panel = .more
            case "altro_cassa": store.selected = .speaker(0); store.panel = .more
            case "altro_build": store.openShop(.casse); store.panel = .more
            case "ampli_zoom": store.edit { p in if let m = Amps.all.first(where: { $0.name == "PM6007" }) { p.pick(m) } }; DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.selected = .amp }
            case "sub_zoom": store.selected = .sub(0)
            case "scatti": break
            case "vetrina": store.example(); store.go(.room)
            case "misure": store.go(.room); store.panel = .room
            case "sposta": store.go(.room); store.arranging = true; store.top = true; DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.selected = store.project.room.furniture.first { $0.kind == .divano }.map { .furniture($0.id) } }
            case "fatto": found { store.finish($0) }
            case "porte": store.go(.room); store.panel = .doors
            case "mobili": store.go(.room); store.panel = .things
            case "impianto": store.go(.room); store.panel = .gear
            case "posti": store.go(.room)
            case "todo": store.edit { $0.done = ["stanza", "casse", "sub"] }; store.panel = .todo
            case "ia": store.photo = true
            case "pannelli", "padedit": store.edit { p in p.resize(5, 4.6, 2.8); p.room.furniture.removeAll { $0.kind == .tv || $0.kind == .mobileTV }; p.room.openings = []; p.room.clouds = [Cloud(x: 2.5, y: 2.2)]
                p.room.panels = [AcousticPanel(kind: .trappola, wall: 0), AcousticPanel(kind: .doghe, wall: 0, s: 1.6, z: 1.24, w: 1.2), AcousticPanel(kind: .diffusore, wall: 0, s: 2.9, z: 1.4, w: 1.2), AcousticPanel(kind: .accordato, wall: 0, s: 4, z: 1.3), AcousticPanel(kind: .tubo, wall: 1), AcousticPanel(kind: .sottile, wall: 1, s: 1.4, z: 1.4), AcousticPanel(kind: .spesso, wall: 1, s: 2.3, z: 1.4, gap: 0.1), AcousticPanel(kind: .profondo, wall: 1, s: 3.4, z: 1.4, w: 0.9), AcousticPanel(kind: .spesso, wall: 3, s: 2, z: 1.4), AcousticPanel(kind: .diffusore, wall: 3, s: 3.2, z: 1.4)]; p.tidy() }
                store.go(.room); if CommandLine.arguments[k + 1] == "padedit" { store.panel = store.project.room.panels.first { $0.kind == .spesso }.map { .pad($0.id) } }
            case "anecoica", "anecoicasera": store.openShop(.casse); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.panel = .step(.camera); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.lab?.side = 30 } }
            case "tipi": store.openShop(.sub); store.panel = .step(.tipi)
            case "aria", "labirinto": let maze = CommandLine.arguments[k + 1] == "labirinto"; store.edit { $0.phaseSub = 1; $0.box.kind = maze ? .labirinto : .reflex; $0.box = Build.auto($0.box, $0.woofer) }; store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.air = true }
            case "build": store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.open = true }
            case "suono3d": store.go(.better); store.panel = .sound
            case "c_torre", "c_scaffale", "c_monitor", "c_sub": store.openShop(.casse); store.design(Style(rawValue: String(CommandLine.arguments[k + 1].dropFirst(2))) ?? .torre, CommandLine.arguments[k + 1] == "c_torre" ? 2 : 1)
            case "proposte": store.openShop(.casse); store.design(.torre, 1); DispatchQueue.main.asyncAfter(deadline: .now() + 8) { store.panel = .step(.proposte) }
            case "surround": store.edit { $0.apply(.s51) }; store.selected = store.project.extras.first { $0.ch != .c }.map { .extra($0.id) }
            case "centrale": store.edit { $0.apply(.s51) }; store.selected = store.project.extras.first { $0.ch == .c }.map { .extra($0.id) }
            case "dritte", "angolo": store.edit { $0.aim = CommandLine.arguments[k + 1] == "dritte" ? .dritte : .angolo; $0.aimAngle = 25 }; store.selected = .speaker(0)
            case "siediti": store.go(.better); store.showSeat()
            case "porta": store.edit { p in p.room.openings = [Opening(wall: 0, s: 0.75, w: 0.85, h: 2.1), Opening(kind: .finestra, wall: 0, s: 3.3, w: 1.2, h: 1.35, z: 0.9), Opening(kind: .finestra, wall: 1, s: 1.6, w: 1.6, h: 2.2, z: 0)] ; p.tidy() }; store.go(.room)
            case "posto": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 9) { store.bestPlace() }
            case "trappole": store.edit { $0.addTraps(); $0.addReflections() }; store.go(.room)
            case "dietro": store.edit { p in p.room.poly = RoomShape.rettangolo.points(4, 3); p.room.walls = p.room.poly.map { _ in .muro }; p.room.openings = []; p.subs = []; if let m = Catalog.speakers.first(where: { $0.name == "RP-6000F" }) { p.speaker = m; p.speakerFinish = .legno; p.speakerZ = 0 }; p.tidy(); if let k = p.room.furniture.firstIndex(where: { $0.kind == .divano }) { p.room.furniture[k].x = 2; p.room.furniture[k].y = 1.9 }; p.ear = Pt(x: 2, y: 1.75); p.speakers = [Pt(x: 0.6, y: 2.65), Pt(x: 3.4, y: 2.65)] }; store.go(.better)
            case "main": store.openShop(.casse)
            case "shelf": store.edit { p in let id = UUID(); p.room.furniture.removeAll { $0.kind == .mobileTV }; p.add(.libreria, id: id); p.adapt(id, to: .sub(0)); p.add(.tv); p.add(.pianta); p.add(.comodino); p.room.openings = [Opening(wall: 1, s: 0.7), Opening(kind: .finestra, wall: 0, s: 2.9, w: 1.2, h: 1.2, z: 0.9)]; p.room.wallColor = 0xDCE5DF; p.tidy() }
            case "long", "longfix":
                store.edit { p in p.room.poly = [Pt(x: 0, y: 0), Pt(x: 4.36, y: 0), Pt(x: 4.36, y: 2.2), Pt(x: 5, y: 2.2), Pt(x: 5, y: 4.1), Pt(x: 4.3, y: 4.1), Pt(x: 4.3, y: 7.15), Pt(x: 0, y: 7.15)]; p.room.walls = p.room.poly.map { _ in .muro }; p.room.ceiling.high = 2.7; p.subs = []; p.tidy() }
                if CommandLine.arguments[k + 1] == "longfix" { store.panel = .room }
            case "size": store.selected = store.project.room.furniture.first.map { .furniture($0.id) }; if let f = store.project.room.furniture.first { store.panel = .furniture(f.id) }
            case "choose": store.openShop(.sub)
            case "car", "carpick": store.edit { var c = Car(); if let s = CarSpec.byID[L("Volkswagen Golf VII")] { c.pick(s) }; $0.car = c; $0.box = Build.sized(Box(), litres: 30) }; if CommandLine.arguments[k + 1] == "carpick" { store.panel = .room }
            case "cardoors": store.edit { $0.car = Car(kind: .suv); $0.box = Build.sized(Box(), litres: 30) }; store.panel = .improve
            case "reflex": store.edit { p in _ = Template.all[1].apply(&p, Drivers.all) }; store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.open = true }
            case "film": store.edit { $0.phantom = true; $0.apply(.s51) }; store.panel = .format
            case "welcome": welcome = true
            case "cut": store.openShop(.sub)
            case "photo": store.photo = true
            case "steps": store.openShop(.sub); store.edit { $0.stepSub = 4 }; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.step = 4 }
            case "xo": store.openShop(.casse); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.board = true }
            case "onda", "nota", "alti", "rimbalzi": store.sightMode = SightMode(rawValue: CommandLine.arguments[k + 1]) ?? .colpo; if store.sightMode == .colpo { store.sightMode = .colpo }; store.see(true)
            case "improve": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { store.compare() }
            case "select": store.selected = .sub(0)
            case "better": store.go(.better)
            case "x_correggi": store.expert = true; store.go(.better); store.panel = .improve
            case "coperta": store.edit { p in let id = UUID(); p.add(.armadio, id: id); if let k = p.room.furniture.firstIndex(where: { $0.id == id }) { let s = p.speakers[0]; p.room.furniture[k].w = 0.7; p.room.furniture[k].d = 0.4; p.room.furniture[k].x = (s.x + p.ear.x) / 2; p.room.furniture[k].y = (s.y + p.ear.y) / 2 } }; store.go(.better)
            case "stanza", "home": store.edit { p in if let m = Amps.all.first(where: { $0.name == "PM6007" }) { p.pick(m) }; if let m = Catalog.speakers.first(where: { $0.name == "Minima Amator II" }) { p.speaker = m; p.speakerFinish = .legno }; p.tidy() }; store.go(CommandLine.arguments[k + 1] == "home" ? .better : .room)
            case "sala", "salasera", "salagiu", "salacassa", "salamigliora", "miglisera", "salasub", "salaampli": let what = CommandLine.arguments[k + 1]; store.edit { p in if let m = Amps.all.first(where: { $0.name == "MODEL 40n" }) { p.pick(m) }; if let m = Catalog.speakers.first(where: { $0.name == "LS50 Meta" }) { p.speaker = m; p.speakerFinish = .bianco }; p.bringDeck(); p.tidy() }; if what == "salacassa" { store.selected = .speaker(0) } else if what == "salasub" { store.selected = .sub(0) } else if what == "salaampli" { store.selected = .amp } else if what == "salamigliora" || what == "miglisera" { store.go(.better) }
            case "pick": store.panel = .pickSpeaker
            case "pickamp": store.panel = .pickAmp
            case "giro": store.edit { $0 = .fresh; $0.ask = nil; $0.invite() }
            case "ask0", "ask1", "ask2", "ask3", "ask4", "ask5", "ask6": store.edit { $0 = .fresh }; store.ask(Int(CommandLine.arguments[k + 1].dropFirst(3)))
            case "trust": store.go(.better); store.panel = .trust
            case "x_better": store.expert = true; store.go(.better)
            case "plan": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { store.compare() }; DispatchQueue.main.asyncAfter(deadline: .now() + 11) { if let f = store.fixes?.min(by: { $0.flat < $1.flat }) { store.use(f) } }
            case "tools": store.go(.better); store.panel = .improve
            case "mossa": store.go(.better); func prova(_ n: Int) { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { if let q = store.best { store.use(q) } else if n < 40 { prova(n + 1) } } }; prova(0)
            case "g_ampli": store.edit { p in if let m = Amps.all.first(where: { $0.name == "PM6007" }) { p.pick(m) } }; store.panel = .amp
            case "g_casse": store.panel = .speakers
            case "g_sub": store.panel = .sub
            case "g_film": store.panel = .format
            case "g_rimedi": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 9) { store.panel = .score }
            case "g_terra": store.edit { p in p.room.furniture.removeAll { $0.kind == .mobileTV }; if let m = Amps.all.first(where: { $0.name == "PM6007" }) { p.pick(m) } }; store.go(.room)
            case "g_nonposso": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 9) { if let q = store.best { store.cannot(q) } }
            case "fixes": store.go(.better); DispatchQueue.main.asyncAfter(deadline: .now() + 5) { store.compare() }; DispatchQueue.main.asyncAfter(deadline: .now() + 10) { store.panel = .score }
            case "measure": store.go(.better); store.panel = .measure
            case "listen": store.go(.better); store.panel = .listen
            case "templates": store.openShop(.sub); store.panel = .templates
            case "p_cono", "p_cassa", "p_tagli", "p_suono": store.openShop(.sub); store.panel = .step(["p_cono": .cono, "p_cassa": .cassa, "p_tagli": .tagli, "p_suono": .suono][CommandLine.arguments[k + 1]] ?? .cono)
            case "p_incrocio": store.openShop(.casse); store.board = true; store.panel = .step(.incrocio)
            case "b1", "b2", "b3", "b4", "b5": store.edit { $0.phaseSub = Int(CommandLine.arguments[k + 1].dropFirst()) ?? 0; $0.stepSub = 4 }; store.openShop(.sub)
            case "ampli": store.edit { p in if let m = Amps.all.first(where: { $0.name == "PM6007" }) { p.pick(m) } }; store.panel = .amp
            case let q where q.hasPrefix("studio_"): if let s = Famous(rawValue: String(q.dropFirst(7))) { store.edit { $0 = s.project } }; store.go(.better)
            case "attic": store.edit { $0.room.poly = RoomShape.elle.points(5, 4); $0.room.walls = [.mattone, .vetro, .muro, .legno, .tenda, .muro]; $0.room.ceiling.kind = .slope; $0.speakerFinish = .legno; $0.room.furniture.append(Furniture(kind: .divano, x: 1.2, y: 3)); $0.room.furniture.append(Furniture(kind: .libreria, x: 4.5, y: 0.2)); $0.tidy() }
            case "nuovi", "nuovisera": store.edit { p in p.resize(5.2, 5, 2.7); p.subs = []; p.room.furniture.removeAll { $0.kind == .tappeto || $0.kind == .tv || $0.kind == .mobileTV }; func put(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int, _ f: (inout Furniture) -> Void = { _ in }) { var q = Furniture(kind: k, x: x, y: y, turns: t); f(&q); p.room.furniture.append(q) }
                put(.camino, 2.6, 0.24, 0); put(.specchio, 2.6, 0.02, 0) { $0.z = 1.4; $0.round = true; $0.w = 0.8; $0.h = 0.8 }; put(.termosifone, 5.14, 3.4, 1); put(.mensola, 1.1, 0.13, 0) { $0.z = 1.5 }; put(.piantana, 0.35, 0.4, 0); put(.applique, 4.3, 0.07, 0); put(.tappeto, 2.6, 2.2, 0) { $0.round = true; $0.w = 2.2; $0.d = 2.2 }; put(.tavolo, 0.9, 2.5, 0) { $0.round = true; $0.w = 0.9; $0.d = 0.9 }
                p.speakers = [Pt(x: 1.4, y: 0.6), Pt(x: 3.8, y: 0.6)]; p.ear = Pt(x: 2.6, y: 3.9); if let k = p.room.furniture.firstIndex(where: { $0.kind == .divano }) { p.room.furniture[k].x = 2.6; p.room.furniture[k].y = 4.05 }; p.room.openings = [Opening(kind: .finestra, wall: 1, s: 1.7, w: 1.2, h: 1.3, z: 0.9, curtain: .leggera, drawn: true, cloth: 0x7C93B8)]; p.tidy() }; store.go(.room)
            case "strumenti": store.edit { p in p.resize(6.5, 6, 2.7); p.room.furniture.removeAll(); func put(_ k: FurnitureKind, _ x: Double, _ y: Double, _ t: Int) { p.room.furniture.append(Furniture(kind: k, x: x, y: y, turns: t)) }
                put(.batteria, 1.3, 1.2, 0); put(.elettronica, 3.2, 0.8, 0); put(.pianoforte, 5.2, 0.35, 0); put(.coda, 1.2, 3.6, 0); put(.tastiera, 3.4, 2.4, 0); put(.chitarra, 4.6, 2.4, 0); put(.combo, 5.4, 2.4, 0); p.subs = []; p.tidy() }; store.go(.room)
            case "soundbar": store.edit { p in if let m = Catalog.speakers.first(where: { $0.form == "b" }) { p.fit(m); p.speakerFinish = .nero } }; store.go(.better)
            case "tocca": DispatchQueue.main.asyncAfter(deadline: .now() + 14) { withAnimation { store.selected = .speaker(1) } }; DispatchQueue.main.asyncAfter(deadline: .now() + 34) { withAnimation { store.selected = nil } }
            case "misura": if let f = Bundle.main.url(forResource: "misura", withExtension: "sala") ?? CommandLine.arguments.last.map({ URL(fileURLWithPath: $0) }) { store.receive(f) }; store.go(.room)
            case "voto": DispatchQueue.main.asyncAfter(deadline: .now() + 8) { store.panel = .score }
            case "cartolina": DispatchQueue.main.asyncAfter(deadline: .now() + 14) { try? Postcard.draw(store)?.pngData()?.write(to: URL.documentsDirectory.appending(path: "cartolina.png")) }
            case "travi": store.edit { p in p.room.ceiling = Ceiling(kind: .slope, high: 3.3, low: 2.45, alongX: false, beams: 5); p.room.top = .legno; p.tidy() }; store.go(.room); DispatchQueue.main.asyncAfter(deadline: .now() + 3) { store.sit(true) }
            case "valvole": store.edit { p in if let m = Amps.all.first(where: { $0.name == "EVO 300" }) { p.pick(m) }; if let m = Catalog.speakers.first(where: { $0.name == "Concertino G4" }) { p.speaker = m; p.speakerFinish = Dress.natural(m) }; p.tidy() }; store.go(.room)
            case let q where q.hasPrefix("m_"): // un modello qualsiasi in primo piano
                let n = q.dropFirst(2).replacingOccurrences(of: "_", with: " "); store.edit { p in if let m = Catalog.speakers.first(where: { $0.name == n }) { p.speaker = m; p.speakerFinish = Dress.natural(m); p.speakerZ = m.form == "f" ? 0 : 0.66; p.tidy() } }; store.selected = .speaker(0)
            default: break
            }
        }
    }
}

/// La sagoma della stanza, con le sue misure vere: pavimento e due muri. Serve finché il 3D non è pronto.
struct Sketch: View {
    let room: Room
    var body: some View {
        Canvas { x, s in
            let b = room.bounds, w = max(1, b.x1 - b.x0), d = max(1, b.y1 - b.y0), h = room.ceiling.high, k = min(Double(s.width) / ((w + d) * 0.88), Double(s.height) / ((w + d) * 0.44 + h)), cx = Double(s.width) / 2, cy = Double(s.height) / 2
            func at(_ a: Double, _ c: Double, _ z: Double) -> CGPoint { CGPoint(x: cx + ((a - w / 2) - (c - d / 2)) * 0.87 * k, y: cy + ((a - w / 2) + (c - d / 2)) * 0.43 * k + (h / 2 - z) * k) }
            func face(_ p: [CGPoint], _ c: Color) { var q = Path(); q.addLines(p); q.closeSubpath(); x.fill(q, with: .color(c)); x.stroke(q, with: .color(Theme.line), lineWidth: 1) }
            face([at(0, 0, 0), at(w, 0, 0), at(w, 0, h), at(0, 0, h)], Theme.cell.opacity(0.7)); face([at(0, 0, 0), at(0, d, 0), at(0, d, h), at(0, 0, h)], Theme.quiet.opacity(0.6)); face([at(0, 0, 0), at(w, 0, 0), at(w, d, 0), at(0, d, 0)], Theme.pill)
        }.accessibilityHidden(true)
    }
}
struct RoomStage: UIViewRepresentable {
    var inset: Double, side: Double
    /// Dentro la stanza, in piedi in fondo.
    var vista = false
    var ready: () -> Void = {}
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    final class Memo { var heat: Double?; var ready = false }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> RoomView {
        let v = Mark.time("vista") { RoomView() }, s = store; v.topInset = type.isAccessibilitySize ? 132 : 100; v.onReady = ready
        v.onGrab = { s.beginDrag($0) }; v.onDrag = { s.dragging($0, to: $1) }; v.onDrop = { s.endDrag() }; v.onLeaveTop = { s.top = false }; v.current = { s.project }
        s.portrait = { [weak v] in v?.portrait() }; s.stage = { [weak v] in v }
        v.onHold = { i in s.panel = nil; s.arranging = true; s.selected = i }
        v.onMedia = { m in guard s.gara == nil, s.film.show == nil, s.sight == nil, s.project.ask == nil, !s.seat, !s.evening else { return }; s.selected = nil; s.media = m; s.back = nil; s.panel = .records }
        v.onTapHit = { [weak v] h in
            // Mentre guardi il suono o il film un tocco per sbaglio non deve chiudere tutto.
            if s.film.show != nil || s.sight != nil { if case .item(let i) = h { s.selected = i }; return }
            if let id = s.hang, s.panel == .doors { if case .wall(let k) = h { s.edit { p in if let n = p.room.openings.firstIndex(where: { $0.id == id }) { p.room.openings[n].wall = k; p.tidy() } } }; return }
            if s.nuova, s.sala, !s.scopri, !s.arranging, s.panel == nil, !s.seat, s.gara == nil,
               s.tab == .better, s.project.ask == nil, s.project.car == nil, !s.visiting, !s.evening,
               case .item(let item) = h {
                switch item {
                case .speaker: s.panel = s.project.pieces.contains(where: { $0.kind == .casse }) ? .piece(.casse) : .pickSpeaker; return
                case .sub: s.panel = .sub; return
                case .amp: s.panel = .amp; return
                case .ear: s.sit(true); return
                case .furniture(let id):
                    if let f = s.project.room.furniture.first(where: { $0.id == id }) {
                        if f.kind == .divano || f.kind == .poltrona { s.sit(true); return }
                        if !f.racks.isEmpty { s.openRack(id); return }
                    }
                default: break
                }
            }
            switch h { case .item(let i):
                switch i { case .amp where s.arranging: break
                case .speaker, .sub, .extra: s.selected = i; if s.panel != nil, !s.arranging { switch i { case .amp: s.panel = .amp; case .sub: s.panel = .sub; case .extra: s.panel = .format; default: s.panel = .speakers } }
                case .furniture(let id) where !s.arranging:
                    guard s.gara == nil, s.project.ask == nil, s.project.car == nil, !s.seat, let f = s.project.room.furniture.first(where: { $0.id == id }) else { return }
                    s.selected = nil; if f.id == s.project.ampHost, s.tab != .room { s.selected = .amp } else if f.kind == .tv { s.panel = .format } else if s.tab == .room || s.nuova && s.sala { s.furnitureOpen = id; s.panel = .furniture(id) }
                case .ear, .furniture: if s.arranging { s.selected = i } }
            case .wall(let k): s.selected = nil; if s.arranging, s.gara == nil { s.panel = .wall(k) }
            case .floor, .nothing: s.selected = nil } }
        v.setInset(inset, side: side, animated: false); return v
    }
    func updateUIView(_ v: RoomView, context c: Context) {
        _ = Rete.shared.fresh; _ = store.hour; let m = c.coordinator; v.setInset(inset, side: side, animated: m.ready); v.disc = Notebook.shared.vinyl
        v.show(store.project, selected: store.selected, top: store.top, night: scheme == .dark, animated: m.ready); v.seat(store.project, store.seat, animated: m.ready); v.stand(store.project, vista && !store.seat, animated: m.ready); m.ready = true
        v.film(store.film.show, store.project); v.evening(store.evening && !store.project.speakers.isEmpty, store.project)
        v.arranging = store.arranging
        switch store.selected { case .speaker, .sub, .extra: v.movable = store.arranging ? store.selected : nil; v.focus(store.seat || store.top || store.arranging ? nil : store.selected, store.project, animated: true); default: v.movable = store.arranging ? store.selected : nil; v.focus(nil, store.project, animated: true) }
        let calm = store.tab == .better && store.project.ask == nil && store.panel == nil && store.sight == nil && store.film.show == nil && !store.seat && !vista && !store.arranging && v.closeUp == nil; Mark.time("nota") { let tinted = calm && store.touched; v.tint(tinted ? store.picked : nil, tinted ? store.pickedStamp : "") }
        v.sound(store.sight, store.project)
        v.probe(store.project.ask == 5 && store.panel == nil ? store.asked : nil, store.project.room)
        v.hint(store.panel == nil && !store.arranging && !store.seat && !vista ? store.trail : nil)
        if m.heat != store.heat?.bestFlat { m.heat = store.heat?.bestFlat; v.heat(store.heat, store.solution) }
    }
}
struct BoardStage: UIViewRepresentable {
    var passive: Passive, inset: Double, side: Double
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    func makeUIView(context: Context) -> BoardView { let v = BoardView(), s = store; v.topInset = context.environment.dynamicTypeSize.isAccessibilitySize ? 132 : 100; v.setInset(inset, side: side, animated: false); v.onPart = { s.part = $0 }; return v }
    func updateUIView(_ v: BoardView, context: Context) { v.night(scheme == .dark); v.show(passive, selected: store.part); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
}

/// Le schermate intere che si aprono sopra la stanza.
struct Doors: ViewModifier {
    @Environment(Store.self) private var store
    func body(content: Content) -> some View {
        content
        .fullScreenCover(isPresented: Binding(get: { store.photo }, set: { store.photo = $0; if !$0 { store.photoNew = false } })) { PhotoRoomView().environment(store) }
        .fullScreenCover(isPresented: Binding(get: { store.scan }, set: { store.scan = $0 })) { ScanView().environment(store) }
        .fullScreenCover(isPresented: Binding(get: { store.floor }, set: { store.floor = $0 })) { FloorView().environment(store) }
        .fullScreenCover(isPresented: Binding(get: { store.rackAR }, set: { store.rackAR = $0 })) { RackAR().environment(store) }
        .fullScreenCover(item: Binding(get: { store.bench }, set: { store.bench = $0 })) { if $0 == .monta { AmpRoom() } else { TubeRoom(kind: $0) } }
        .fullScreenCover(isPresented: Binding(get: { store.market }, set: { store.market = $0 })) { Market().environment(store) }
        .fullScreenCover(item: Binding(get: { store.mano }, set: { store.mano = $0 })) { HandRoom(mano: $0) }
        .fullScreenCover(item: Binding(get: { store.game }, set: { store.game = $0 })) { g in GameRoom(game: g) { store.after(g) } }
    }
}
