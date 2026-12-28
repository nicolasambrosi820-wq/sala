import Foundation

enum TrialChannel: String, Codable, CaseIterable {
    case left = "L", right = "R", sub = "Sub", pair = "L+R", all = "L+R+Sub"
    var source: Int? { self == .left ? 0 : (self == .right ? 1 : nil) }
}
struct TrialPoint: Codable, Equatable {
    let name: String
    let role: CaptureRole
    let x,y: Double
    static func plan(precise: Bool) -> [TrialPoint] {
        let base = TrialPoint(name:"P0",role:.taratura,x:0,y:0)
        var points = [base,TrialPoint(name:"P1",role:.taratura,x:-0.35,y:0)]
        if precise { points.append(TrialPoint(name:"P2",role:.taratura,x:0.35,y:0)) }
        points.append(TrialPoint(name:precise ? "P3" : "P2",role:.verifica_oos,x:0,y:0.4))
        if precise {
            points.append(TrialPoint(name:"P4",role:.verifica_oos,x:0,y:-0.4))
            points.append(TrialPoint(name:"P0 replica",role:.ripetibilita,x:0,y:0))
        }
        points.append(TrialPoint(name:"P0 + cassa 30 cm",role:.verifica_oos,x:0,y:0))
        return points
    }
}
struct TrialRow: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    let session: UUID
    let point: TrialPoint
    let channel: TrialChannel
    let moved: Bool
    let phone: Bool
    var rate: Double
    var precise = true, external = false, rew = false
    var angle = 0
    var firstHz, stepHz: Double?
    var unstable = false
    var source = ""
    var error: String?
    var snr, ppm, latency, directSeconds: Double?
    var peaks = [Double](), arrivals = [Double](), levels = [Double]()
    var predicted = [Double](), expectedMS = [Double]()
    var summaries = [String]()
    var t20: Double?
    var bassT20: Double?
    var micOffsetZ: Double?
    var setup118: Setup118?
    var amplifierMode: AmpMode118?
    var modalRatios: [String:Double]?
    var check: LFCheck?
    var ready = false
    var reliable: Bool { ready && error == nil && (snr ?? 0) >= 25 }
    var trains: Bool { reliable && !moved && point.role == .taratura }
}
enum FieldTrial {
    struct Pair {
        let reference,observed: Double
        var percent: Double { 100*abs(reference-observed)/observed }
    }
    static func match(_ expected: [Double],_ measured: [Double],time: Bool = false) -> [Pair] {
        var pool = measured.filter { $0 > 0 && $0.isFinite }
        var result = [Pair]()
        for x in expected where x > 0 {
            guard let i = pool.indices.min(by:{ abs(pool[$0]-x) < abs(pool[$1]-x) }),
                  abs(pool[i]-x) <= (time ? 2 : 0.15*x) else { continue }
            result.append(Pair(reference:x,observed:pool.remove(at:i)))
        }
        return result
    }
    static func median(_ xs: [Double]) -> Double? {
        let v = xs.sorted()
        return v.isEmpty ? nil : (v[(v.count-1)/2]+v[v.count/2])/2
    }
    static func wall(_ room:Room, index:Int, light:Bool, confirmed:Bool) -> Room {
        var copy = room
        guard confirmed, copy.walls.indices.contains(index) else { return copy }
        copy.walls[index] = light ? .gesso : .muro
        return copy
    }
}

struct LFOverlay: Codable, Equatable {
    var ids = [UUID]()
    var stretch = [1.0,1.0,1.0]
    var loss = 1.0
    var groups = [1.0,1.0,1.0]
    var changed: Bool { loss != 1 || groups.contains { $0 != 1 } || stretch.contains { $0 != 1 } }

