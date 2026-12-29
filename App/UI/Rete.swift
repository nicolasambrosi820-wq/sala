import Foundation
import Observation

/// I modelli 3D più comuni stanno nell'app. Gli altri si scaricano la prima volta che li scegli, poi restano sul telefono.
@Observable final class Rete {
    static let shared = Rete()
    struct Voce { let mesh: Int, skin: Int }
    /// Quale versione dei modelli serve a questa app: l'indirizzo è bloccato, non può cambiare sotto.
    private static let pack: (URL?, [String: Voce]) = {
        guard let u = Bundle.main.url(forResource: "rete", withExtension: "txt"), let t = try? String(contentsOf: u, encoding: .utf8) else { return (nil, [:]) }
        let l = t.split(separator: "\n"); var o: [String: Voce] = [:]
        for r in l.dropFirst() { let p = r.split(separator: " "); if p.count == 3, let a = Int(p[1]), let b = Int(p[2]) { o[String(p[0])] = Voce(mesh: a, skin: b) } }
        return (l.first.flatMap { URL(string: String($0)) }, o)
    }()
    static var base: URL? { pack.0 }
    static var list: [String: Voce] { pack.1 }
    static let folder: URL = {
        let all = URL.applicationSupportDirectory.appending(path: "modelli"), own = all.appending(path: "uno"), m = FileManager.default
        for old in (try? m.contentsOfDirectory(at: all, includingPropertiesForKeys: nil)) ?? [] where old.lastPathComponent != own.lastPathComponent { try? m.removeItem(at: old) }
        try? m.createDirectory(at: own, withIntermediateDirectories: true); var u = own; var v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v); return u
    }()
    static func file(_ n: String, _ e: String) -> URL? {
        guard let v = list[n] else { return nil }; let u = folder.appending(path: n + "." + e)
        func size(_ u: URL) -> Int? { (try? FileManager.default.attributesOfItem(atPath: u.path(percentEncoded: false)))?[.size] as? Int }; let want = e == "cassa" ? v.mesh : v.skin
        // Quelli delle stanze da visitare stanno già dentro l'app.
        if let b = Bundle.main.url(forResource: e == "cassa" ? n : "c_" + n, withExtension: e), size(b) == want { return b }
        // Se il modello è stato rifatto il peso cambia: la copia vecchia non vale più e si riscarica.
        return size(u) == want ? u : nil
    }
    static func here(_ n: String) -> Bool { list[n] == nil || file(n, "cassa") != nil }

    /// Cambia ogni volta che arriva un modello: chi disegna la stanza si rinfresca.
    private(set) var fresh = 0
    private(set) var going: Set<String> = []
    private(set) var stuck = false
    private var missed: [String: Date] = [:]
    /// Per "Scarica tutti": quanti ne mancano.
    private(set) var left: Int?
    @ObservationIgnored private var job: Task<Void, Never>?

    func want(_ n: String) {
        guard Rete.list[n] != nil, !Rete.here(n), !going.contains(n), missed[n].map({ Date().timeIntervalSince($0) > 15 }) ?? true else { return }
        going.insert(n); Task { @MainActor in let ok = await Rete.fetch(n); going.remove(n); if !ok { missed[n] = Date() }; stuck = !ok; if ok { Cotta.arrived(n); fresh += 1 } }
    }
    private static func fetch(_ n: String) async -> Bool {
        guard let v = Rete.list[n], let base = Rete.base else { return false }
        async let a = Rete.get(base.appending(path: n + ".cassa"), v.mesh), b = Rete.get(base.appending(path: "c_" + n + ".webp"), v.skin)
        guard let mesh = await a, let skin = await b else { return false }
        // La forma si scrive per ultima: se c'è lei, c'è tutto.
        do { try skin.write(to: Rete.folder.appending(path: n + ".webp"), options: .atomic); try mesh.write(to: Rete.folder.appending(path: n + ".cassa"), options: .atomic); return true } catch { return false }
    }
    private static func get(_ u: URL, _ size: Int) async -> Data? {
        let q = URLRequest(url: u, timeoutInterval: 30)
        guard let (d, r) = try? await URLSession.shared.data(for: q), (r as? HTTPURLResponse)?.statusCode == 200, d.count == size else { return nil }; return d
    }
    var missing: Int { _ = fresh; return Rete.list.keys.filter { !Rete.here($0) }.count }
    var weight: Double { _ = fresh; return Double(Rete.list.filter { !Rete.here($0.key) }.values.reduce(0) { $0 + $1.mesh + $1.skin }) / 1_000_000 }
    func all() {
        guard job == nil else { job?.cancel(); job = nil; left = nil; return }
        let need = Rete.list.keys.filter { !Rete.here($0) }.sorted(); left = need.count
        job = Task { @MainActor in
            var k = 0
            while k < need.count, !Task.isCancelled {
                let some = need[k..<min(k + 4, need.count)]; k += 4
                let r = await withTaskGroup(of: (String, Bool).self) { g in for n in some { g.addTask { (n, await Rete.fetch(n)) } }; return await g.reduce(into: []) { $0.append($1) } }
                for (n, ok) in r where ok { Cotta.arrived(n) }; if r.allSatisfy({ !$0.1 }) { stuck = true; break }; stuck = false; if !Task.isCancelled { left = need.count - min(k, need.count) }
            }
            if !Task.isCancelled { job = nil; left = nil }; fresh += 1
        }
    }
}
