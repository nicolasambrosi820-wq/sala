import Foundation

public enum RoomImportValidator {
    public enum Origin: String, Codable {
        case misurato_metro, misurato_sensore, stimato_foto, tabella_default, sconosciuto
    }
    public enum Material: String, Codable { case muratura, leggero, cartongesso, legno, sconosciuto }
    public enum Role: String, Codable { case L, R, sub, surround }
    public enum Kind: String, Codable { case porta, finestra, apertura }
    public enum State: String, Codable { case aperta, chiusa, parziale, sconosciuto }
    public struct Opening: Codable {
        public let kind: Kind, wall: Int, offset: Double, width: Double
        public let sill, height: Double?
        public let state, curtain: State?
        public let unit: String?
    }
    public struct ObjectBox: Codable {
        public let name: String
        public let center, size: [Double]
        public let unit: String?
    }
    public struct Speaker: Codable {
        public let role: Role
        public let box: ObjectBox
        public let acousticCenter: [Double]
        public let unit: String?
    }
    public struct Room: Codable {
        public let version: Int?
        public let unit: String
        public let polygon: [[Double]]
        public let height: Double?
        public let diagonals: [Double]?
        public let materials: [Material]?
        public let openings: [Opening]?
        public let furniture: [ObjectBox]?
        public let speakers: [Speaker]
        public let p0: [Double]
        public let origins: [String: Origin]?
    }
    public struct Report {
        public let room: Room?
        public let errors, warnings: [String]
        public var valid: Bool { room != nil && errors.isEmpty }
    }
    private typealias P = [Double]
    private static let eps = 1e-8
    private static func cross(_ a: P, _ b: P, _ c: P) -> Double {
        (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])
    }
    private static func distance(_ a: P, _ b: P) -> Double { hypot(a[0]-b[0], a[1]-b[1]) }
    private static func on(_ a: P, _ b: P, _ p: P) -> Bool {
        abs(cross(a,b,p)) < eps && (0...1).allSatisfy {
            p[$0] >= min(a[$0],b[$0])-eps && p[$0] <= max(a[$0],b[$0])+eps
        }
    }
    private static func intersects(_ a: P, _ b: P, _ c: P, _ d: P) -> Bool {
        if on(a,b,c) || on(a,b,d) || on(c,d,a) || on(c,d,b) { return true }
        return cross(a,b,c)*cross(a,b,d) < 0 && cross(c,d,a)*cross(c,d,b) < 0
    }
    public static func validate(_ data: Data) -> Report {
        var errors = [String](), warnings = [String]()
        let r: Room
        do { r = try JSONDecoder().decode(Room.self, from: data) }
        catch { return Report(room: nil, errors: ["JSON o campi non validi — \(error)"], warnings: []) }
        func report() -> Report { Report(room: errors.isEmpty ? r : nil, errors: errors, warnings: warnings) }
        func unit(_ u: String?) { if let u, u != "m" { errors.append("unit: consentiti solo metri") } }
        unit(r.unit)
        if !(1...2).contains(r.version ?? 1) { errors.append("version: versione non supportata") }
        let v = r.polygon, n = v.count - 1
        guard (3...512).contains(n), v.allSatisfy({ p in
            (2...3).contains(p.count) && p.allSatisfy { $0.isFinite && abs($0) <= 10000 } &&
            (p.count == 2 || abs(p[2]) < eps)
        }) else { errors.append("polygon: vertici invalidi o pavimento diverso da z=0"); return report() }
        guard distance(v[0],v[n]) < eps else { errors.append("polygon: pianta aperta"); return report() }
        var area = 0.0, lengths = [Double]()
        for i in 0..<n {
            let a = v[i], b = v[i+1], c = v[(i+2)%n]
            let len = distance(a,b)
            lengths.append(len)
            if len < 0.001 || on(a,b,c) || on(b,c,a) { errors.append("polygon: lato nullo o sovrapposto \(i)") }
            area += cross([0,0],a,b)
            for j in (i+1)..<n where j > i+1 && !(i == 0 && j == n-1) {
                if intersects(a,b,v[j],v[j+1]) { errors.append("polygon: autointersezione \(i),\(j)"); return report() }
            }
        }
        if abs(area) < eps { errors.append("polygon: area nulla") }
        if !errors.isEmpty { return report() }
        if let h = r.height {
            if h <= 0 || h > 100 { errors.append("height: quota invalida") }
        } else { warnings.append("height: altezza mancante") }
        if let m = r.materials, m.count != n { errors.append("materials: occorre un materiale per lato") }
        if r.materials == nil { warnings.append("materials: pareti ignote") }
        if let d = r.diagonals {
            if d.count != 2 || d.contains(where: { $0 <= 0 }) { errors.append("diagonals: richieste due lunghezze positive") }
            else {
                let expected = [distance(v[0],v[2]),distance(v[1],v[3])]
                if (0...1).contains(where: { abs(d[$0]-expected[$0]) > max(0.03,expected[$0]*0.01) }) {
                    warnings.append("diagonals: misure incoerenti")
                }
                if n == 4 && abs(d[0]-d[1]) > max(d[0],d[1])*0.01 { warnings.append("square: possibile fuori squadra") }
            }
        } else { warnings.append("diagonals: controllo assente") }
        if n == 4, let lo = lengths.min(), let hi = lengths.max(), hi/lo <= 1.05 {
            warnings.append("modes: pianta quasi quadrata, verificare sovrapposizioni")
        }
        let openings = r.openings ?? []
        if !openings.contains(where: { $0.kind == .porta }) { warnings.append("door: porta mancante") }
        for (i,o) in openings.enumerated() {
            unit(o.unit)
            let z = o.sill ?? 0
            if !lengths.indices.contains(o.wall) || o.width <= 0 || o.offset < 0 ||
                o.offset+o.width > lengths[o.wall]+eps || z < 0 || (o.height ?? 1) <= 0 ||
                z+(o.height ?? 0) > (r.height ?? .infinity)+eps { errors.append("openings[\(i)]: ingombro invalido") }
            if o.state == nil || o.state == .sconosciuto { warnings.append("state: apertura \(i) non dichiarata") }
            if o.kind == .finestra && (o.curtain == nil || o.curtain == .sconosciuto) { warnings.append("curtain: stato tenda \(i) ignoto") }
        }
        func inside(_ p: P) -> Bool {
            guard p.count == 3, p.allSatisfy({ $0.isFinite && abs($0) <= 10000 }),
                  p[2] >= -eps, p[2] <= (r.height ?? .infinity)+eps else { return false }
            var odd = false
            for i in 0..<n {
                let a = v[i], b = v[i+1]
                if on(a,b,p) { return true }
                if (a[1] > p[1]) != (b[1] > p[1]) {
                    if p[0] < a[0]+(p[1]-a[1])*(b[0]-a[0])/(b[1]-a[1]) { odd.toggle() }
                }
            }
            return odd
        }
        func box(_ obj: ObjectBox, _ path: String) {
            unit(obj.unit)
            let c = obj.center, d = obj.size
            guard inside(c), d.count == 3, d.allSatisfy({ $0 > 0 && $0 <= 1000 }) else {
                errors.append(path + ": centro o dimensioni invalidi"); return
            }
            for x in [-0.5,0.5] { for y in [-0.5,0.5] { for z in [-0.5,0.5] {
                if !inside([c[0]+x*d[0],c[1]+y*d[1],c[2]+z*d[2]]) {
                    errors.append(path + ": box fuori stanza"); return
                }
            } } }
            // Un rientro concavo può attraversare il box anche con otto vertici interni.
            for i in 0..<n {
                var low = 0.0, high = 1.0
                for axis in 0...1 {
                    let delta = v[i+1][axis] - v[i][axis], x = c[axis] - v[i][axis]
                    let radius = d[axis]/2 - eps
                    if abs(delta) < eps { if abs(x) >= radius { high = -1 }; continue }
                    let a = (x-radius)/delta, b = (x+radius)/delta
                    low = max(low,min(a,b)); high = min(high,max(a,b))
                }
                if low < high { errors.append(path + ": box attraversa parete"); return }
            }
        }
        if !inside(r.p0) { errors.append("p0: punto di ascolto fuori stanza") }
        for (i,b) in (r.furniture ?? []).enumerated() { box(b,"furniture[\(i)]") }
        for (i,s) in r.speakers.enumerated() {
            unit(s.unit); box(s.box,"speakers[\(i)]")
            if !inside(s.acousticCenter) { errors.append("speakers[\(i)]: centro acustico fuori stanza") }
            else if s.role == .sub && v.contains(where: { distance($0,s.acousticCenter) < 0.5 }) {
                warnings.append("sub: vicino a un angolo")
            }
        }
        if r.speakers.isEmpty { warnings.append("speakers: nessun diffusore") }
        return report()
    }
}
