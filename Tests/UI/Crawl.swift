import XCTest

/// Tocca davvero l'app: apre ogni pulsante di ogni pagina, fotografa e segna quando si chiude da sola.
final class Crawl: XCTestCase {
    let app = XCUIApplication(), out = URL(fileURLWithPath: "/tmp/tocco"); var log = "", n = 0, start = Date()
    let limit = 1500.0
    override func setUp() { continueAfterFailure = true; try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
    var pad: String { UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone" }
    func note(_ s: String) { log += s + "\n"; try? log.write(to: out.appendingPathComponent("\(pad)-\(name.filter { $0.isLetter })-diario.txt"), atomically: true, encoding: .utf8) }
    func shot(_ s: String) { n += 1; let c = String(s.map { $0.isLetter || $0.isNumber ? $0 : "_" }.prefix(46)), i = XCUIScreen.main.screenshot().image; try? i.jpegData(compressionQuality: 0.6)?.write(to: out.appendingPathComponent(String(format: "%@-%@-%03d-%@.jpg", pad, String(name.filter { $0.isLetter }.suffix(5)), n, c))) }
    func open(_ args: [String]) { app.terminate(); app.launchArguments = ["-demo"] + args; app.launch(); _ = app.buttons.firstMatch.waitForExistence(timeout: 20); sleep(3) }
    var alive: Bool { app.state == .runningForeground }
    /// Quello che si può toccare adesso, senza doppioni.
    func targets() -> [String] {
        var seen = Set<String>(), o: [String] = []
        for q in [app.buttons, app.switches, app.segmentedControls.buttons] { for e in q.allElementsBoundByIndex.prefix(70) where e.exists && e.isHittable { let l = e.label; if l.isEmpty { note("SENZA NOME: pulsante a \(e.frame)"); continue }; if seen.insert(l).inserted { o.append(l) } } }
        return o
    }
    func tap(_ l: String) -> Bool { for q in [app.buttons, app.switches] { let e = q.matching(NSPredicate(format: "label == %@", l)).allElementsBoundByIndex.first { $0.exists && $0.isHittable }; if let e { e.tap(); return true } }; return false }
    /// Scritte tagliate o uscite dallo schermo.
    func look(_ at: String) {
        let w = app.windows.firstMatch.frame; for t in app.staticTexts.allElementsBoundByIndex.prefix(90) where t.exists { let f = t.frame; if f.width > 2, f.minX < -2 || f.maxX > w.maxX + 2, f.minY >= 0, f.maxY <= w.maxY { note("FUORI: \(at): \"\(t.label.prefix(60))\" \(f)") }; if t.label.contains(" nan") || t.label.contains("inf ") || t.label.contains("Optional(") { note("TESTO ROTTO: \(at): \(t.label)") } }
    }
    func testSuono() { ogniPagina(["Sound"]) }
    func testStanza() { ogniPagina(["Room"]) }
    func testCostruisci() { ogniPagina(["Build"]) }
    private func ogniPagina(_ tabs: [String]) {
        start = Date(); let skip = ["Delete", "Reset", "Start measuring", "Listen for 20", "Start over"]
        for tab in tabs {
            open([]); guard tap(tab) else { note("MANCA la scheda \(tab)"); continue }; sleep(2); shot(tab); let first = targets(); note("== \(tab): \(first)")
            for l in first where !["Sound", "Room", "Build"].contains(l) && !skip.contains(where: l.contains) {
                if Date().timeIntervalSince(start) > limit { note("tempo finito"); return }
                open([]); _ = tap(tab); sleep(1); guard tap(l) else { note("NON SI TOCCA: \(tab) > \(l)"); continue }; sleep(2)
                guard alive else { note("CHIUSA: \(tab) > \(l)"); continue }; shot("\(tab) \(l)"); look("\(tab) > \(l)")
                let inner = targets().filter { !first.contains($0) && !skip.contains(where: $0.contains) && !["Close", "Chiudi", "Back"].contains($0) }; note("  \(l): \(inner)")
                for m in inner.prefix(9) {
                    if Date().timeIntervalSince(start) > limit { note("tempo finito"); return }
                    guard tap(m) else { note("NON SI TOCCA: \(tab) > \(l) > \(m)"); continue }; usleep(1_300_000)
                    guard alive else { note("CHIUSA: \(tab) > \(l) > \(m)"); open([]); _ = tap(tab); sleep(1); _ = tap(l); sleep(1); continue }
                    shot("\(l) \(m)"); look("\(l) > \(m)")
                    let back = app.navigationBars.buttons.element(boundBy: 0); if back.exists, back.isHittable, app.navigationBars.count > 0, !targets().contains(m) { back.tap(); usleep(700_000) }
                    if !targets().contains(where: { inner.contains($0) }) { open([]); _ = tap(tab); sleep(1); _ = tap(l); sleep(1) }
                }
            }
        }
        note("FINITO in \(Int(Date().timeIntervalSince(start))) s, \(n) foto")
    }
    /// Tocchi a caso, sempre gli stessi, per cercare chiusure improvvise.
    func testACaso() {
        var seed: UInt64 = 7; func r(_ k: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % UInt64(max(1, k))) }
        open([]); var path: [String] = []; let t = Date()
        while Date().timeIntervalSince(t) < 480 {
            let v = targets().filter { !$0.contains("Delete") }; guard !v.isEmpty else { open([]); path = []; continue }; let l = v[r(v.count)]; path.append(l); _ = tap(l); usleep(500_000)
            if r(6) == 0 { let c = app.coordinate(withNormalizedOffset: CGVector(dx: 0.3 + Double(r(40)) / 100, dy: 0.25 + Double(r(20)) / 100)); c.press(forDuration: 0.4, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.3 + Double(r(40)) / 100, dy: 0.25 + Double(r(20)) / 100))) }
            if !alive { note("CHIUSA A CASO dopo: \(path.suffix(8))"); open([]); path = [] }
        }
        shot("fine a caso"); note("a caso: finito")
    }
}
