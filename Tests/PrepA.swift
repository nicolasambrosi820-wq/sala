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
