import SwiftUI

// I riferimenti seguono la posizione reale dei controlli, anche nella colonna iPad.
enum SalaTourStop: Int, CaseIterable {
    case room, controls, system, improve, discover
    var title: String {
        switch self {
        case .room: "Sala"
        case .controls: L("I comandi della stanza")
        case .system: L("Il tuo impianto")
        case .improve: L("Migliora")
        case .discover: L("Scopri")
        }
    }
    var explanation: String {
        switch self {
        case .room: L("Qui torni alla tua stanza. Trascina un dito per guardarti intorno e pizzica per avvicinarti.")
        case .controls: L("Misura con il microfono, scegli un disco in Collezione, avvia la Serata o sposta i mobili con Arreda.")
        case .system: L("Scorri verso il basso e tocca il titolo per aprire il rack e i cavi. Tocca un apparecchio per vedere la sua scheda.")
        case .improve: L("Qui trovi le modifiche consigliate per far suonare meglio la stanza.")
        case .discover: L("Visita altre sale, prova l’Officina e costruisci il tuo impianto. Per rivedere la guida, torna in Sala e apri il menu in alto.")
        }
    }
}

private struct TourAnchor: PreferenceKey {
    static var defaultValue: [SalaTourStop: Anchor<CGRect>] { [:] }
    static func reduce(value: inout [SalaTourStop: Anchor<CGRect>], nextValue: () -> [SalaTourStop: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

extension View {
    func tourTarget(_ stop: SalaTourStop) -> some View {
        anchorPreference(key: TourAnchor.self, value: .bounds) { [stop: $0] }
    }
}

struct SalaTour: ViewModifier {
    let ready: Bool
    @Binding var pending: Bool
    @State private var stop = SalaTourStop.room
    @AccessibilityFocusState private var reading: Bool

    func body(content: Content) -> some View {
        let active = ready && pending
        content
            .environment(\.salaTourStop, active ? stop : nil)
            .accessibilityHidden(active)
            .allowsHitTesting(!active)
            .overlayPreferenceValue(TourAnchor.self) { anchors in
                if active {
                    GeometryReader { geo in
                        let rect = anchors[stop].map { geo[$0] } ?? .zero
                        let window = rect.insetBy(dx: -4, dy: -4)
                        let above = rect.midY >= geo.size.height / 2
                        let space = above ? window.minY : geo.size.height - window.maxY
                        ZStack(alignment: above ? .top : .bottom) {
                            Color.black.opacity(0.52)
                                .overlay {
                                    if !rect.isEmpty {
                                        RoundedRectangle(cornerRadius: 16)
                                            .frame(width: window.width, height: window.height)
                                            .position(x: window.midX, y: window.midY)
                                            .blendMode(.destinationOut)
                                    }
                                }.compositingGroup().accessibilityHidden(true)
                            if !rect.isEmpty {
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.white, lineWidth: 2)
                                    .frame(width: window.width, height: window.height)
                                    .position(x: window.midX, y: window.midY)
                                    .accessibilityHidden(true)
                            }
                            ViewThatFits(in: .vertical) {
                                instructions
                                ScrollView { instructions }
                            }
                            .frame(maxWidth: 400)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                            .padding(12)
                            .frame(maxHeight: max(130, space), alignment: above ? .bottom : .top)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .accessibilityAction(.escape) { finish() }
                    }
                }
            }
    }

    private func finish() {
        pending = false
        stop = .room
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(stop.rawValue + 1) / \(SalaTourStop.allCases.count)").monospacedDigit()
                Spacer()
                Button(L("Salta")) { finish() }.frame(minHeight: 44)
            }.font(.subheadline)
            VStack(alignment: .leading, spacing: 6) {
                Text(stop.title).font(.title2.bold())
                Text(stop.explanation).font(.body)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($reading)
            .id(stop)
            .task(id: stop) {
                reading = false
                await Task.yield()
                if !Task.isCancelled { reading = true }
            }
            HStack {
                if let previous = SalaTourStop(rawValue: stop.rawValue - 1) {
                    Button(L("Indietro")) { stop = previous }.frame(minHeight: 44)
                }
                Spacer()
                Button {
                    if let next = SalaTourStop(rawValue: stop.rawValue + 1) { stop = next }
                    else { finish() }
                } label: {
                    Text(stop == .discover ? L("Fine") : L("Avanti"))
                        .font(.headline).padding(.horizontal, 6).frame(minHeight: 36)
                }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
            }
        }.padding(.horizontal, 18).padding(.vertical, 10)
    }
}

private struct SalaTourKey: EnvironmentKey {
    static let defaultValue: SalaTourStop? = nil
}

extension EnvironmentValues {
    var salaTourStop: SalaTourStop? {
        get { self[SalaTourKey.self] }
        set { self[SalaTourKey.self] = newValue }
    }
}
