import Foundation

// A directory, not a new .sala encoding. Raw audio is copied one file at a time.
enum RoomArchiveC {
    struct Index: Codable {
        let version: Int
        let files: [String:Int]
    }
    static let project = "Progetto.sala"
    static let settings = "Vincoli.json"
    static let manifest = "Indice.json"
    static let fm = FileManager.default

    static func measurements(_ id: String) throws -> URL {
        let key = Data(id.utf8).base64EncodedString().replacingOccurrences(of:"/",with:"_")
        return try RoomFilesC.folder("Misure").appendingPathComponent(key)
    }

    static func regular(_ url: URL) throws -> Int {
        let values = try url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return size
    }

    static func validate(_ url: URL) throws {
        let name = url.lastPathComponent
        if name == project { return }
        if name == settings {
            _ = try JSONDecoder().decode(RoomLimitsC.self,from:Data(contentsOf:url))
            return
        }
        let stem = url.deletingPathExtension().lastPathComponent
        guard let id = UUID(uuidString:stem), id.uuidString == stem,
              ["json","caf","wav","model","cal"].contains(url.pathExtension) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if url.pathExtension == "json" {
            let row = try JSONDecoder().decode(TrialRow.self,from:Data(contentsOf:url))
            guard row.id == id else { throw CocoaError(.fileReadCorruptFile) }
        }
    }

    static func export(_ id:String, bytes:Data, to parent:URL) throws -> URL {
        let dir = parent.appendingPathComponent("Sala-" + UUID().uuidString)
        try fm.createDirectory(at:dir,withIntermediateDirectories:false)
        var finished = false
        defer { if !finished { try? fm.removeItem(at:dir) } }
        try bytes.write(to:dir.appendingPathComponent(project))
        var map = [project:bytes.count]
        let prefs = try RoomFilesC.limitsURL(id)
        if fm.fileExists(atPath:prefs.path) {
            let dest = dir.appendingPathComponent(settings)
            try fm.copyItem(at:prefs,to:dest)
            map[settings] = try regular(dest)
            try validate(dest)
        }
        let source = try measurements(id)
        if fm.fileExists(atPath:source.path) {
            for file in try fm.contentsOfDirectory(at:source,includingPropertiesForKeys:nil,options:.skipsHiddenFiles) {
                let name = file.lastPathComponent
                guard ![project,settings,manifest].contains(name) else { throw CocoaError(.fileReadCorruptFile) }
                let length = try regular(file)
                try validate(file)
                let dest = dir.appendingPathComponent(name)
                try fm.copyItem(at:file,to:dest)
                guard try regular(dest) == length else { throw CocoaError(.fileReadCorruptFile) }
                map[name] = length
            }
        }
        try JSONEncoder().encode(Index(version:1,files:map)).write(to:dir.appendingPathComponent(manifest),options:.atomic)
        finished = true
        return dir
    }

    static func stage(_ dir:URL, id:String) throws -> Data {
        let file = dir.appendingPathComponent(manifest)
        guard try regular(file) < 8_000_000 else { throw CocoaError(.fileReadCorruptFile) }
        let index = try JSONDecoder().decode(Index.self,from:Data(contentsOf:file))
        let files = try fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
        guard index.version == 1, index.files[manifest] == nil,
              let count = index.files[project], count > 0, count < 60_000_000,
              Set(files.map(\.lastPathComponent)) == Set(index.files.keys).union([manifest]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let dest = try measurements(id)
        let prefs = try RoomFilesC.limitsURL(id)
        guard UUID(uuidString:id) != nil, !fm.fileExists(atPath:prefs.path) else { throw CocoaError(.fileWriteFileExists) }
        try fm.createDirectory(at:dest,withIntermediateDirectories:false)
        var finished = false
        defer { if !finished { try? fm.removeItem(at:dest); try? fm.removeItem(at:prefs) } }
        for item in files where item.lastPathComponent != manifest {
            let name = item.lastPathComponent
            guard try regular(item) == index.files[name] else { throw CocoaError(.fileReadCorruptFile) }
            try validate(item)
            if name == project { continue }
            let target = name == settings ? prefs : dest.appendingPathComponent(name)
            try fm.copyItem(at:item,to:target)
            guard try regular(target) == index.files[name] else { throw CocoaError(.fileReadCorruptFile) }
        }
        let bytes = try Data(contentsOf:dir.appendingPathComponent(project))
        finished = true
        return bytes
    }
}
