import Foundation
var bad = 0
func check(_ name: String,_ ok: Bool) { print(ok ? "ok" : "ERR",name); if !ok { bad += 1 } }
do {
    var p = Project()
    p.room.furniture = []
    let m = RoomAudit.modes(p)
    check("modo assiale", m.contains { $0.order == [1,0,0] && abs($0.hz - 42.875) < 0.001 && $0.low < $0.hz && $0.high > $0.hz })
    check("modi misti", m.contains { $0.dimensions == 2 } && m.contains { $0.dimensions == 3 })
    let step = Sim.grid(p.room).dt
    p.room.airCelsius = 35
    check("aria calda", Sim.grid(p.room).dt < step)
    p.room.airCelsius = nil
    let a = p.room.envelope(2).absorption
    let o = Opening(kind: .finestra, wall: 0, s: 2, w: 1, h: 1, z: 1)
    p.room.openings = [o,o]
    check("sostituzione singola", abs(p.room.envelope(2).absorption - a - o.mid + Mat.muro.mid) < 1e-8)
    let t = p.room.reverb
    p.room.listeners = 4
    check("pubblico", p.room.reverb < t)
    p.room.ceiling.kind = .slope
    check("niente modi rettangolari con falda", RoomAudit.modes(p).isEmpty)
    check("misura incompleta", RoomAudit.deviation([],[]) == nil)
}
do {
    let curve = (0..<1000).map { pow(10.0,-6.0*Double($0)/500.0) }
    let test = DecayAudit.fit(curve,dt:0.001,hz:500)
    check("T20 esponenziale", abs((test.t20 ?? 0)-0.5) < 0.01)
    check("T30 esponenziale", abs((test.t30 ?? 0)-0.5) < 0.01)
    check("fondo costante", DecayAudit.fit(Array(repeating:1.0,count:1000),dt:0.001,hz:500).edt == nil)
    var panel = AcousticPanel(kind:.spesso,wall:0)
    panel.testedBands = [0.2,0.3,0.4,0.6,0.7,0.8]
    check("coefficiente senza raddoppio", panel.part(2) == 0.4 && panel.mid == 0.4)
}
do {
    let a = [Double](repeating:0,count:Sim.nf)
    let b = [Double](repeating:10,count:Sim.nf)
    var c = Curve(sum:a,sub:a,main:a)
    c.side = [b]
    check("media in energia", abs(c.spatial[0].energyMean - 10*log10(5.5)) < 1e-8)
    check("dispersione", abs(c.spatial[0].sigma - 5) < 1e-8 && c.placementCost > c.flat)
    check("RMS invariante al livello", (RoomAudit.deviation(Array(repeating:4,count:Audio.mf.count),a) ?? 10) < 1e-6)
}
do {
    var lab = ResonatorLab(c:343)
    check("QRD", lab.depths.count == 7 && lab.depths[1] == lab.depths[6] && lab.depths[0] == 0)
    check("Helmholtz", lab.resonance(lab.free) != nil && lab.resonance(0) == nil)
    check("massa della membrana", abs((lab.membrane(1.1) ?? 0)/(lab.membrane(1) ?? 1) - 1/sqrt(1.1)) < 1e-8)
    lab.prime = 6
    check("QRD non primo", lab.depths.isEmpty)
    var r = Room()
    r.ceiling.kind = .slope
    check("area inclinata", r.roofArea > r.area)
}
do {
    var r = Room()
    r.walls[0] = .trappola
    let panel = AcousticPanel(kind:.diffusore,wall:0,s:1)
    check("evita suggerimenti peggiorativi", !r.suitableTreatment(panel))
    let bare = r.rumble
    r.panels = [panel]
    check("rispetta una posa manuale peggiorativa", r.rumble > bare)
}
do {
    let n = 2048
    let x = (0..<n).map { cos(-2*Double.pi*Double($0)*0.004) }
    let y = (0..<n).map { sin(-2*Double.pi*Double($0)*0.004) }
    let v = ImpulseDetail.spectrum(x,y,step:1,pre:0,floor:0.01)
    check("ritardo noto 4 ms", v.count > 30 && abs((v[30].delay ?? 0)-4) < 1e-6)
    let w = ImpulseDetail.spectrum(x,y,step:1,pre:0,floor:2)
    check("fase esclusa sotto il rumore", w.allSatisfy { $0.phase == nil && $0.delay == nil })
    var a = [Double](repeating:0,count:32000)
    a[1600] = 1
    let t = DecayAudit.read(a,peak:1600,rate:16000)
    check("impulso noto", t?.detail?.traces.count == 7 && t?.detail?.waterfall.count == 31)
}
do {
    let p = Project()
    let positions = p.speakers + p.subs.map { Pt(x:$0.x,y:$0.y) }
    let a = Take(ear:p.ear,z:p.earZ,data:Array(repeating:1.0,count:Audio.mf.count),spots:positions,setup:MeasurementSetup(p))
    var b = a
    b.ear.x += 0.6
    let pair = RoomAudit.split(p,[a,b])
    check("seduta esclusa", pair?.test == b && pair?.training == [a])
    check("punto ripetuto escluso", RoomAudit.split(p,[a,a]) == nil)
    var t = p
    t.room.airCelsius = 28
    check("stato diverso", RoomAudit.split(t,[a,b]) == nil)
    let old = Take(ear:p.ear,z:p.earZ,data:[])
    let data = try! JSONEncoder().encode(old)
    check("compatibilità dati", (try? JSONDecoder().decode(Take.self,from:data)) == old)
}
do {
    var p = Project()
    p.room.furniture = []
    check("due coppie parallele", RoomAudit.flutter(p).count == 2)
    p.room.walls[0] = .trappola
    check("una coppia trattata", RoomAudit.flutter(p).count == 1)
    let air = LayerAudit.solve([.air(0.1)],frequency:500,speed:343,angle:0)
    check("strato senza perdite", (air?.alpha ?? 1) < 1e-8)
    let wool = LayerAudit.solve([.facing(50),.fibre(0.12,10000),.air(0.05)],frequency:500,speed:343,angle:30)
    check("passività", (wool?.alpha ?? 0) > 0 && (wool?.reflection.abs ?? 2) <= 1)
    check("limite modello", LayerAudit.solve([.fibre(0.1,50000)],frequency:80,speed:343,angle:0) == nil)
    var points = [ImpulseDetail.Point]()
    for i in 0...12 { points.append(ImpulseDetail.Point(frequency:Double(94+i),db: -Double(abs(i-6)),phase:0,delay:nil)) }
    let test = ImpulseDetail(binHz:1,points:points,traces:[],stepMS:1,waterfall:[],lowBins:[],windowMS:100)
    check("Q su picco isolato", abs((RoomAudit.isolated(test).first?.q ?? 0)-100.0/6) < 1e-6)
}
do {
    let r = Room()
    var survey = RoomSurvey()
    survey.measuredRoom = r.poly
    survey.first = 5; survey.second = 5.01
    check("diagonali", survey.mismatch(r) == false)
    survey.second = 5.04
    check("errore di rilievo", survey.mismatch(r) == true)
    survey.fileAngle = 90
    check("orientamento", survey.micMismatch)
    let a: ([Float],[Float]) = ([1,0],[0,1])
    let b: ([Float],[Float]) = ([0.25,0],[0,0.25])
    let buffers = ListeningTest.prepare([a,a,b],mono:true,match:true)
    check("voce mono", buffers[0].0 == buffers[0].1)
    check("volume RMS", abs(ListeningTest.rms(buffers[1])-ListeningTest.rms(buffers[2])) < 1e-6)
}
do {
    var m = PorousFluid(phi:0.95,sigma:10000,tortuosity:1.1,viscous:90e-6,thermal:180e-6)
    let a = m.state(frequency:500,speed:343)
    check("JCA impedenza", abs((a?.z.re ?? 0)-1.46522199745) < 1e-7 && abs((a?.z.im ?? 0)+0.69011983076) < 1e-7)
    check("JCA propagazione", abs((a?.k.re ?? 0)-15.515139649) < 1e-7 && abs((a?.k.im ?? 0)+9.684942637) < 1e-7)
    m.permeability = m.phi*m.thermal*m.thermal/8
    let jcal = m.state(frequency:500,speed:343)
    check("limite JCAL", abs((jcal?.k.re ?? 0)-15.515139649) < 1e-7)
    m.permeability = 3e-9
    let stack: [LayerAudit.Layer] = [.fluid(0.1,m),.air(0.05)]
    let l = LayerAudit.solve(stack,frequency:500,speed:343,angle:0)
    let r = LayerAudit.solve(stack,frequency:500,speed:343,angle:0,extended:true)
    check("reazione normale", l != nil && abs((l?.alpha ?? -1)-(r?.alpha ?? 2)) < 1e-9)
    check("obliqua passiva", Bands.hz.allSatisfy { LayerAudit.solve(stack,frequency:$0,speed:343,angle:55,extended:true) != nil })
    let sheet = PorousFluid.screen(radius:0.00025,thickness:0.001,fraction:0.01)
    check("microfori", (sheet?.tortuosity ?? 0) > 1 && (sheet?.sigma ?? 0) > 0)
}
print(bad == 0 ? "TUTTO BENE" : "\(bad) ERRORI"); exit(bad == 0 ? 0 : 1)
