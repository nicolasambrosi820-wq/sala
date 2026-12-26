import Foundation

/// Come si scrivono le distanze: centimetri sotto i due metri, metri sopra. Piedi e pollici a chi usa l'inglese con le misure americane sul telefono.
enum Units {
    static var feet: Bool = {
        if let v = ProcessInfo.processInfo.environment["SALA_PIEDI"] { return v == "1" }
        if CommandLine.arguments.contains("-piedi") { return true }
        if UserDefaults.standard.object(forKey: "piedi") != nil { return UserDefaults.standard.bool(forKey: "piedi") }
        return !Lingua.italian && Locale.current.measurementSystem == .us
    }()
    private static func plain(_ v: Double, _ digits: Int) -> String { Lingua.point(String(format: "%.\(digits)f", v)) }
    /// Una distanza sola, in metri.
    static func long(_ m: Double) -> String {
        if feet { return foot(m) }
        return m < 1.995 ? "\(Int((m * 100).rounded())) cm" : "\(plain(m, 2)) m"
    }
    private static func foot(_ m: Double) -> String { let i = Int((m / 0.0254).rounded()); return i < 36 ? "\(i) in" : i % 12 == 0 ? "\(i / 12) ft" : "\(i / 12) ft \(i % 12) in" }
    /// Larghezza per profondità di una stanza o di un mobile.
    static func area(_ a: Double, _ b: Double) -> String { feet ? "\(foot(a)) × \(foot(b))" : "\(plain(a, 2)) × \(plain(b, 2)) m" }
    private static let rule = try! NSRegularExpression(pattern: "(?<![\\d.,])(\\d+(?:[.,]\\d+)?(?:(?: × |-| to | and | e | o | or )\\d+(?:[.,]\\d+)?)*) (cm|m)(?![\\p{L}²³/])")
    /// Rimette a posto le distanze dentro una frase già scritta.
    static func turn(_ s: String) -> String {
        guard s.contains(" m") || s.contains(" cm") else { return s }; let n = s as NSString; var o = s
        for q in rule.matches(in: s, range: NSRange(location: 0, length: n.length)).reversed() {
            let list = n.substring(with: q.range(at: 1)), unit = n.substring(with: q.range(at: 2)) == "m" ? 1.0 : 0.01, one = Double(list.replacingOccurrences(of: ",", with: "."))
            var t: String?
            if feet {
                if let v = one { t = unit < 1 && list.contains(where: { $0 == "." }) ? "\(plain(v / 2.54, 1)) in" : foot(v * unit) }
                else if unit == 1 { t = swap(list) { foot($0) } } else { t = swap(list) { plain($0 / 2.54, 1) } + " in" }
            } else if let v = one, unit == 1, v < 1.995, list.contains(where: { $0 == "," || $0 == "." }) { t = long(v) }
            if let t, let r = Range(q.range, in: o) { o.replaceSubrange(r, with: t) }
        }
        return o
    }
    private static func swap(_ s: String, _ f: (Double) -> String) -> String {
        var o = "", d = ""; func flush() { if let v = Double(d.replacingOccurrences(of: ",", with: ".")) { o += f(v) } else { o += d }; d = "" }
        for c in s { if c.isNumber || (c == "." || c == ",") && !d.isEmpty { d.append(c) } else { flush(); o.append(c) } }; flush(); return o
    }
}
