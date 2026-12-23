import SwiftUI

@main struct SalaApp: App {
    @State private var store = Store.shared
    var body: some Scene { WindowGroup { HomeView().environment(store).preferredColorScheme(.light).tint(.blue).environment(\.locale, Locale(identifier: "it_IT")) } }
}

enum Panel: Hashable { case room, system, improve, build, wall(Int) }

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var width
    private var panel: Panel? { store.panel }
    private var compact: Bool { width == .compact }
    private var building: Bool { panel == .build }

    var body: some View {
        GeometryReader { g in
            let sheet: Double = Double(g.size.height) * 0.48 + 20, side = Double(g.safeAreaInsets.trailing), low: Double = compact && panel != nil ? sheet : showsCard ? 190 : 100, p = store.project
            ZStack {
                Color(uiColor: UIColor(hex: 0xEEF0F3)).ignoresSafeArea()
                RoomStage(inset: low, side: side).ignoresSafeArea().opacity(building ? 0 : 1).allowsHitTesting(!building)
                if building {
                    Group {
                        if store.board { BoardStage(passive: p.passive, inset: low, side: side) }
                        else { BoxStage(box: store.shopBox, woofer: store.shopWoofer, finish: store.shop == .sub ? p.subFinish : p.speakerFinish, tweeter: store.shop == .casse, open: store.open ? 1 : 0, inset: low, side: side) }
                    }
                    .ignoresSafeArea().transition(.opacity)
                }
                VStack(spacing: 0) {
                    bar; Spacer(minLength: 0)
                    if !(compact && panel != nil) { controls.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
            }
            .animation(.smooth(duration: 0.35), value: panel).animation(.smooth(duration: 0.3), value: store.board)
        }
        .ignoresSafeArea(.keyboard)
        .inspector(isPresented: Binding(get: { panel != nil }, set: { if !$0 { close() } })) {
            PanelView(panel: panel ?? .room, close: close)
                .inspectorColumnWidth(min: 340, ideal: 380, max: 440)
                .presentationDetents([.fraction(0.48), .large]).presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.48))).presentationDragIndicator(.visible).presentationContentInteraction(.scrolls)
        }
        .sensoryFeedback(.selection, trigger: store.selected).sensoryFeedback(.selection, trigger: store.part)
        .sensoryFeedback(.impact(weight: .light), trigger: panel)
        .onAppear(perform: shot)
    }
    /// Con il pannello aperto restano solo i nomi: la curva è già lì.
    private var showsCard: Bool { panel == nil || (!building && store.selected != nil && store.selected != .ear) }
    private func close() { store.panel = nil; store.open = false; store.clearHeat() }

    private var bar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                if !store.undoStack.isEmpty { Button("Annulla", systemImage: "arrow.uturn.backward") { withAnimation { store.undo() } }.transition(.scale.combined(with: .opacity)).sensoryFeedback(.impact(weight: .light), trigger: store.undoStack.count) }
                Spacer()
                if building { if !store.board { Button(store.open ? "Chiudi la cassa" : "Smonta", systemImage: store.open ? "cube.fill" : "square.3.layers.3d") { store.open.toggle() }.sensoryFeedback(.impact(weight: .medium), trigger: store.open) } }
                else { Button(store.top ? "Vista 3D" : "Vista dall'alto", systemImage: store.top ? "cube" : "square.dashed") { store.top.toggle() }.contentTransition(.symbolEffect(.replace)) }
            }
            .labelStyle(.iconOnly).font(.title3).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
        }
        .padding(.horizontal, 16).padding(.top, 4).animation(.snappy, value: store.undoStack.isEmpty)
    }
    private var controls: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 10) {
                if showsCard { Group { if let i = store.selected, i != .ear { selection(i) } else { sound } }
                    .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26)).transition(.opacity) }
                HStack(spacing: 0) {
                    dock("Stanza", "square.split.bottomrightquarter", .room)
                    dock("Impianto", "hifispeaker.2", .system)
                    dock("Officina", "hammer", .build)
                }
                .padding(6).glassEffect(.regular.interactive(), in: .capsule).frame(maxWidth: 340)
            }
        }
        .frame(maxWidth: 440).padding(.horizontal, 14).padding(.bottom, 6).animation(.snappy(duration: 0.28), value: store.selected).animation(.snappy(duration: 0.28), value: panel)
    }
    /// La curva è il tasto per migliorare i bassi.
    private var sound: some View {
        Button { store.panel = .improve } label: {
            HStack(spacing: 12) { CurveView(); Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.secondary) }.padding(.leading, 18).padding(.trailing, 14).padding(.vertical, 13).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityHint(Text("Apre i consigli per migliorare"))
    }
    private func dock(_ t: String, _ icon: String, _ p: Panel) -> some View {
        let on = panel == p
        return Button { if on { close() } else { store.clearHeat(); store.selected = nil; store.panel = p } } label: {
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
                tool("Elimina", "trash") { store.selected = nil; store.edit { $0.room.furniture.removeAll { $0.id == id } } }
            } else if case .sub(let n) = i {
                tool("Ruota", "rotate.right") { store.edit { p in p.subs[n].turns = (p.subs[n].turns + 1) % 4; p.tidy() } }
                tool("Modifica", "slider.horizontal.3") { store.panel = .system }
            } else { tool("Modifica", "slider.horizontal.3") { store.panel = .system } }
            tool("Chiudi", "xmark") { store.selected = nil }
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
    }
    private func tool(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(t)) }
    private func name(_ i: Item) -> String { switch i { case .speaker: store.project.speaker.full; case .sub(let n): store.project.subs.count > 1 ? "Sub \(n + 1)" : store.project.subModel?.full ?? "Il tuo sub"; case .furniture(let id): store.project.room.furniture.first { $0.id == id }?.kind.name ?? ""; case .extra(let c): Channel(rawValue: c)?.name ?? ""; case .ear: "Tu" } }
    /// Distanza dai due muri più vicini: è quello che serve per metterla giù davvero.
    private func place(_ i: Item) -> String {
        if case .extra(let c) = i, let e = store.project.extras.first(where: { $0.id == c }) { let t = store.project.target(e.ch); return "\(num(store.project.measured(e), 0))°, ideale \(num(t.lo, 0))-\(num(t.hi, 0))°" }
        guard let p = store.project.position(i) else { return "" }; let r = store.project.room, d = r.poly.indices.map { Sim.segment(p.x, p.y, r.poly[$0], r.poly[r.next($0)]) }.sorted()
        return "Dai muri \(num(d[0], 2)) e \(num(d.count > 1 ? d[1] : d[0], 2)) m"
    }
    private func shot() {
        guard let k = CommandLine.arguments.firstIndex(of: "-shot"), CommandLine.arguments.count > k + 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            switch CommandLine.arguments[k + 1] {
            case "room": store.panel = .room
            case "system": store.edit { $0.apply(.s714) }; store.panel = .system
            case "atmos": store.edit { $0.apply(.s724) }
            case "build": store.openShop(.sub); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { store.open = true }
            case "main": store.openShop(.casse)
            case "xo": store.openShop(.casse); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { store.board = true }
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
    final class Memo { var heat: Double?; var ready = false }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> RoomView {
        let v = RoomView(), s = store; v.topInset = 100
        v.onGrab = { s.beginDrag($0) }; v.onDrag = { s.dragging($0, to: $1) }; v.onDrop = { s.endDrag() }
        v.onTapHit = { h in switch h { case .item(let i): s.selected = s.selected == i ? nil : i; case .wall(let k): s.selected = nil; s.panel = .wall(k); case .floor, .nothing: s.selected = nil } }
        v.setInset(inset, side: side, animated: false); return v
    }
    func updateUIView(_ v: RoomView, context c: Context) {
        let m = c.coordinator; if v.setInset(inset, side: side, animated: m.ready) { v.refit(animated: m.ready) }
        v.show(store.project, selected: store.selected, top: store.top, animated: m.ready); m.ready = true
        if m.heat != store.heat?.bestFlat { m.heat = store.heat?.bestFlat; v.heat(store.heat, store.solution) }
    }
}
struct BoardStage: UIViewRepresentable {
    var passive: Passive, inset: Double, side: Double
    @Environment(Store.self) private var store
    func makeUIView(context: Context) -> BoardView { let v = BoardView(), s = store; v.topInset = 100; v.setInset(inset, side: side, animated: false); v.onPart = { s.part = $0 }; return v }
    func updateUIView(_ v: BoardView, context: Context) { v.show(passive, selected: store.part); if v.setInset(inset, side: side, animated: true) { v.frame(animated: true) } }
}
