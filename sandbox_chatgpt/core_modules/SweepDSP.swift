import Foundation
#if canImport(Accelerate)
import Accelerate
#endif

/// Mono PCM normalizzato. Elaborare fuori dal callback audio.
public enum SweepDSP {
    public enum Failure: Error { case invalidInput, tooLong, syncMissing, unstableClock, noDirect }
    public enum Profile {
        case calibrated, phoneOnly
        public func masked(hz: Double) -> Bool { self == .phoneOnly && hz < 60 }
    }
    public struct Probe {
        public let rate: Double
        public let playback, sweep, inverse, marker: [Double]
        public let first, start, end: Int
    }
    public struct Alignment {
        public let latencySeconds, driftPPM, correlation: Double
        public var driftWarning: Bool { abs(driftPPM) > 100 }
        public let corrected: [Double] // sweep + coda, esclusi i marker
    }
    public struct Peak {
        public let sample: Int
        public let delayMS, relativeDB: Double
        public let close: Bool
        /// Possibile lobo del diretto. Non contare come riflessione indipendente.
        public let overlapsDirect: Bool
    }
    public struct Fit {
        public let seconds, rSquared: Double
        /// Intervallo di sensibilità alle variazioni della finestra, non IC statistico.
        public let range: ClosedRange<Double>
        /// Jackknife su otto blocchi contigui. Stima indicativa, non copre errori sistematici.
        public let approximate95: ClosedRange<Double>
        /// Autocorrelazione dei residui detrendizzati a un campione e a un blocco.
        public let residualLag1, residualBlockLag: Double?
        public let blockSamples: Int
        /// Soglia diagnostica euristica. Anche un valore basso non prova indipendenza.
        public var correlationWarning: Bool {
            guard let one = residualLag1, let block = residualBlockLag else { return true }
            return abs(one) >= 0.5 || abs(block) >= 0.2
        }
        public var screened95: ClosedRange<Double>? { correlationWarning ? nil : approximate95 }
    }
    public struct Decay {
        public let curveDB: [Double]
        public let cutoffSeconds, noisePower: Double
        public let edt, rt20, rt30: Fit?
    }
    public static func make(rate: Double = 48000, low: Double = 20, high: Double = 20000,
                            seconds: Double = 4, tail: Double = 2, fade: Double = 0.01) throws -> Probe {
        guard (8000.0...192000.0).contains(rate), low >= 1, high > low, high < rate / 2,
              (0.2...30).contains(seconds), (0.1...20).contains(tail), fade > 0,
              fade < seconds / 2, (2 * seconds + tail + 1) * rate < 4194304 else { throw Failure.invalidInput }
        let n = Int(seconds * rate), f = max(2, Int(fade * rate))
        let k = Double(n) / rate / log(high / low)
        func window(_ i: Int, _ count: Int, _ width: Int) -> Double {
            let u = Double(min(width, min(i, count - 1 - i))) / Double(width)
            return 0.5 - 0.5 * cos(.pi * u)
        }
        let x = (0..<n).map { i in
            0.7 * window(i, n, f) * sin(2 * .pi * low * k * expm1(Double(i) / (rate * k)))
        }
        var inv = (0..<n).map { x[n - 1 - $0] * exp(-Double($0) / (rate * k)) }
        let norm = (0..<n).reduce(0.0) { $0 + x[n - 1 - $1] * inv[$1] }
        guard norm.isFinite, norm > 1e-12 else { throw Failure.invalidInput }
        for i in inv.indices { inv[i] /= norm }
        let m = Int(0.025 * rate)
        let marker = (0..<m).map { i -> Double in
            let t = Double(i)
            return 0.55 * window(i, m, m / 8) * sin(2 * .pi * (0.38 * t - 0.09 * t * t / Double(m)))
        }
        var y = [Double](repeating: 0, count: Int(rate * 0.15))
        let first = y.count
        y += marker
        y += [Double](repeating: 0, count: Int(rate * 0.15))
        let start = y.count
        y += x
        y += [Double](repeating: 0, count: Int(rate * tail))
        let end = y.count
        y += marker
        y += [Double](repeating: 0, count: Int(rate * 0.05))
        return Probe(rate: rate, playback: y, sweep: x, inverse: inv, marker: marker,
                     first: first, start: start, end: end)
    }

