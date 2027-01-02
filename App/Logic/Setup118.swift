import Foundation

extension AmpMode118 {
    var title: String {
        switch self {
        case .direct: return "Direct"
        case .stereo: return "Stereo"
        case .pureAudio: return "Pure Audio"
        case .audyssey: return "Audyssey"
        case .dynamicEQ: return "Dynamic EQ"
        }
    }
}

struct Setup118: Codable, Equatable {
    var onkyo = false
    var amplifierLabel: String?
    mutating func followAmp(_ project: Project) {
        amplifierLabel = project.amp.model?.full
        onkyo = amplifierLabel?.lowercased().filter { $0.isLetter || $0.isNumber } == "onkyotxsr608"
    }
    var flat = false
    var diagonal = false
    var forward = -1.0 // Sala stores depth from the front wall; positive local Y faces the speakers.
    var meters = 3.0, section = 2.5, average = 75.0, crest = 15.0, cutoff = 0.0
    var woofer = 0.0, tweeter = 0.0, port = 0.0
    var speaker = ""
    var distance = 0.0
    var volume = 0.0
    var bw: Bool { speaker == "B&W 685 S2" || speaker == "B&W DM685 S2" }
    static func direction(_ p:Project) -> Double {
        guard p.speakers.count >= 2 else { return -1 }
        return p.speakers[0].y+p.speakers[1].y > 2*p.ear.y ? 1 : -1
    }
    func points(_ precise:Bool) -> [TrialPoint] {
        var list = TrialPoint.plan(precise:precise)
        let proposed = TrialPoint.proposed3D(ySign:forward)
        list[1] = proposed[1].point
        if precise {
            for i in 2...4 { list[i] = proposed[i].point }
            if diagonal { list[4] = TrialPoint(name:"P4",role:.verifica_oos,x:-0.30,y:0.35*forward) }
        } else {
            list[2] = TrialPoint(name:"P2",role:.verifica_oos,x:0,y:0.4*forward)
        }
        return list
    }
    func dz(_ point:TrialPoint) -> Double {
        guard !flat,point.role == .taratura else { return 0 }
        return point.name == "P1" ? 0.20 : (point.name == "P2" ? -0.20 : 0)
    }
    func driver(_ kind:Driver118.Kind) -> Driver118 {
        let v = kind == .woofer ? woofer : (kind == .tweeter ? tweeter : port)
        return Driver118(kind:Fact118(kind,.verificato,"Selezione utente"),x:.init(),y:.init(),
            z:v > 0 ? Fact118(v,.verificato,"Quota confermata dall’utente, m") : .init(),
            diameter:.init(),crossover:.init())
    }
    var cable: (ohm:Double,df:Double,db:Double)? {
        guard onkyo,bw,let d = Drive118.damping.value,let z = Drive118.nominal.value else { return nil }
        return Drive118.cable(meters:meters,mm2:section,outputOhm:8/d,nominal:z,loadR:z)
    }
    var volts: Double? {
        guard onkyo,let watts = Drive118.continuous8.value else { return nil }
        return sqrt(watts*8)
    }
    var margin: Drive118.Margin? {
        guard let volts,let cable,let sensitivity = Drive118.sensitivity.value else { return nil }
        return Drive118.margin(sensitivity:sensitivity,vrms:volts,distance:distance,roomDB:cable.db,average:average,crest:crest)
    }
    var load: (rms:Double,peak:Double)? {
        guard bw,let v = volts,let z = Drive118.minimum.value else { return nil }
        return Drive118.current(vrms:v,modulus:z)
    }
    func snapshot(_ p:Project,_ c:TrialChannel) -> Self {
        var copy = self
        copy.followAmp(p)
        copy.speaker = p.speaker.brand+" "+p.speaker.name
        copy.volume = p.room.volume
        if let n = c.source,p.speakers.indices.contains(n) {
            let a = p.bassPoint(n)
            copy.distance = hypot(hypot(a.at.x-p.ear.x,a.at.y-p.ear.y),a.z-p.earZ)
        }
        return copy
    }
}

