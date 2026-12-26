import CryptoKit
import SwiftUI

/// Tiene uguali le stanze tra i tuoi dispositivi con una cartella di iCloud Drive (o di un altro servizio) che scegli tu. Non cancella mai niente dalla cartella.
@Observable final class Folder {
    static let shared = Folder()
    private(set) var name: String? = UserDefaults.standard.string(forKey: "cartellaNome")
    private(set) var last: Date? = UserDefaults.standard.object(forKey: "cartellaData") as? Date
    private(set) var busy = false
    private(set) var failed = false
    private var bases: [String: String] { get { UserDefaults.standard.dictionary(forKey: "cartellaBasi") as? [String: String] ?? [:] } set { UserDefaults.standard.set(newValue, forKey: "cartellaBasi") } }
    static func mark(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }

    func choose(_ u: URL) {
        let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
        guard let b = try? u.bookmarkData() else { failed = true; return }
        UserDefaults.standard.set(b, forKey: "cartella"); bases = [:]; name = u.lastPathComponent; UserDefaults.standard.set(name, forKey: "cartellaNome"); run()
    }
    func leave() { for k in ["cartella", "cartellaNome", "cartellaData", "cartellaBasi"] { UserDefaults.standard.removeObject(forKey: k) }; name = nil; last = nil; failed = false }

    func run() {
        guard !busy, let b = UserDefaults.standard.data(forKey: "cartella") else { return }
        let store = Store.shared; store.flush(); let here = store.files(), old = bases; busy = true
        DispatchQueue.global(qos: .utility).async {
            var stale = false; let dir = try? URL(resolvingBookmarkData: b, bookmarkDataIsStale: &stale), ok = dir?.startAccessingSecurityScopedResource() ?? false
            defer { if ok { dir?.stopAccessingSecurityScopedResource() } }
            guard let dir, let list = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { DispatchQueue.main.async { self.busy = false; self.failed = true }; return }
            let fresh = stale ? try? dir.bookmarkData() : nil
            var there: [String: Data] = [:], bad = false
            for u in list where u.pathExtension == "json" { if let d = Self.read(u), d.count < 60_000_000 { there[u.deletingPathExtension().lastPathComponent] = d } else { bad = true } }
            // Un file che non si è riuscito a leggere non va scambiato per uno che manca: si salta tutto quello che lo riguarda.
            let names = Set(list.map { $0.deletingPathExtension().lastPathComponent }); var pulls: [(String, Data, Bool)] = [], next = old
            for id in Set(here.keys).union(there.keys) {
                if there[id] == nil, names.contains(id) { continue }
                let a = here[id].map(Self.mark), z = there[id].map(Self.mark)
                switch Sync.decide(here: a, there: z, last: old[id]) {
                case .nothing: if a != nil { next[id] = a }
                case .pull: pulls.append((id, there[id]!, false))
                case .push: if Self.write(here[id]!, dir.appending(path: id + ".json")) { next[id] = a } else { bad = true }
                case .both: pulls.append((id, there[id]!, true)); if Self.write(here[id]!, dir.appending(path: id + ".json")) { next[id] = a } else { bad = true }
                }
            }
            DispatchQueue.main.async {
                if let fresh { UserDefaults.standard.set(fresh, forKey: "cartella") }
                for (id, d, copy) in pulls { if store.take(id, d, was: here[id], copy: copy), !copy { next[id] = Self.mark(d) } }
                self.bases = next; self.busy = false; self.failed = bad; if !bad { self.last = .now; UserDefaults.standard.set(self.last, forKey: "cartellaData") }
            }
        }
    }
    /// Il coordinatore aspetta che iCloud abbia scaricato il file.
    private static func read(_ u: URL) -> Data? { var d: Data?, e: NSError?; NSFileCoordinator().coordinate(readingItemAt: u, options: [], error: &e) { d = try? Data(contentsOf: $0) }; return d }
    private static func write(_ d: Data, _ u: URL) -> Bool { var ok = false, e: NSError?; NSFileCoordinator().coordinate(writingItemAt: u, options: .forReplacing, error: &e) { ok = (try? d.write(to: $0, options: .atomic)) != nil }; return ok }
}
struct FolderSection: View {
    @State private var picking = false
    var body: some View {
        let c = Folder.shared
        Section {
            if let n = c.name {
                HStack { Label(n, systemImage: "folder").foregroundStyle(Theme.ink).lineLimit(1); Spacer(); if c.busy { ProgressView() } else { Button(L("Aggiorna")) { c.run() }.buttonStyle(.borderless) } }
                Button(L("Smetti di usarla")) { withAnimation { c.leave() } }
            } else { Button { picking = true } label: { Label(L("Scegli una cartella in iCloud Drive"), systemImage: "icloud") } }
        } header: { Text(L("Stesse stanze su iPhone e iPad")) } footer: {
            Text(c.failed ? L("Non riesco a leggere la cartella. Controlla la rete, o sceglila di nuovo.") : c.name == nil ? L("Scegli la stessa cartella su tutti e due: le stanze si aggiornano quando apri e chiudi l'app.") : (c.last.map { L("Aggiornato: ") + $0.formatted(.dateTime.day().month().hour().minute().locale(Lingua.locale)) + ". " } ?? "") + L("Se cambi la stessa stanza su tutti e due, le tengo entrambe.")).font(.footnote).foregroundStyle(c.failed ? Theme.ember : Theme.soft)
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { r in if case .success(let u) = r { c.choose(u) } }
    }
}