    // Convoluzione lineare con zero padding e FFT radix 2.
    private static func fft(_ a: inout [Double], _ b: inout [Double], inverse: Bool) {
        let n = a.count
        #if canImport(Accelerate)
        guard n > 1 else { return }
        let logN = vDSP_Length(n.trailingZeroBitCount)
        if let plan = vDSP_create_fftsetupD(logN, FFTRadix(kFFTRadix2)) {
            defer { vDSP_destroy_fftsetupD(plan) }
            a.withUnsafeMutableBufferPointer { real in
                b.withUnsafeMutableBufferPointer { imag in
                    var z = DSPDoubleSplitComplex(realp: real.baseAddress!, imagp: imag.baseAddress!)
                    vDSP_fft_zipD(plan, &z, 1, logN, FFTDirection(inverse ? FFT_INVERSE : FFT_FORWARD))
                }
            }
            if inverse { for i in 0..<n { a[i] /= Double(n); b[i] /= Double(n) } }
            return
        }
        #endif
        var j = 0
        for i in 1..<n {
            var bit = n >> 1
            while j & bit != 0 { j ^= bit; bit >>= 1 }
            j ^= bit
            if i < j { a.swapAt(i, j); b.swapAt(i, j) }
        }
        var size = 2
        while size <= n {
            let theta = (inverse ? 2.0 : -2.0) * Double.pi / Double(size)
            let c = cos(theta), s = sin(theta)
            for base in stride(from: 0, to: n, by: size) {
                var u = 1.0, v = 0.0
                for p in base..<(base + size / 2) {
                    let q = p + size / 2
                    let r = u * a[q] - v * b[q], t = v * a[q] + u * b[q]
                    a[q] = a[p] - r; b[q] = b[p] - t
                    a[p] += r; b[p] += t
                    (u, v) = (u * c - v * s, v * c + u * s)
                }
            }
            size *= 2
        }
        if inverse { for i in a.indices { a[i] /= Double(n); b[i] /= Double(n) } }
    }
    private static func convolve(_ x: [Double], _ h: [Double]) throws -> [Double] {
        let count = x.count + h.count - 1
        guard count <= 4194304 else { throw Failure.tooLong }
        var n = 1
        while n < count { n *= 2 }
        var a = x + [Double](repeating: 0, count: n - x.count)
        var b = [Double](repeating: 0, count: n)
        var c = h + [Double](repeating: 0, count: n - h.count), d = b
        fft(&a, &b, inverse: false); fft(&c, &d, inverse: false)
        for i in 0..<n {
            let r = a[i] * c[i] - b[i] * d[i]
            b[i] = a[i] * d[i] + b[i] * c[i]; a[i] = r
        }
        fft(&a, &b, inverse: true)
        return Array(a.prefix(count))
    }
    public static func align(_ recording: [Double], probe p: Probe,
                             maxDelay: Double = 1.5) throws -> Alignment {
        let m = p.marker.count, span = p.end - p.first
        guard recording.count >= span + m - span / 100, recording.allSatisfy(\.isFinite),
              (0...10).contains(maxDelay) else { throw Failure.invalidInput }
        let energy = p.marker.reduce(0.0) { $0 + $1 * $1 }
        func locate(_ lo: Int, _ hi: Int) throws -> (Double, Double) {
            let l = max(0, lo), r = min(hi, recording.count - m)
            guard l <= r else { throw Failure.syncMissing }
            let y = Array(recording[l..<(r + m)])
            let corr = try convolve(y, Array(p.marker.reversed()))
            var sum = y.prefix(m).reduce(0.0) { $0 + $1 * $1 }
            var best = 0.0, at = 0
            for i in 0...(r - l) {
                if i > 0 { sum += y[i+m-1] * y[i+m-1] - y[i-1] * y[i-1] }
                let score = abs(corr[i + m - 1]) / sqrt(max(1e-14, sum * energy))
                if score > best { best = score; at = i }
            }
            guard best >= 0.40 else { throw Failure.syncMissing }
            var offset = 0.0
            if at > 0 && at < r-l {
                let j = at + m - 1
                let u = corr[j-1], v = corr[j], w = corr[j+1]
                let d = u - 2*v + w
                if abs(d) > 1e-14 { offset = max(-0.5,min(0.5,0.5*(u-w)/d)) }
            }
            return (Double(l+at)+offset, min(1, best))
        }
        let a = try locate(0, min(p.first + Int(maxDelay * p.rate), recording.count - m - span + span / 100))
        let expected = Int(a.0.rounded()) + span
        let z = try locate(expected - span / 100, expected + span / 100)
        let ratio = (z.0 - a.0) / Double(span)
        guard abs(ratio - 1) <= 0.005 else { throw Failure.unstableClock }
        let corrected = (p.start..<p.end).map { i -> Double in
            let t = Double(a.0) + Double(i - p.first) * ratio
            let j = Int(t)
            let u = t - Double(j)
            let x = recording[j-1], y = recording[j], z = recording[j+1], w = recording[j+2]
            let c = 2*x - 5*y + 4*z - w
            let d = 3*(y-z) + w-x
            return y + 0.5*u*((z-x)+u*(c+u*d))
        }
        return Alignment(latencySeconds: (Double(a.0) - Double(p.first) * ratio) / p.rate,
                         driftPPM: (ratio - 1) * 1e6, correlation: min(a.1, z.1), corrected: corrected)
    }
    /// Percorso completo. L'overload con array presuppone invece campioni già allineati.
    public static func measure(_ recording: [Double], probe p: Probe,
                               maxDelay: Double = 1.5) throws -> (alignment: Alignment, ir: [Double]) {
        let a = try align(recording, probe: p, maxDelay: maxDelay)
        return (a, try impulse(a.corrected, probe: p))
    }
    public static func impulse(_ aligned: [Double], probe p: Probe) throws -> [Double] {
        guard aligned.count >= p.sweep.count, aligned.allSatisfy(\.isFinite) else { throw Failure.invalidInput }
        let v = try convolve(aligned, p.inverse)
        return Array(v[(p.sweep.count - 1)..<aligned.count])
    }
    public static func quality(_ x: [Double], signal: Range<Int>, noise: Range<Int>,
                               rail: Double = 0.999) throws -> (snrDB: Double, clipped: Bool) {
        guard !signal.isEmpty, !noise.isEmpty, !signal.overlaps(noise), rail > 0,
              min(signal.lowerBound,noise.lowerBound) >= 0, max(signal.upperBound,noise.upperBound) <= x.count,
              x.allSatisfy(\.isFinite) else { throw Failure.invalidInput }
        func power(_ r: Range<Int>) -> Double { x[r].reduce(0.0) { $0 + $1 * $1 } / Double(r.count) }
        let n = power(noise), s = max(0, power(signal) - n)
        var clipped = x.contains { abs($0) >= rail }
        if x.count >= 4 {
            for i in 3..<x.count where abs(x[i]) >= 0.8*rail {
                if x[i] == x[i-1] && x[i] == x[i-2] && x[i] == x[i-3] {
                    clipped = true; break
                }
            }
        }
        return (10 * log10(max(1e-20, s) / max(1e-20, n)), clipped)
    }
    /// Indice del diretto esplicito, non necessariamente il massimo della IR.
    public static func peaks(_ ir: [Double], rate: Double, direct: Int = 0,
                             thresholdDB: Double = -24, separationMS: Double = 0.7) throws -> [Peak] {
        guard ir.indices.contains(direct), abs(ir[direct]) > 1e-12, ir.allSatisfy(\.isFinite),
              (1000...384000).contains(rate), separationMS > 0, thresholdDB.isFinite else { throw Failure.noDirect }
        let v = ir.map { abs($0) }, limit = v[direct] * pow(10, thresholdDB / 20)
        var ids = [direct]
        let end = min(v.count - 1, direct + Int(0.08 * rate) + 1)
        if end > direct + 1 {
            for i in (direct + 1)..<end where v[i] >= limit && v[i] > v[i-1] && v[i] >= v[i+1] { ids.append(i) }
        }
        return ids.indices.dropFirst().map { j in
            let i = ids[j]
            let gap = min(i - ids[j-1], j+1 < ids.count ? ids[j+1] - i : Int.max)
            return Peak(sample: i, delayMS: 1000 * Double(i - direct) / rate,
                        relativeDB: 20 * log10(v[i] / v[direct]), close: Double(gap) * 1000 < separationMS * rate,
                        overlapsDirect: Double(i-direct) * 1000 < separationMS * rate)
        }
    }
    /// IR già tagliata al diretto, eventualmente filtrata in banda.
    public static func decay(_ ir: [Double], rate: Double) throws -> Decay {
        guard (1000...384000).contains(rate), ir.count >= Int(rate * 0.15),
              ir.allSatisfy(\.isFinite) else { throw Failure.invalidInput }
        let power = ir.map { $0 * $0 }, block = Int(rate / 100), count = ir.count / block
        var bins = [Double]()
        for j in 0..<count {
            let p = power[(j*block)..<((j+1)*block)].reduce(0,+) / Double(block)
            bins.append(p)
        }
        guard let top = bins.max(), top > 1e-20 else { throw Failure.noDirect }
        let tail = max(3, count / 10)
        let noise = max(top * 1e-14, bins.suffix(tail).sorted()[tail/2])
        // Incrocio prudente: tre blocchi consecutivi sotto rumore + 3 dB.
        var stop = count
        let peak = bins.firstIndex(of: top) ?? 0
        if peak < count - 2 {
            for j in peak..<(count - 2) where bins[j..<(j+3)].allSatisfy({ $0 <= 2 * noise }) {
                stop = j; break
            }
        }
        let cut = stop * block
        var db = [Double](repeating: 0, count: cut), sum = 0.0
        for i in (0..<cut).reversed() { sum += power[i]; db[i] = sum }
        guard sum > 0 else { throw Failure.noDirect }
        for i in db.indices { db[i] = 10 * log10(max(1e-20,db[i] / sum)) }
        func regression(_ start: Double, _ end: Double) -> (Double, Double)? {
            guard 10 * log10(top / noise) >= end + 10,
                  let a = db.firstIndex(where: { $0 <= -start }),
                  let b = db.firstIndex(where: { $0 <= -end }),
                  b - a >= 10, cut - b >= max(block, (b-a)/3) else { return nil }
            let mid = 0.5 * Double(a+b), mean = db[a...b].reduce(0,+) / Double(b-a+1)
            var xy = 0.0, xx = 0.0, yy = 0.0
            for i in a...b {
                let x = Double(i) - mid, y = db[i] - mean
                xy += x*y; xx += x*x; yy += y*y
            }
            guard xy < 0, yy > 0 else { return nil }
            let r2 = xy * xy / (xx * yy)
            guard r2 >= 0.95 else { return nil }
            return (-60 * xx / (rate * xy), min(1,r2))
        }
        func fit(_ a: Double, _ b: Double) -> Fit? {
            guard let base = regression(a,b), let left = regression(a+1,b),
                  let right = regression(a,b-1) else { return nil }
            let lo = min(base.0,min(left.0,right.0)), hi = max(base.0,max(left.0,right.0))
            guard let start = db.firstIndex(where: { $0 <= -a }),
                  let end = db.firstIndex(where: { $0 <= -b }), end-start >= 31 else { return nil }
            let length = end-start+1
            var estimates = [Double]()
            for group in 0..<8 {
                let skip = (group*length/8)..<((group+1)*length/8)
                var sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0
                for j in 0..<length where !skip.contains(j) {
                    let x = Double(j), y = db[start+j]
                    sx += x; sy += y; sxx += x*x; sxy += x*y
                }
                let n = Double(length-skip.count)
                let cov = sxy - sx*sy/n
                guard cov < 0 else { return nil }
                estimates.append(-60 * (sxx - sx*sx/n) / (rate * cov))
            }
            let mean = estimates.reduce(0,+)/8
            let ss = estimates.reduce(0.0) { $0 + ($1-mean)*($1-mean) }
            let margin = 2.365 * sqrt(0.875 * ss)
            let band = max(0,base.0-margin)...(base.0+margin)
            let slope = -60.0 / (rate * base.0)
            let center = Double(length-1) / 2
            let level = db[start...end].reduce(0,+) / Double(length)
            let residual = (0..<length).map { j -> Double in
                db[start+j] - level - slope * (Double(j)-center)
            }
            let energy = residual.reduce(0.0) { $0 + $1*$1 }
            func rho(_ lag: Int) -> Double? {
                guard energy > 1e-20 * Double(length) else { return nil }
                var cross = 0.0
                for j in lag..<length { cross += residual[j]*residual[j-lag] }
                return cross / energy
            }
            return Fit(seconds: base.0, rSquared: base.1, range: lo...hi, approximate95: band,
                       residualLag1: rho(1), residualBlockLag: rho(length/8), blockSamples: length/8)
        }
        return Decay(curveDB: db, cutoffSeconds: Double(cut)/rate, noisePower: noise,
                     edt: fit(0,10), rt20: fit(5,25), rt30: fit(5,35))
    }
}

