import Foundation

/// La lingua dell'app: italiano se il telefono è in italiano, altrimenti inglese. I testi nascono in italiano; `en.txt` ha l'inglese, una riga per testo.
enum Lingua {
    static let italian: Bool = {
        if let k = CommandLine.arguments.firstIndex(of: "-lingua"), CommandLine.arguments.count > k + 1 { return CommandLine.arguments[k + 1] == "it" }
        if let v = ProcessInfo.processInfo.environment["SALA_LINGUA"] { return v == "it" }
        // La scelta la fa il sistema, così vale anche la lingua messa solo per Sala nelle Impostazioni.
        guard Bundle.main.localizations.contains("it") else { return true }
        return Bundle.main.preferredLocalizations.first?.hasPrefix("it") ?? true
    }()
    static let table: [String: String] = {
        if italian { return [:] }
        guard let u = Bundle.main.url(forResource: "en", withExtension: "txt") ?? (FileManager.default.fileExists(atPath: "App/en.txt") ? URL(fileURLWithPath: "App/en.txt") : nil), let t = try? String(contentsOf: u, encoding: .utf8) else { return [:] }
        var o: [String: String] = [:]
        for l in t.split(separator: "\n") { let p = l.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false); if p.count == 2 { o[open(p[0])] = open(p[1]) } }
        return o
    }()
    private static func open(_ s: Substring) -> String { s.replacingOccurrences(of: "\\n", with: "\n") }
    /// Solo per le prove: avvisa quando manca una traduzione.
    static var missed: ((String) -> Void)?
    static var locale: Locale { Locale(identifier: italian ? "it_IT" : "en_US") }
    /// Virgola o punto, come si usa nella lingua.
    static func point(_ s: String) -> String { italian ? s.replacingOccurrences(of: ".", with: ",") : s }
}
/// Un testo con dentro dei valori: ricorda il modello ("Alza le casse di {}") così si può cercare nella tabella.
struct Loc: ExpressibleByStringInterpolation {
    var key: String, bits: [String], args: [String]
    init(stringLiteral v: String) { key = v; bits = [v]; args = [] }
    init(stringInterpolation s: StringInterpolation) { key = s.key; bits = []; args = s.args }
    struct StringInterpolation: StringInterpolationProtocol {
        var key = "", args: [String] = []
        init(literalCapacity: Int, interpolationCount: Int) { key.reserveCapacity(literalCapacity + interpolationCount * 2) }
        mutating func appendLiteral(_ s: String) { key += s }
        mutating func appendInterpolation<T>(_ v: T) { key += "{}"; args.append(String(describing: v)) }
    }
    var text: String {
        if !Lingua.italian, let f = Lingua.missed, Lingua.table[key] == nil { f(key) }
        let t = Lingua.italian ? key : Lingua.table[key] ?? key; if args.isEmpty { return t }
        // Nella traduzione l'ordine può cambiare: {2} vuol dire il secondo valore.
        var o = "", k = 0, i = t.startIndex
        while i < t.endIndex {
            if t[i] == "{", let e = t[i...].firstIndex(of: "}") {
                let n = t[t.index(after: i)..<e]; if n.isEmpty { if k < args.count { o += args[k] }; k += 1 } else if let j = Int(n), args.indices.contains(j - 1) { o += args[j - 1] } else { o += t[i...e] }; i = t.index(after: e)
            } else { o.append(t[i]); i = t.index(after: i) }
        }
        return o
    }
}
func L(_ s: Loc) -> String { Units.turn(s.text) }
/// Per un testo già pronto, di solito una parola sola.
func Ld(_ s: String) -> String { Lingua.italian ? s : Lingua.table[s] ?? s }
