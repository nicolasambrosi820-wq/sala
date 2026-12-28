import Foundation

/// The C kernel accepts four taps per receiver. Sum partial complex pressures before dB.
struct ContinuousEar {
    let taps: [(Int32,Float)]
    init?(_ g:Sim.Grid,_ p:Project) {
        let x = p.ear.x, y = p.ear.y, z = p.earZ
        guard !g.cells.isEmpty, x.isFinite,y.isFinite,z.isFinite else { return nil }
        let xyz = [x-g.x0,y-g.y0,z]
        let extent = [g.sx*Double(g.nx),g.sy*Double(g.ny),g.sz*Double(g.nz)]
        guard xyz.indices.allSatisfy({ xyz[$0] >= -1e-6 && xyz[$0] <= extent[$0]+1e-6 }) else { return nil }
        var weights = [Int32:Float]()
        for (i,w) in g.spread(x,y,z) { weights[i,default:0] += w }
        let sum = weights.values.reduce(0,+)
        guard sum.isFinite, abs(sum-1) < 0.001 else { return nil }
        taps = weights.keys.sorted().compactMap { i in
            let w = weights[i]! / sum
            return w == 0 ? nil : (i,w)
        }
    }
    func response(_ g:Sim.Grid,_ src:[(Int32,Float)],_ f:[Double]) -> (re:[Float],im:[Float])? {
        var rec = [Sim.Ear]()
        for start in stride(from:0,to:taps.count,by:4) {
            var v = taps[start..<min(start+4,taps.count)].map { (Int($0.0),Double($0.1)) }
            while v.count < 4 { v.append((0,0.0)) }
            rec.append(Sim.Ear(v))
        }
        guard !rec.isEmpty, let raw = Sim.run(g,from:src,to:rec,frequencies:f) else { return nil }
        var re = [Float](repeating:0,count:f.count), im = re
        for j in rec.indices { for i in f.indices {
            re[i] += raw.re[j*f.count+i]; im[i] += raw.im[j*f.count+i]
        }}
        return (re,im)
    }
    func trace(_ g:Sim.Grid,_ src:[[(Int32,Float)]],every:Int,into out:inout [Float]) -> Double {
        var raw = [Float](repeating:0,count:taps.count*out.count)
        let dt = Wave.movie(g,src,taps.map { $0.0 },every:every,frames:out.count,&raw)
        guard dt > 0 else { return 0 }
        for i in out.indices {
            var v:Float = 0
            for j in taps.indices { v += raw[i*taps.count+j]*taps[j].1 }
            out[i] = v
        }
        return dt
    }
}
