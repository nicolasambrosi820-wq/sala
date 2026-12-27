import Foundation

// Estimates for one deconvolved sweep, relative to its strongest peak.
// Only the statistics are saved. No microphone audio is retained.
struct DecayAudit: Codable, Equatable {
    struct BandResult: Codable, Equatable {
        var hz: Int
        var edt, t20, t30: Double?
        var split: Bool
    }
    let rate: Double
    let peakSeconds: Double
    let results: [BandResult]
    var detail: ImpulseDetail?

    static func read(_ signal: [Double], peak: Int, rate: Double) -> DecayAudit? {
        guard rate >= 16000, rate <= 192000, signal.indices.contains(peak),
              signal.count-peak >= Int(rate*0.5), abs(signal[peak]) > 1e-12 else { return nil }
        let count = min(signal.count-peak,Int(rate*1.5))
        let step = max(1,Int(rate/1000))
        var rows = [BandResult]()
        func normalized(_ power: [Double]) -> [Double] {
            let peak = max(1e-24,power.max() ?? 0)
            return power.prefix(250).map { 10*log10(max(1e-8,$0/peak)) }
        }
        var total = [Double](repeating:0,count:count/step)
        for i in 0..<(total.count*step) { total[i/step] += signal[peak+i]*signal[peak+i] }
        var traces = [normalized(total)]
        for f in Bands.hz {
            // Constant-Q octave bandpass, two cascaded sections.
            let w = 2*Double.pi*f/rate
            let alpha = sin(w)/(2*sqrt(2.0))
            let b = alpha/(1+alpha), a1 = -2*cos(w)/(1+alpha), a2 = (1-alpha)/(1+alpha)
            var v = Array(signal[peak..<(peak+count)])
            for _ in 0..<2 {
                var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
                for i in v.indices {
                    let x = v[i], y = b*(x-x2) - a1*y1 - a2*y2
                    x2 = x1; x1 = x; y2 = y1; y1 = y; v[i] = y
                }
            }
            var power = [Double](repeating:0,count:count/step)
            for i in 0..<(power.count*step) { power[i/step] += v[i]*v[i] }
            traces.append(normalized(power))
            rows.append(fit(power,dt:Double(step)/rate,hz:Int(f)))
        }
        return DecayAudit(rate:rate,peakSeconds:Double(peak)/rate,results:rows, detail:ImpulseDetail.analyze(signal,peak:peak,rate:rate,bands:traces,step:step))
    }

    static func fit(_ power: [Double], dt: Double, hz: Int) -> BandResult {
        var row = BandResult(hz:hz,edt:nil,t20:nil,t30:nil,split:false)
        guard power.count >= 100, dt > 0, let peak = power.max(), peak > 0, peak.isFinite else { return row }
        let tail = power.count/5
        let floor = max(peak*1e-12,power.suffix(tail).reduce(0,+)/Double(tail))
        let end = power.count-tail
        guard let last = power[..<end].lastIndex(where: { $0 > floor*10 }), last > 10 else { return row }
        var energy = [Double](repeating:0,count:last+1), sum = 0.0
        for i in (0...last).reversed() {
            sum += max(0,power[i]-floor)
            energy[i] = sum
        }
        guard sum > 0, sum.isFinite else { return row }
        let db = energy.map { 10*log10(max(1e-15,$0/sum)) }
        func regression(_ start: Double, _ stop: Double) -> Double? {
            guard let l = db.firstIndex(where: { $0 <= start }), let h = db.firstIndex(where: { $0 <= stop }),
                  h-l >= 8, h+5 < last, energy[h] > 10*floor*Double(last-h+1) else { return nil }
            let n = Double(h-l+1), mid = Double(l+h)/2, mean = db[l...h].reduce(0,+)/n
            var xx = 0.0, xy = 0.0, yy = 0.0
            for i in l...h {
                let x = (Double(i)-mid)*dt, y = db[i]-mean
                xx += x*x; xy += x*y; yy += y*y
            }
            guard xy < 0, xx*yy > 0, xy*xy/(xx*yy) >= 0.97 else { return nil }
            let t = -60*xx/xy
            return t > 3/Double(hz) && t < 10 ? t : nil
        }
        row.edt = regression(0,-10)
        row.t20 = regression(-5,-25)
        row.t30 = regression(-5,-35)
        if let a = row.edt, let b = row.t30 ?? row.t20 { row.split = abs(a-b) > 0.25*b }
        return row
    }
}
