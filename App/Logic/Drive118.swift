import Foundation

enum Source118:String,Codable { case verificato, stimatoDaScheda, mancante }
struct Fact118<T:Codable>:Codable {
    let value:T?
    let origin:Source118
    let source:String?
    init(_ value:T? = nil,_ origin:Source118 = .mancante,_ source:String? = nil) {
        self.value = origin == .mancante ? nil : value
        self.origin = value == nil ? .mancante : origin
        self.source = self.value == nil ? nil : source
    }
}
enum AmpMode118:String,Codable { case direct,pureAudio,stereo,audyssey,dynamicEQ }
enum Drive118 {
    static let speaker="B&W 685 S2 · SoundStage Access 776 · specifiche dichiarate"
    static let receiver="Onkyo TX-SR608 · manuale p.71"
    static let sensitivity=Fact118(87.0,.stimatoDaScheda,speaker+" · 2,83 V / 1 m")
    static let nominal=Fact118(8.0,.stimatoDaScheda,speaker)
    static let minimum=Fact118(3.5,.stimatoDaScheda,speaker)
    static let epdr=Fact118<[Double]>()
    static let continuous8=Fact118(100.0,.verificato,receiver+" · FTC Nord America, 2 canali, 20 Hz–20 kHz")
    static let iec6=Fact118(160.0,.verificato,receiver+" · IEC 1 canale 1 kHz")
    static let dynamic4=Fact118(210.0,.verificato,receiver+" · dinamica frontali")
    static let dynamic8=Fact118(120.0,.verificato,receiver+" · dinamica frontali")
    static let continuous4=Fact118<Double>()
    static let damping=Fact118(60.0,.verificato,receiver+" · 1 kHz, 8 Ω")
    struct Margin {
        let spl,headroom:Double
        var availablePowerRatio:Double { pow(10,headroom/10) }
    }
    // All levels use equivalent RMS voltage. Single speaker, no compression model.
    static func margin(sensitivity:Double,vrms:Double,distance:Double,roomDB:Double,
                       average:Double,crest:Double) -> Margin? {
        guard [sensitivity,vrms,distance,roomDB,average,crest].allSatisfy({$0.isFinite}),
              vrms>0,distance>0,crest>=0 else { return nil }
        let spl=sensitivity+20*log10(vrms/2.83)-20*log10(distance)+roomDB
        return Margin(spl:spl,headroom:spl-average-crest)
    }
    static func current(vrms:Double,modulus:Double) -> (rms:Double,peak:Double)? {
        guard vrms.isFinite,vrms>=0,modulus.isFinite,modulus>0 else { return nil }
        let i=vrms/modulus
        return (i,i*sqrt(2))
    }
    static func cable(meters:Double,mm2:Double,outputOhm:Double,nominal:Double,
                      loadR:Double,loadX:Double=0) -> (ohm:Double,df:Double,db:Double)? {
        guard [meters,mm2,outputOhm,nominal,loadR,loadX].allSatisfy({$0.isFinite}),
              meters>=0,mm2>0,outputOhm>=0,nominal>0,loadR>0 else { return nil }
        let copper=0.035*meters/mm2, series=copper+outputOhm
        guard series>0 else { return nil }
        let ratio=hypot(loadR,loadX)/hypot(loadR+series,loadX)
        return (copper,nominal/series,20*log10(ratio))
    }
    // Ideal LR4 electrical split. Excursion relative to unfiltered at the same frequency.
    static func split(hz:Double,crossover:Double) -> (excursion:Double,sub:Double,powerFraction:Double)? {
        guard hz.isFinite,crossover.isFinite,hz>0,crossover>0 else { return nil }
        let hp=1/(1+pow(crossover/hz,4))
        return (hp,1-hp,hp*hp)
    }
}

extension Drive118 {
    /// Linear RMS pressures at the seat. Correlation includes source and path phase.
    /// Returns nil for exact cancellation (no finite level in dB).
    static func combinedDB(left:Double,right:Double,correlation:Double) -> Double? {
        guard left.isFinite,right.isFinite,(-1.0...1.0).contains(correlation) else { return nil }
        let reference=max(left,right)
        let relative=pow(10,(min(left,right)-reference)/20)
        let power=1+relative*relative+2*correlation*relative
        return power>0 ? reference+10*log10(power) : nil
    }
}