extension SweepDSP {
    /// Spettro relativo, su griglia FFT densa. Conserva i bin originali per il fit locale.
    public static func bass(_ ir: [Double], rate: Double, profile: Profile,
                            correction: ((Double) -> Double?)? = nil) throws -> [(hz:Double,db:Double)] {
        guard rate >= 8000, rate <= 192000, ir.count >= Int(rate*0.25) else { throw Failure.invalidInput }
        let length = min(ir.count,Int(rate*4))
        var n = 1
        while n < Int(rate*4) { n *= 2 }
        var a = Array(ir.prefix(length)) + [Double](repeating:0,count:n-length)
        let fade = min(length/4,Int(rate*0.05))
        for i in 0..<fade { a[length-1-i] *= 0.5-0.5*cos(.pi*Double(i)/Double(fade)) }
        var b = [Double](repeating:0,count:n)
        fft(&a,&b,inverse:false)
        var out = [(Double,Double)]()
        for i in 1...Int(200*Double(n)/rate) {
            let f = rate*Double(i)/Double(n)
            if f < 20 || profile.masked(hz:f) { continue }
            var value = 20*log10(max(1e-12,hypot(a[i],b[i])))
            if let correction {
                guard let db = correction(f) else { continue }
                value += db
            }
            out.append((f,value))
        }
        return out
    }
}
