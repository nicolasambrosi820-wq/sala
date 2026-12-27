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
print(bad == 0 ? "TUTTO BENE" : "\(bad) ERRORI"); exit(bad == 0 ? 0 : 1)
