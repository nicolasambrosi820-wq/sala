do {
    func driver(_ k:Driver118.Kind,_ z:Double) -> Driver118 {
        Driver118(kind:Fact118(k,.verificato,"fixture"),x:Fact118(),y:Fact118(),z:Fact118(z,.stimatoDaScheda,"fixture"),diameter:Fact118(),crossover:Fact118())
    }
    let low=driver(.woofer,0.12).floor(base:0.65,distance:3,ear:1,speed:343)!
    let high=driver(.tweeter,0.29).floor(base:0.65,distance:3,ear:1,speed:343)!
    let old=driver(.woofer,0.345*0.8).floor(base:0.65,distance:3,ear:1,speed:343)!
    expect118(low.delayMS<old.delayMS && high.delayMS>old.delayMS,"B driver vs point")
    expect118(low.firstCancellationHz>high.firstCancellationHz && abs(low.hit.z)<1e-9,"B floor")
    expect118(driver(.reflex,0.05).floor(base:0.65,distance:3,ear:1,speed:343)==nil,"B no port phase")
    let wall=Driver118.reflection(source:SIMD3(1,1,1),listener:SIMD3(1,3,1),normal:SIMD3(1,0,0),offset:0,speed:343)!
    expect118(wall.hit == SIMD3<Double>(0,2,1),"B wall")
}
