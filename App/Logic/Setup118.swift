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
        copy.speaker = p.speaker.brand+" "+p.speaker.name
        copy.volume = p.room.volume
        if let n = c.source,p.speakers.indices.contains(n) {
            let a = p.speakers[n]
            let h = p.base(.speaker(n))+p.speaker.h*0.0006
            copy.distance = hypot(hypot(a.x-p.ear.x,a.y-p.ear.y),h-p.earZ)
        }
        return copy
    }
}

extension TrialRow {
    var usable118: Bool { reliable && !levels.isEmpty && rate > 0 }
    var failure118: String {
        if let e = error {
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
            guard row.point.name != "P0",let other = row.sample(hz),let center = FieldTrial.median(row.levels) else { return false }
            return diff < 0 ? other-center <= -4 : other-center >= 4
        }
        var transition: Double?
        if let t = base.t20,!base.unstable,t > 0,config.volume > 0 { transition = 2000*sqrt(t/config.volume) }
        let evidence = Advice118.Evidence(issue:diff < 0 ? .null : .peak,hz:hz,phone:phone,schroederHz:transition,
            repeated:repeated,margin:config.margin,requestDB:max(-30,min(30,-diff)))
        return Advice118.report(evidence,check:check)
    }
}
