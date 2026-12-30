import Foundation

/// Da dove si fotografa la stanza stando dentro: in fondo, di lato, in piedi, con le due casse in vista.
struct Lookout: Equatable { var x, y, z, yaw, pitch, span: Double }
extension Project {
    var lookout: Lookout? {
        guard !speakers.isEmpty else { return nil }
        let b = room.bounds, f = front, n = Double(speakers.count), cx = speakers.map(\.x).reduce(0, +) / n, cy = speakers.map(\.y).reduce(0, +) / n
        func turn(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
        // Quello che da in piedi copre la vista: armadi, librerie, colonne.
        let tall = room.furniture.filter { $0.h > 1.25 && !$0.kind.hung }
        func covers(_ q: Furniture, _ x: Double, _ y: Double, _ more: Double) -> Bool { let w = (q.turns % 2 == 0 ? q.w : q.d) / 2 + more, d = (q.turns % 2 == 0 ? q.d : q.w) / 2 + more; return abs(x - q.x) < w && abs(y - q.y) < d }
        func free(_ x: Double, _ y: Double) -> Bool { let m = 0.22; return [(0.0, 0.0), (m, 0), (-m, 0), (0, m), (0, -m)].allSatisfy { room.contains(x + $0.0, y + $0.1) } && !tall.contains { covers($0, x, y, 0.3) } }
        var best: (Double, Double, Double)?; let N = 24
        for i in 0...N { for j in 0...N {
            let x = b.x0 + (b.x1 - b.x0) * Double(i) / Double(N), y = b.y0 + (b.y1 - b.y0) * Double(j) / Double(N), dx = cx - x, dy = cy - y, far = hypot(dx, dy); guard far > 0.8, free(x, y) else { continue }
            let off = abs(turn(atan2(dx, dy) - atan2(f.x, f.y))); guard off < 0.95 else { continue }
            var v = min(far, 5.5) - abs(off - 0.38) * 2.2
            for s in speakers { for k in 1..<12 { let t = Double(k) / 12, px = x + (s.x - x) * t, py = y + (s.y - y) * t; if !room.contains(px, py) || tall.contains(where: { covers($0, px, py, 0) }) { v -= 1.6; break } } }
            for o in room.openings where o.kind == .finestra && room.poly.indices.contains(o.wall) { let p = room.poly[o.wall], q = room.poly[room.next(o.wall)]; if abs(turn(atan2((p.x + q.x) / 2 - x, (p.y + q.y) / 2 - y) - atan2(dx, dy))) < 0.7 { v += 0.35; break } }
            if v > (best?.0 ?? -99) { best = (v, x, y) }
        } }
        guard let (_, x, y) = best else { return nil }
        let z = max(1.1, min(1.62, room.height(x, y) - 0.35)), yaw = atan2(cx - x, cy - y), far = max(0.8, hypot(cx - x, cy - y))
        let span = speakers.map { abs(turn(atan2($0.x - x, $0.y - y) - yaw)) + atan(speaker.w / 2000 / max(0.4, hypot($0.x - x, $0.y - y))) + 0.05 }.max() ?? 0
        return Lookout(x: x, y: y, z: z, yaw: yaw, pitch: -min(0.24, atan2(z - 0.75, far)), span: span)
    }
}
