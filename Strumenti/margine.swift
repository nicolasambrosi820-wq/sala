/// Di quanto cambia il voto se quello che hai scritto è un po' sbagliato: serve a dire "più o meno".
let N = Int(ProcessInfo.processInfo.environment["QUANTE"] ?? "") ?? 240, D = Int(ProcessInfo.processInfo.environment["DA"] ?? "") ?? 300_000, L = NSLock(); Sim.detail = 0.5
var v: [String: [Double]] = [:]
DispatchQueue.concurrentPerform(iterations: N) { k in
    let (p, _) = Stanze.crea(D + k); guard let s = Sim.solve(p) else { return }; let a = Score(p, p.curve(s)).exact; var d = Dado((D + k) * 77 + 5)
    func voto(_ q: Project) -> Double? { var q = q; q.tidy(); guard q.speakers.count == p.speakers.count, let u = Sim.solve(q) else { return nil }; return Score(q, q.curve(u)).exact }
    func j(_ m: Double) -> Double { Double.random(in: -m...m, using: &d) }
    /// Metro e occhio: 5 cm sulle posizioni, 7 sul soffitto, un muro di un altro materiale, assorbimento da due terzi a una volta e mezza.
    func piccolo(_ q: inout Project, _ pos: Double) { q.room.ceiling.high += j(0.07); let m = Int.random(in: 0..<q.room.walls.count, using: &d); if [.muro, .gesso, .mattone].contains(q.room.walls[m]) { q.room.walls[m] = [Mat.muro, .gesso, .mattone].randomElement(using: &d)! }; q.room.damp = pow(1.5, j(1)); q.ear.x += j(pos); q.ear.y += j(pos); for i in q.speakers.indices { q.speakers[i].x += j(pos); q.speakers[i].y += j(pos) }; for i in q.subs.indices { q.subs[i].x += j(pos); q.subs[i].y += j(pos) } }
    var o: [String: Double] = [:]
    var q = p; piccolo(&q, 0.05); o["base"] = voto(q); q = p; piccolo(&q, 0.35); o["posto"] = voto(q)
    q = p; piccolo(&q, 0.05); let b = q.room.bounds; if q.room.poly.count == 4 { q.resize((b.x1 - b.x0) * (1 + j(0.15)), (b.y1 - b.y0) * (1 + j(0.15)), q.room.ceiling.high); o["stanza"] = voto(q) }
    q = p; piccolo(&q, 0.05); if let c = Catalog.speakers.filter({ $0.form == p.speaker.form }).randomElement(using: &d) { q.speaker = c; o["casse"] = voto(q) }
    L.lock(); for (k, x) in o { v[k, default: []].append(abs(x - a)) }; L.unlock()
}
for (k, x) in v.sorted(by: { $0.key < $1.key }) { let y = x.sorted(); func q(_ f: Double) -> String { String(format: "%.1f", y[min(y.count - 1, Int(Double(y.count) * f))]) }; print(k, y.count, "mediana", q(0.5), "80%", q(0.8), "90%", q(0.9), "95%", q(0.95)) }
