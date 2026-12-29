import Foundation

// Il banco dell'ampli a valvole: si monta, si smonta per capire, si rimette a nuovo. Qui l'ordine e le spiegazioni.

enum Officina: String, CaseIterable, Identifiable {
    case monta, smonta, restauro
    var id: String { rawValue }
    var title: String { switch self { case .monta: L("Monta un ampli a valvole"); case .smonta: L("Smonta l'ampli"); case .restauro: L("Restauro") } }
    var say: String { switch self { case .monta: L("Un pezzo per volta, poi lo accendi"); case .smonta: L("Tocca i pezzi e segui il segnale"); case .restauro: L("Un ampli vecchio da rimettere a nuovo") } }
    var icon: String { switch self { case .monta: "wrench.and.screwdriver"; case .smonta: "square.3.layers.3d.down.right"; case .restauro: "paintbrush" } }
}
/// I pezzi, nell'ordine in cui si montano: prima i pesanti, il vetro per ultimo.
enum AmpPart: String, CaseIterable, Identifiable {
    case alimentazione, uscite, condensatori, volume, segnale, finali
    var id: String { rawValue }
    var name: String { switch self { case .alimentazione: L("Trasformatore di alimentazione"); case .uscite: L("Trasformatori di uscita"); case .condensatori: L("Condensatori"); case .volume: L("Volume"); case .segnale: L("Valvole piccole"); case .finali: L("Valvole finali") } }
    var short: String { switch self { case .alimentazione: L("Alimentazione"); case .uscite: L("Uscita"); default: name } }
    var say: String {
        switch self {
        case .alimentazione: L("Alza la tensione di casa a centinaia di volt per le valvole, e ne dà pochi ai loro filamenti.")
        case .uscite: L("Le valvole danno tanti volt e poca corrente, le casse vogliono il contrario: loro fanno il cambio. Uno per canale.")
        case .condensatori: L("Fanno da serbatoio: tengono ferma la tensione. Se invecchiano, senti un ronzio.")
        case .volume: L("Decide quanto segnale far entrare. Non aggiunge potenza, ne lascia passare di meno.")
        case .segnale: L("Prendono il segnale piccolo della sorgente e lo fanno crescere.")
        case .finali: L("Spingono davvero: sono loro a dare la potenza alle casse. E scaldano.")
        }
    }
    /// La strada della musica dentro l'ampli. Alimentazione e condensatori non la toccano: danno l'energia.
    static let path: [AmpPart] = [.volume, .segnale, .finali, .uscite, .alimentazione, .condensatori]
    /// Perché non è ancora il suo turno.
    func early(_ done: [AmpPart]) -> String? {
        guard let n = AmpPart.allCases.first(where: { !done.contains($0) }), n != self else { return nil }
        switch self { case .segnale, .finali: return L("Il vetro va per ultimo: prima i pezzi pesanti."); case .condensatori, .volume: return L("Prima i trasformatori: pesano, e si montano a telaio vuoto."); default: return L("Prima il trasformatore di alimentazione: è il più pesante.") }
    }
}
/// I lavori del restauro, dal più facile.
enum Cura: String, CaseIterable, Identifiable {
    case polvere, condensatore, volume, valvola
    var id: String { rawValue }
    var title: String { switch self { case .polvere: L("Togli la polvere"); case .condensatore: L("Cambia il condensatore gonfio"); case .volume: L("Il volume gratta"); case .valvola: L("Una valvola è finita") } }
    var say: String { switch self { case .polvere: L("Passa il dito su tutto il telaio."); case .condensatore: L("Tira via quello con la testa gonfia, poi metti quello nuovo."); case .volume: L("Gira la manopola avanti e indietro: il contatto si pulisce."); case .valvola: L("Quella con la macchia bianca ha preso aria. Toglila e metti quella nuova.") } }
}
struct Banco: Equatable {
    var kind: Officina, placed: [AmpPart] = [], held: AmpPart?, look = 0, cured = 0, swapped = false, on = false
    init(_ k: Officina) { kind = k; if k != .monta { placed = AmpPart.allCases } }
    var ready: Bool { switch kind { case .monta: placed.count == AmpPart.allCases.count; case .smonta: true; case .restauro: cured == Cura.allCases.count } }
    var cure: Cura? { kind == .restauro && Cura.allCases.indices.contains(cured) ? Cura.allCases[cured] : nil }
    /// Tre pezzi tra cui scegliere: c'è sempre quello giusto, e mai in un posto fisso.
    var choices: [AmpPart] {
        let l = AmpPart.allCases.filter { !placed.contains($0) }; guard l.count > 1 else { return l }; var o = Array(l.dropFirst().suffix(2)); o.insert(l[0], at: placed.count * 2 % (o.count + 1)); return o
    }
    /// Prende in mano un pezzo, o dice perché è presto.
    mutating func take(_ p: AmpPart) -> String? { guard !placed.contains(p) else { return nil }; if let s = p.early(placed) { return s }; held = p; return nil }
    /// Il pezzo in mano è al suo posto; nel restauro, il lavoro è finito.
    mutating func settle() {
        if kind == .restauro { if (cure == .condensatore || cure == .valvola) && !swapped { swapped = true } else if cure != nil { cured += 1; swapped = false }; return }
        if let h = held { placed.append(h); held = nil }
    }
}
