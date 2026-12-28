import Foundation

enum ModalPeaks {
    static func refine(_ x:[Double], index i:Int, hz:Double, step:Double) -> Double {
        guard i>0,i<x.count-1,step>0,step.isFinite else { return hz }
        let a=x[i-1], b=x[i], c=x[i+1], curvature=a+c-2*b
        guard b>a, b>c, curvature.isFinite, curvature < -1e-10 else { return hz }
        return hz+step*min(0.5,max(-0.5,0.5*(a-c)/curvature))
    }
    static func detect(_ x:[Double],first:Double,step:Double) -> [Double] {
        guard step.isFinite, step >= 0.0001, first.isFinite else { return [] }
        let radius = max(1,Int(3/step))
        guard x.count > 2*radius else { return [] }
        var result = [(Double,Double)]()
        for i in radius..<(x.count-radius) {
            let v=x[i]
            guard v.isFinite, v>x[i-1], v>=x[i+1] else { continue }
            func drop(_ direction:Int) -> Double {
                var low=v
                for d in 1...radius {
                    let y=x[i+d*direction]
                    if !y.isFinite || y>v { break }
                    low=min(low,y)
                }
                return v-low
            }
            guard min(drop(-1),drop(1))>1.5 else { continue }
            result.append((refine(x,index:i,hz:first+Double(i)*step,step:step),v))
        }
        return result.sorted { $0.1 > $1.1 }.prefix(15).map { $0.0 }
    }
}

struct ModalMetrics {
    struct Errors { let median, maximum:Double }
    let count,total:Int
    let pre,post:Errors?
    init(_ check:LFCheck) {
        let f = check.hz
        func peaks(_ x:[Double]) -> [Double] {
            guard x.count == f.count, f.count>1 else { return [] }
            return ModalPeaks.detect(x,first:f[0],step:f[1]-f[0])
        }
        let m=peaks(check.measured), a=peaks(check.pre), b=peaks(check.post)
        var before=[Double](), after=[Double]()
        // Same measured peak and one unambiguous counterpart on both curves.
        func nearest(_ x:Double,_ pool:[Double]) -> Double? {
            let candidates=pool.sorted { abs($0-x)<abs($1-x) }
            guard let first=candidates.first else { return nil }
            if candidates.count>1 && abs(candidates[1]-x)-abs(first-x)<0.15 { return nil }
            return first
        }
        func unique(_ f:Double,_ pool:[Double]) -> Double? {
            guard let v=nearest(f,pool), abs(v-f)<=max(1.0,0.06*f), nearest(v,m)==f else { return nil }
            return 100*abs(f-v)/f
        }
        for f in m where f>0 {
            if let x=unique(f,a),let y=unique(f,b) { before.append(x); after.append(y) }
        }
        func stats(_ v:[Double]) -> Errors? {
            guard let med=FieldTrial.median(v),let worst=v.max() else { return nil }
            return Errors(median:med,maximum:worst)
        }
        total=m.count; count=before.count; pre=stats(before); post=stats(after)
    }
}

extension TrialPoint {
    static func proposed3D(ySign:Double=1) -> [(point:TrialPoint,dz:Double)] {
        let center = TrialPoint.plan(precise:true)[0]
        let direction:Double = ySign < 0 ? -1 : 1
        return [(center,0),(TrialPoint(name:"P1",role:.taratura,x:-0.35,y:0),0.20),
                (TrialPoint(name:"P2",role:.taratura,x:0,y:0.35*direction),-0.20),
                (TrialPoint(name:"P3",role:.verifica_oos,x:0.40,y:0),0),
                (TrialPoint(name:"P4",role:.verifica_oos,x:0,y:-0.40*direction),0)]
    }
}
