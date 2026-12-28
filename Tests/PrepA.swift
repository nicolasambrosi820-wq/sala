import Foundation
func expect118(_ yes:Bool,_ name:String) {
    print(yes ? "PASS118" : "FAIL118",name)
    precondition(yes,name)
}
do {
    let g = Sim.grid(p.room)
    var q=p
    q.ear.x=0; q.ear.y=0
    let rec=ContinuousEar(g,q)!
    expect118(abs(rec.taps.reduce(Float(0)){$0+$1.1}-1)<1e-5,"A corner")
    q.ear.x=Double.nan
    expect118(ContinuousEar(g,q)==nil,"A NaN")
    q=p
    q.ear.x=1.0624
    let a=LFCheck.response(q,0,[30,60,90],nil)!
    q.ear.x=1.0626
    let b=LFCheck.response(q,0,[30,60,90],nil)!
    let delta=zip(a,b).map { abs($0-$1) }.max()!
    expect118(delta>0 && delta<0.2,"A continuous response")
    var trace=[Float](repeating:0,count:600)
    let dt=rec.trace(g,[LFCheck.source(q,0,g)],every:1,into:&trace)
    expect118(dt>0 && trace.allSatisfy{$0.isFinite} && trace.contains{$0 != 0},"A decay")
    let hz=(0...640).map { 20+Double($0)*0.25 }
    func shape(_ f:Double)->[Double] { hz.map { x in -pow(x-f,2) } }
    let peak=ModalPeaks.detect(shape(73.088),first:20,step:0.25)
    expect118(peak.count==1 && abs(peak[0]-73.088)<1e-6,"A sub-bin")
    let stats=ModalMetrics(LFCheck(candidate:fit,hz:hz,measured:shape(80),pre:shape(82),post:shape(80.4)))
    expect118(stats.count==1 && abs(stats.pre!.median-2.5)<1e-6 && abs(stats.post!.maximum-0.5)<1e-6,"A modal percent")
    let empty=ModalMetrics(LFCheck(candidate:fit,hz:[],measured:[],pre:[],post:[]))
    expect118(empty.count==0 && empty.pre==nil,"A no matches")
    let points=TrialPoint.proposed3D()
    let target=LFOverlay(stretch:[1.01,0.985,1],loss:1.12,groups:[1.07,0.94,1])
    var contrasts=[Double]()
    for row in points {
        var test=p
        test.ear.x += row.point.x; test.ear.y += row.point.y; test.earZ += row.dz
        let baseline=LFCheck.response(test,0,hz,nil)!
        let changed=LFCheck.response(test,0,hz,target)!
        contrasts.append(zip(changed,baseline).map { abs($0-$1) }.max()!)
    }
    print("XYZ max dB",contrasts)
    expect118(contrasts.allSatisfy { $0.isFinite && $0>0.1 },"A multi-axis FDTD")
    let u=points[1],v=points[2]
    let area=abs(u.point.x*v.point.y-u.point.y*v.point.x)
    expect118(area>0.08 && u.dz*v.dz<0,"A non-collinear")
}
do {
    var grid=Sim.grid(p.room), test=p
    test.ear.x=grid.sx*5; test.ear.y=grid.sy*4; test.earZ=grid.sz*3
    let blocked=grid.id(5,4,3), inactive=grid.index[blocked]
    grid.index[blocked] = -1
    let near=ContinuousEar(grid,test)!
    expect118(near.taps.count==7 && !near.taps.contains { $0.0==inactive },"A blocked neighbor")
    let dc=near.taps.reduce(Float(0)) { $0+3.5*$1.1 }
    expect118(abs(dc-3.5)<1e-5 && near.taps.allSatisfy{$0.1>0},"A constant pressure")
    let step=48000.0/262144
    let hz=(0..<150).map { 74+Double($0)*step }
    func pair(_ offset:Double) -> [Double] {
        hz.map { x in
            let a=(x-86-offset)/0.42, b=(x-88-offset)/0.42
            return 10*log10(1/(1+a*a)+0.6/(1+b*b))
        }
    }
    let close=ModalPeaks.detect(pair(0),first:74,step:step)
    print("CLOSE",close)
    expect118(close.count==2 && abs(close[0]-86)<0.06 && abs(close[1]-88)<0.06,"A 86 and 88")
    let check=LFCheck(candidate:fit,hz:hz,measured:pair(0),pre:pair(0.35),post:pair(0.1))
    let error=ModalMetrics(check)
    expect118(error.count==2 && error.post!.maximum<error.pre!.median,"A close matching")
    let merged=hz.map { -pow($0-87,2) }
    expect118(ModalPeaks.detect(merged,first:74,step:step).count==1,"A unresolved")
}
do {
    for sign in [1.0,-1.0] {
        let points=TrialPoint.proposed3D(ySign:sign)
        var closest=Double.infinity
        for i in points.indices {
            for j in points.indices where j>i {
                let a=points[i], b=points[j]
                closest=min(closest,hypot(hypot(a.point.x-b.point.x,a.point.y-b.point.y),a.dz-b.dz))
            }
        }
        expect118(abs(closest-0.4)<1e-8,"A spacing")
    }
    for i in [3,4,6] {
        let (q,r)=synthetic(i)
        let x=LFCheck.run(q,r,fit)!
        let metrics=ModalMetrics(x)
        if let a=metrics.pre,let b=metrics.post {
            print("MODES",i,metrics.count,metrics.total,a.median,a.maximum,b.median,b.maximum,"DB",x.error(x.pre),x.error(x.post))
        }
        expect118(metrics.count>0 && metrics.post!.maximum.isFinite,"A OOS modes")
    }
}
