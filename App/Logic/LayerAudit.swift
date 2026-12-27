import Foundation

// exp(+jωt), volume velocity per unit area positive into the wall.
// Pressure and normal velocity scaled by Z0. Rigid backing: (p,u)=(1,0).
// The Miki approximation is limited here to the conventional f/σ range.
// Normal propagation by default. Extended reaction conserves tangential wavenumber.
enum LayerAudit {
    enum Layer {
        case air(Double)
        case fibre(Double,Double)
        case facing(Double)
        case fluid(Double,PorousFluid)
    }
    struct Result { let impedance: Cx; let reflection: Cx; let alpha: Double }
    static func solve(_ layers: [Layer], frequency f: Double, speed: Double, angle: Double, extended: Bool = false) -> Result? {
        guard speed > 0, f > 0, angle >= 0, angle < 90 else { return nil }
        var p = Cx(1), u = Cx(0)
        let j = Cx(0,1), k = 2*Double.pi*f/speed
        let theta = angle*Double.pi/180
        let tangential = k*sin(theta)
        for layer in layers.reversed() {
            let z: Cx, phase: Cx
            switch layer {
            case .fluid(let d,let model):
                guard d > 0, let state = model.state(frequency:f,speed:speed) else { return nil }
                if extended && angle > 0 {
                    var normal = PorousFluid.root(state.k*state.k + Cx(-tangential*tangential))
                    if normal.im > 0 { normal = normal * -1 }
                    guard normal.abs > 1e-10 else { return nil }
                    z = state.z*state.k/normal
                    phase = normal*d
                } else { z = state.z; phase = state.k*d }
            case .facing(let resistance):
                guard resistance >= 0 else { return nil }
                p = p + u*(resistance/(1.2*speed))
                continue
            case .air(let d):
                guard d >= 0 else { return nil }
                let cosine = extended ? cos(theta) : 1.0
                z = Cx(1/cosine); phase = Cx(k*d*cosine)
            case .fibre(let d,let sigma):
                guard !extended else { return nil }
                let x = f/sigma
                guard d > 0, x >= 0.01, x <= 1 else { return nil }
                let a = pow(x,-0.632), b = pow(x,-0.618)
                z = Cx(1+0.070*a,-0.107*a)
                phase = Cx(1+0.109*b,-0.160*b)*(k*d)
            }
            guard abs(phase.im) < 80 else { return nil }
            let c = Cx(cos(phase.re)*cosh(phase.im),-sin(phase.re)*sinh(phase.im))
            let s = Cx(sin(phase.re)*cosh(phase.im),cos(phase.re)*sinh(phase.im))
            let newP = c*p + j*s*z*u
            let newU = (j*s/z)*p + c*u
            let norm = max(newP.abs,newU.abs)
            guard norm > 0, norm.isFinite else { return nil }
            p = newP*(1/norm); u = newU*(1/norm)
        }
        guard u.abs > 1e-10 else { return nil }
        let zs = p/u
        let projected = zs*cos(angle*Double.pi/180)
        let r = (projected + Cx(-1))/(projected + Cx(1))
        guard zs.re >= -1e-9, r.abs.isFinite, r.abs <= 1.0000001 else { return nil }
        return Result(impedance:zs,reflection:r,alpha:max(0,1-r.abs*r.abs))
    }
}
