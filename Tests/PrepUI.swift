do {
    var config = Setup118()
    config.forward = 1
    let list = config.points(true)
    expect118(list.count == 7 && list[1].x == -0.35 && list[2].y == 0.35 && list[3].x == 0.4 && list[4].y == -0.4,"118 plan")
    expect118(list.map(config.dz) == [0,0.2,-0.2,0,0,0,0],"118 elevations")
    config.diagonal = true
    let alt = config.points(true)[4]
    expect118(alt.role == .verifica_oos && alt.y > 0 && alt.x < 0,"118 alternative")
    config.flat = true
    expect118(config.points(false).count == 4 && config.points(true).allSatisfy{config.dz($0)==0},"118 flat")
    var row = TrialRow(session:UUID(),point:list[0],channel:.left,moved:false,phone:true,rate:0)
    expect118(!row.usable118 && !row.failure118.contains("Hz"),"empty result")
    let old = try! JSONDecoder().decode(TrialRow.self,from:JSONEncoder().encode(row))
    expect118(old.id == row.id && old.setup118 == nil,"117 history")
    for mode in [AmpMode118.direct,.stereo,.pureAudio,.audyssey,.dynamicEQ] {
        row.amplifierMode = mode
        row.setup118 = config
        let restored = try! JSONDecoder().decode(TrialRow.self,from:JSONEncoder().encode(row))
        expect118(restored.id == row.id && restored.amplifierMode == mode && restored.setup118 == config,mode.title)
    }
    print("UI118 11 checks passed")
}
do {
    var config = Setup118()
    config.onkyo = true
    config.speaker = "B&W 685 S2"
    config.distance = 3; config.volume = 45; config.cutoff = 80
    let list = config.points(true)
    let id = UUID()
    func observation(_ i:Int) -> TrialRow {
        var r = TrialRow(session:id,point:list[i],channel:.left,moved:false,phone:true,rate:48000)
        r.setup118 = config; r.amplifierMode = .direct
        r.ready = true; r.snr = 38; r.firstHz = 60; r.stepHz = 1
        r.t20 = 0.42; r.levels = Array(repeating:0,count:141); r.levels[30] = -12
        return r
    }
    let a = observation(0), b = observation(1)
    let items = a.actions118([a,b])
    expect118((3...5).contains(items.count) && items.first!.contains("Sposta") && items.last!.contains("buco"),"118 priorities")
    expect118(a.suggestions([a,b])!.details.requestedPowerFactor! > 15,"118 power")
    expect118(config.margin != nil && config.load != nil && config.cable != nil,"118 profile")
    expect118(config.driver(.reflex).z.value == nil,"118 no invented height")
    var bad = a; bad.error = "SNR sotto 25 dB."
    expect118(!bad.failure118.contains("SNR") && bad.actions118([bad]).isEmpty,"118 invalid")
    var test = observation(3); test.arrivals = [3.7]; test.expectedMS = [3.0]
    expect118(test.anomaly118,"118 reflection")
    let probe118 = try SweepDSP.make(rate:48000,low:20,high:20000,seconds:5,tail:3)
    let first118 = probe118.playback.firstIndex { abs($0)>1e-8 }!
    expect118(abs(1+Double(first118)/48000-1.15)<0.001 && probe118.sweep.count == 240000,"118 HDMI")
}
