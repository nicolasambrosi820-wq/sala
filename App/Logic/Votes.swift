import Foundation

extension Project {
    /// Come sarebbe la stanza con queste casse, messe dove stanno adesso le tue.
    func trying(_ m: SpeakerModel) -> Project { var q = self; q.fit(m); q.tidy(); return q }
    /// Il voto che avresti con ogni modello, senza spostare niente. La stanza si calcola una volta per ogni altezza di cassa, arrotondata a 10 cm: il resto cambia da modello a modello.
    /// `got` riceve i voti man mano che arrivano.
    func votes(_ list: [SpeakerModel], stop: @escaping () -> Bool = { false }, got: @escaping ([String: Int]) -> Void) {
        Deep.run {
            let all = list.map { ($0.id, trying($0)) }, groups = Dictionary(grouping: all) { "\($0.1.speaker.form)\(Int(($0.1.speaker.h / 100).rounded()))" }
            // Prima i gruppi più numerosi: i primi voti arrivano dove servono di più.
            for g in groups.values.sorted(by: { ($1.count, $0[0].0) < ($0.count, $1[0].0) }) {
                if stop() { return }; let mid = g.sorted { $0.1.speaker.h < $1.1.speaker.h }[g.count / 2].1; guard let s = Sim.solve(mid) else { continue }
                let lock = NSLock(); var o: [String: Int] = [:]
                Deep.each(g.count) { k in if stop() { return }; let v = Score(g[k].1, g[k].1.curve(s)).total; lock.lock(); o[g[k].0] = v; lock.unlock() }
                if !stop() { got(o) }
            }
        }
    }
}
