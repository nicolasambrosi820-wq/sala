import Foundation

extension Room {
    // Split only decorated walls at actual edges. A hole replaces the wall,
    // a panel replaces its footprint. Overlapping panels use the larger alpha.
    func resolved(_ treatment: [Pad], _ cuts: [Pad]) -> [Pad] {
        if treatment.isEmpty && cuts.isEmpty { return [] }
        var result = [Pad]()
        for i in poly.indices {
            let l = length(i)
            let rows = (treatment + cuts).filter { $0.wall == i && $0.s1 > 0 && $0.s0 < l && $0.z1 > 0 }
            if rows.isEmpty { continue }
            let xs = Set(rows.flatMap { [max(0, $0.s0), min(l, $0.s1)] }).sorted()
            for (a,b) in zip(xs,xs.dropFirst()) where b > a {
                let active = rows.filter { $0.s0 < b && $0.s1 > a }
                let zs = Set(active.flatMap { [max(0, $0.z0), $0.z1] }).sorted()
                for (u,v) in zip(zs,zs.dropFirst()) where v > u {
                    let patch = active.filter { $0.z0 < v && $0.z1 > u }
                    guard let alpha = patch.map(\.a).max() else { continue }
                    let opening = cuts.first { $0.wall == i && $0.s0 < b && $0.s1 > a && $0.z0 < v && $0.z1 > u }
                    result.append(Pad(wall:i, s0:a, s1:b, z0:u, z1:v, a:opening?.a ?? alpha))
                }
            }
        }
        return result
    }

    var roofArea: Double {
        guard ceiling.kind != .flat else { return area }
        let b = bounds
        let span = max(0.01,ceiling.alongX ? b.x1-b.x0 : b.y1-b.y0)
        let rise = abs(ceiling.high-ceiling.low)
        if ceiling.kind != .press { return area*hypot(1,rise*(ceiling.kind == .gable ? 2 : 1)/span) }
        let y = b.y0+0.66*(b.y1-b.y0)
        // Clip the footprint at the end of the sloping section.
        var lower = [Pt]()
        for i in poly.indices {
            let a = poly[i], q = poly[next(i)]
            if a.y <= y { lower.append(a) }
            if (a.y <= y) != (q.y <= y) {
                lower.append(Pt(x:a.x+(q.x-a.x)*(y-a.y)/(q.y-a.y),y:y))
            }
        }
        var portion = self
        portion.poly = lower
        return area + portion.area*(hypot(1,rise/max(0.01,y-b.y0))-1)
    }

    func envelope(_ k: Int) -> (surface: Double, absorption: Double) {
        func material(_ m: Mat) -> Double { k == 0 ? m.soaked(damp) : m.bands[k] }
        let base = area
        let roof = roofArea
        var total = base + roof, absorbed = base * material(floor) + roof * material(top)
        let treatment = regions { k == 0 && $0.testedBands == nil ? $0.low : $0.part(k) }
        let cuts = openings.map { o in
            Pad(wall:o.wall, s0:o.s-o.w/2, s1:o.s+o.w/2, z0:o.z, z1:o.z+o.h, a:k == 0 ? o.alpha : o.band(k))
        }
        let blocks = resolved(treatment, cuts)
        for i in poly.indices {
            let l = length(i), alpha = material(walls.indices.contains(i) ? walls[i] : .muro)
            func patch(_ a: Double, _ b: Double, _ bottom: Double, _ top: Double) -> Double {
                if ceiling.kind == .flat { return (b-a) * max(0, min(top,ceiling.high)-bottom) }
                var sum = 0.0
                for j in 0..<16 {
                    let p = onWall(i, a + (b-a)*(Double(j)+0.5)/16)
                    sum += max(0, min(top,height(p.x,p.y))-bottom)
                }
                return sum * (b-a) / 16
            }
            let size = patch(0,l,0,.infinity)
            total += size
            absorbed += size * alpha
            for q in blocks where q.wall == i { absorbed += patch(q.s0,q.s1,q.z0,q.z1) * (q.a-alpha) }
        }
        return (total,absorbed)
    }

    // Comparison for an empty diffuse enclosure only. Never feed object
    // equivalent areas into the logarithm.
    func eyring(_ k: Int) -> Double? {
        let (s,a) = envelope(k)
        guard a > 0, a < s, volume > 0 else { return nil }
        return 0.161 * volume / (-s * log1p(-a/s) + 4 * Bands.air[k] * volume)
    }
}

