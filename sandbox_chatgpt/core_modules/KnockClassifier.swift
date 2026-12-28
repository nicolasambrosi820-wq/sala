import Foundation

/// Un asse normale alla parete, campionamento uniforme, accelerazione in g.
public enum KnockClassifier {
    public enum Label: String { case probabile_rigida, probabile_cava_leggera, inconcludente }
    public struct Result {
        public let label: Label
        public let confidence, nyquistHz: Double
        public let acceptedSamples: [Int]
        public let tailRatios: [Double]
        public let rejected: Int
        public let notes: [String]
    }
    public static func classify(_ samples: [Double], rate: Double = 100, railG: Double = 2) -> Result {
        let nyquist = rate.isFinite && rate > 0 ? rate / 2 : 0
        var hits = [Int](), ratios = [Double](), rejected = 0, notes = [String]()
        func result(_ label: Label = .inconcludente, _ score: Double = 0) -> Result {
            Result(label: label, confidence: score, nyquistHz: nyquist, acceptedSamples: hits,
                   tailRatios: ratios, rejected: rejected, notes: notes)
        }
        guard (80...400).contains(rate), railG.isFinite, railG > 0,
              samples.count >= Int(rate), samples.allSatisfy(\.isFinite) else {
            notes.append("Finestra, scala o frequenza invalida"); return result()
        }
        let pre = Int(0.2 * rate), base = samples.prefix(pre).sorted()[pre/2]
        let x = samples.map { abs($0 - base) }
        let floor = max(0.002, 1.4826 * x.prefix(pre).sorted()[pre/2])
        let trigger = max(0.06, 8 * floor)
        var candidates = [Int](), i = pre
        while i < x.count {
            let nearby = candidates.last.map { i - $0 < Int(0.16 * rate) ? 0.35*x[$0] : 0 } ?? 0
            if x[i] < max(trigger,nearby) { i += 1; continue }
            let end = min(i + Int(0.04*rate), x.count)
            var k = i
            for j in i..<end where x[j] > x[k] { k = j }
            candidates.append(k)
            i = k + Int(0.04*rate)
            while i < x.count && x[i] > 0.3*x[k] { i += 1 }
        }
        for j in candidates.indices {
            let k = candidates[j]
            let a = k - Int(0.02*rate), b = k + Int(0.16*rate)
            let prev = j > 0 && Double(k-candidates[j-1]) < 0.35*rate
            let next = j+1 < candidates.count && Double(candidates[j+1]-k) < 0.35*rate
            if prev || next || b > x.count || samples[a..<b].contains(where: { abs($0) >= 0.98*railG }) {
                rejected += 1; notes.append("Colpo vicino, saturo o incompleto a \(k)"); continue
            }
            let t = k + Int(0.03*rate)
            let power = x[t..<b].reduce(0.0) { $0 + $1*$1 } / Double(b-t)
            hits.append(k); ratios.append(sqrt(max(0,power-floor*floor))/x[k])
        }
        guard ratios.count >= 2, let lo = ratios.min(), let hi = ratios.max(), hi-lo <= 0.08 else {
            notes.append("Servono almeno due colpi coerenti"); return result()
        }
        let confidence = min(0.8, 0.55 + 0.08*Double(hits.count) - 2*(hi-lo))
        if hi <= 0.045 { return result(.probabile_rigida, confidence) }
        if lo >= 0.12 { return result(.probabile_cava_leggera, confidence) }
        notes.append("Coda intermedia"); return result()
    }
}
