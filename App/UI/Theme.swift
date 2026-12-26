import SwiftUI

/// Colori di fondo, chiari e scuri. Seguono il telefono.
enum Theme {
    static func pair(_ light: UInt32, _ dark: UInt32) -> UIColor { UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) } }
    static let back = Color(uiColor: pair(0xF4F2EE, 0x141413))
    static let ink = Color(uiColor: pair(0x151515, 0xF3F0EA))
    static let onInk = Color(uiColor: pair(0xFFFFFF, 0x151515))
    static let soft = Color(uiColor: pair(0x6B6862, 0xA29E96))
    static let ember = Color(uiColor: pair(0xCB4A17, 0xF07A45))
    static let good = Color(uiColor: pair(0x2C7A4B, 0x6FC48F))
    /// Manca poco, e da sistemare: gli stessi due colori ovunque si giudica.
    static let near = Color(uiColor: pair(0xB07A12, 0xE5B454)), bad = Color(uiColor: pair(0xB83A1A, 0xF0805A))
    static let quiet = Color(uiColor: pair(0xE7E3DC, 0x2A2927))
    static let form = Color(uiColor: pair(0xF4F2EE, 0x141413))
    static let cell = Color(uiColor: pair(0xFFFFFF, 0x232220))
    static let pill = Color(uiColor: pair(0xEFECE6, 0x383633))
    static let line = Color(uiColor: pair(0xDDD8CF, 0x35332F))
    static func stage(_ night: Bool) -> UIColor { UIColor(hex: night ? 0x141413 : 0xF4F2EE) }
}
extension View {
    /// Superficie della barra e delle schede sopra la stanza: quasi piena, non prende il colore di quello che c'è sotto.
    func plate<S: InsettableShape>(_ s: S) -> some View { background(s.fill(Theme.cell.opacity(0.96)).shadow(color: Color.black.opacity(0.14), radius: 16, y: 5)).overlay { s.strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.5).allowsHitTesting(false) } }
}
