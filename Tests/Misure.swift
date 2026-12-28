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
let a = FieldTrial.scale(training)!
let b = FieldTrial.scale(training+[row(3,0.96),row(4,0.96),row(5,0.96),row(6,0.96)])
precondition(a == b && abs(a-1.008)<1e-8)
precondition(FieldTrial.scale([row(0,1.03),row(1,1.03)]) == 1.01)
precondition(FieldTrial.compare(row(3,0.90),scale:a).contains { $0.contains("⚠") })
precondition(FieldTrial.match([50,51],[50]).count == 1)
let levels = Sim.freqs.map { sin($0) }
let refined = SeatField.refine(levels)
precondition(refined.count > 96 && refined == refined.sorted())
print("OK misure: esclusione OOS, ripetizioni, spostamento, limite fisico, allarme, griglia")
