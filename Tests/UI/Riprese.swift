import XCTest

/// Riprese per il trailer: gesti lenti, che poi si velocizzano nel montaggio.
final class Riprese: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true }
    func segna(_ s: String) { print(String(format: "SEGNA %.2f %@", Date().timeIntervalSince1970, s)) }
    func apri(_ a: [String]) { app.launchArguments = ["-demo", "-lingua", "it"] + a; segna("apre"); app.launch(); segna("aperta") }
    func p(_ x: Double, _ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)) }
    func gira(_ x0: Double, _ x1: Double, _ y0: Double = 0.36, _ y1: Double = 0.36, _ v: Double = 45) { segna("gira"); p(x0, y0).press(forDuration: 0.02, thenDragTo: p(x1, y1), withVelocity: XCUIGestureVelocity(CGFloat(v)), thenHoldForDuration: 0.3); segna("girata") }
    func tocca(_ l: String, _ wait: Double = 12) { let b = app.buttons[l].firstMatch; if b.waitForExistence(timeout: wait) { segna("tocca \(l)"); b.tap(); segna("toccato") } else { segna("MANCA \(l)") } }
    func testStanza() { apri(["-shot", "vetrina"]); sleep(9); gira(0.85, 0.15); gira(0.2, 0.75) }
    func testSuono() { apri(["-shot", "suono3d"]); sleep(12); tocca("Bassi"); sleep(4); gira(0.8, 0.3, 0.33, 0.33); sleep(2) }
    func testMossa() { apri(["-shot", "home"]); let b = app.buttons["Fatto"].firstMatch; for _ in 0..<60 { if b.exists, b.isEnabled { break }; usleep(500_000) }; sleep(3); segna("tocca Fatto"); if b.exists { b.tap() }; segna("toccato"); sleep(9) }
    func testCostruisci() { apri(["-shot", "build"]); sleep(7); tocca("Rimonta"); sleep(4); tocca("Smonta"); sleep(4); gira(0.8, 0.25, 0.33, 0.33) }
    func testSerata() { apri(["-shot", "serata"]); sleep(14); gira(0.7, 0.35, 0.45, 0.45, 30); sleep(3) }
    func testAmpli() { apri(["-shot", "ampli_zoom"]); sleep(9) }
    func testSettanta() { apri(["-shot", "settanta_sera"]); sleep(13); gira(0.75, 0.3, 0.45, 0.45, 30); sleep(3) }
    func testRack() { apri(["-shot", "accendi_tutto"]); sleep(11); gira(0.75, 0.3, 0.3, 0.3, 30); sleep(2) }
    func testDischi() { apri(["-shot", "dischi"]); sleep(5); for _ in 0..<3 { segna("sfoglia"); p(0.7, 0.45).press(forDuration: 0.02, thenDragTo: p(0.25, 0.45), withVelocity: 300, thenHoldForDuration: 0); usleep(700_000) }; tocca("Metti sul piatto"); sleep(9) }
    func testLuci() { apri(["-shot", "luci"]); sleep(7); for l in ["Tramonto", "Sera"] { tocca(l, 4); sleep(4) } }
}
