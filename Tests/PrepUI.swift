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
