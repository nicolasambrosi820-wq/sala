import SwiftUI

@main struct SalaApp: App {
    @State private var store = Store.shared
    var body: some Scene { WindowGroup { HomeView().environment(store).preferredColorScheme(.light).tint(.blue).environment(\.locale, Locale(identifier: "it_IT")) } }
}

enum Panel: Hashable { case room, speakers, sub, improve, wall(Int) }

struct HomeView: View {
    @Environment(Store.self) private var store
    @Environment(\.horizontalSizeClass) private var width
    @State private var panel: Panel?
    private var compact: Bool { width == .compact }

    var body: some View {
        GeometryReader { g in
            let sheet: Double = Double(g.size.height) * 0.52 + 20
            ZStack {
                RoomStage(panel: $panel, inset: compact && panel != nil ? sheet : showsCard ? 190 : 100, side: Double(g.safeAreaInsets.trailing)).ignoresSafeArea()
                VStack(spacing: 0) {
                    bar; Spacer(minLength: 0)
                    if !(compact && panel != nil) { controls.transition(.move(edge: .bottom).combined(with: .opacity)) }
                }
            }
                .animation(.smooth(duration: 0.35), value: panel == nil)
        }
        .ignoresSafeArea(.keyboard)
        .inspector(isPresented: Binding(get: { panel != nil }, set: { if !$0 { close() } })) {
            PanelView(panel: panel ?? .room, close: close)
                .inspectorColumnWidth(min: 340, ideal: 380, max: 440)
                .presentationDetents([.medium, .large]).presentationBackgroundInteraction(.enabled(upThrough: .medium)).presentationDragIndicator(.visible).presentationContentInteraction(.scrolls)
        }
        .fullScreenCover(item: Binding(get: { store.shop }, set: { store.shop = $0 })) { s in WorkshopView(shop: s).environment(store) }
        .sensoryFeedback(.selection, trigger: store.selected)
        .sensoryFeedback(.impact(weight: .light), trigger: panel)
        .onAppear(perform: shot)
    }
    /// Con il pannello aperto la curva è già lì: non si ripete.
    private var showsCard: Bool { panel == nil || (store.selected != nil && store.selected != .ear) }
    private func close() { panel = nil; store.clearHeat() }

