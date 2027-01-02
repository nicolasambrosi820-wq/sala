import UIKit
import SceneKit

enum BenchDetail {
    // Rettangoli e venatura sono in spazio UV, generati una volta per tutte le tavole.
    static let oak: UIImage = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 1024), format: format).image { context in
            let c = context.cgContext
            c.setFillColor(UIColor(hex: 0xC89564).cgColor)
            c.fill(CGRect(x: 0, y: 0, width: 1024, height: 1024))
            var seed: UInt32 = 87
            func noise() -> Double {
                seed = seed &* 1664525 &+ 1013904223
                return Double(seed >> 8) / 16777216
            }
            for _ in 0..<2900 {
                let y = noise() * 1060 - 18
                let color = noise() > 0.42 ? UIColor(hex: 0x613A24) : UIColor(hex: 0xFFE0AA)
                c.setStrokeColor(color.withAlphaComponent(0.04 + noise() * 0.12).cgColor)
                c.setLineWidth(0.3 + noise() * 1.5)
                for x in stride(from: 0, through: 1024, by: 16) {
                    let t = Double(x) / 1024 * 2 * Double.pi
                    let dy = 8 * sin(t + y / 98) + 2 * cos(3 * t + y / 25) + noise()
                    let p = CGPoint(x: Double(x), y: y + dy)
                    if x == 0 { c.move(to: p) } else { c.addLine(to: p) }
                }
                c.strokePath()
            }
        }
    }()

    static func screw() -> SCNNode {
        let metal = Gloss.studio.skin(0xB6B4AE, 0.25, metal: 0.9)
        let n = SCNNode(Mesh.lathe([(0.0001,-0.019),(0.0016,-0.016),(0.0016,-0.0015),
            (0.0048,-0.0007),(0.0048,0.0008),(0.0043,0.0016),(0.003,0.002),(0.0001,0.002)], metal, sides: 36))
        let thread: [SIMD3<Double>] = (0...128).map { i in
            let a = Double(i) * Double.pi / 8
            return SIMD3(0.00164 * cos(a), -0.016 + Double(i) * 0.0001, 0.00164 * sin(a))
        }
        n.addChildNode(SCNNode(Mesh.tube(thread, 0.00029, metal, sides: 5)))
        let dark = Gloss.studio.skin(0x282625, 0.58)
        n.addChildNode(.box(0.006,0.00018,0.00096,0.00008,dark,0,0.002,0))
        n.addChildNode(.box(0.00096,0.00018,0.006,0.00008,dark,0,0.002,0))
        return n.flattenedClone()
    }

    static func foam(_ index: Int, residue: Bool) -> SCNNode {
        let mat = Gloss.studio.skin(residue ? 0x946435 : 0x443F36, 0.94)
        let arc: [SIMD3<Double>] = (0...24).map { j in
            let a = (Double(index) - 0.5 + Double(j) / 24) * Double.pi / 4
            let r = 0.128 + 0.0006 * sin(a * 59)
            return SIMD3(sin(a) * r, residue ? 0.110 : 0.114 + sin(a * 37) * 0.0007, cos(a) * r)
        }
        let n = SCNNode(Mesh.tube(arc, residue ? 0.002 : 0.008, mat, sides: 14))
        if !residue {
            for j in stride(from: 1, to: 24, by: 2) {
                let p = arc[j]
                let chip = SCNNode.box(0.005,0.002,0.004,0.0006,mat,p.x,p.y + 0.007,p.z)
                chip.eulerAngles.y = Float(j)
                n.addChildNode(chip)
            }
        }
        return n.flattenedClone()
    }

    // Sette trefoli in coordinate locali, con un'anima centrale.
    static func copper(_ turn: Double) -> SCNNode {
        let n = SCNNode()
        let m = Gloss.studio.skin(0xDC894B, 0.26, metal: 0.93)
        for strand in 0...6 {
            let path: [SIMD3<Double>] = (0...40).map { j in
                let u = Double(j) / 40
                let angle = Double(strand) * Double.pi / 3 + u * turn * 6 * Double.pi
                let radius = strand == 6 ? 0.0 : 0.0018 + (1 - turn) * u * 0.003
                return SIMD3(0.035 * u, radius * sin(angle), radius * cos(angle))
            }
            n.addChildNode(SCNNode(Mesh.tube(path,0.00084,m,sides:8)))
        }
        return n.flattenedClone()
    }

    static func lead(_ a: SIMD3<Double>, _ b: SIMD3<Double>, red: Bool) -> SCNNode {
        let points: [SIMD3<Double>] = (0...24).map { j in
            let u = Double(j) / 24
            var p = a + (b - a) * u
            p.y = max(0.012, p.y - 0.038 * sin(Double.pi * u))
            p.z += 0.024 * sin(Double.pi * u)
            return p
        }
        let m = Gloss.studio.skin(red ? 0xA72E25 : 0x242427, 0.53)
        return SCNNode(Mesh.tube(points, 0.0017, m, sides: 10))
    }
}
