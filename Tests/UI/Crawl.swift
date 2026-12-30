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
    /// Fuori dallo schermo non si chiede nemmeno: su una scheda di lato la domanda fa fallire la prova.
    func seen(_ e: XCUIElement) -> Bool { let f = e.frame; return f.width > 1 && f.height > 1 && app.windows.firstMatch.frame.contains(CGPoint(x: f.midX, y: f.midY)) && e.isHittable }
    /// Quello che si può toccare adesso, senza doppioni.
    func targets() -> [String] {
        var done = Set<String>(), o: [String] = [], blank: [CGRect] = [], named: [CGRect] = []
        for q in [app.buttons, app.switches, app.segmentedControls.buttons] { for e in q.allElementsBoundByIndex.prefix(70) where e.exists && seen(e) { let l = e.label; if l.isEmpty { blank.append(e.frame); continue }; named.append(e.frame); if done.insert(l).inserted { o.append(l) } } }
        // La levetta dentro una riga che ha già il suo nome non è un pulsante muto.
        for f in blank where !named.contains(where: { $0.insetBy(dx: -4, dy: -4).contains(f) }) { note("SENZA NOME: pulsante a \(f)") }
        return o
    }
    /// Porta in vista quello che è uscito di lato o sotto, poi tocca il centro: un filtro fuori schermo non ferma più la prova.
    func tap(_ l: String) -> Bool {
        for _ in 0..<5 {
            var far: XCUIElement?
            for q in [app.buttons, app.switches] { for e in q.matching(NSPredicate(format: "label == %@", l)).allElementsBoundByIndex.prefix(6) where e.exists { if seen(e) { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); return true }; if far == nil, e.frame.width > 1 { far = e } } }
            guard let e = far else { return false }; let w = app.windows.firstMatch.frame, f = e.frame, y = min(0.95, max(0.05, f.midY / w.height)), at = { (x: Double, y: Double) in self.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
            if f.midX > w.maxX { at(0.8, y).press(forDuration: 0.05, thenDragTo: at(0.25, y)) } else if f.midX < 0 { at(0.25, y).press(forDuration: 0.05, thenDragTo: at(0.8, y)) } else { at(0.5, 0.85).press(forDuration: 0.05, thenDragTo: at(0.5, 0.6)) }; usleep(500_000)
        }
        return false
    }
    /// Scorre in basso finché la voce si vede, poi la tocca.
    func down(_ l: String) -> Bool { let b = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", l)).firstMatch; for _ in 0..<9 { if b.exists, seen(b) { b.tap(); return true }; app.swipeUp() }; return false }
    /// Scritte tagliate o uscite dallo schermo.
    func look(_ at: String) {
        let w = app.windows.firstMatch.frame; for t in app.staticTexts.allElementsBoundByIndex.prefix(90) where t.exists { let f = t.frame; if f.width > 2, f.minX < -2 || f.maxX > w.maxX + 2, f.minY >= 0, f.maxY <= w.maxY { note("FUORI: \(at): \"\(t.label.prefix(60))\" \(f)") }; if t.label.contains(" nan") || t.label.contains("inf ") || t.label.contains("Optional(") { note("TESTO ROTTO: \(at): \(t.label)") } }
    }
    func testSuono() { ogniPagina(["Sala"]) }
    func testStanza() { ogniPagina(["Improve"]) }
    func testCostruisci() { ogniPagina(["Discover"]) }
    private func ogniPagina(_ tabs: [String]) {
        start = Date(); let skip = ["Delete", "Reset", "Start measuring", "Listen for 20", "Start over"]
        for tab in tabs {
            open([]); guard tap(tab) else { note("MANCA la scheda \(tab)"); continue }; sleep(2); shot(tab); let first = targets(); note("== \(tab): \(first)")
            for l in first where !["Sala", "Improve", "Discover"].contains(l) && !skip.contains(where: l.contains) {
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
    // MARK: Schermate che il giro non raggiunge
    /// Nome, argomenti in più, scura, iPad sdraiato.
    func testSchermate() {
        let phone: [(String, [String], Bool)] = [("home", ["-lingua", "it"], false), ("room", ["-lingua", "it"], false), ("home", [], true), ("stanza", ["-lingua", "it"], true), ("card", ["-lingua", "it"], false), ("ask5", ["-lingua", "it"], false), ("giro", ["-lingua", "it"], false), ("ask5", [], true), ("ask6", ["-lingua", "it"], false), ("ask6", [], true), ("sub", [], false), ("fatto", ["-lingua", "it"], false), ("misure", ["-lingua", "it"], false), ("porte", ["-lingua", "it"], false), ("mobili", ["-lingua", "it"], false), ("sposta", ["-lingua", "it"], false), ("sub_zoom", ["-lingua", "it"], false), ("ampli_zoom", ["-lingua", "it"], false), ("altro", ["-lingua", "it"], false), ("impianto", ["-lingua", "it"], false), ("alti", [], false), ("x_better", [], false), ("x_correggi", [], false), ("pannelli", [], false), ("padedit", [], false), ("p_cassa", [], false), ("p_tagli", ["-lingua", "it"], false), ("b1", [], false), ("b3", [], false), ("p_incrocio", [], false), ("xo", [], true), ("anecoica", [], false), ("tipi", ["-lingua", "it"], false), ("ia", [], false), ("car", ["-lingua", "it"], false), ("cardoors", [], false), ("listen", [], false), ("measure", [], false), ("suono3d", [], false), ("nota", [], false), ("rimbalzi", [], false), ("g_film", [], false), ("g_casse", [], false), ("g_sub", [], false), ("gestisci", ["-lingua", "it"], false), ("impostazioni", ["-lingua", "it"], false), ("todo", [], false), ("studio_angeles", [], false), ("pickamp", [], false), ("divano", [], false), ("siediti", [], false), ("welcome", ["-lingua", "it"], false), ("ask0", ["-lingua", "it"], false), ("home", ["-piedi"], false)]
        let flat = pad == "ipad"
        for (name, args, dark) in phone {
            XCUIDevice.shared.appearance = dark ? .dark : .light; if flat { XCUIDevice.shared.orientation = .landscapeLeft }
            open(args + ["-shot", name]); sleep(name.hasPrefix("x_") || name == "home" || name == "sub" ? 8 : 4); let t = name + (dark ? " scura" : "") + (args.first.map { " " + $0 } ?? "")
            guard alive else { note("CHIUSA: \(t)"); continue }; shot(t); look(t); _ = targets()
        }
        XCUIDevice.shared.appearance = .light; if flat { XCUIDevice.shared.orientation = .portrait }; note("schermate: finito, \(n) foto")
    }
    /// Le cose che si fanno davvero: prima apertura, spostare un mobile, condividere, aprire un file.
    func testMosse() {
        // Prima apertura, senza dati finti: benvenuto, esempio, poi riapre dov'era.
        app.launchArguments = []; app.launch(); sleep(5); shot("benvenuto")
        if tap("See an example") { sleep(10); shot("esempio"); look("esempio"); if app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Example room'")).count == 0, app.buttons["Example room"].exists == false { note("ESEMPIO: non si apre") } } else { note("MANCA: See an example") }
        app.terminate(); app.launch(); sleep(6); shot("riaperta"); if app.buttons["See an example"].exists { note("BENVENUTO: torna ogni volta") }
        // Girare la vista non deve spostare niente.
        open([]); _ = tap("Sala"); sleep(2); let c = { (x: Double, y: Double) in self.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        for (a, b) in [((0.3, 0.3), (0.7, 0.32)), ((0.5, 0.36), (0.3, 0.28)), ((0.62, 0.3), (0.4, 0.34))] { c(a.0, a.1).press(forDuration: 0.05, thenDragTo: c(b.0, b.1)); usleep(600_000) }
        shot("vista girata"); if app.buttons["View and settings"].value as? String == "Edited" { note("SPOSTATO: girando la vista qualcosa si è mosso") }
        // Nel modo Sposta invece sì.
        if tap("Arrange") { sleep(2); shot("sposta"); for y in [0.45, 0.4, 0.35, 0.3, 0.25] where !app.buttons["Undo"].exists { c(0.5, y).press(forDuration: 0.15, thenDragTo: c(0.62, y + 0.06)); usleep(900_000) }; shot("spostato"); if !app.buttons["Undo"].exists { note("FERMO: nel modo Sposta non si muove niente") } } else { note("MANCA: Arrange") }
        // Il consiglio: un tocco su Done e la mossa è nella stanza, con il voto nuovo. Poi si annulla.
        open(["-shot", "home"]); let done = app.buttons["Done"]; if done.waitForExistence(timeout: 60) { shot("consiglio"); done.tap(); sleep(3); shot("consiglio fatto"); if app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Done.'")).count == 0 { note("CONSIGLIO: dopo Done non dice com'è andata") } } else { note("CONSIGLIO: non arriva") }
        // Il sub si toglie, e i mobili, le porte e le finestre si aggiungono da una pagina sola.
        open(["-shot", "sub_zoom"]); if tap("Remove") { sleep(2); shot("sub tolto") } else { note("MANCA: togliere il sub") }
        open(["-shot", "ampli_zoom"]); sleep(2); if tap("Remove") { sleep(2); shot("ampli tolto") } else { note("MANCA: togliere l'ampli") }
        open([]); _ = tap("Sala"); sleep(1); if down("Doors and windows") { sleep(1); if tap("Door") { sleep(2); shot("porta aggiunta") } else { note("MANCA: Door") } } else { note("MANCA: Doors and windows") }
        open([]); _ = tap("Sala"); sleep(1); if down("Furniture") { sleep(1); if tap("Bookcase") || tap("Bookshelf") || tap("Rug") { sleep(2); shot("mobile aggiunto") } else { note("MANCA: un mobile da aggiungere \(targets())") } } else { note("MANCA: Furniture") }
        // Gestisci: l'immagine è pronta prima del tocco, il foglio si apre.
        open(["-shot", "gestisci"]); let share = app.buttons["Share an image"]; if share.waitForExistence(timeout: 25) { share.tap(); sleep(4); shot("condividi"); if app.otherElements["ActivityListView"].exists == false, app.sheets.count + app.popovers.count == 0 { note("CONDIVIDI: il foglio non si vede") } } else { shot("condividi mai pronto"); note("CONDIVIDI: immagine mai pronta") }
        open(["-shot", "gestisci"]); if down("Open a file") { sleep(5); shot("apri file") } else { note("MANCA: Open a file") }
        open(["-shot", "listen"]); if down("Choose your own track") { sleep(5); shot("scegli brano") } else { note("MANCA: scegli brano \(targets())") }
        // Il primo risultato con tre misure sole, contando i secondi, poi le casse vere.
        open(["-shot", "ask0"]); sleep(2); shot("prime misure"); let go = Date()
        if tap("Next"), { sleep(2); return tap("Skip") }() {
            let ring = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'sample speakers'")).firstMatch; if ring.waitForExistence(timeout: 40) { note("PRIMO RISULTATO in \(Int(Date().timeIntervalSince(go))) s") } else { note("PRIMO RISULTATO: non arriva") }; shot("primo risultato")
            if ring.exists { ring.tap(); sleep(3); shot("scegli casse") }
        } else { note("MANCA: Next o Skip") }
        // Il voto: divano intero e relazione.
        open(["-shot", "altro"]); sleep(9); shot("altro"); if down("For the whole sofa") { sleep(1) }
        if down("Check every seat") { sleep(20); shot("divano intero") } else { note("MANCA: Check every seat") }
        open(["-shot", "gestisci"]); sleep(6); if down("Make a PDF report") { let s = app.buttons["Share the report"]; if s.waitForExistence(timeout: 20) { s.tap(); sleep(4); shot("relazione") } else { note("RELAZIONE: mai pronta") } } else { note("MANCA: Make a PDF report") }
        open(["-shot", "impostazioni"]); if down("Choose a folder in iCloud Drive") { sleep(4); shot("cartella") } else { note("MANCA: cartella") }
        note("mosse: finito")
    }
    /// L'impianto: rack, cavi, dischi, sogni, serata e stanze da visitare, con i tocchi che si fanno davvero.
    func testImpianto() {
        let c = { (x: Double, y: Double) in self.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        func need(_ l: String, _ at: String, _ wait: UInt32 = 2) -> Bool { if tap(l) { sleep(wait); if !alive { note("CHIUSA: \(at) > \(l)"); return false }; look(at); return true }; note("MANCA: \(l) in \(at) \(targets())"); return false }
        // Il rack: si tocca un ripiano, si trascina, si gira, si torna alla stanza.
        open(["-shot", "componi"]); sleep(4); shot("rack"); for y in [0.2, 0.28, 0.36, 0.44] where !app.buttons["Done"].exists { c(0.5, y).tap(); sleep(2) }
        if app.buttons["Done"].exists { shot("ripiano"); _ = need("Done", "ripiano") } else { note("RACK: toccando i ripiani non succede niente") }
        c(0.5, 0.2).press(forDuration: 0.4, thenDragTo: c(0.5, 0.36)); sleep(2); shot("rack trascinato")
        if need("Change cabinet", "rack", 5) { shot("mobili"); _ = tap("Close"); sleep(2) }
        if need("Turn", "rack", 3) { shot("dietro"); for _ in 0..<5 where app.buttons["Next cable"].exists { _ = tap("Next cable"); sleep(2) }; shot("ultimo cavo"); _ = need("Back to the front", "dietro") }
        if need("Back to the room", "rack") { if !app.buttons["Room"].exists { note("RACK: tornando non ci sono le tre voci") }; shot("di nuovo stanza") }
        // I dischi: si sfogliano, uno va sul piatto e comincia la serata. La serata finisce con un tocco.
        open(["-shot", "dischi"]); sleep(3); shot("dischi"); c(0.7, 0.45).press(forDuration: 0.05, thenDragTo: c(0.25, 0.45)); sleep(2); shot("dischi sfogliati")
        if need("Put it on", "dischi", 6) { shot("serata"); sleep(4); if !app.buttons["Done"].exists { c(0.5, 0.3).tap(); sleep(1) }; if need("Done", "serata", 3) { shot("dopo la serata") } }
        // I sogni: si comincia, si cambia, si torna al vero.
        open(["-shot", "sogno"]); sleep(2); if need("Start dreaming", "sogni", 3) { shot("impianto dei sogni"); _ = tap("Close"); sleep(2); if need("Yours", "sogno in stanza", 2), !app.buttons["Dream"].exists { note("SOGNI: non si torna al sogno") }; shot("di nuovo il tuo") }
        // In visita: si copia un pezzo e si torna a casa.
        for r in ["Seventies living room", "Minimal", "The tube room", "Home cinema"] { open(["-shot", "esplora"]); sleep(2); let b = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", r)).firstMatch; guard b.waitForExistence(timeout: 5) else { note("MANCA: \(r)"); continue }
            b.tap(); sleep(9); guard alive else { note("CHIUSA: \(r)"); continue }; shot(r); look(r); let s = app.buttons.matching(NSPredicate(format: "label CONTAINS ' ' AND NOT label BEGINSWITH 'Back'")).firstMatch; if s.exists { s.tap(); sleep(1) }
            if tap("Copy and go home") || tap("Back home") { sleep(5); shot("casa dopo \(r)"); if app.buttons["Back home"].exists { note("VISITA: non si esce da \(r)") } } else { note("MANCA: tornare da \(r) \(targets())") } }
        // Luci: la sera e la striscia si accendono dalla pagina.
        open(["-shot", "luci"]); sleep(2); for l in ["Sunset", "Evening", "Light 4"] { if need(l, "luci", 1) { shot("luci " + l) } }
        note("impianto: finito")
    }
    /// I giochi delle stanze e l'ampli da zero: prima col dito, poi da soli fino in fondo.
    func testGiochi() {
        let c = { (x: Double, y: Double) in self.app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
        for g in ["radio", "singolo", "bobina", "matita", "vhs", "popcorn"] {
            open(["-shot", "gioco_" + g]); for (a, b) in [((0.5, 0.5), (0.6, 0.35)), ((0.6, 0.55), (0.45, 0.4)), ((0.3, 0.45), (0.5, 0.4)), ((0.8, 0.5), (0.7, 0.6))] { c(a.0, a.1).press(forDuration: 0.15, thenDragTo: c(b.0, b.1)) }
            guard alive else { note("CHIUSA: gioco \(g) col dito"); continue }; shot("gioco \(g)"); open(["-shot", "gioco_" + g, "auto"]); sleep(16); guard alive else { note("CHIUSA: gioco \(g) in fondo"); continue }; shot("gioco \(g) finito"); look("gioco \(g)"); note("gioco \(g): \(targets())")
        }
        for r in ["loft_vesti", "riverberante_palloncino", "normata_microfono", "negozio_scaffale", "jazz_parete", "monolocale_cavi", "oggi_accendi", "mansarda_pioggia", "cinema_elicottero", "a10_spazzola", "a00_cd", "a80_cassetta", "settanta_lato"] {
            open(["-shot", "fai_" + r]); sleep(4); guard alive else { note("CHIUSA: \(r)"); continue }; shot(r); look(r); let v = targets(); note("\(r): \(v)")
            for l in v.prefix(4) where alive { _ = tap(l); usleep(900_000) }; if alive { shot("\(r) toccata") } else { note("CHIUSA: \(r) toccando \(v.prefix(4))") }
        }
        for k in stride(from: 0, through: 38, by: 1) { open(["-shot", "banco_monta", "-passo", "\(k)", "auto"]); c(0.5, 0.5).press(forDuration: 0.2, thenDragTo: c(0.6, 0.35)); sleep(1); guard alive else { note("CHIUSA: ampli, passo \(k)"); continue }; if k % 6 == 0 || k > 36 { shot("ampli \(k)"); look("ampli \(k)") } }
        note("giochi: finito")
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
