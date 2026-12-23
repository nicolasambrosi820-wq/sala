import SwiftUI

/// Colori di fondo, chiari e scuri. Seguono il telefono.
enum Theme {
    static func pair(_ light: UInt32, _ dark: UInt32) -> UIColor { UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) } }
    static let back = Color(uiColor: pair(0xEEF0F3, 0x16181C))
    static let sky = LinearGradient(colors: [Color(uiColor: pair(0xFAFBFC, 0x1B1E23)), Color(uiColor: pair(0xEDF1F6, 0x15181C)), Color(uiColor: pair(0xDFE6EF, 0x101215))], startPoint: .top, endPoint: .bottom)
    static let form = Color(uiColor: pair(0xF2F3F6, 0x1A1C20))
    static let cell = Color(uiColor: pair(0xFFFFFF, 0x282B30))
    static let pill = Color(uiColor: pair(0xEFF1F5, 0x3A3E45))
    static let line = Color(uiColor: pair(0xE2E5EA, 0x34383F))
    static func stage(_ night: Bool) -> UIColor { UIColor(hex: night ? 0x16181C : 0xEEF0F3) }
}
extension View {
    /// Superficie della barra e delle schede sopra la stanza: quasi piena, non prende il colore di quello che c'è sotto.
    func plate<S: InsettableShape>(_ s: S) -> some View { background(s.fill(Theme.cell.opacity(0.96)).shadow(color: Color.black.opacity(0.14), radius: 16, y: 5)).overlay { s.strokeBorder(Theme.line.opacity(0.7), lineWidth: 0.5).allowsHitTesting(false) } }
}
