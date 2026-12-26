import Foundation

/// I calcoli lunghi portano con sé tante copie del progetto. I processi di sistema danno solo mezzo mega di memoria di lavoro e in certe stanze non bastava: l'app si chiudeva.
/// Qui ogni calcolo lungo ha il suo spazio, sempre lo stesso, da qualunque punto parta.
enum Deep {
    static let room = 8 << 20
    private static let mark = "sala.profondo"
    static var inside: Bool { Thread.current.threadDictionary[mark] != nil }
    private static func thread(_ q: QualityOfService, _ f: @escaping () -> Void) { let t = Thread { Thread.current.threadDictionary[mark] = true; f() }; t.stackSize = room; t.qualityOfService = q; t.start() }
    /// Fa il lavoro e aspetta il risultato.
    static func run<T>(_ f: @escaping () -> T) -> T {
        if inside { return f() }; var r: T?; let s = DispatchSemaphore(value: 0); thread(Thread.current.qualityOfService) { r = f(); s.signal() }; s.wait(); return r!
    }
    /// Tanti lavori insieme, uno per nucleo.
    static func each(_ n: Int, _ f: @escaping (Int) -> Void) {
        guard n > 0 else { return }; let lock = NSLock(), q = Thread.current.qualityOfService, d = DispatchGroup(); var next = 0
        func work() { while true { lock.lock(); let k = next; next += 1; lock.unlock(); if k >= n { return }; f(k) } }
        for _ in 0..<min(n, max(1, ProcessInfo.processInfo.activeProcessorCount)) { d.enter(); thread(q) { work(); d.leave() } }; d.wait()
    }
}
