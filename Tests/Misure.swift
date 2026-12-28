import Foundation
let plan = TrialPoint.plan(precise:true)
precondition(plan.filter { $0.role == .taratura }.count == 3)
precondition(TrialPoint.plan(precise:false).filter { $0.role == .taratura }.count == 2)
let session = UUID()
func row(_ n: Int, _ ratio: Double) -> TrialRow {
    var r = TrialRow(session:session,point:plan[n],channel:.left,moved:n == 6,phone:false,rate:48000)
    r.snr = 35; r.ready = true; r.predicted = [50,80]; r.peaks = [50*ratio,80*ratio]
    return r
}
let training = [row(0,1.008),row(1,1.008),row(2,1.008)]
precondition(FieldTrial.match([50,51],[50]).count == 1)
let levels = Sim.freqs.map { sin($0) }
let refined = SeatField.refine(levels)
precondition(refined.count > 96 && refined == refined.sorted())
print("OK misure: esclusione OOS, ripetizioni, spostamento, limite fisico, allarme, griglia")
var p = Project.start
p.room.furniture = []
p.room.poly = [Pt(x:0,y:0),Pt(x:6,y:0),Pt(x:6,y:2.4),Pt(x:0,y:2.4)]
p.room.ceiling.high = 2.3
p.room.walls = [.muro,.muro,.muro,.muro]
p.ear = Pt(x:1.04,y:1.25)
p.speakers[0] = Pt(x:0.3,y:0.38)
p.room.airCelsius = 20
let original = p
let hf = Wave.echoes(p).map { $0.ms }
let truth = LFOverlay(stretch:[1.01,1,1],loss:1.2)
let freqs = (0...720).map { 20.0+Double($0)*0.25 }
func synthetic(_ i:Int) -> (Project,TrialRow) {
    var q = p, r = row(i,1)
    q.ear.x += r.point.x; q.ear.y += r.point.y
    if r.moved { q.speakers[0].y += 0.30 }
    r.firstHz = 20; r.stepHz = 0.25
    r.levels = LFCheck.response(q,0,freqs,truth)!
    r.peaks = []
    for j in 1..<(freqs.count-1) where r.levels[j] > max(r.levels[j-1],r.levels[j+1]) { r.peaks.append(freqs[j]) }
    return (q,r)
}
var samples = (0...2).map { synthetic($0).1 }
samples[0].bassT20 = 0.5
let fit = LFOverlay.fit(p,samples,priorT:0.72)
print("FDTD fit",fit,samples.map { Array($0.peaks.prefix(4)) })
precondition(fit.loss > 1 && fit.stretch[0] > 1)
precondition(LFOverlay.fit(p,samples+[row(3,0.96),row(4,0.96),row(5,0.96),row(6,0.96)],priorT:0.72) == fit)
precondition(!LFOverlay.fit(p,training,priorT:nil).changed)
var noisy = samples
for i in noisy.indices { noisy[i].snr = 5 }
precondition(!LFOverlay.fit(p,noisy,priorT:0.72).changed)
var verified = [TrialRow]()
for i in [3,4,6] {
    var (q,r) = synthetic(i)
    let check = LFCheck.run(q,r,fit)!
    print("OOS",i,check.error(check.pre),check.error(check.post))
    precondition(check.error(check.pre) > check.error(check.post))
    r.check = check
    verified.append(r)
}
precondition(LFCheck.active(verified,precise:true) == fit)
let c = verified[0].check!
verified[0].check = LFCheck(candidate:fit,hz:c.hz,measured:c.pre,pre:c.pre,post:c.post)
precondition(LFCheck.active(verified,precise:true) == nil)
precondition(p == original && Wave.echoes(p).map { $0.ms } == hf && !hf.isEmpty)
precondition(FieldTrial.wall(p.room,index:2,light:true,confirmed:false) == p.room)
precondition(FieldTrial.wall(p.room,index:2,light:true,confirmed:true).walls == [.muro,.muro,.gesso,.muro])
print("OK FDTD 117")
