/// Mette alla prova il motore su tante stanze. Uso: prova-linux.sh stanze [quante] [dalla numero]. Calcolo veloce (celle doppie) su tutte, quello completo su una ogni cento.
let arg = ProcessInfo.processInfo.environment, quante = Int(arg["QUANTE"] ?? "") ?? 1000, da = Int(arg["DA"] ?? "") ?? 0, blocco = NSLock(), inizio = Date()
var guai: [Guaio] = [], numeri: [String: [Double]] = [:], fatte = 0
DispatchQueue.concurrentPerform(iterations: quante) { k in
    let r = Prova.una(da + k); blocco.lock(); guai += r.guai; for e in r.guai { print("  !", e.tipo, "#\(e.n)", String(format: "%.2f", e.quanto), e.nota); fflush(stdout) }; for (a, b) in r.num { numeri[a, default: []].append(b) }; fatte += 1; if fatte % 5000 == 0 { print("fatte", fatte, "guai", guai.count, "secondi", Int(Date().timeIntervalSince(inizio))); fflush(stdout) }; blocco.unlock()
}
print("stanze \(quante) in \(Int(Date().timeIntervalSince(inizio))) s, con guai \(Set(guai.map(\.n)).count)")
for (k, v) in numeri.sorted(by: { $0.key < $1.key }) { let s = v.sorted(); func q(_ p: Double) -> String { String(format: "%.3f", s[max(0, min(s.count - 1, Int(Double(s.count) * p)))]) }; print("  \(k): \(s.count) stanze, mediana \(q(0.5)), 95% \(q(0.95)), 99% \(q(0.99)), 99,9% \(q(0.999)), max \(q(1))") }
for (t, g) in Dictionary(grouping: guai, by: \.tipo).sorted(by: { $0.value.count > $1.value.count }) { print("GUAIO \(t): \(g.count) (\(String(format: "%.3f", Double(g.count) * 100 / Double(quante)))%)"); for e in g.sorted(by: { $0.quanto > $1.quanto }).prefix(Int(arg["ESEMPI"] ?? "") ?? 6) { print("    #\(e.n) \(String(format: "%.2f", e.quanto)) \(e.nota)") } }
