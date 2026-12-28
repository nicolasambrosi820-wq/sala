import Foundation

// Derived data only. Keep the samples in memory for the duration of analysis.
struct ImpulseDetail: Codable, Equatable {
    struct Point: Codable, Equatable {
        var frequency, db: Double
        var phase, delay: Double?
    }
    let binHz: Double
    let points: [Point]
    let traces: [[Double]]
    let stepMS: Double
    let waterfall: [[Double]]
    let lowBins: [Double]
    let windowMS: Double

    // No interpolation across low-SNR regions or the edges of a gap.
    static func spectrum(_ x: [Double], _ y: [Double], step: Double, pre: Int, floor: Double) -> [Point] {
        let n = x.count
        guard n == y.count, n >= 8, step > 0 else { return [] }
        var result = [Point]()
        var previous: Double?
        for i in 1..<(n/2) {
            let f = Double(i)*step
            if f < 20 { continue }
            if f > 500 { break }
            let m = hypot(x[i],y[i])
            var angle: Double?
            if m > max(1e-12,floor) {
                let w = atan2(y[i],x[i]) + 2*Double.pi*Double(i)*Double(pre)/Double(n)
                if let p = previous { angle = p + atan2(sin(w-p),cos(w-p)) }
                else { angle = atan2(sin(w),cos(w)) }
            }
            result.append(Point(frequency:f,db:dB(m),phase:angle,delay:nil))
            previous = angle
        }
        if result.count > 2 {
            for i in 1..<(result.count-1) {
                if result[i].phase != nil, let left = result[i-1].phase, let right = result[i+1].phase {
                    result[i].delay = -1000*(right-left)/(4*Double.pi*step)
                }
            }
        }
        return result
    }

    static func analyze(_ signal: [Double], peak: Int, rate: Double, bands: [[Double]], step: Int) -> ImpulseDetail {
        let pre = min(peak,Int(0.005*rate))
        var n = 1
        while n < Int(rate*0.5) { n *= 2 }
        let start = peak-pre
        let available = min(n,signal.count-start)
        var x = [Double](repeating:0,count:n), y = x
        var noise = 0.0
        for i in 0..<available {
            let edge = min(1.0,Double(available-i)/Double(max(1,available/5)))
            x[i] = signal[start+i]*(0.5-0.5*cos(.pi*edge))
            if i >= available*4/5 { noise += signal[start+i]*signal[start+i] }
        }
        sala_fft(&x,&y,Int32(n),0)
        let points = spectrum(x,y,step:rate/Double(n),pre:pre,floor:3.1623*sqrt(noise*5))
        // Low-frequency STFT. The first Hann window is centred at the peak.
        var size = 1
        while size < Int(rate*0.125) { size *= 2 }
        let last = min(size/2,Int(250*Double(size)/rate))
        let bins = (1...last).map { Double($0)*rate/Double(size) }
        let window = (0..<size).map { 0.5-0.5*cos(2*Double.pi*Double($0)/Double(size)) }
        var rows = [[Double]]()
        let stop = min(30,max(0,Int(Double(signal.count-peak-size/2)/rate*50)))
        for frame in 0...stop {
            let left = peak+Int(rate*Double(frame)/50)-size/2
            var a = [Double](repeating:0,count:size), b = a
            for i in 0..<size where signal.indices.contains(left+i) { a[i] = signal[left+i]*window[i] }
            sala_fft(&a,&b,Int32(size),0)
            rows.append((1...last).map { dB(hypot(a[$0],b[$0])) })
        }
        let top = rows.flatMap { $0 }.max() ?? 0
        return ImpulseDetail(binHz:rate/Double(n),points:points,traces:bands,stepMS:1000*Double(step)/rate,
            waterfall:rows.map { $0.map { max(-60,$0-top) } },lowBins:bins,windowMS:1000*Double(size)/rate)
    }
}
