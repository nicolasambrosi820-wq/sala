import SwiftUI
import SceneKit

/// Solo per i video: scrive la stanza in 3D su file, così com'è nell'app.
enum Esporta {
    static func room(_ v: RoomView, _ p: Project, names: [ObjectIdentifier: String], to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var bin = Data(), meshes: [[String: Any]] = [], mats: [[String: Any]] = [], matIndex: [ObjectIdentifier: Int] = [:], pics: [ObjectIdentifier: String] = [:]
        func floats(_ m: SCNMatrix4) -> [Double] { [m.m11, m.m12, m.m13, m.m14, m.m21, m.m22, m.m23, m.m24, m.m31, m.m32, m.m33, m.m34, m.m41, m.m42, m.m43, m.m44].map { Double($0) } }
        func picture(_ i: CGImage, _ key: ObjectIdentifier) -> String {
            if let n = pics[key] { return n }
            let solid: Bool = [CGImageAlphaInfo.none, .noneSkipLast, .noneSkipFirst].contains(i.alphaInfo), n = "t\(pics.count)." + (solid ? "jpg" : "png"), u = UIImage(cgImage: i)
            if let d = solid ? u.jpegData(compressionQuality: 0.93) : u.pngData() { try? d.write(to: dir.appending(path: n)) }
            pics[key] = n; return n
        }
        func value(_ q: SCNMaterialProperty) -> [String: Any] {
            var o: [String: Any] = ["k": Double(q.intensity), "xf": floats(q.contentsTransform), "ch": q.mappingChannel]
            guard let c = q.contents else { return o }
            if let c = c as? UIColor { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; c.getRed(&r, green: &g, blue: &b, alpha: &a); o["rgb"] = [Double(r), Double(g), Double(b), Double(a)] }
            else if let c = c as? UIImage { if let g = c.cgImage { o["img"] = picture(g, ObjectIdentifier(c)) } }
            else if let c = c as? NSNumber { o["n"] = c.doubleValue }
            else if CFGetTypeID(c as CFTypeRef) == CGImage.typeID { let g = c as! CGImage; o["img"] = picture(g, ObjectIdentifier(g)) }
            else { o["type"] = String(describing: type(of: c)) }
            return o
        }
        func material(_ m: SCNMaterial) -> Int {
            if let k = matIndex[ObjectIdentifier(m)] { return k }
            var o: [String: Any] = ["name": m.name ?? "", "model": m.lightingModel.rawValue, "alpha": Double(m.transparency), "blend": m.blendMode.rawValue, "code": m.shaderModifiers != nil, "depth": m.writesToDepthBuffer]
            o["diffuse"] = value(m.diffuse); o["emission"] = value(m.emission); o["multiply"] = value(m.multiply); o["rough"] = value(m.roughness); o["metal"] = value(m.metalness); o["normal"] = value(m.normal); o["clear"] = value(m.transparent)
            if m.name == Gloss.solid { for k in ["ruvido", "metallo", "lucido", "filo"] { if let n = m.value(forKey: k) as? NSNumber { o[k] = n.doubleValue } } }
            mats.append(o); matIndex[ObjectIdentifier(m)] = mats.count - 1; return mats.count - 1
        }
        func source(_ g: SCNGeometry, _ s: SCNGeometrySource.Semantic, _ width: Int) -> [Float]? {
            guard let q = g.sources(for: s).first, q.usesFloatComponents, q.bytesPerComponent == 4, q.componentsPerVector >= width else { return nil }
            var o = [Float](); o.reserveCapacity(q.vectorCount * width)
            q.data.withUnsafeBytes { b in for i in 0..<q.vectorCount { for j in 0..<width { let at = q.dataOffset + i * q.dataStride + j * 4; o.append(at + 4 <= b.count ? b.loadUnaligned(fromByteOffset: at, as: Float.self) : 0) } } }
            return o
        }
        func indices(_ e: SCNGeometryElement) -> [UInt32] {
            let w = e.bytesPerIndex; guard w == 1 || w == 2 || w == 4 else { return [] }
            let raw: [UInt32] = e.data.withUnsafeBytes { b in (0..<(b.count / w)).map { k in w == 4 ? b.loadUnaligned(fromByteOffset: k * 4, as: UInt32.self) : w == 2 ? UInt32(b.loadUnaligned(fromByteOffset: k * 2, as: UInt16.self)) : UInt32(b[k]) } }
            switch e.primitiveType {
            case .triangles: return Array(raw.prefix(e.primitiveCount * 3))
            case .triangleStrip: var o = [UInt32](); for k in 0..<max(0, raw.count - 2) { let t = k % 2 == 0 ? [raw[k], raw[k + 1], raw[k + 2]] : [raw[k + 1], raw[k], raw[k + 2]]; if t[0] != t[1], t[1] != t[2], t[0] != t[2] { o += t } }; return o
            default: return []
            }
        }
        func put(_ a: [Float]) -> Int { let at = bin.count; a.withUnsafeBytes { bin.append(contentsOf: $0) }; return at }
        func walk(_ n: SCNNode, _ owner: String, _ alpha: Double, _ hidden: Bool) {
            let own = names[ObjectIdentifier(n)] ?? owner, a = alpha * Double(n.opacity), h = hidden || n.isHidden
            if let g = n.geometry, let v = source(g, .vertex, 3), !v.isEmpty {
                var o: [String: Any] = ["of": own, "name": n.name ?? "", "alpha": a, "hidden": h, "xf": floats(n.worldTransform), "nv": v.count / 3, "v": put(v)]
                if let q = source(g, .normal, 3), q.count == v.count { o["n"] = put(q) }; if let q = source(g, .texcoord, 2), q.count / 2 == v.count / 3 { o["uv"] = put(q) }
                var parts: [[String: Int]] = []; for (k, e) in g.elements.enumerated() { let i = indices(e); guard !i.isEmpty else { continue }; let at = bin.count; i.withUnsafeBytes { bin.append(contentsOf: $0) }; parts.append(["at": at, "count": i.count, "mat": g.materials.isEmpty ? -1 : material(g.materials[k % g.materials.count])]) }
                o["parts"] = parts; meshes.append(o)
            }
            for c in n.childNodes { walk(c, own, a, h) }
        }
        walk(v.world, "", 1, false)
        let all: [String: Any] = ["meshes": meshes, "mats": mats]
        try? bin.write(to: dir.appending(path: "stanza.bin")); if let d = try? JSONSerialization.data(withJSONObject: all) { try? d.write(to: dir.appending(path: "stanza.json")) }
        if let d = try? JSONEncoder().encode(p) { try? d.write(to: dir.appending(path: "progetto.json")) }
        try? Data("ok".utf8).write(to: dir.appending(path: "fatto.txt"))
    }
}