extension TrialRow {
    var usable118: Bool { reliable && !levels.isEmpty && rate > 0 }
    var failure118: String {
        if let e = error {
            if e.contains("SNR") { return "Il rumore copre il suono. Chiudi le finestre e riprova." }
            if e.contains("Fondo scala") { return "Il file è troppo forte. Esportalo di nuovo senza aumentare il volume." }
            if e.hasPrefix("DSP") {
                if e.lowercased().contains("clip") { return "Volume troppo alto. Abbassalo e riprova." }
                return "Non ho riconosciuto il suono di prova. Controlla il volume e l’avvio del file esterno."
            }
            return e
        }
        return rew && snr == nil ? "Indica il rapporto segnale/rumore del file prima di importarlo." : "Segnale troppo debole o disturbato. Riduci il rumore e riprova."
    }
    func suggestions(_ series:[TrialRow]) -> Results118? {
        guard usable118,let config = setup118 else { return nil }
        let rows = series.filter { $0.session == session && $0.channel == channel && $0.usable118 && !$0.moved }
        guard let base = rows.first(where:{ $0.point.name == "P0" }),let start = base.firstHz,
              let stride = base.stepHz,stride > 0,let middle = FieldTrial.median(base.levels) else { return nil }
        let candidates = base.levels.indices.filter { start+stride*Double($0) >= (phone ? 60 : 20) && start+stride*Double($0) <= 200 }
        guard let index = candidates.max(by:{ abs(base.levels[$0]-middle) < abs(base.levels[$1]-middle) }) else { return nil }
        let hz = start+Double(index)*stride, diff = base.levels[index]-middle
        guard abs(diff) >= 5 else { return nil }
        let repeated = rows.contains { row in
            guard row.point.role != .ripetibilita,row.point.name != "P0",let other = row.sample(hz),let center = FieldTrial.median(row.levels) else { return false }
            return diff < 0 ? other-center <= -4 : other-center >= 4
        }
        var transition: Double?
        if let t = base.t20,!base.unstable,t > 0,config.volume > 0 { transition = 2000*sqrt(t/config.volume) }
        let evidence = Advice118.Evidence(issue:diff < 0 ? .null : .peak,hz:hz,phone:phone,schroederHz:transition,
            repeated:repeated,margin:config.margin,requestDB:max(-30,min(30,-diff)))
        return Advice118.report(evidence,check:check)
    }
}


