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
    /// Un solo parametro globale di velocità efficace. Una voce per posizione.
    static func scale(_ rows: [TrialRow]) -> Double? {
        var byPoint = [String:Double]()
        for r in rows.sorted(by: { $0.date > $1.date }) where r.trains && byPoint[r.point.name] == nil {
            let pairs = match(r.predicted,r.peaks).filter { $0.percent <= 5 }
            guard pairs.count >= 2 else { continue }
            byPoint[r.point.name] = median(pairs.map { $0.observed/$0.reference })
        }
        guard byPoint.count >= 2, let k = median(Array(byPoint.values)) else { return nil }
        return min(1.01,max(0.99,k))
    }
    static func compare(_ row: TrialRow, scale k: Double) -> [String] {
        var lines = [String]()
        let modes = match(row.predicted,row.peaks)
        let times = match(row.expectedMS,row.arrivals,time:true)
        func summary(_ name: String,_ unit: String,_ pre: [Double],_ post: [Double],_ limit: Double) {
            guard let a = median(pre), let b = median(post), let worst = post.max() else {
                lines.append("\(name) · nessun confronto valido"); return
            }
            lines.append(String(format:"%@ · mediana PRE %.2f → POST %.2f %@ · max %.2f %@",name,a,b,unit,worst,unit))
            if worst > limit {
                lines.append("⚠ Scarto \(name). Controlla porta, pareti leggere e arredi. Sposta la cassa di 30 cm a microfono fermo e ripeti senza ritarare.")
            }
        }
        summary("Modi","%",modes.map { $0.percent },modes.map { 100*abs($0.reference*k-$0.observed)/$0.observed },4)
        summary("Arrivi","ms",times.map { abs($0.reference-$0.observed) },times.map { abs($0.reference/k-$0.observed) },0.5)
        lines.append("Abbinati \(modes.count)/\(row.predicted.count) modi, \(times.count)/\(row.expectedMS.count) arrivi. Picchi senza coppia \(row.peaks.count-modes.count).")
        if modes.count < row.predicted.count || times.count < row.expectedMS.count {
            lines.append("⚠ Eventi mancanti. Verifica rumore, geometria e posizione. Usa la misura locale.")
        }
        return lines
    }
}
