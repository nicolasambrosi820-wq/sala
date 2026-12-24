import Foundation

/// Mobile dal frontale curvo, che si stringe verso il dorso. Solo punti e triangoli: chi disegna ci mette il materiale.
struct Prow {
    var p: [SIMD3<Double>] = [], n: [SIMD3<Double>] = [], uv: [(Double, Double)] = [], idx: [Int32] = []
    /// Pianta del mobile, da dietro a destra girando davanti fino a dietro a sinistra. `nose` è quanto sporge la curva, `tail` quanto è largo il dorso.
    struct Plan {
        var w: Double, d: Double, nose: Double, tail: Double
        private static let e = 2.25
        /// Quanto è avanti il frontale in quel punto.
        func front(_ x: Double) -> Double { d / 2 - nose + nose * pow(max(0, 1 - pow(min(1, abs(x) / (w / 2)), Self.e)), 1 / Self.e) }
        func points(_ inset: Double = 0) -> [(x: Double, z: Double)] {
            let a = w / 2, z0 = d / 2 - nose, zb = -d / 2, N = 40, B = 16; var o: [(x: Double, z: Double)] = []
            for i in 0..<B { let t = 1 - Double(i) / Double(B); o.append((a * (1 - (1 - tail) * t * t), z0 + (zb - z0) * t)) }
            for i in 0...N { let t = Double(i) / Double(N) * .pi, c = cos(t), s = sin(t); o.append((a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / Self.e), z0 + nose * pow(abs(s), 2 / Self.e))) }
            for i in 1...B { let t = Double(i) / Double(B); o.append((-a * (1 - (1 - tail) * t * t), z0 + (zb - z0) * t)) }
            guard inset > 0 else { return o }; let k = (a - inset) / a, kz = (d - 2 * inset) / d; return o.map { ($0.x * k, $0.z * kz) }
        }
    }
    private static func unit(_ v: SIMD3<Double>) -> SIMD3<Double> { v / max(1e-9, (v * v).sum().squareRoot()) }
    private mutating func add(_ q: SIMD3<Double>, _ m: SIMD3<Double>, _ u: Double, _ v: Double) -> Int32 { p.append(q); n.append(m); uv.append((u, v)); return Int32(p.count - 1) }
    /// Fascia verticale lungo la pianta: `rows` sono altezza e rientro. La vena sale dritta.
    mutating func wall(_ f: Plan, _ rows: [(y: Double, inset: Double)], holes: [(y: Double, r: Double)] = []) {
        var at: [[Int32]] = []; let base = f.points()
        for (j, r) in rows.enumerated() {
            let l = f.points(r.inset), a = rows[max(0, j - 1)], b = rows[min(rows.count - 1, j + 1)], lean = (b.inset - a.inset) / max(1e-6, hypot(b.y - a.y, b.inset - a.inset)); var row: [Int32] = [], run = 0.0
            for i in l.indices {
                if i > 0 { run += hypot(base[i].x - base[i - 1].x, base[i].z - base[i - 1].z) }
                let u = l[max(0, i - 1)], v = l[min(l.count - 1, i + 1)], out = Self.unit(SIMD3(-(v.z - u.z), 0, v.x - u.x)) * -1; row.append(add(SIMD3(l[i].x, r.y, l[i].z), Self.unit(SIMD3(out.x, lean, out.z)), r.y / 0.9, run / 0.9))
            }
            at.append(row)
        }
        for j in 0..<(rows.count - 1) { for i in 0..<(at[j].count - 1) {
            let q = [at[j][i], at[j + 1][i], at[j + 1][i + 1], at[j][i + 1]], c = q.reduce(SIMD3<Double>()) { $0 + p[Int($1)] } / 4
            if c.z > f.d / 2 - f.nose, holes.contains(where: { hypot(c.x, c.y - $0.y) < $0.r }) { continue }
            idx += [q[0], q[1], q[2], q[0], q[2], q[3]]
        } }
        // Il dorso chiude la pianta.
        for j in 0..<(rows.count - 1) { let l = f.points(rows[j].inset), m = f.points(rows[j + 1].inset); guard let a = l.first, let b = l.last, let c = m.first, let e = m.last else { continue }
            let k = SIMD3(0.0, 0, -1), q = [add(SIMD3(a.x, rows[j].y, a.z), k, 0, 0), add(SIMD3(b.x, rows[j].y, b.z), k, 0, a.x * 2 / 0.9), add(SIMD3(e.x, rows[j + 1].y, e.z), k, 1, a.x * 2 / 0.9), add(SIMD3(c.x, rows[j + 1].y, c.z), k, 1, 0)]; idx += [q[0], q[1], q[2], q[0], q[2], q[3]] }
    }
    /// Coperchio appena bombato.
    mutating func lid(_ f: Plan, y: Double, rise: Double, inset: Double) {
        let l = f.points(inset), R = 10; var last: [Int32] = []
        for j in 0...R { let t = Double(j) / Double(R), y1 = y + rise * (1 - t * t); var row: [Int32] = []
            for q in l { let r = max(0.02, hypot(q.x, q.z)), k = 2 * rise * t / r; row.append(add(SIMD3(q.x * t, y1, q.z * t), Self.unit(SIMD3(q.x / r * k, 1, q.z / r * k)), q.x * t / 0.9, q.z * t / 0.9)) }
            if j > 0 { for i in 0..<l.count { let e = (i + 1) % l.count; idx += [last[i], row[e], row[i], last[i], last[e], row[e]] } }; last = row }
    }
}
