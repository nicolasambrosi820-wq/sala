do {
    for (n,x) in [(1.02,"1,02"), (0.67,"0,67"), (7.128,"7,13"), (5.9,"5,90")] {
        expect118(IT119.format("%.2f",n) == x, "Italian decimals "+x)
    }
    expect118(IT119.format("%.0f m/s",343.0) == "343 m/s","speed")
    for (n,x) in [(1,"l’1 Hz"),(8,"gli 8 Hz"),(11,"gli 11 Hz"),(18,"i 18 Hz"),(80,"gli 80 Hz"),(87,"gli 87 Hz"),(131,"i 131 Hz"),(180,"i 180 Hz")] {
        expect118(IT119.frequency(n) == x, x)
    }
    for i in -200...200 {
        let v = Double(i)/10, t = NoteMap.tint119(v)!
        let legend: NoteMap.State = t == 0 ? .good : t < 0 ? .gone : .boom
        expect118(legend == NoteMap.state(v),"legend")
    }
    expect118(NoteMap.tint119(nil) == nil && NoteMap.tint119(.nan) == nil,"missing")
    var sample = Project.start
    sample.done.removeAll { $0 == "casse" }
    expect118(sample.sample119 && sample.speaker119.hasPrefix("Esempio"),"sample")
    sample.done.append("casse")
    expect118(!sample.sample119 && sample.speaker119 == sample.speaker.label,"chosen")
    sample.room.airCelsius = nil
    expect118(sample.room.temperatureLabel119.contains("proposta"),"proposed")
    sample.room.airCelsius = 20.5
    expect118(sample.room.temperatureLabel119 == "20,5 °C","confirmed")
    print("UI119 419 checks passed")
}
