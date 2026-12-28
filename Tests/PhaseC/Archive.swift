import Foundation

// Isolate the archive transport from the app's Darwin-only audio types.
struct TrialRow: Codable { let id: UUID; let mode: String }
@main enum ArchiveChecks {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:root,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:root) }
        let from = UUID().uuidString, to = UUID().uuidString
        let source = try RoomArchiveC.measurements(from)
        let copy = try RoomArchiveC.measurements(to)
        try fm.createDirectory(at:source,withIntermediateDirectories:false)
        defer {
            for dir in [source,copy] { try? fm.removeItem(at:dir) }
            for key in [from,to] { try? fm.removeItem(at:RoomFilesC.limitsURL(key)) }
        }
        let audio = Data([0,5,7,128,255])
        var limits = RoomLimitsC()
        limits.seatCM = 25
        try RoomFilesC.saveLimits(limits,id:from)
        for mode in ["direct","pureAudio","stereo","audyssey","dynamicEQ"] {
            let row = TrialRow(id:UUID(),mode:mode)
            let base = source.appendingPathComponent(row.id.uuidString)
            try JSONEncoder().encode(row).write(to:base.appendingPathExtension("json"))
            for ext in ["cal","model",mode == "direct" ? "wav" : "caf"] {
                try audio.write(to:base.appendingPathExtension(ext))
            }
        }
        let original = Data("{\"project\":{}}".utf8)
        let archive = try RoomArchiveC.export(from,bytes:original,to:root)
        let bytes = try RoomArchiveC.stage(archive,id:to)
        precondition(bytes == original && RoomFilesC.limits(to) == limits)
        let names = try fm.contentsOfDirectory(atPath:source.path)
        precondition(names.count == 20)
        for name in names {
            let a = try Data(contentsOf:source.appendingPathComponent(name))
            let b = try Data(contentsOf:copy.appendingPathComponent(name))
            precondition(a == b)
        }
        do { _ = try RoomArchiveC.stage(archive,id:from); fatalError("overwrite") } catch {}
        let failed = UUID().uuidString
        try Data().write(to:archive.appendingPathComponent(names[0]))
        do { _ = try RoomArchiveC.stage(archive,id:failed); fatalError("truncation") } catch {}
        let partial = try RoomArchiveC.measurements(failed)
        precondition(!fm.fileExists(atPath:partial.path))
        print("PASS C: archive round trip 20/20 files, collision and truncation")
    }
}
