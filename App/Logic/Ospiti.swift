import Foundation

/// Casse e ampli arrivati dentro il file di una stanza: entrano nel catalogo di questo telefono senza aggiornare l'app.
struct Guests: Codable, Equatable {
    var speakers: [SpeakerModel] = [], amps: [AmpModel] = []
    static var now = Guests()
    /// Così si chiamano nei file fatti per le versioni che non li conoscevano ancora.
    static let mark = "su misura · "
    static func sane(_ m: SpeakerModel) -> Bool {
        let size = [m.h, m.w, m.d].allSatisfy { $0 >= 40 && $0 <= 3000 }, text = !m.name.isEmpty && m.full.count < 80 && !m.full.fileName.isEmpty
        return size && text && (10...400).contains(m.f3) && m.cones.count <= 24 && m.cones.allSatisfy { $0.mm > 5 && $0.mm < 1500 && (0...1).contains($0.y) && (0...1).contains($0.x ?? 0.5) } && (m.db.map { (60...125).contains($0) } ?? true) && (m.ohm.map { (1...32).contains($0) } ?? true)
    }
    static func sane(_ a: AmpModel) -> Bool {
        [a.h, a.w, a.d].allSatisfy { $0 >= 20 && $0 <= 1500 } && !a.name.isEmpty && a.full.count < 80 && !a.full.fileName.isEmpty && (1...16).contains(a.channels) && a.w8 > 0 && a.w8 < 5000 && a.w4 >= 0 && a.w4 < 10000
    }
    /// Un modello del catalogo non si tocca mai; uno già arrivato si aggiorna.
    mutating func take(_ s: [SpeakerModel], _ a: [AmpModel]) {
        let taken = Set(Catalog.built.map(\.full.fileName) + Amps.built.map(\.full.fileName))
        for m in s where Self.sane(m) && !taken.contains(m.full.fileName) && !m.brand.hasPrefix(Self.mark) { speakers.removeAll { $0.full.fileName == m.full.fileName }; if speakers.count < 200 { speakers.append(m) } }
        for m in a where Self.sane(m) && !taken.contains(m.full.fileName) && !m.brand.hasPrefix(Self.mark) { amps.removeAll { $0.full.fileName == m.full.fileName }; if amps.count < 200 { amps.append(m) } }
    }
    var names: Set<String> { Set(speakers.map(\.full.fileName) + amps.map(\.full.fileName)) }
}
extension Project {
    /// Le casse e gli ampli che usa questa stanza.
    var usedSpeakers: [SpeakerModel] { [speaker, subModel, surround.model, surround.centre].compactMap { $0 } }
    var usedAmps: [AmpModel] { [amp.model].compactMap { $0 } }
    /// Se il catalogo ormai ha quel modello, si usa il suo.
    mutating func adopt() {
        if speaker.brand.hasPrefix(Guests.mark), let m = Catalog.built.first(where: { Guests.mark + $0.id == speaker.id }) { speaker = m }
        if let a = amp.model, a.brand.hasPrefix(Guests.mark), let m = Amps.built.first(where: { Guests.mark + $0.id == a.id }) { amp.model = m; amp.place = "mobile" }
    }
}