    static func fit(_ p:Project,_ rows:[TrialRow], priorT:Double?) -> LFOverlay {
        var o = LFOverlay()
        var train = [TrialRow]()
        for r in rows.sorted(by: { $0.date > $1.date }) where r.trains && ["P0","P1","P2"].contains(r.point.name) {
            if let a = train.first, a.session != r.session || a.channel != r.channel || a.phone != r.phone { continue }
            if !train.contains(where: { $0.point.name == r.point.name }) { train.append(r) }
        }
        guard train.count >= 2 else { return o }
        if let r = train.first(where: { $0.point.name == "P0" }), let t = r.bassT20, !r.unstable,
           (r.snr ?? 0) >= 35, let priorT, priorT > 0, t > 0, (0.5...2).contains(priorT/t) {
            o.loss = min(1.3,max(0.75,sqrt(priorT/t)))
            o.ids = [r.id]
        }
        let b = p.room.bounds
        let lengths = [b.x1-b.x0,b.y1-b.y0,p.room.ceiling.high]
        let modes = RoomAudit.modes(p,limit:210)
        var losses = [Int:Double]()
        for axis in 0..<3 {
            var axisLoss = [Double]()
            var ratios = [Double]()
            for m in modes where m.dimensions == 1 && m.order[axis] > 0 && m.hz <= 200 {
                let tol = min(0.025,0.08/lengths[axis])
                guard !modes.contains(where: { $0.order != m.order && abs($0.hz-m.hz) < max(2,2*tol*m.hz) }) else { continue }
                var matched = [Double](), residual = [Double]()
                for r in train {
                    let peaks = r.peaks.filter { abs($0/m.hz-1) <= tol && (!r.phone || $0 >= 60) }
                    guard peaks.count == 1, let f = peaks.first, let db = r.sample(f) else { break }
                    let position = [p.ear.x+r.point.x-b.x0,p.ear.y+r.point.y-b.y0,p.earZ+(r.micOffsetZ ?? 0)][axis]
                    let gain = abs(cos(Double.pi*Double(m.order[axis])*position/lengths[axis]))
                    guard gain > 0.1 else { break }
                    residual.append(db-20*log10(gain))
                    matched.append(m.hz/f)
                }
                guard matched.count == train.count, residual.max()! - residual.min()! <= 4,
                      matched.max()! - matched.min()! < 0.006 else { continue }
                ratios.append(FieldTrial.median(matched)!)
                let key = modeKey(m)
                let factors = train.compactMap { r -> Double? in
                    guard !r.unstable, (r.snr ?? 0) >= 40 else { return nil }
                    return r.modalRatios?[key]
                }
                if factors.count == train.count, factors.max()! - factors.min()! <= 0.15,
                   let ratio = FieldTrial.median(factors), (0.6...1.6).contains(ratio) {
                    axisLoss.append(ratio)
                }
            }
            if let ratio = FieldTrial.median(axisLoss) { losses[axis] = ratio }
            guard ratios.count >= 2, ratios.max()! - ratios.min()! < 0.008,
                  let ratio = FieldTrial.median(ratios) else { continue }
            let limit = min(0.025,0.08/lengths[axis])
            o.stretch[axis] = min(1+limit,max(1-limit,ratio))
            o.ids = train.map { $0.id }
        }
        // Un solo contrasto regolarizzato per coppia. Nessun aggiornamento da un asse isolato.
        if losses.count >= 2, let center = FieldTrial.median(Array(losses.values)) {
            for (axis,factor) in losses {
                o.groups[axis] = min(1.08,max(0.92,pow(factor/center,0.2)))
            }
            o.ids = train.map { $0.id }
        }
        return o
    }

    static func modeKey(_ m:RoomAudit.Mode) -> String {
        m.order.map { String($0) }.joined(separator:"-")
    }

    // Stesso filtro sul decadimento registrato e sulla risposta numerica locale.
    static func contrasts(_ p:Project,_ r:TrialRow,_ v:[Double],rate:Double) -> [String:Double] {
        guard let n = r.channel.source, p.speakers.indices.contains(n), r.trains,
              !r.unstable, (r.snr ?? 0) >= 40 else { return [:] }
        let modes = RoomAudit.modes(p,limit:210)
        let isolated = modes.filter { m in
            m.dimensions == 1 && m.hz <= 200 && m.hz >= (r.phone ? 60 : 20) &&
            !modes.contains { $0.order != m.order && abs($0.hz-m.hz) < 9 }
        }
        guard !isolated.isEmpty else { return [:] }
        let g = Sim.grid(p.room)
        guard g.cells.count > 20 else { return [:] }
        let count = Int(3/g.dt)
        var ref = [Float](repeating:0,count:count)
        guard let mic = ContinuousEar(g,p) else { return [:] }
        let dt = mic.trace(g,[LFCheck.source(p,n,g)],every:1,into:&ref)
        guard dt > 0 else { return [:] }
        var result = [String:Double]()
        for m in isolated {
            let peaks = r.peaks.filter { abs($0-m.hz) < min(3,m.hz*0.025) }
            guard peaks.count == 1, let f = peaks.first,
                  let a = LFCheck.decay(ref.map(Double.init),dt,hz:m.hz,q:m.hz/5),
                  let b = LFCheck.decay(Array(v.prefix(Int(3*rate))),1/rate,hz:f,q:f/5),
                  min(a,b) > 0.8 else { continue }
            result[modeKey(m)] = a/b
        }
        return result
    }
}