enum RoomAudit {
    struct Mode {
        let order: [Int]
        let hz, coupling, low, high: Double
        var dimensions: Int { order.filter { $0 > 0 }.count }
    }

    static func modes(_ p: Project, limit: Double = 200, tolerance: Double = 0.02) -> [Mode] {
        let r = p.room, b = r.bounds, c = r.soundSpeed
        let w = b.x1-b.x0, d = b.y1-b.y0, h = r.ceiling.high
        guard r.ceiling.kind == .flat, r.poly.count == 4, abs(r.area-w*d) < 0.00001,
              [w,d,h].allSatisfy({ $0 > 0.1 && $0 <= 40 }), limit > 0, limit <= 250 else { return [] }
        let margin = min(0.09,max(0,tolerance))
        var out = [Mode]()
        let sources = p.speakers.indices.map { n in
            SIMD3(p.speakers[n].x-b.x0, p.speakers[n].y-b.y0, p.base(.speaker(n)) + p.speaker.h*0.0006)
        }
        let ear = SIMD3(p.ear.x-b.x0,p.ear.y-b.y0,p.earZ)
        for i in 0...Int(2*w*limit/c) {
            for j in 0...Int(2*d*limit/c) {
                for k in 0...Int(2*h*limit/c) where i+j+k > 0 {
                    let x = Double(i), y = Double(j), z = Double(k)
                    func frequency(_ delta: Double) -> Double {
                        let a = x/(w+delta), b = y/(d+delta), e = z/(h+delta)
                        return c/2 * sqrt(a*a+b*b+e*e)
                    }
                    let f = frequency(0)
                    if f > limit { break }
                    func shape(_ v: SIMD3<Double>) -> Double {
                        cos(.pi*x*v.x/w) * cos(.pi*y*v.y/d) * cos(.pi*z*v.z/h)
                    }
                    let gain = sources.map { abs(shape($0)*shape(ear)) }.max() ?? 0
                    out.append(Mode(order:[i,j,k], hz:f, coupling:gain, low:frequency(margin), high:frequency(-margin)))
                }
            }
        }
        return out.sorted { $0.hz < $1.hz }
    }

    struct Zone {
        let wall: Int
        let start, end, bottom, top: Double
        let blocked: Bool
    }
    static func coverage(_ p: Project, radius: Double) -> [Zone] {
        var echoes = [Echo]()
        let r = p.room
        var seats = [p.ear] + p.places
        for a in [-radius,radius] {
            for b in [-radius,radius] { seats.append(Pt(x:p.ear.x+a,y:p.ear.y+b)) }
        }
        for at in seats where r.contains(at.x,at.y) {
            var q = p
            q.ear = at
            echoes += Wave.echoes(q).filter { $0.dirty }
        }
        var zones = [Zone]()
        for i in r.poly.indices {
            let hits = echoes.filter { $0.wall == i }
            guard !hits.isEmpty else { continue }
            let x = hits.map(\.along), y = hits.map { $0.hit.z }
            let a = max(0,(x.min() ?? 0)-0.1), b = min(r.length(i),(x.max() ?? 0)+0.1)
            let z = max(0,(y.min() ?? 0)-0.1), t = min(r.ceiling.high,(y.max() ?? 0)+0.1)
            let conflict = r.holes.contains { $0.wall == i && $0.s1 > a && $0.s0 < b && $0.z1 > z && $0.z0 < t }
            if b > a && t > z { zones.append(Zone(wall:i,start:a,end:b,bottom:z,top:t,blocked:conflict)) }
        }
        return zones
    }

    static func deviation(_ measured: [Double], _ predicted: [Double]) -> Double? {
        guard measured.count == Audio.mf.count, predicted.count == Sim.nf,
              measured.allSatisfy({ $0.isFinite }), predicted.allSatisfy({ $0.isFinite }) else { return nil }
        let m = Learn.onSim(measured)
        let offset = Audio.level(Sim.freqs,m) - Audio.level(Sim.freqs,predicted)
        let error = Sim.freqs.indices.filter { Sim.freqs[$0] >= 20 }.map { m[$0]-predicted[$0]-offset }
        return sqrt(error.reduce(0.0) { $0 + $1*$1 } / Double(error.count))
    }
}

