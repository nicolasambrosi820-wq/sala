import Foundation

/// Come una cassa stringe il suono salendo, e quanto ne arriva dove sei.
enum Beam {
    /// Quanto esce in una direzione rispetto a davanti: cono o cupola che si restringe salendo, più la cassa che scherma dietro.
    static func spread(_ hz: Double, _ off: Double, _ cone: Double) -> Double {
        let a = hz < 2500 ? cone : 0.0127, x = 2 * Double.pi * hz / 343 * a * abs(sin(off)); var d = 1.0
        if x > 0.01 { var s = 0.0; for i in 0..<48 { let t = (Double(i) + 0.5) / 48 * .pi; s += cos(t - x * sin(t)) }; d = abs(2 * s / 48 / x) }
        let back = max(0, min(1, log2(hz / 200) / 2)); return d * (1 - back + back * (0.5 + 0.5 * cos(off)))
    }
    /// La stessa direzione in cui la cassa è disegnata: conta come l'hai girata tu, non il mobile su cui sta.
    static func toward(_ p: Project, _ n: Int) -> Double { p.yaw(n) }
    static func cone(_ p: Project) -> Double { min(0.1, (p.speaker.cones.map(\.mm).max() ?? 165) / 2000 * 0.8) }
    /// Di quanti gradi la cassa peggiore manca chi ascolta e quanto suono gli arriva.
    static func aim(_ p: Project, _ hz: Double) -> (degrees: Double, level: Double) {
        var o = (degrees: 0.0, level: 1.0)
        for n in p.speakers.indices { let want: Double = atan2(p.ear.x - p.speakers[n].x, p.ear.y - p.speakers[n].y); var d: Double = want - toward(p, n); while d > Double.pi { d -= 2 * Double.pi }; while d < -Double.pi { d += 2 * Double.pi }; let l = spread(hz, abs(d), cone(p)); if l < o.level { o = (abs(d) * 180 / Double.pi, l) } }
        return o
    }
}