    private var bar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                if !store.undoStack.isEmpty { Button("Annulla", systemImage: "arrow.uturn.backward") { withAnimation { store.undo() } }.transition(.scale.combined(with: .opacity)).sensoryFeedback(.impact(weight: .light), trigger: store.undoStack.count) }
                Spacer()
                Button(store.top ? "Vista 3D" : "Vista dall'alto", systemImage: store.top ? "cube" : "square.dashed") { store.top.toggle() }.contentTransition(.symbolEffect(.replace))
            }
            .labelStyle(.iconOnly).font(.title3).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
        }
        .padding(.horizontal, 16).padding(.top, 4).animation(.snappy, value: store.undoStack.isEmpty)
    }
    private var controls: some View {
        GlassEffectContainer(spacing: 14) {
            VStack(spacing: 10) {
                if showsCard { Group { if let i = store.selected, i != .ear { selection(i) } else { CurveView().padding(.horizontal, 18).padding(.vertical, 13) } }
                    .glassEffect(.regular, in: .rect(cornerRadius: 26)).transition(.opacity) }
                HStack(spacing: 0) {
                    dock("Stanza", "square.split.bottomrightquarter", panel == .room) { panel = .room }
                    dock("Casse", "hifispeaker.2", panel == .speakers) { panel = .speakers }
                    dock("Sub", "hifispeaker", panel == .sub) { panel = .sub }
                    dock("Migliora", "wand.and.sparkles", panel == .improve) { panel = .improve }
                    dock("Costruisci", "hammer", false) { store.shop = .sub }
                }
                .padding(6).glassEffect(.regular.interactive(), in: .capsule)
            }
        }
        .frame(maxWidth: 460).padding(.horizontal, 14).padding(.bottom, 6).animation(.snappy(duration: 0.28), value: store.selected).animation(.snappy(duration: 0.28), value: panel)
    }
    private func dock(_ t: String, _ icon: String, _ on: Bool, _ f: @escaping () -> Void) -> some View {
        Button { store.clearHeat(); f() } label: {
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
                tool("Modifica", "slider.horizontal.3") { panel = .sub }
            } else { tool("Modifica", "slider.horizontal.3") { panel = .speakers } }
            tool("Chiudi", "xmark") { store.selected = nil }
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
    }
    private func tool(_ t: String, _ icon: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { Image(systemName: icon).font(.system(size: 18, weight: .medium)).frame(width: 44, height: 44).contentShape(.rect) }.buttonStyle(.plain).accessibilityLabel(Text(t)) }
    private func name(_ i: Item) -> String { switch i { case .speaker: store.project.speaker.full; case .sub(let n): store.project.subs.count > 1 ? "Sub \(n + 1)" : store.project.subModel?.full ?? "Il tuo sub"; case .furniture(let id): store.project.room.furniture.first { $0.id == id }?.kind.name ?? ""; case .ear: "Tu" } }
    /// Distanza dai due muri più vicini: è quello che serve per metterla giù davvero.
    private func place(_ i: Item) -> String {
        guard let p = store.project.position(i) else { return "" }; let r = store.project.room, d = r.poly.indices.map { Sim.segment(p.x, p.y, r.poly[$0], r.poly[r.next($0)]) }.sorted()
        return "Dai muri \(num(d[0], 2)) e \(num(d.count > 1 ? d[1] : d[0], 2)) m"
    }
    private func shot() {
        guard let k = CommandLine.arguments.firstIndex(of: "-shot"), CommandLine.arguments.count > k + 1 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            switch CommandLine.arguments[k + 1] {
            case "room": panel = .room
            case "speakers": panel = .speakers
            case "sub": panel = .sub; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { store.toggleHeat() }
            case "xo": store.shop = .crossover
            case "build": store.shop = .sub
            case "main": store.shop = .casse
            case "improve": panel = .improve; store.edit { $0.addTraps(); $0.addReflections() }; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { store.compare() }
            case "select": store.selected = .sub(0)
            case "attic": store.edit { $0.room.poly = RoomShape.elle.points(5, 4); $0.room.walls = [.mattone, .vetro, .muro, .legno, .tenda, .muro]; $0.room.ceiling.kind = .slope; $0.speakerFinish = .legno; $0.room.furniture.append(Furniture(kind: .divano, x: 1.2, y: 3)); $0.room.furniture.append(Furniture(kind: .libreria, x: 4.5, y: 0.2)); $0.tidy() }
            default: break
            }
        }
    }
}

struct RoomStage: UIViewRepresentable {
    @Binding var panel: Panel?
    var inset: Double, side: Double
    @Environment(Store.self) private var store
    final class Memo { var heat: Double?; var ready = false }
    func makeCoordinator() -> Memo { Memo() }
    func makeUIView(context: Context) -> RoomView {
        let v = RoomView(), s = store, p = $panel; v.topInset = 100
        v.onGrab = { s.beginDrag($0) }; v.onDrag = { s.dragging($0, to: $1) }; v.onDrop = { s.endDrag() }
        v.onTapHit = { h in switch h { case .item(let i): s.selected = s.selected == i ? nil : i; case .wall(let k): s.selected = nil; p.wrappedValue = .wall(k); case .floor, .nothing: s.selected = nil } }
        v.setInset(inset, side: side, animated: false); return v
    }
    func updateUIView(_ v: RoomView, context c: Context) {
        let m = c.coordinator; if v.setInset(inset, side: side, animated: m.ready) { v.refit(animated: m.ready) }
        v.show(store.project, selected: store.selected, top: store.top, animated: m.ready); m.ready = true
        if m.heat != store.heat?.bestFlat { m.heat = store.heat?.bestFlat; v.heat(store.heat, store.solution) }
    }
}
struct BoardStage: UIViewRepresentable {
    @Binding var part: String?
    var passive: Passive
    func makeUIView(context: Context) -> BoardView { let v = BoardView(), p = $part; v.onPart = { p.wrappedValue = $0 }; return v }
    func updateUIView(_ v: BoardView, context: Context) { v.show(passive, selected: part) }
}
