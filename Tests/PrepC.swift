do {
    let m=Drive118.margin(sensitivity:87,vrms:2.83,distance:1,roomDB:0,average:70,crest:12)!
    expect118(m.spl==87 && m.headroom==5,"C SPL")
    expect118(abs(m.availablePowerRatio-sqrt(10))<1e-8,"C reserve")
    let i=Drive118.current(vrms:sqrt(800),modulus:8)!
    expect118(abs(i.peak-5)<1e-8 && abs(i.rms-sqrt(12.5))<1e-8,"C current")
    expect118(Drive118.current(vrms:1,modulus:0)==nil,"C invalid")
    let wire=Drive118.cable(meters:5,mm2:2.5,outputOhm:8.0/60,nominal:8,loadR:3.5)!
    expect118(abs(wire.ohm-0.07)<1e-8 && abs(wire.df-39.344)<0.001 && abs(wire.db+0.49)<0.01,"C cable")
    let split=Drive118.split(hz:80,crossover:80)!
    expect118(split.excursion==0.5 && split.sub==0.5 && split.powerFraction==0.25,"C crossover")
    expect118(abs(Drive118.split(hz:40,crossover:80)!.excursion-1.0/17)<1e-9,"C excursion")
    expect118(Drive118.epdr.value==nil && Drive118.continuous4.value==nil,"C no invented data")
    var trial=row(0,1)
    trial.amplifierMode = .pureAudio
    let restored=try JSONDecoder().decode(TrialRow.self,from:JSONEncoder().encode(trial))
    expect118(restored.amplifierMode == .pureAudio && restored.id==trial.id,"C mode UUID")
}
do {
    let mono=Drive118.combinedDB(left:80,right:80,correlation:1)!
    let stereo=Drive118.combinedDB(left:80,right:80,correlation:0)!
    print("PAIR",mono,stereo)
    expect118(abs(mono-86.0206)<0.0001,"C coherent mono")
    expect118(abs(stereo-83.0103)<0.0001,"C uncorrelated stereo")
    expect118(Drive118.combinedDB(left:80,right:80,correlation:-1)==nil,"C cancellation")
    expect118(Drive118.combinedDB(left:80,right:80,correlation:1.1)==nil,"C invalid correlation")
    var take=Take(ear:p.ear,z:p.earZ,data:[1,2])
    take.amplifierMode = .dynamicEQ
    let disk=try JSONEncoder().encode(take)
    let restored=try JSONDecoder().decode(Take.self,from:disk)
    expect118(restored.amplifierMode == .dynamicEQ && restored.acquisitionID==take.acquisitionID,"C take mode")
}
