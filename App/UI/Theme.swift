import SwiftUI

/// Colori di fondo, chiari e scuri. Seguono il telefono.
enum Theme {
    static func pair(_ light: UInt32, _ dark: UInt32) -> UIColor { UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) } }
    static let back = Color(uiColor: pair(0xF4F2EE, 0x141413))
    static let ink = Color(uiColor: pair(0x151515, 0xF3F0EA))
    static let onInk = Color(uiColor: pair(0xFFFFFF, 0x151515))
    static let soft = Color(uiColor: pair(0x6B6862, 0xA29E96))
    static let ember = Color(uiColor: pair(0xB23F11, 0xF07A45))
    static let good = Color(uiColor: pair(0x2C7A4B, 0x6FC48F))
    /// Manca poco, e da sistemare: gli stessi due colori ovunque si giudica.
    static let near = Color(uiColor: pair(0x8A5C06, 0xE5B454)), bad = Color(uiColor: pair(0xB83A1A, 0xF0805A))
    static let quiet = Color(uiColor: pair(0xE1DCD2, 0x33312E))
    /// Bordo dei pulsanti secondari: si vede che si toccano.
    static let edge = Color(uiColor: pair(0xBDB6A8, 0x57534D))
    static let form = Color(uiColor: pair(0xEEEAE2, 0x171615))
    static let cell = Color(uiColor: pair(0xFFFFFF, 0x232220))
    static let pill = Color(uiColor: pair(0xEFECE6, 0x383633))
    static let line = Color(uiColor: pair(0xCFC8BC, 0x3F3C37))
    static func stage(_ night: Bool) -> UIColor { UIColor(hex: night ? 0x141413 : 0xF4F2EE) }
}
extension View {
    /// Fondo dei pulsanti: pieno quello principale, chiaro col bordo gli altri. Uno solo per tutta l'app.
    func key(_ main: Bool) -> some View { background { RoundedRectangle(cornerRadius: 14).fill(main ? Theme.ink : Theme.quiet).strokeBorder(main ? Color.clear : Theme.edge, lineWidth: 1) }.contentShape(.rect) }
    /// Superficie della barra e delle schede sopra la stanza: quasi piena, non prende il colore di quello che c'è sotto.
    func plate<S: InsettableShape>(_ s: S) -> some View { background(s.fill(Theme.cell.opacity(0.96)).shadow(color: Color.black.opacity(0.14), radius: 16, y: 5)).overlay { s.strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.5).allowsHitTesting(false) } }
}
/// Scheda alta quanto serve, fino a un limite; oltre scorre invece di rimpicciolire la stanza.
struct Fitted<C: View>: View {
    var limit: Double
    @ViewBuilder var content: () -> C
    @State private var need = 0.0
    var body: some View {
        ScrollView { content().onGeometryChange(for: Double.self) { Double($0.size.height) } action: { need = $0 } }
            .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).frame(height: max(60, min(limit, need > 0 ? need : 330)))
    }
}
