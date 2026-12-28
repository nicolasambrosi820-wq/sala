import Foundation

/// Presentation data only. The GUI decides how to render the disclosure.
struct Results118 {
    struct Details {
        let title = "Dettagli scientifici"
        let initiallyExpanded = false
        let curves: LFCheck?
        let modes: ModalMetrics?
        let meanAbsoluteDB: (pre:Double,post:Double)?
        let requestedPowerFactor,availablePowerFactor:Double?
        let warnings:[String]
    }
    let verdict:String
    let actions:[String]
    let details:Details
}
enum Advice118 {
    enum Issue { case null,sbir,peak,earlyReflection,broadDeficit }
    struct Evidence {
        let issue:Issue
        let hz:Double
        let phone:Bool
        let schroederHz:Double?
        let repeated:Bool
        let margin:Drive118.Margin?
        let requestDB:Double
    }
    static func report(_ e:Evidence,check:LFCheck?=nil) -> Results118 {
        var warnings=[String](), actions=[String]()
        let valid = e.hz.isFinite && e.hz>0
        let masked = e.phone && e.hz<60
        let cancellation = e.issue == .null || e.issue == .sbir
        let factor = e.requestDB.isFinite && abs(e.requestDB)<=60 ? pow(10,e.requestDB/10) : nil
        let budget = e.margin?.availablePowerRatio
        let verdict:String
        if !valid || masked || !e.repeated {
            verdict="Verifica prima la misura"
            if masked { warnings.append("Sotto 60 Hz il telefono non è affidabile. Usa un microfono calibrato.") }
            if !valid { warnings.append("Frequenza non valida") }
            actions.append("Ripeti a P0 mantenendo lo stesso volume e la stessa modalità.")
        } else {
            verdict = cancellation ? "Controlla la cancellazione" : "Verifica la posizione prima di correggere"
            actions.append("Sposta una sola cassa di 30 cm, se possibile. Rimisura con il microfono fermo.")
            if e.issue == .earlyReflection && e.hz>=500 {
                actions.append("Prova un pannello poroso da 8–12 cm con 5–10 cm d’aria al punto di riflessione. Verifica la curva del materiale.")
            } else if e.hz<150 {
                actions.append("Per code lunghe valuta un trattamento profondo da 30–60 cm o accordato. Verifica dati di assorbimento alla frequenza interessata.")
            } else {
                actions.append("Prova un trattamento solo dopo aver identificato la superficie. Confronta prima e dopo.")
            }
            let low = e.schroederHz.map { $0.isFinite && $0>0 && e.hz<$0 } ?? false
            if !low { warnings.append("Niente EQ stretta sopra Schroeder o con transizione ignota.") }
            if cancellation { warnings.append("Non aumentare il guadagno su un nullo o una cancellazione SBIR.") }
            if let factor, factor>1 {
                let allowed = budget.map { $0.isFinite && $0>=factor*pow(10,0.3) } ?? false
                if !allowed { warnings.append("Margine insufficiente o ignoto inclusa la riserva di 3 dB.") }
                if allowed && !cancellation && e.issue == .broadDeficit && low && e.requestDB<=3 {
                    actions.append("Solo dopo la nuova misura valuta una correzione larga fino a +3 dB. Controlla corrente ed escursione.")
                }
            } else if low && e.issue == .peak && e.requestDB<0 && factor != nil {
                actions.append("EQ in attenuazione solo se il picco persiste in più posizioni.")
            }
        }
        let details=Results118.Details(curves:check,modes:check.map(ModalMetrics.init),
            meanAbsoluteDB:check.map { ($0.error($0.pre),$0.error($0.post)) },
            requestedPowerFactor:factor,availablePowerFactor:budget,warnings:warnings)
        return Results118(verdict:verdict,actions:actions,details:details)
    }
}
