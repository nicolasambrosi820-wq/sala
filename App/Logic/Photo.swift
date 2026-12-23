import Foundation

/// Prospettiva di una foto: dai 4 angoli della parete di fondo alle misure della stanza.
struct PhotoRoom {
    /// Larghezza della parete, posizione della fotocamera e direzioni della stanza viste dalla fotocamera.
    var width: Double, height: Double, camera: (x: Double, y: Double, z: Double)
    private var a: V, b: V, n: V, focal: Double, cx: Double, cy: Double
    private typealias V = (Double, Double, Double)
    private static func dot(_ p: V, _ q: V) -> Double { p.0 * q.0 + p.1 * q.1 + p.2 * q.2 }
    private static func unit(_ p: V) -> V { let l = max(1e-12, dot(p, p).squareRoot()); return (p.0 / l, p.1 / l, p.2 / l) }
    private static func cross(_ p: V, _ q: V) -> V { (p.1 * q.2 - p.2 * q.1, p.2 * q.0 - p.0 * q.2, p.0 * q.1 - p.1 * q.0) }

    /// Angoli in pixel: alto sinistra, alto destra, basso destra, basso sinistra. `focal` in pixel, se la foto la conosce.
    init?(corners q: [Pt], size: (Double, Double), focal f0: Double?, height H: Double) {
        guard q.count == 4, H > 0.5 else { return nil }; let ox = size.0 / 2, oy = size.1 / 2, p = q.map { ($0.x - ox, $0.y - oy) }
        // Trasformazione dal quadrato unitario (u a destra, v in basso) alla foto.
        let dx1 = p[1].0 - p[2].0, dy1 = p[1].1 - p[2].1, dx2 = p[3].0 - p[2].0, dy2 = p[3].1 - p[2].1, sx = p[0].0 - p[1].0 + p[2].0 - p[3].0, sy = p[0].1 - p[1].1 + p[2].1 - p[3].1, det = dx1 * dy2 - dx2 * dy1
        guard abs(det) > 1e-6 else { return nil }; let g = (sx * dy2 - dx2 * sy) / det, h = (dx1 * sy - sx * dy1) / det
        let h1: V = (p[1].0 - p[0].0 + g * p[1].0, p[1].1 - p[0].1 + g * p[1].1, g), h2: V = (p[3].0 - p[0].0 + h * p[3].0, p[3].1 - p[0].1 + h * p[3].1, h), h3: V = (p[0].0, p[0].1, 1)
        // Se la foto non dice l'obiettivo, si ricava dagli angoli retti; di fronte non si può e si usa il grandangolo del telefono.
        var f = f0 ?? 0; let long = max(size.0, size.1)
        if f <= 0 { let k = -(h1.0 * h2.0 + h1.1 * h2.1) / (h1.2 * h2.2); f = abs(h1.2 * h2.2) * long * long > 0.02 && k > 0 ? k.squareRoot() : long * 0.75; if f < long * 0.35 || f > long * 3 { f = long * 0.75 } }
        func ray(_ v: V) -> V { (v.0 / f, v.1 / f, v.2) }; let A = ray(h1), B = ray(h2), T = ray(h3), s = H / Self.dot(B, B).squareRoot(); guard s.isFinite else { return nil }
        width = Self.dot(A, A).squareRoot() * s; height = H; focal = f; cx = ox; cy = oy
        b = Self.unit(B); let raw = Self.unit(A), k = Self.dot(raw, b); a = Self.unit((raw.0 - k * b.0, raw.1 - k * b.1, raw.2 - k * b.2)); n = Self.cross(a, b); if n.2 > 0 { n = (-n.0, -n.1, -n.2) }
        // Origine: angolo in basso a sinistra. x lungo la parete, y verso chi fotografa, z in alto.
        let o: V = ((T.0 + B.0) * s, (T.1 + B.1) * s, (T.2 + B.2) * s); camera = (-Self.dot(o, a), -Self.dot(o, n), Self.dot(o, b)); guard camera.y > 0.3, width > 0.3, width < 30, camera.y < 30 else { return nil }
    }
    private func look(_ q: Pt) -> (Double, Double, Double) { let r: V = ((q.x - cx) / focal, (q.y - cy) / focal, 1); return (Self.dot(r, a), Self.dot(r, n), -Self.dot(r, b)) }
    /// Punto del pavimento toccato nella foto.
    func floor(_ q: Pt) -> Pt? { let r = look(q); guard r.2 < -1e-4 else { return nil }; let t = -camera.z / r.2; let p = Pt(x: camera.x + r.0 * t, y: camera.y + r.1 * t); return p.y > -0.4 && p.y < camera.y ? p : nil }
    /// Punto della parete di fondo: distanza da sinistra e altezza.
    func wall(_ q: Pt) -> Pt? { let r = look(q); guard r.1 < -1e-4 else { return nil }; let t = -camera.y / r.1; return Pt(x: camera.x + r.0 * t, y: camera.z + r.2 * t) }
    /// Per disegnare sulla foto un punto della stanza.
    func project(_ x: Double, _ y: Double, _ z: Double) -> Pt? {
        let d = (x - camera.x, y - camera.y, z - camera.z), v: V = (a.0 * d.0 + n.0 * d.1 - b.0 * d.2, a.1 * d.0 + n.1 * d.1 - b.1 * d.2, a.2 * d.0 + n.2 * d.1 - b.2 * d.2); guard v.2 > 0.05 else { return nil }; return Pt(x: v.0 / v.2 * focal + cx, y: v.1 / v.2 * focal + cy)
    }
    /// Mobile dai suoi due angoli davanti in basso: posizione, larghezza e verso.
    func furniture(_ k: FurnitureKind, _ p: Pt, _ q: Pt) -> Furniture {
        let dx = abs(p.x - q.x), dy = abs(p.y - q.y), mx = (p.x + q.x) / 2, my = (p.y + q.y) / 2; var f = Furniture(kind: k, x: mx, y: my)
        f.w = min(5, max(0.25, hypot(dx, dy))); if dx >= dy { f.turns = 0; f.y = my - f.d / 2 } else if camera.x > mx { f.turns = 3; f.x = mx - f.d / 2 } else { f.turns = 1; f.x = mx + f.d / 2 }; return f
    }
}
