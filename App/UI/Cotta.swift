import SceneKit
import UIKit

/// Casse modellate pezzo per pezzo, con luce e ombre già dentro la foto. Qui si aggiungono solo i riflessi, che seguono la vista.
enum Cotta {
    private struct Part { var p: [SCNVector3]; var n: [SCNVector3]; var uv: [CGPoint]; var sets: [[Int32]] }
    private static var parts: [String: Part] = [:], none: Set<String> = [], looks: [String: UIImage] = [:]
    /// La finitura in cui è stata fotografata: con quella non si tocca niente.
    private static let born: [String: Finish] = {
        guard let u = Bundle.main.url(forResource: "nate", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) else { return [:] }; var o: [String: Finish] = [:]
        for l in t.split(separator: "\n") { let p = l.split(separator: " "); if p.count == 2 { o[String(p[0])] = p[1] == "bianco" ? .bianco : p[1] == "nero" ? .nero : .legno } }; return o
    }()
    /// I modelli stanno nell'app compressi: i primi quattro byte dicono se vanno aperti.
    private static func open(_ d: Data) -> Data? {
        guard d.prefix(4) == Data("CSZ1".utf8) else { return d }
        #if canImport(Darwin)
        return try? (d.dropFirst(4) as NSData).decompressed(using: .zlib) as Data
        #else
        return nil
        #endif
    }
    /// I mobili su misura arrivano dentro il file della stanza e restano nei documenti dell'app.
    struct Piece: Codable { var mesh: Data; var skin: Data }
    private static let folder = URL.documentsDirectory.appending(path: "misura")
    private static func where_(_ n: String, _ e: String = "cassa") -> URL? { guard n.hasPrefix("su_") else { return Rete.file(n, e) }; let u = folder.appending(path: n + "." + e); return FileManager.default.fileExists(atPath: u.path(percentEncoded: false)) ? u : nil }
    static func keep(_ all: [String: Piece]) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (n, p) in all where n.hasPrefix("su_") && slug(n) == n && n.count < 80 { try? p.mesh.write(to: folder.appending(path: n + ".cassa"), options: .atomic); try? p.skin.write(to: folder.appending(path: n + ".webp"), options: .atomic); parts[n] = nil; none.remove(n); looks[n] = nil }
    }
    static func pieces(_ r: Room) -> [String: Piece]? {
        var o: [String: Piece] = [:]; for n in Set(r.furniture.compactMap(\.made)) { if let a = where_(n), let b = where_(n, "webp"), let x = try? Data(contentsOf: a), let y = try? Data(contentsOf: b) { o[n] = Piece(mesh: x, skin: y) } }; return o.isEmpty ? nil : o
    }
    static func piece(_ name: String) -> SCNNode? {
        guard name.hasPrefix("su_"), let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.8, map: own, baked: true, shine: 0.008), s.skin(0xFFFFFF, 0.3, map: own, baked: true, shine: 0.03), s.skin(0xFFFFFF, 0.28, metal: 0.8, map: own)]
        // I mobili sono piu' alti delle casse: nel file sono a meta' misura.
        let n = SCNNode(geometry: g), o = SCNNode(); n.scale = SCNVector3(2, 2, 2); o.addChildNode(n); return o
    }
    static func common(_ m: SpeakerModel) -> Bool { let n = slug(m); return born[n] != nil && Rete.list[n] == nil }
    static func ready(_ m: SpeakerModel) -> Bool { Rete.here(slug(m)) }
    static func ready(_ m: AmpModel) -> Bool { Rete.here(slug(m.full)) }
    static func slug(_ m: SpeakerModel) -> String { slug(m.brand + " " + m.name) }
    static func slug(_ t: String) -> String {
        var o = "", gap = true; for c in t.unicodeScalars { if (48...57).contains(c.value) || (65...90).contains(c.value) || (97...122).contains(c.value) { o.unicodeScalars.append(c); gap = false } else if !gap { o += "_"; gap = true } }
        return o.hasSuffix("_") ? String(o.dropLast()) : o
    }
    static func natural(_ m: SpeakerModel) -> Finish? { let n = slug(m); return Rete.list[n] != nil ? born[n] ?? .legno : load(n) == nil ? nil : born[n] ?? .legno }
    /// È arrivato dalla rete: si può riprovare a leggerlo.
    static func arrived(_ n: String) { none.remove(n); parts[n] = nil; looks = looks.filter { !$0.key.hasPrefix(n) }; shapes = [:] }
    private static func load(_ name: String) -> Part? {
        if let q = parts[name] { return q }; if none.contains(name) || !Rete.here(name) { none.insert(name); Task { @MainActor in Rete.shared.want(name) }; return nil }
        guard let u = where_(name) ?? Bundle.main.url(forResource: name, withExtension: "cassa"), let raw = try? Data(contentsOf: u), let d = open(raw), d.count > 16 else { none.insert(name); return nil }
        let q: Part? = d.withUnsafeBytes { (b: UnsafeRawBufferPointer) -> Part? in
            func w(_ o: Int) -> Int { Int(b.loadUnaligned(fromByteOffset: o, as: UInt32.self)) }; let short = w(0) >> 31 == 1, nv = w(0) & 0x7FFF_FFFF, c = [w(4), w(8), w(12)], step = short ? 2 : 4, o1 = 16, o2 = o1 + nv * 6, o3 = o2 + nv * 4, o4 = o3 + nv * 4; guard d.count == o4 + (c[0] + c[1] + c[2]) * step else { return nil }
            var r = Part(p: [], n: [], uv: [], sets: []); r.p.reserveCapacity(nv); r.n.reserveCapacity(nv); r.uv.reserveCapacity(nv)
            func s(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int16.self)) / 20000 }; func t(_ o: Int) -> CGFloat { CGFloat(b.loadUnaligned(fromByteOffset: o, as: UInt16.self)) / 65535 }; func m(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int8.self)) / 127 }
            for i in 0..<nv { let x = o1 + i * 6, y = o2 + i * 4, z = o3 + i * 4; r.p.append(SCNVector3(s(x), s(x + 2), s(x + 4))); r.uv.append(CGPoint(x: t(y), y: t(y + 2))); r.n.append(SCNVector3(m(z), m(z + 1), m(z + 2))) }
            var o = o4; for k in c { r.sets.append(short ? (0..<k).map { Int32(b.loadUnaligned(fromByteOffset: o + $0 * 2, as: UInt16.self)) } : (0..<k).map { Int32(bitPattern: b.loadUnaligned(fromByteOffset: o + $0 * 4, as: UInt32.self)) }); o += k * step }; return r
        }
        if let q { parts[name] = q } else { none.insert(name) }; return q
    }
    /// La foto cotta, oppure la stessa col mobile in un altro colore: restano ombre e vena, cambia la tinta.
    private static func image(_ name: String, _ f: Finish?) -> UIImage? {
        let key = name + (f?.rawValue ?? ""); if let i = looks[key] { return i }; guard let u = where_(name, "webp") ?? Bundle.main.url(forResource: "c_" + name, withExtension: "webp") ?? Bundle.main.url(forResource: name, withExtension: "jpg"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) else { return nil }
        guard let f, let c = i.cgImage else { looks[key] = i; return i }
        let w = c.width, h = c.height; var px = [UInt8](repeating: 255, count: w * h * 4); guard let g = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return i }; g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
        let from: Double = switch born[name] ?? .legno { case .bianco: 205; case .nero: 34; default: 122 }, want: [Double] = switch f { case .nero: [30, 31, 33]; case .bianco: [222, 221, 217]; default: [122, 82, 56] }, power = f == .bianco ? 0.55 : 0.9
        let t: [[UInt8]] = want.map { v in (0..<256).map { l in UInt8(max(0, min(255, v * min(1.4, pow(Double(l) / from, power))))) } }
        for o in stride(from: 0, to: px.count, by: 4) { let l = (Int(px[o]) * 77 + Int(px[o + 1]) * 151 + Int(px[o + 2]) * 28) >> 8; for j in 0..<3 { px[o + j] = t[j][l] } }
        guard let q = Surf.bitmap(px, w, h) else { return i }; let r = UIImage(cgImage: q); looks[key] = r; return r
    }
    /// Un ampli modellato pezzo per pezzo dalle foto: `nil` se quel modello non c'è ancora.
    static func amp(_ m: AmpModel) -> SCNNode? {
        let name = slug(m.full); guard let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.32, map: own, baked: true, shine: 0.04), s.skin(0xFFFFFF, 0.28, map: own, baked: true, shine: 0.035), s.skin(0xFFFFFF, 0.24, metal: 0.9, map: own)]; return SCNNode(g)
    }
    /// Le due casse di una coppia sono la stessa forma: si prepara una volta sola.
    private static var shapes: [String: SCNGeometry] = [:]
    static func node(_ m: SpeakerModel, _ f: Finish) -> SCNNode? {
        let name = slug(m), key = "\(name) \(f) \(ObjectIdentifier(Gloss.current))"; if let g = shapes[key] { return SCNNode(geometry: g) }; guard let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current, same = f == (born[name] ?? .legno)
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.34, map: own, baked: true, shine: 0.04), s.skin(0xFFFFFF, f == .legno ? 0.11 : 0.24, map: same ? own : image(name, f), baked: true, shine: f == .legno ? 0.04 : 0.03), s.skin(0xFFFFFF, 0.24, metal: 0.9, map: own)]; if shapes.count > 5 { shapes = [:] }; shapes[key] = g; return SCNNode(g)
    }
}
