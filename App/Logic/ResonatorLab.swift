import Foundation

// Small-signal lumped approximations. The end correction is an explicit
// input, never inferred from an unknown mounting. No implied absorption.
struct ResonatorLab {
    var c: Double
    var width = 60.0, height = 120.0, depth = 15.0
    var diameter = 40.0, count = 1, neck = 18.0, correction = 30.0
    var slotWidth = 3.0, slotLength = 400.0
    var mass = 5.0, density = 1.2
    var prime = 7, design = 700.0, well = 40.0

    var area: Double { width*height/10000 }
    var volume: Double { area*depth/100 }
    var free: Double { Double(count)*Double.pi*pow(diameter/2000,2) }
    var slot: Double { Double(count)*slotWidth*slotLength/1e6 }
    func resonance(_ opening: Double) -> Double? {
        let length = (neck+correction)/1000
        guard length > 0, volume > 0, opening > 0, opening < area, c > 0 else { return nil }
        return c/(2 * .pi)*sqrt(opening/(volume*length))
    }
    func membrane(_ factor: Double) -> Double? {
        guard mass > 0, factor > 0, depth > 0, density > 0 else { return nil }
        return c/(2 * .pi)*sqrt(density/(mass*factor*depth/100))
    }
    var depths: [Double] {
        guard [5,7,11,13,17,19,23].contains(prime), design > 0 else { return [] }
        let unit = 1000*c/(2*Double(prime)*design)
        return (0..<prime).map { Double(($0*$0)%prime)*unit }
    }
    var upper: Double { c*500/max(1,well) }
}
