import Foundation

public enum CalibrationParser {
    public enum Orientation: Int { case axial = 0, grazing = 90 }
    public struct Row {
        public let hz, db: Double
        public let phaseDegrees: Double?
    }
    public struct Problem: LocalizedError {
        public let line: Int, reason: String
        public var errorDescription: String? { "Riga \(line) — \(reason)" }
    }
    public struct Curve {
        public let orientation: Orientation
        public let rows: [Row]
        fileprivate init(_ o: Orientation, _ data: [Row]) { orientation = o; rows = data }
        public func value(at hz: Double) throws -> Row {
            guard hz >= rows[0].hz, hz <= rows[rows.count-1].hz else {
                throw Problem(line: 0, reason: "Frequenza fuori calibrazione")
            }
            var l = 0, h = rows.count - 1
            while h - l > 1 {
                let m = (h + l) / 2
                if rows[m].hz <= hz { l = m } else { h = m }
            }
            let a = rows[l], b = rows[h]
            if hz == a.hz { return a }
            if hz == b.hz { return b }
            let t = log(hz/a.hz) / log(b.hz/a.hz)
            var phase: Double?
            if let p = a.phaseDegrees, let q = b.phaseDegrees { phase = p + t * (q-p) }
            return Row(hz: hz, db: a.db + t * (b.db-a.db), phaseDegrees: phase)
        }
    }
    /// In automatico le virgole senza spazi separano le colonne CSV.
    public static func parse(_ text: String, orientation: Orientation,
                             separator: Character? = nil) throws -> Curve {
        var rows = [Row]()
        let lines = text.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines)
        for (index, raw) in lines.enumerated() {
            let s = String(raw.prefix { $0 != "#" && $0 != "*" }).trimmingCharacters(in: .whitespaces)
            if s.isEmpty { continue }
            let ws = s.split(whereSeparator: { $0.isWhitespace })
            let parts: [String]
            if let sep = separator ?? (s.contains(";") ? ";" : nil) {
                parts = s.split(separator: sep, omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
            } else if ws.count > 1 && !ws.contains(where: { $0.hasSuffix(",") || $0.hasPrefix(",") }) {
                parts = ws.map { String($0) }
            } else {
                parts = s.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces) }
            }
            let first = parts.first ?? ""
            if rows.isEmpty, first.first?.isLetter == true || first.hasPrefix("\""),
               !["nan","inf","infinity"].contains(first.lowercased()) { continue }
            func fail(_ message: String) -> Problem { Problem(line: index+1, reason: message) }
            guard (2...3).contains(parts.count) else { throw fail("Attese 2 o 3 colonne") }
            let nums = try parts.map { token -> Double in
                guard let v = Double(token.replacingOccurrences(of: ",", with: ".")), v.isFinite else {
                    throw fail("Numero non valido: \(token)")
                }
                return v
            }
            guard nums[0] > (rows.last?.hz ?? 0), nums[0] <= 1e6 else { throw fail("Frequenze positive strettamente crescenti richieste") }
            guard abs(nums[1]) <= 120 else { throw fail("Livello oltre ±120 dB") }
            var phase: Double?
            if nums.count == 3 {
                guard abs(nums[2]) <= 1e7 else { throw fail("Fase fuori scala") }
                var v = nums[2]
                if let p = rows.last?.phaseDegrees { v = p + (v-p).remainder(dividingBy: 360) }
                phase = v
            }
            rows.append(Row(hz: nums[0], db: nums[1], phaseDegrees: phase))
        }
        guard rows.count >= 2 else { throw Problem(line: 0, reason: "Servono almeno due righe numeriche") }
        return Curve(orientation, rows)
    }
}
