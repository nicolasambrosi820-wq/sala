import Foundation

/// Il percorso di chi apre Sala per la prima volta: una cosa alla volta, poi sparisce.
struct GuideStep: Equatable, Identifiable { var id: String; var n: Int; var title: String; var detail: String; var icon: String }
extension Project {
    static let guide: [GuideStep] = [
        GuideStep(id: "stanza", n: 1, title: L("Metti le misure della stanza"), detail: L("Bastano larghezza, profondità e altezza"), icon: "ruler"),
        GuideStep(id: "casse", n: 2, title: L("Scegli le tue casse"), detail: L("Dal catalogo, o scrivi tu le misure"), icon: "hifispeaker.2.fill"),
        GuideStep(id: "posto", n: 3, title: L("Metti il punto blu dove ti siedi"), detail: L("Matita in alto, tocchi e trascini"), icon: "hand.draw.fill"),
        GuideStep(id: "consigli", n: 4, title: L("Guarda cosa migliorare"), detail: L("Sala prova tutto e ti dice cosa rende di più"), icon: "wand.and.sparkles"),
        GuideStep(id: "misura", n: 5, title: L("Misura la stanza vera"), detail: L("Col microfono, così i consigli sono i tuoi"), icon: "mic.fill"),
    ]
    func finished(_ id: String, measured: Bool) -> Bool {
        if done.contains(id) { return true }
        switch id { case "stanza": return room.poly != Room().poly; case "casse": return speaker != Catalog.base[0]; case "posto": return ear != Project().ear; case "misura": return measured; default: return false }
    }
    func nextStep(measured: Bool) -> GuideStep? { car != nil ? nil : Project.guide.first { !finished($0.id, measured: measured) } }
}