extension Setup118 {
    func notes118() -> [String] {
        var lines = [speaker,amplifierLabel ?? (onkyo ? "Onkyo TX-SR608" : "Amplificatore non documentato")]
        func add(_ label:String,_ fact:Fact118<Double>) {
            let value = fact.value.map { IT119.format("%g",$0) } ?? "—"
            lines.append(label+" "+value+" · "+fact.origin.rawValue+" · "+(fact.source ?? "dato assente"))
        }
        if bw {
            add("Sensibilità (dB)",Drive118.sensitivity)
            add("Nominale (Ω)",Drive118.nominal)
            add("Minimo (Ω)",Drive118.minimum)
            lines.append("EPDR sconosciuta. Manca la curva di fase.")
        }
        if onkyo {
            add("Potenza continua 8 Ω (W)",Drive118.continuous8)
            add("Potenza continua 4 Ω (W)",Drive118.continuous4)
            add("Potenza dinamica 4 Ω (W)",Drive118.dynamic4)
            add("Fattore di smorzamento",Drive118.damping)
        }
        for kind in [Driver118.Kind.woofer,.tweeter,.reflex] {
            let item = driver(kind)
            if item.z.value != nil { add(kind.rawValue+" (m)",item.z) }
        }
        if let m = margin,let c = cable,let i = load {
            lines.append("Stima per una cassa in campo libero. Riferimento FTC da scheda, nessuna misura assoluta.")
            lines.append(IT119.format("%.2f m · %.1f dB medi + %.1f dB di cresta · limite teorico %.1f dB · margine %.1f dB",distance,average,crest,m.spl,m.headroom))
            lines.append(IT119.format("Rame %.2f m × %.2f mm² · %.3f Ω · DF %.1f · %.2f dB nominali",meters,section,c.ohm,c.df,c.db))
            lines.append(IT119.format("Richiesta al minimo a tensione piena %.1f A RMS / %.1f A di picco. Erogazione non verificata.",i.rms,i.peak))
        } else { lines.append("Margine non stimabile con questo canale o profilo.") }
        if let s = Drive118.split(hz:60,crossover:cutoff) {
            lines.append(IT119.format("Filtro ideale a %.0f Hz · a 60 Hz escursione residua %.0f%% e potenza %.0f%%",cutoff,s.excursion*100,s.powerFraction*100))
        }
        return lines
    }
}
extension TrialRow {
    func actions118(_ rows:[TrialRow]) -> [String] {
        guard usable118 else { return [] }
        var result = [String]()
        let report = suggestions(rows)
        if let a = report?.actions.first { result.append(a) }
        else if !rows.contains(where:{ $0.usable118 && $0.point.role == .verifica_oos }) {
            result.append("Completa la scansione per verificare il modello lontano dalla posizione di partenza.")
        }
        else { result.append("Ripeti al centro allo stesso volume per controllare che il risultato sia stabile.") }
        if let config = setup118 {
            if let cable = config.cable,cable.db < -1 { result.append("Verifica lunghezza e sezione dei cavi per ridurre la perdita di livello.") }
            if let m = config.margin,m.headroom < 3 {
                result.append("Abbassa il volume. Il margine stimato per i picchi è ridotto.")
            }
            if let i = config.load,let watts = Drive118.dynamic4.value,i.rms > sqrt(watts/4),report?.details.requestedPowerFactor ?? 0 > 1 {
                result.append("Evita di alzare i bassi. La corrente disponibile sul carico minimo non è confermata.")
            }
            if let split = Drive118.split(hz:60,crossover:config.cutoff),split.powerFraction < 0.5 {
                result.append("Confronta le casse da sole e con il sub per controllare il passaggio dei bassi.")
            }
        }
        if arrivals.contains(where: { $0 > 0.5 && $0 < 5 }) && report == nil {
            result.append("Prova una coperta dietro la testa e ripeti al centro. Se l’eco cala, hai individuato una superficie da trattare.")
        }
        if let report {
            if report.actions.count > 1 { result.append(report.actions[1]) }
            if let power = report.details.requestedPowerFactor,power > 1 {
                let limited = (report.details.availablePowerFactor ?? 0) < power*pow(10,0.3)
                result.append(limited ? "Non aumentare i bassi nel buco. Il margine è insufficiente o ignoto." : "Non amplificare il buco. Spostare la cassa può ridurre la cancellazione.")
            } else if report.actions.count == 3 { result.append("Solo se il picco rimane, riduci quella frequenza con l’equalizzatore.") }
        }
        if result.count < 3 && channel.source != nil {
            result.append("Confronta sinistra e destra separatamente per capire se il problema riguarda una sola cassa.")
        }
        if result.count < 3 { result.insert("Controlla porte e tende. Mantieni la stessa posizione per rendere confrontabili le prove.",at:1) }
        if result.count > 5 { return Array(result.prefix(3))+Array(result.suffix(2)) }
        return result
    }
}

extension TrialRow {
    var anomaly118: Bool {
        guard usable118,point.role == .verifica_oos else { return false }
        let timing = FieldTrial.match(expectedMS,arrivals,time:true)
        if timing.contains(where:{ abs($0.reference-$0.observed) > 0.5 }) { return true }
        if let c = check,let stats = ModalMetrics(c).post { return stats.maximum > 4 }
        return FieldTrial.match(predicted,peaks).contains { $0.percent > 4 }
    }
}
