import Foundation

/// Campo diretto delle casse su tutto il piano. Cambiare x/y della testa non cambia le sorgenti.
final class SeatField {
    private let lock = NSLock()
    private var cache: (Project,Tones,[Double],LFOverlay?)?
    static let shared = SeatField()

    static func refine(_ levels: [Double]) -> [Double] {
        let f = Sim.freqs
        guard levels.count == f.count else { return f }
        var grid = Set(f)
        for i in 1..<(f.count-1) {
            let a = levels[i]-levels[i-1], b = levels[i+1]-levels[i]
            guard a*b < 0 else { continue }
            for k in -3...3 where k != 0 {
                grid.insert(f[i]*pow(f[i+1]/f[i],Double(k)/4))
            }
        }
        return grid.sorted()
    }

    private func field(_ p: Project,_ overlay: LFOverlay?) -> (Tones,[Double])? {
        var key = p
        key.ear = Pt(x:0,y:0)
        lock.lock(); defer { lock.unlock() }
        if let (k,t,f,o) = cache, k == key, o == overlay { return (t,f) }
        guard let coarse = Wave.tones(p,overlay:overlay) else { return nil }
        let grid = Self.refine(Sim.freqs.indices.compactMap { coarse.db(p.ear,$0) })
        guard let t = grid.count == Sim.nf ? coarse : Wave.tones(p,frequencies:grid,overlay:overlay) else { return nil }
        cache = (key,t,grid,overlay)
        return (t,grid)
    }

    func best(_ p: Project,overlay: LFOverlay? = nil) -> (position: Pt, bins: Int, improvement: Double)? {
        guard let (t,grid) = field(p,overlay) else { return nil }
        func cost(_ pt: Pt) -> Double? {
            guard p.room.contains(pt.x,pt.y) else { return nil }
            let levels = grid.indices.compactMap { t.db(pt,$0) }
            guard levels.count == grid.count else { return nil }
            let avg = levels.reduce(0,+)/Double(levels.count)
            return sqrt(levels.reduce(0.0) { $0+($1-avg)*($1-avg) }/Double(grid.count))
        }
        func score(_ pt: Pt) -> Double? {
            let samples = [pt,Pt(x:pt.x-0.1,y:pt.y),Pt(x:pt.x+0.1,y:pt.y)]
            let costs = samples.compactMap(cost)
            return costs.count == 3 ? costs.max() : nil
        }
        guard let start = score(p.ear) else { return nil }
        var point = p.ear, lowest = start
        for step in [0.20,0.10,0.05,0.02] {
            let center = point
            for i in -2...2 { for j in -2...2 {
                let v = Pt(x:center.x+Double(i)*step,y:center.y+Double(j)*step)
                guard hypot(v.x-p.ear.x,v.y-p.ear.y) <= 0.6, let s = score(v), s < lowest else { continue }
                point = v; lowest = s
            } }
        }
        return (point,grid.count,start-lowest)
    }
}
