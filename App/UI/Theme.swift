import SwiftUI

/// Colori di fondo, chiari e scuri. Seguono il telefono.
enum Theme {
    static func pair(_ light: UInt32, _ dark: UInt32) -> UIColor { UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) } }
    /// Il vestito bianco e di vetro, in tutta l'app. Quello di prima resta a disposizione solo per confrontarli nelle prove.
    static let fresh = !CommandLine.arguments.contains("-vecchio")
    /// La grafica nuova, la stessa scelta di `Store.nuova`: qui per i colori.
    static var nuova = !CommandLine.arguments.contains("-prima") && (UserDefaults.standard.object(forKey: "grafica") as? Bool ?? true)
    /// Il colore delle cose che si toccano o si trascinano.
    static var touch: Color { fresh ? blue : ink }
    static func look(_ a: UInt32, _ b: UInt32, _ c: UInt32, _ d: UInt32) -> UIColor { fresh ? pair(c, d) : pair(a, b) }
    /// Quello che si tocca: nero nella grafica nuova, blu in quella di prima.
    static var blue: Color { nuova ? ink : azure }
    /// Il blu delle curve e dei disegni.
    static let azure = Color(uiColor: pair(0x0A62DE, 0x5AA2FF))
    /// Il segno sulle cose in 3D, dove il nero non si vedrebbe.
    static var mark: Color { nuova ? Color(uiColor: pair(0xFF6B35, 0xFF8A5E)) : azure }
    /// Le misure di tutta l'app, solo qui. Uno spazio tra le cose e uno dal bordo.
    static let gap = 12.0, rim = 20.0, round = 28.0
    /// Gli angoli sono tre: piccolo per i riquadri dentro una scheda, medio per figure e riquadri che si toccano, `round` per schede e pulsanti.
    static let small: CGFloat = 10, mid: CGFloat = 18
    /// Quanto è alto un pulsante pieno, ovunque.
    static let tall: CGFloat = 50
    // Le scritte sono quattro: title3 per i titoli, body per quello che si tocca, subheadline per spiegare, footnote per le note. In più title, per i nomi e i numeri grandi.
    static let back = Color(uiColor: look(0xF4F2EE, 0x141413, 0xF7F8FA, 0x0E0F11))
    static let ink = Color(uiColor: look(0x151515, 0xF3F0EA, 0x111214, 0xF4F5F7))
    static let onInk = Color(uiColor: pair(0xFFFFFF, 0x151515))
    static let soft = Color(uiColor: look(0x6B6862, 0xA29E96, 0x5F646C, 0xA0A5AE))
    static let ember = Color(uiColor: pair(0xB23F11, 0xF07A45))
    static let good = Color(uiColor: pair(0x2C7A4B, 0x6FC48F))
    /// Manca poco, e da sistemare: gli stessi due colori ovunque si giudica.
    static let near = Color(uiColor: pair(0x8A5C06, 0xE5B454)), bad = Color(uiColor: pair(0xB83A1A, 0xF0805A))
    static let quiet = Color(uiColor: look(0xE1DCD2, 0x33312E, 0xE9ECF0, 0x2A2C30))
    /// Bordo dei pulsanti secondari: si vede che si toccano.
    static let edge = Color(uiColor: look(0xBDB6A8, 0x57534D, 0xD3D8DF, 0x44484F))
    static let form = Color(uiColor: look(0xEEEAE2, 0x171615, 0xF2F4F7, 0x141518))
    static let cell = Color(uiColor: look(0xFFFFFF, 0x232220, 0xFFFFFF, 0x1E2023))
    static let pill = Color(uiColor: look(0xEFECE6, 0x383633, 0xEDF0F4, 0x33363B))
    static let line = Color(uiColor: look(0xCFC8BC, 0x3F3C37, 0xDDE1E7, 0x34373C))
    static func stage(_ night: Bool) -> UIColor { UIColor(hex: fresh ? (night ? 0x0E0F11 : 0xF7F8FA) : (night ? 0x141413 : 0xF4F2EE)) }
}
extension View {
    /// Fondo dei pulsanti: pieno quello principale, chiaro col bordo gli altri. Uno solo per tutta l'app.
    func key(_ main: Bool) -> some View { background { RoundedRectangle(cornerRadius: Theme.fresh ? Theme.round : 14, style: .continuous).fill(main ? Theme.touch : Theme.fresh ? Theme.ink.opacity(0.07) : Theme.quiet).strokeBorder(main || Theme.fresh ? Color.clear : Theme.edge, lineWidth: 1) }.contentShape(.rect) }
    /// Superficie della barra e delle schede sopra la stanza: quasi piena, non prende il colore di quello che c'è sotto.
    func plate<S: InsettableShape>(_ s: S) -> some View { background(s.fill(Theme.cell.opacity(0.96)).shadow(color: Color.black.opacity(0.14), radius: 16, y: 5)).overlay { s.strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.5).allowsHitTesting(false) } }
}
/// Scheda alta quanto serve, fino a un limite; oltre scorre invece di rimpicciolire la stanza.
struct Fitted<C: View>: View {
    var limit: Double
    @ViewBuilder var content: () -> C
    /// La misura la dà il contenuto da solo: niente numeri che arrivano un attimo dopo e fanno saltare la scheda.
    var body: some View { ScrollView { content() }.scrollIndicators(.automatic).scrollIndicatorsFlash(onAppear: true).scrollBounceBehavior(.basedOnSize).frame(maxHeight: max(60, limit)).fixedSize(horizontal: false, vertical: true) }
}
/// Quanto può essere alta la scheda in basso: oltre, il testo scorre e i pulsanti restano fermi.
private struct CardRoomKey: EnvironmentKey { static let defaultValue: Double = 10_000 }
extension EnvironmentValues { var cardRoom: Double { get { self[CardRoomKey.self] } set { self[CardRoomKey.self] = newValue } } }
/// Un solo ritmo per tutto quello che si muove nelle schermate.
extension Animation { static let sala = Animation.smooth(duration: 0.32) }
extension AnyTransition {
    /// Una scheda al posto di un'altra: la vecchia esce subito, poi entra la nuova. Mai due testi uno sull'altro.
    static var swap: AnyTransition { .asymmetric(insertion: .opacity.animation(.smooth(duration: 0.24).delay(0.09)), removal: .opacity.animation(.easeOut(duration: 0.09))) }
}

