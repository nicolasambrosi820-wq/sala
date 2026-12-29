import Foundation

// Altre otto stanze da visitare: tre dove il suono si studia, e cinque dove si ascolta. Inventate da noi, con pezzi veri.

extension Ready {
    /// Le stanze dei laboratori: ci si va per capire, non per copiare.
    static let labs: [Ready] = [.anecoica, .riverberante, .normata]
    /// La cosa da notare quando ci entri. Vuoto per le stanze che si guardano e basta.
    var learn: String? {
        switch self {
        case .anecoica: L("Qui il suono parte e non torna: niente eco. Serve a misurare le casse da sole, non ad ascoltare musica.")
        case .riverberante: L("Tutto duro: il suono resta in giro per secondi. Qui si misura quanto assorbe un materiale.")
        case .normata: L("Eco breve e uguale in ogni nota, casse a pari distanza: così si confrontano le casse alla pari.")
        case .jazz: L("Casse a tromba, pareti di dischi e silenzio in sala. I dischi rompono i rimbalzi meglio di un muro liscio.")
        case .loft: L("Tanto spazio aiuta i bassi, ma mattoni e vetro allungano l'eco: servono tappeti e tende.")
        case .mansarda: L("Il tetto inclinato manda i rimbalzi altrove. I bassi no: quelli dipendono ancora da quanto è lunga e larga la stanza.")
        case .monolocale: L("Casse piccole vicino a te: senti più loro e meno la stanza.")
        case .negozio: L("Moquette, legno e divani: qui l'eco è più corta che in tante case. Per questo la stessa cassa, a casa tua, suona diversa.")
        default: nil
        }
    }
}