extension Curve {
    struct Spatial {
        var frequency, energyMean, sigma: Double
    }
    var spatial: [Spatial] {
        let rows = ([sum]+side).filter { $0.count == Sim.nf }
        guard !rows.isEmpty else { return [] }
        let count = Double(rows.count)
        return Sim.freqs.indices.map { i in
            let values = rows.map { $0[i] }
            let mean = values.reduce(0,+)/count
            let variance = values.reduce(0.0) { $0 + ($1-mean)*($1-mean) } / count
            let peak = values.max() ?? 0
            let power = values.reduce(0.0) { $0 + pow(10.0,($1-peak)/10) } / count
            return Spatial(frequency:Sim.freqs[i],energyMean:peak+10*log10(power),sigma:sqrt(variance))
        }
    }

    // The existing displacement penalty is added by optimized(). Keep
    // main seat priority while rejecting narrow improvements in the centre.
    var placementCost: Double {
        guard !side.isEmpty else { return flat }
        let bins = spatial.filter { $0.frequency >= 25 && $0.frequency <= 120 }
        let scatter = bins.map(\.sigma).reduce(0,+)/Double(max(1,bins.count))
        let worst = side.map { Audio.flatness($0) }.max() ?? flat
        return flat + 0.25*max(0,worst-flat) + 0.25*scatter
    }
}

extension RoomAudit {
    struct TrialRange { let low, median, high: Double }
    // Local uncertainty, no re-meshing. Same draws for each layout.
    static func perturb(_ p: Project, _ solution: Solution, meters: Double) -> TrialRange? {
        guard meters > 0, !p.speakers.isEmpty else { return nil }
        var state: UInt64 = 24571
        func sample() -> Double {
            state = (state &* 1664525 &+ 1013904223) & 0xffffffff
            return (Double(state)/2147483648.0-1)*meters
        }
        let g = p.gains()
        var values = [Double]()
        for _ in 0..<64 {
            var q = p
            for i in q.speakers.indices {
                q.speakers[i].x += sample()
                q.speakers[i].y += sample()
            }
            guard q.speakers.allSatisfy({ p.room.contains($0.x,$0.y) }) else { continue }
            let a = solution.tone(q.speakerSpot(solution))
            let sub = solution.tone(p.subs.indices.flatMap { p.subSpot(solution,$0) })
            let curve = Sim.freqs.indices.map { i -> Double in
                let c = a[i] * g.main[i] + sub[i] * g.sub[i]
                return dB(c.abs*g.eq[i])
            }
            values.append(Audio.flatness(curve))
        }
        guard values.count >= 40 else { return nil }
        values.sort()
        let n = values.count-1
        return TrialRange(low:values[n/10],median:values[n/2],high:values[9*n/10])
    }
}

extension Room {
    // Reject unsuitable automatic placements. A manually entered assembly
    // still replaces the wall even if its model predicts higher reverberation.
    func suitableTreatment(_ q: AcousticPanel) -> Bool {
        guard poly.indices.contains(q.wall) else { return false }
        let targets = q.kind.corner ? [q.wall,(q.wall+poly.count-1)%poly.count] : [q.wall]
        let low = q.low, mid = q.part(2)
        return targets.allSatisfy { i in
            let m: Mat = walls.indices.contains(i) ? walls[i] : .muro
            return low >= m.soaked(damp) && mid >= m.mid
        }
    }
}