/// La croce per chiudere una pagina a tutto schermo: sempre in alto a destra, sempre uguale.
struct CloseKey: View {
    let action: () -> Void
    var body: some View { Button(action: action) { Image(systemName: "xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain).accessibilityLabel(Text(L("Chiudi"))) }
}
/// Il pulsante pieno, per le pagine che usano i collegamenti.
struct Primary119: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.body.weight(.semibold))
            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            .foregroundStyle(enabled ? Theme.onInk : Theme.ink)
            .padding(.horizontal,16).padding(.vertical,10)
            .frame(maxWidth:.infinity,minHeight:Theme.tall,alignment:.center)
            .background(enabled ? Theme.blue : Theme.quiet,in:.rect(cornerRadius:Theme.round))
            .contentShape(.rect).opacity(configuration.isPressed ? 0.74 : 1)
    }
}
extension View {
    func cleanBar119() -> some View {
        navigationBarTitleDisplayMode(.inline).tint(Theme.blue)
    }
    /// Il pulsante pieno di una pagina: uno solo, fermo in basso, con sotto il fondo della pagina.
    func foot<F: View>(@ViewBuilder _ f: () -> F) -> some View { safeAreaInset(edge: .bottom, spacing: 0) { f().fixedBar119() } }
    func fixedBar119() -> some View { modifier(Bar119()) }
}
private struct Bar119: ViewModifier {
    @Environment(\.horizontalSizeClass) private var width
    /// Nel pannello di vetro dell'iPad il fondo è il vetro.
    func body(content: Content) -> some View { content.padding(.horizontal, Theme.rim).padding(.vertical, 10).frame(maxWidth: .infinity).background { if width == .compact { Theme.form.ignoresSafeArea(edges: .bottom) } else { Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .bottom) } } }
}
