import Foundation

// SI, exp(+jωt). Dynamic density and bulk modulus for rigid skeletons.
// https://apmr.matelys.com/PropagationModels/MotionlessSkeleton/JohnsonChampouxAllardLafargeModel.html
// Johnson, Koplik & Dashen (1987), Champoux & Allard (1991), Lafarge et al. (1997).
struct PorousFluid {
    let phi, sigma, tortuosity, viscous, thermal: Double
    var permeability: Double?
    static let eta = 1.84e-5
    static func root(_ z: Cx) -> Cx {
        let a = sqrt(max(0,(z.abs+z.re)/2))
        let b = sqrt(max(0,(z.abs-z.re)/2))
        return Cx(a,z.im < 0 ? -b : b)
    }
    func state(frequency: Double,speed: Double) -> (z:Cx,k:Cx)? {
        let k0 = permeability ?? phi*thermal*thermal/8
        guard phi > 0, phi <= 1, sigma > 0, tortuosity >= 1, viscous > 0, thermal > 0,
              speed > 0, frequency > 0, k0 > 0 else { return nil }
        let w = 2*Double.pi*frequency, air = 1.2, cp = 1005.0, conductivity = 0.026
        let ratio = tortuosity/(sigma*viscous*phi)
        let visc = Self.root(Cx(1,4*Self.eta*air*w*ratio*ratio))
        let density = Cx(air*tortuosity/phi) + Cx(0,-sigma/w)*visc
        let factor = k0/(thermal*phi)
        let diffusion = cp*air*w/conductivity
        let heat = Self.root(Cx(1,4*factor*factor*diffusion))
        let t = Cx(1) + Cx(0,-phi/(k0*diffusion))*heat
        let bulk = Cx(air*speed*speed/phi)/(Cx(1.4) + Cx(-0.4)/t)
        let z = Self.root(density*bulk)*(1/(air*speed))
        let k = Self.root(density/bulk)*w
        guard z.abs.isFinite, k.abs.isFinite, z.re > 0, k.im <= 1e-8 else { return nil }
        return (z,k)
    }

    // Circular straight pores with interaction-adjusted end correction.
    // Atalla & Sgard, Journal of Sound and Vibration 303 (2007), 195–208.
    static func screen(radius r: Double, thickness h: Double, fraction p: Double) -> PorousFluid? {
        guard r > 0, h > 0, p > 0, p <= 0.5 else { return nil }
        let x = 2*sqrt(p/Double.pi)
        let correction = (1-1.13*x-0.09*x*x+0.27*x*x*x)*8*r/(3*Double.pi)
        return PorousFluid(phi:p,sigma:8*eta/(p*r*r),tortuosity:1+2*correction/h,viscous:r,thermal:r)
    }
}
