import Foundation

/// Impianti pronti da visitare: dodici stanze inventate da noi, con pezzi veri. Si gira, si guarda, si copia quello che piace.
enum Ready: String, CaseIterable, Identifiable {
    case settanta, essenziale, valvole, cinema, jazz, loft, mansarda, monolocale, negozio, anecoica, riverberante, normata
    var id: String { rawValue }
    var name: String { switch self { case .settanta: L("Salotto anni 70"); case .essenziale: L("Essenziale"); case .valvole: L("Sala delle valvole"); case .cinema: L("Cinema in casa"); case .jazz: L("Jazz bar giapponese"); case .loft: L("Loft a New York"); case .mansarda: L("Mansarda"); case .monolocale: L("Monolocale"); case .negozio: L("Negozio hi-fi anni 70"); case .anecoica: L("Camera anecoica"); case .riverberante: L("Camera riverberante"); case .normata: L("Sala d'ascolto da laboratorio") } }
    var say: String { switch self { case .settanta: L("Legno, dischi e casse grandi"); case .essenziale: L("Bianco, pochi pezzi scelti"); case .valvole: L("Luce calda e casse ad alta resa"); case .cinema: L("Cinque casse, sub e schermo grande"); case .jazz: L("Pareti di dischi, e si sta zitti"); case .loft: L("Mattoni, vetrate e tanto spazio"); case .mansarda: L("Travi, tetto basso e pioggia fuori"); case .monolocale: L("Un impianto vero in 23 metri quadri"); case .negozio: L("Il sabato pomeriggio a provare casse"); case .anecoica: L("La stanza senza eco"); case .riverberante: L("La stanza che non smette mai"); case .normata: L("Dove si giudicano le casse") } }
    var icon: String { switch self { case .settanta: "record.circle"; case .essenziale: "square"; case .valvole: "lightbulb"; case .cinema: "popcorn"; case .jazz: "music.note.house"; case .loft: "building.2"; case .mansarda: "house"; case .monolocale: "bed.double"; case .negozio: "storefront"; case .anecoica: "speaker.slash"; case .riverberante: "waveform"; case .normata: "ruler" } }
}
