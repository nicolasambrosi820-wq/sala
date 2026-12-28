import Foundation

/// Local metres from the middle of the front baffle at cabinet bottom.
/// The caller rotates local coordinates into the room before tracing rays.
struct Driver118: Codable {
    enum Kind:String,Codable { case woofer,midrange,tweeter,reflex }
    let kind: Fact118<Kind>
    let x,y,z,diameter,crossover: Fact118<Double>
    struct Reflection {
        let delayMS:Double
        let firstCancellationHz:Double
        let hit:SIMD3<Double>
    }
    // Single plane, unit specular reflection coefficient. No port phase inferred.
    static func reflection(source:SIMD3<Double>,listener:SIMD3<Double>,normal:SIMD3<Double>,
                           offset:Double,speed:Double) -> Reflection? {
        func dot(_ a:SIMD3<Double>,_ b:SIMD3<Double>) -> Double { (a*b).sum() }
        func length(_ a:SIMD3<Double>) -> Double { sqrt(dot(a,a)) }
        let norm=length(normal)
        guard norm.isFinite,norm>0,speed.isFinite,speed>0 else { return nil }
        let n=normal/norm
        let h=dot(source,n)-offset/norm
        let other=dot(listener,n)-offset/norm
        guard h*other>0 else { return nil }
        let image=source-n*(2*h)
        let extra=length(listener-image)-length(listener-source)
        guard extra.isFinite,extra>1e-8 else { return nil }
        let hit=image+(listener-image)*(h/(h+other))
        return Reflection(delayMS:1000*extra/speed,firstCancellationHz:speed/(2*extra),hit:hit)
    }
    func floor(base:Double,distance:Double,ear:Double,speed:Double) -> Reflection? {
        guard let k=kind.value,k != .reflex,let z=z.value,distance>0 else { return nil }
        return Self.reflection(source:SIMD3(0,0,base+z),listener:SIMD3(distance,0,ear),
                               normal:SIMD3(0,0,1),offset:0,speed:speed)
    }
}
