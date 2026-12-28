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
        let coords = [xyz[0]/g.sx+0.5,xyz[1]/g.sy+0.5,xyz[2]/g.sz+0.5]
        let base = coords.map { Int(floor($0)) }
        let frac = coords.map { $0-floor($0) }
        var weights = [Int32:Float]()
        for mask in 0..<8 {
            let d = [mask&1,(mask>>1)&1,(mask>>2)&1]
            let id = g.id(base[0]+d[0],base[1]+d[1],base[2]+d[2])
            guard g.index.indices.contains(id), g.index[id]>=0 else { continue }
            var w=1.0
            for k in 0..<3 { w *= d[k]==0 ? 1-frac[k] : frac[k] }
            if w>0 { weights[g.index[id]]=Float(w) }
        }
        // Follow only connected fluid cells in the local stencil, including thin barriers.
        guard let seed=weights.keys.sorted().max(by:{ weights[$0]! < weights[$1]! }) else { return nil }
        var open=[seed], reached=Set([seed])
        while let cell=open.popLast() {
            for j in 0..<6 {
                let other=g.nb[Int(cell)*6+j]
                if weights[other] != nil && reached.insert(other).inserted { open.append(other) }
            }
        }
        weights = weights.filter { reached.contains($0.key) }
        let sum = weights.values.reduce(0,+)
        guard sum.isFinite, sum>1e-8 else { return nil }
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
