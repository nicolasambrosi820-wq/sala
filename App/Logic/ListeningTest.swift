import Foundation

enum ListeningTest {
    static func rms(_ pair: ([Float],[Float])) -> Double {
        let n = pair.0.count+pair.1.count
        guard n > 0 else { return 0 }
        var sum = 0.0
        for v in pair.0 { sum += Double(v)*Double(v) }
        for v in pair.1 { sum += Double(v)*Double(v) }
        return sqrt(sum/Double(n))
    }
    static func prepare(_ buffers: [([Float],[Float])], mono: Bool, match: Bool) -> [([Float],[Float])] {
        var result = buffers
        if mono {
            for i in buffers.indices {
                let x = zip(buffers[i].0,buffers[i].1).map { ($0+$1)*0.5 }
                result[i] = (x,x)
            }
        }
        if match && result.count >= 3 {
            let a = rms(result[1]), b = rms(result[2])
            guard min(a,b) > 1e-8 else { return result }
            let loud = a > b ? 1 : 2
            let gain = Float(min(a,b)/max(a,b))
            result[loud] = (result[loud].0.map { $0*gain },result[loud].1.map { $0*gain })
        }
        return result
    }
}
