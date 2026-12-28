import Foundation

struct RoomLimitsC: Codable, Equatable {
    enum Panels: String, Codable { case none, ready, diy, either }
    var speakersCM = 0
    var seatCM = 0
    var subCM = 0
    var panels = Panels.none
    var rack = false
    var budget = 0
    var drilling = false

    func allows(speakers: Double, seat: Double, sub: Double) -> Bool {
        zip([speakers, seat, sub], [speakersCM, seatCM, subCM]).allSatisfy {
            $0.isFinite && $0 >= 0 && $0 * 100 <= Double($1) + 1e-8
        }
    }
}

// Staging only. The original bytes remain distinct from the completed validation input.
struct RoomDraftC: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var source: Data?
    var front = "", amplifier = "", sub = ""
    var limits = RoomLimitsC()
    var width = "", depth = "", height = ""
    var left = Coordinates(), right = Coordinates(), seat = Coordinates(), bass = Coordinates()

    struct Coordinates: Codable {
        var x = "", y = "", z = ""
        var metres: [Double]? {
            let v = [x,y,z].compactMap(RoomDraftC.number)
            return v.count == 3 ? v : nil
        }
    }
    static func number(_ s: String) -> Double? {
        let v = s.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard let n = Double(v), n.isFinite, abs(n) < 100 else { return nil }
        return n
    }
    typealias Object = [String:Any]
    var document: Object? {
        guard let source else { return nil }
        return (try? JSONSerialization.jsonObject(with: source)) as? Object
    }
    var roles: [String] {
        (document?["speakers"] as? [Object] ?? []).compactMap { $0["role"] as? String }
    }
    var needsSeat: Bool { document?["p0"] == nil || document?["p0"] is NSNull }
    var needsHeight: Bool { document?["height"] == nil || document?["height"] is NSNull }
    static func incomplete(_ data: Data) -> Bool {
        let d = RoomDraftC(source: data)
        guard let obj = d.document, obj["polygon"] is [[Double]], obj["project"] == nil else { return false }
        return d.needsSeat || !d.roles.contains("L") || !d.roles.contains("R")
    }

    func completed(frontSize: [Double], bassSize: [Double]?) -> Data? {
        var root: Object
        if let obj = document { root = obj }
        else {
            guard source == nil, let w = Self.number(width), let d = Self.number(depth),
                  w >= 1, d >= 1 else { return nil }
            root = ["unit":"m","polygon":[[0.0,0.0],[w,0],[w,d],[0,d],[0,0]]]
        }
        if needsHeight {
            guard let h = Self.number(height), (1...10).contains(h) else { return nil }
            root["height"] = h
        }
        if needsSeat {
            guard let p = seat.metres else { return nil }
            root["p0"] = p
        }
        if let entries = root["speakers"], !(entries is NSNull), !(entries is [Object]) { return nil }
        var entries = root["speakers"] as? [Object] ?? []
        for (role, point, size) in [("L",left,frontSize), ("R",right,frontSize), ("sub",bass,bassSize ?? [])] {
            if roles.contains(role) || (role == "sub" && bassSize == nil) { continue }
            guard let xyz = point.metres, size.count == 3, size.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
            let box: Object = ["name":role, "size":size, "center":xyz]
            entries.append(["role":role, "box":box, "acousticCenter":xyz])
        }
        root["speakers"] = entries
        return try? JSONSerialization.data(withJSONObject:root)
    }
}

enum RoomFilesC {
    static func folder(_ name: String) throws -> URL {
        let fm = FileManager.default
        let url = try fm.url(for:.applicationSupportDirectory, in:.userDomainMask, appropriateFor:nil, create:true)
            .appendingPathComponent(name, isDirectory:true)
        try fm.createDirectory(at:url, withIntermediateDirectories:true)
        return url
    }
    static func save(_ draft: RoomDraftC) throws {
        let path = try folder("BozzeC").appendingPathComponent(draft.id.uuidString)
        try JSONEncoder().encode(draft).write(to:path, options:.atomic)
    }
    static func drafts() throws -> [RoomDraftC] {
        let files = try FileManager.default.contentsOfDirectory(at:folder("BozzeC"), includingPropertiesForKeys:nil, options:.skipsHiddenFiles)
        return try files.map { try JSONDecoder().decode(RoomDraftC.self,from:Data(contentsOf:$0)) }
    }
    static func remove(_ draft: RoomDraftC) throws {
        let path = try folder("BozzeC").appendingPathComponent(draft.id.uuidString)
        if FileManager.default.fileExists(atPath:path.path) { try FileManager.default.removeItem(at:path) }
    }
    static func limitsURL(_ id: String) throws -> URL {
        try folder("VincoliC").appendingPathComponent(id)
    }
    static func limits(_ id: String) -> RoomLimitsC? {
        try? JSONDecoder().decode(RoomLimitsC.self, from:Data(contentsOf:limitsURL(id)))
    }
    static func saveLimits(_ value: RoomLimitsC, id: String) throws {
        try JSONEncoder().encode(value).write(to:limitsURL(id),options:.atomic)
    }
}
