import Foundation

/// Le stesse stanze su iPhone e iPad, attraverso una cartella scelta da te. Per ogni stanza si confrontano tre impronte: quella qui, quella nella cartella e quella dell'ultima volta che erano uguali.
enum Sync: Equatable {
    /// Niente da fare, porta qui, manda là, oppure cambiata da tutte e due le parti: si tengono entrambe.
    case nothing, pull, push, both
    static func decide(here: String?, there: String?, last: String?) -> Sync {
        if here == there { return .nothing }
        guard let there else { return .push }
        // Tolta qui e mai più toccata là: resta tolta. Se di là l'hanno cambiata, vale la pena rivederla.
        guard let here else { return there == last ? .nothing : .pull }
        if here == last { return .pull }; if there == last { return .push }; return .both
    }
}
