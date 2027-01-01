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
    struct Piece: Codable { var mesh: Data; var skin: Data; var photo: Data? = nil }
    private static let folder = URL.documentsDirectory.appending(path: "misura")
    private static func where_(_ n: String, _ e: String = "cassa") -> URL? { if !n.hasPrefix("su_") { if let u = Rete.file(n, e) { return u }; guard !n.hasPrefix("sc_"), Rete.list[n] == nil, Bundle.main.url(forResource: n, withExtension: "cassa") == nil else { return nil } }; let u = folder.appending(path: n + "." + e); return FileManager.default.fileExists(atPath: u.path(percentEncoded: false)) ? u : nil }
    static func keep(_ all: [String: Piece]) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let guests = Guests.now.names
        for (n, p) in all where (n.hasPrefix("su_") || guests.contains(n)) && slug(n) == n && n.count < 80 { if let f = p.photo { try? f.write(to: folder.appending(path: n + ".foto"), options: .atomic) }; try? p.mesh.write(to: folder.appending(path: n + ".cassa"), options: .atomic); try? p.skin.write(to: folder.appending(path: n + ".webp"), options: .atomic); arrived(n) }
    }
    private static let book = folder.appending(path: "ospiti.json")
    /// Casse e ampli ricevuti le altre volte.
    static func recall() { if let d = try? Data(contentsOf: book), let g = try? JSONDecoder().decode(Guests.self, from: d) { var n = Guests(); n.take(g.speakers, g.amps); Guests.now = n } }
    /// Mette in catalogo quello che porta una stanza: i modelli elencati nel file e quelli che usa, se è arrivata anche la loro forma.
    static func welcome(_ p: Project, _ s: [SpeakerModel], _ a: [AmpModel], _ all: [String: Piece]) {
        let old = Guests.now; Guests.now.take(s + p.usedSpeakers.filter { all[slug($0)] != nil }, a + p.usedAmps.filter { all[slug($0.full)] != nil })
        keep(all); if Guests.now != old { try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true); try? JSONEncoder().encode(Guests.now).write(to: book, options: .atomic) }
    }
    static func photo(_ n: String) -> UIImage? { guard !n.isEmpty, Guests.now.names.contains(n) else { return nil }; return UIImage(contentsOfFile: folder.appending(path: n + ".foto").path(percentEncoded: false)) }
    /// La forma dei mobili su misura e dei modelli ricevuti, da mandare insieme alla stanza.
    static func pieces(_ p: Project) -> [String: Piece]? {
        var o: [String: Piece] = [:]; let guests = Guests.now.names, used = p.usedSpeakers.map { slug($0) } + p.usedAmps.map { slug($0.full) }
        for n in Set(p.room.furniture.compactMap(\.made) + used.filter { guests.contains($0) || $0.hasPrefix("su_") }) { if let a = where_(n), let b = where_(n, "webp"), let x = try? Data(contentsOf: a), let y = try? Data(contentsOf: b) { o[n] = Piece(mesh: x, skin: y, photo: try? Data(contentsOf: folder.appending(path: n + ".foto"))) } }; return o.isEmpty ? nil : o
    }
    static func piece(_ name: String) -> SCNNode? {
        guard name.hasPrefix("su_") || name.hasPrefix("sc_"), let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.8, map: own, baked: true, shine: 0.008), s.skin(0xFFFFFF, 0.3, map: own, baked: true, shine: 0.03), s.skin(0xFFFFFF, 0.28, metal: 0.8, map: own)]
        // I mobili sono piu' alti delle casse: nel file sono a meta' misura.
        let n = SCNNode(geometry: g), o = SCNNode(); n.scale = SCNVector3(2, 2, 2); o.addChildNode(n); return o
    }
    static func common(_ m: SpeakerModel) -> Bool { let n = slug(m); return born[n] != nil && Rete.list[n] == nil }
    static func ready(_ m: SpeakerModel) -> Bool { Rete.here(slug(m)) }
    static func ready(_ m: AmpModel) -> Bool { Rete.here(slug(m.full)) }
    static func slug(_ m: SpeakerModel) -> String { slug(m.brand + " " + m.name) }
    static func slug(_ t: String) -> String { t.fileName }
    static func natural(_ m: SpeakerModel) -> Finish? { let n = slug(m); return Rete.list[n] != nil ? born[n] ?? .legno : load(n) == nil ? nil : born[n] ?? .legno }
    /// È arrivato dalla rete: si può riprovare a leggerlo.
    static func arrived(_ n: String) { none.remove(n); parts[n] = nil; looks = looks.filter { !$0.key.hasPrefix(n) }; shapes = [:] }
    private static func load(_ name: String) -> Part? {
        // Una cassa generica non ha nome: con un nome vuoto il sistema darebbe il primo modello che trova.
        guard !name.isEmpty else { return nil }; if let q = parts[name] { return q }; if none.contains(name) || !Rete.here(name) { none.insert(name); Task { @MainActor in Rete.shared.want(name) }; return nil }
        if let q = read(name) { parts[name] = q; return q }; none.insert(name); return nil
    }
    private static func read(_ name: String) -> Part? {
        guard let u = where_(name) ?? Bundle.main.url(forResource: name, withExtension: "cassa"), let raw = try? Data(contentsOf: u), let d = open(raw), d.count > 16 else { return nil }
        return d.withUnsafeBytes { (b: UnsafeRawBufferPointer) -> Part? in
            func w(_ o: Int) -> Int { Int(b.loadUnaligned(fromByteOffset: o, as: UInt32.self)) }; let short = w(0) >> 31 == 1, nv = w(0) & 0x7FFF_FFFF, c = [w(4), w(8), w(12)], step = short ? 2 : 4, o1 = 16, o2 = o1 + nv * 6, o3 = o2 + nv * 4, o4 = o3 + nv * 4; guard d.count == o4 + (c[0] + c[1] + c[2]) * step else { return nil }
            var r = Part(p: [], n: [], uv: [], sets: []); r.p.reserveCapacity(nv); r.n.reserveCapacity(nv); r.uv.reserveCapacity(nv)
            func s(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int16.self)) / 20000 }; func t(_ o: Int) -> CGFloat { CGFloat(b.loadUnaligned(fromByteOffset: o, as: UInt16.self)) / 65535 }; func m(_ o: Int) -> Float { Float(b.loadUnaligned(fromByteOffset: o, as: Int8.self)) / 127 }
            for i in 0..<nv { let x = o1 + i * 6, y = o2 + i * 4, z = o3 + i * 4; r.p.append(SCNVector3(s(x), s(x + 2), s(x + 4))); r.uv.append(CGPoint(x: t(y), y: t(y + 2))); r.n.append(SCNVector3(m(z), m(z + 1), m(z + 2))) }
            var o = o4; for k in c { r.sets.append(short ? (0..<k).map { Int32(b.loadUnaligned(fromByteOffset: o + $0 * 2, as: UInt16.self)) } : (0..<k).map { Int32(bitPattern: b.loadUnaligned(fromByteOffset: o + $0 * 4, as: UInt32.self)) }); o += k * step }; return r
        }
    }
    /// La foto cotta, oppure la stessa col mobile in un altro colore: restano ombre e vena, cambia la tinta.
    private static func image(_ name: String, _ f: Finish?) -> UIImage? {
        guard !name.isEmpty else { return nil }; let key = name + (f?.rawValue ?? ""); if let i = looks[key] { return i }; let i = picture(name, f); if let i { looks[key] = i }; return i
    }
    private static func picture(_ name: String, _ f: Finish?) -> UIImage? {
        guard let u = where_(name, "webp") ?? Bundle.main.url(forResource: "c_" + name, withExtension: "webp") ?? Bundle.main.url(forResource: name, withExtension: "jpg"), let i = UIImage(contentsOfFile: u.path(percentEncoded: false)) else { return nil }
        guard let f, let c = i.cgImage else { return i }
        let w = c.width, h = c.height; var px = [UInt8](repeating: 255, count: w * h * 4); guard let g = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return i }; g.draw(c, in: CGRect(x: 0, y: 0, width: w, height: h))
        let from: Double = switch born[name] ?? .legno { case .bianco: 205; case .nero: 34; default: 122 }, want: [Double] = switch f { case .nero: [30, 31, 33]; case .bianco: [222, 221, 217]; default: [122, 82, 56] }, power = f == .bianco ? 0.55 : 0.9
        let t: [[UInt8]] = want.map { v in (0..<256).map { l in UInt8(max(0, min(255, v * min(1.4, pow(Double(l) / from, power))))) } }
        for o in stride(from: 0, to: px.count, by: 4) { let l = (Int(px[o]) * 77 + Int(px[o + 1]) * 151 + Int(px[o + 2]) * 28) >> 8; for j in 0..<3 { px[o + j] = t[j][l] } }
        guard let q = Surf.bitmap(px, w, h) else { return i }; return UIImage(cgImage: q)
    }
    /// Legge e apre i modelli di questa stanza lontano dallo schermo: quando servono sono già pronti.
    @MainActor static func warm(_ p: Project) async {
        var jobs: [(name: String, finish: Finish?)] = []
        func add(_ n: String, _ f: Finish?) { guard !n.isEmpty, parts[n] == nil, !none.contains(n), Rete.here(n), !jobs.contains(where: { $0.name == n && $0.finish == f }) else { return }; jobs.append((n, f == (born[n] ?? .legno) ? nil : f)) }
        add(slug(p.speaker), p.speakerFinish); if !p.subs.isEmpty { add(slug(p.subLook), p.subFinish) }; if let m = p.amp.model { add(slug(m.full), nil) }; for f in p.room.furniture { if let n = f.made { add(n, nil) } }
        let list = jobs, got = await Task.detached(priority: .userInitiated) { () -> [(String, Finish?, Part?, UIImage?, UIImage?)] in
            _ = Surf.studio; return list.map { j in let own = picture(j.name, nil); return (j.name, j.finish, read(j.name), own?.preparingForDisplay() ?? own, j.finish.flatMap { picture(j.name, $0) }) }
        }.value
        for (n, f, q, own, dyed) in got { if let q, parts[n] == nil { parts[n] = q }; if let own, looks[n] == nil { looks[n] = own }; if let f, let dyed, looks[n + f.rawValue] == nil { looks[n + f.rawValue] = dyed } }
    }
    /// Un ampli modellato pezzo per pezzo dalle foto: `nil` se quel modello non c'è ancora.
    static func amp(_ m: AmpModel) -> SCNNode? {
        let name = slug(m.full); guard let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current, end = m.full == Project.classic ? -Float.infinity : -Float(m.d / 2000 + 0.0045)
        // Le prese tipiche modellate dietro lasciano il posto a quelle vere del pannello.
        func cut(_ l: [Int32]) -> [Int32] { var o: [Int32] = []; o.reserveCapacity(l.count); for t in stride(from: 0, to: l.count - 2, by: 3) where q.p[Int(l[t])].z > end && q.p[Int(l[t + 1])].z > end && q.p[Int(l[t + 2])].z > end { o += l[t...t + 2] }; return o }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: cut($0), primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.32, map: own, baked: true, shine: 0.04), s.skin(0xFFFFFF, 0.28, map: own, baked: true, shine: 0.035), s.skin(0xFFFFFF, 0.24, metal: 0.9, map: own)]; let n = SCNNode(g); veil(name, n); return n
    }
    /// Spie, schermi, strumenti e filamenti: sul modello sono dipinti accesi. Qui si coprono col vetro spento, e sopra c'è la luce vera, che si può spegnere.
    private static func veil(_ name: String, _ n: SCNNode) {
        guard Bundle.main.url(forResource: "luce_" + name, withExtension: "cassa") != nil, let q = load("luce_" + name), let lit = image("luce_" + name, nil), let dark = image("buio_" + name, nil), let set = q.sets.first else { return }
        func skin(_ out: Float, _ m: SCNMaterial) -> SCNNode { let p = zip(q.p, q.n).map { SCNVector3($0.x + $1.x * out, $0.y + $1.y * out, $0.z + $1.z * out) }, g = SCNGeometry(sources: [SCNGeometrySource(vertices: p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: [SCNGeometryElement(indices: set, primitiveType: .triangles)]); g.materials = [m]; let k = SCNNode(g); k.castsShadow = false; return k }
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = lit; m.diffuse.mipFilter = .linear; m.isDoubleSided = true
        n.addChildNode(skin(0.0003, Gloss.current.skin(0xFFFFFF, 0.12, map: dark, baked: true, shine: 0.05))); let l = skin(0.0007, m); l.name = "luce"; n.addChildNode(l)
    }
    /// Le due casse di una coppia sono la stessa forma: si prepara una volta sola.
    private static var shapes: [String: SCNGeometry] = [:]
    static func node(_ m: SpeakerModel, _ f: Finish) -> SCNNode? {
        let name = slug(m), key = "\(name) \(f) \(ObjectIdentifier(Gloss.current))"; guard !name.isEmpty else { return nil }; if let g = shapes[key] { return SCNNode(geometry: g) }; guard let q = load(name), let own = image(name, nil) else { return nil }; let s = Gloss.current, same = f == (born[name] ?? .legno)
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: q.p), SCNGeometrySource(normals: q.n), SCNGeometrySource(textureCoordinates: q.uv)], elements: q.sets.map { SCNGeometryElement(indices: $0, primitiveType: .triangles) })
        g.materials = [s.skin(0xFFFFFF, 0.34, map: own, baked: true, shine: 0.04), s.skin(0xFFFFFF, f == .legno ? 0.11 : 0.24, map: same ? own : image(name, f), baked: true, shine: f == .legno ? 0.04 : 0.03), s.skin(0xFFFFFF, 0.24, metal: 0.9, map: own)]; if shapes.count > 5 { shapes = [:] }; shapes[key] = g; return SCNNode(g)
    }
}
