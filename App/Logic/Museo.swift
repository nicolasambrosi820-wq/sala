import Foundation

/// Il museo: una sala per decennio. Gli apparecchi sono quelli che l'app ha in 3D, scelti per ricordare l'epoca: non sono i modelli di allora.
enum Decade: String, CaseIterable, Identifiable {
    case a50, a60, a70, a80, a90, a00, a10, oggi
    var id: String { rawValue }
    var name: String { switch self { case .a50: L("Anni 50"); case .a60: L("Anni 60"); case .a70: L("Anni 70"); case .a80: L("Anni 80"); case .a90: L("Anni 90"); case .a00: L("Anni 2000"); case .a10: L("Anni 2010"); case .oggi: L("Oggi, in salotto") } }
    var say: String { switch self { case .a50: L("Quando bastava una cassa"); case .a60: L("Arrivano in due"); case .a70: L("Il mobile diventa un altare"); case .a80: L("Cassette e dischi d'argento"); case .a90: L("Il cinema entra in casa"); case .a00: L("La musica diventa un file"); case .a10: L("Tornano i dischi"); case .oggi: L("Pochi pezzi, tutto in rete") } }
    var learn: String {
        switch self {
        case .a50: L("Si ascoltava in mono: di casse ne bastava una, qui ne vedi due. I dischi stereo arrivano nei negozi nel 1958.")
        case .a60: L("Lo stereo entra nelle case: due casse, e la voce compare in mezzo dove non c'è niente. Nel 1963 nasce la cassetta.")
        case .a70: L("Ampli grandi, bobine, lancette e casse da pavimento. L'impianto si mette in mostra.")
        case .a80: L("Nel 1982 arriva il CD: niente fruscio e niente puntina. Intanto tutti copiano cassette.")
        case .a90: L("Cinque casse e un sub: i film si sentono intorno. Nel 1992 esce il MiniDisc.")
        case .a00: L("Migliaia di canzoni in tasca. Tanti impianti finiscono in cantina.")
        case .a10: L("Il vinile torna a crescere ogni anno, insieme allo streaming: uno per il gesto, l'altro per la comodità.")
        case .oggi: L("Un apparecchio solo fa da lettore e da ampli. La differenza la fa la stanza, come nel 1958.")
        }
    }
    static func find(_ n: String) -> Decade? { allCases.first { n.hasPrefix($0.name) } }
}