extension TrialRow {
    func sample(_ f:Double) -> Double? {
        guard let start = firstHz, let step = stepHz, step > 0, !levels.isEmpty else { return nil }
        let x = ((f-start)/step).rounded()
        guard x >= 0, x < Double(levels.count), levels[Int(x)].isFinite else { return nil }
        return levels[Int(x)]
    }
}

struct LFCheck: Codable {
    let candidate: LFOverlay
    let hz, measured, pre, post: [Double]
    static func center(_ x:[Double]) -> [Double] {
        let mean = x.reduce(0,+)/Double(max(1,x.count))
        return x.map { $0-mean }
    }
    func error(_ x:[Double]) -> Double {
        zip(measured,x).reduce(0.0) { $0+abs($1.0-$1.1) }/Double(max(1,hz.count))
    }
    var worse: Bool { error(post) > error(pre)+0.15 }
    static func active(_ rows:[TrialRow], precise:Bool) -> LFOverlay? {
        let tests = rows.filter { $0.reliable && $0.point.role == .verifica_oos }
        guard let o = tests.first?.check?.candidate, o.changed else { return nil }
        let required = precise ? ["P3","P4"] : ["P2"]
        guard required.allSatisfy({ name in tests.contains { !$0.moved && $0.point.name == name } }),
              tests.allSatisfy({ $0.check?.candidate == o && $0.check?.worse == false }) else { return nil }
        let gain = tests.compactMap { $0.check }.map { $0.error($0.pre)-$0.error($0.post) }
        return gain.reduce(0,+) > 0.02*Double(gain.count) ? o : nil
    }
    static func source(_ p:Project,_ n:Int,_ g:Sim.Grid) -> [(Int32,Float)] {
        let s = p.speakers[n]
        return g.spread(s.x,s.y,p.base(.speaker(n))+p.speaker.h*0.0006)
    }
    static func priorDecay(_ p:Project,_ n:Int) -> Double? {
        let g = Sim.grid(p.room)
        guard g.cells.count > 20 else { return nil }
        guard let rec = ContinuousEar(g,p) else { return nil }
        let count = Int(3/g.dt)
        var v = [Float](repeating:0,count:count)
        let dt = rec.trace(g,[source(p,n,g)],every:1,into:&v)
        return dt > 0 ? decay(v.map(Double.init),dt) : nil
    }
    static func decay(_ samples:[Double],_ dt:Double,hz:Double = 125,q:Double = 1.41) -> Double? {
        var v = samples
        let w = 2*Double.pi*hz*dt, a = sin(w)/(2*q)
        for _ in 0..<2 {
            var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
            for i in v.indices {
                let x = v[i]
                let y = (a*(x-x2)+2*cos(w)*y1-(1-a)*y2)/(1+a)
                x2=x1; x1=x; y2=y1; y1=y; v[i]=y
            }
        }
        let fit = DecayAudit.fit(v.map { $0*$0 },dt:dt,hz:Int(hz.rounded()))
        guard !fit.split, let t = fit.t20, t > 0, t < Double(v.count)*dt*1.4 else { return nil }
        return t
    }
    static func response(_ p:Project,_ n:Int,_ hz:[Double],_ o:LFOverlay?) -> [Double]? {
        let g = Sim.grid(p.room,overlay:o)
        guard g.cells.count > 20 else { return nil }
        guard let rec = ContinuousEar(g,p) else { return nil }
        guard let out = rec.response(g,source(p,n,g),hz) else { return nil }
        var values = [Double]()
        for i in hz.indices {
            let amp = hypot(Double(out.re[i]),Double(out.im[i]))
            guard amp.isFinite else { return nil }
            values.append(20*log10(max(1e-12,amp)))
        }
        return center(values)
    }
    static func run(_ p:Project,_ r:TrialRow,_ o:LFOverlay) -> LFCheck? {
        guard let n = r.channel.source, p.speakers.indices.contains(n) else { return nil }
        let f = (20...200).map { Double($0) }.filter { (!r.phone || $0 >= 60) && r.sample($0) != nil }
        guard f.count >= 30, let a = response(p,n,f,nil), let b = response(p,n,f,o) else { return nil }
        return LFCheck(candidate:o,hz:f,measured:center(f.compactMap { r.sample($0) }),pre:a,post:b)
    }
}