extension RoomAudit {
    struct Comparison {
        let trainingCount: Int
        let before, after: Double
        let at: Pt
    }
    static func split(_ p: Project,_ takes: [Take]) -> (training:[Take],test:Take)? {
        let setup = MeasurementSetup(p)
        let valid = takes.filter {
            $0.setup == setup && $0.spots != nil && $0.holds(p) && $0.data.count == Audio.mf.count
                && $0.data.allSatisfy({ $0.isFinite }) && p.room.contains($0.ear.x,$0.ear.y)
        }
        guard let last = valid.last(where: { $0.role == .verifica_oos }) ?? valid.last(where: { $0.trains }) else { return nil }
        let training = valid.filter { $0.trains && $0.acquisitionID != last.acquisitionID && hypot($0.ear.x-last.ear.x,$0.ear.y-last.ear.y) >= 0.35 }
        guard !training.isEmpty else { return nil }
        return (Array(training.suffix(3)),last)
    }
    static func validate(_ p: Project, _ takes: [Take]) -> Comparison? {
        guard let pair = split(p,takes), !p.eqOn else { return nil }
        var q = p
        q.room.damp = 1; q.low = 1
        guard let fit = Learn.fit(q,pair.training) else { return nil }
        let held = pair.test
        q.ear = held.ear; q.earZ = held.z
        guard let a = Sim.solve(q), let pre = deviation(held.data,q.curve(a).sum) else { return nil }
        q.room.damp = fit.damp; q.low = fit.low
        if let w = fit.walls { q.room.walls = w }
        guard let b = Sim.solve(q), let post = deviation(held.data,q.curve(b).sum) else { return nil }
        return Comparison(trainingCount:pair.training.count,before:pre,after:post,at:held.ear)
    }
}

extension RoomAudit {
    struct Peak {
        let hz, lower, upper: Double
        var q: Double { hz/(upper-lower) }
        var t60: Double { 2.2*q/hz }
    }
    static func isolated(_ info: ImpulseDetail) -> [Peak] {
        let points = info.points
        guard points.count > 6, info.binHz > 0 else { return [] }
        var found = [Peak]()
        for i in 2..<(points.count-2) where points[i].frequency <= 200 {
            let v = points[i].db
            guard v > points[i-1].db, v > points[i+1].db, points[i].phase != nil else { continue }
            func crossing(_ direction: Int) -> Double? {
                var j = i
                while points.indices.contains(j+direction) {
                    let a = points[j], b = points[j+direction]
                    guard b.phase != nil, b.db <= a.db else { return nil }
                    if b.db <= v-3 {
                        return a.frequency + (b.frequency-a.frequency)*(a.db-v+3)/(a.db-b.db)
                    }
                    j += direction
                }
                return nil
            }
            guard let l = crossing(-1), let h = crossing(1), h-l >= 3*info.binHz else { continue }
            let peak = Peak(hz:points[i].frequency,lower:l,upper:h)
            if peak.q >= 3 { found.append(peak) }
        }
        return found
    }

    struct Flutter {
        let wall, opposite: Int
        let ms: Double
    }
    static func flutter(_ p: Project) -> [Flutter] {
        let r = p.room, patches = r.resolved(r.pads(\.hush),r.veils)
        // Screen opposite walls along the normal through the listener.
        // This is a geometric warning, not a measured echo train.
        var out = [Flutter]()
        func hard(_ i: Int, _ pos: Double) -> Bool {
            let alpha = r.walls.indices.contains(i) ? r.walls[i].mid : Mat.muro.mid
            return (patches.first { $0.wall == i && pos >= $0.s0 && pos <= $0.s1 && p.earZ >= $0.z0 && p.earZ <= $0.z1 }?.a ?? alpha) < 0.2
        }
        for i in r.poly.indices {
            let a = r.poly[i], b = r.poly[r.next(i)], d = r.length(i)
            guard d > 0.5 else { continue }
            let tx = (b.x-a.x)/d, ty = (b.y-a.y)/d
            let x = Sim.along(p.ear.x,p.ear.y,a,b)
            guard x > 0, x < d, hard(i,x) else { continue }
            for j in r.poly.indices where j > i {
                let c = r.poly[j], e = r.poly[r.next(j)], w = r.length(j)
                guard w > 0.5, (tx*(e.x-c.x)+ty*(e.y-c.y))/w < -0.9998 else { continue }
                let y = Sim.along(p.ear.x,p.ear.y,c,e)
                guard y > 0, y < w, hard(j,y) else { continue }
                let start = r.onWall(i,x), end = r.onWall(j,y)
                let distance = hypot(end.x-start.x,end.y-start.y)
                guard distance > 0.5 else { continue }
                let inside = (1..<20).allSatisfy { n in
                    let k = Double(n)/20
                    return r.contains(start.x+k*(end.x-start.x),start.y+k*(end.y-start.y))
                }
                if inside { out.append(Flutter(wall:i,opposite:j,ms:2000*distance/r.soundSpeed)) }
            }
        }
        return out
    }
}
