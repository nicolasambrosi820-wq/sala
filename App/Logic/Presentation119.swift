import Foundation

enum IT119 {
    static func format(_ pattern: String, _ values: CVarArg...) -> String {
        String(format: pattern, locale: Lingua.locale, arguments: values)
    }
    static func frequency(_ hz: Int) -> String {
        if hz == 1 { return "l’1 Hz" }
        var first = hz
        while first >= 1000 { first /= 1000 }
        let vowel = first == 8 || first == 11 || (80...89).contains(first) || (800...899).contains(first)
        return (vowel ? "gli " : "i ") + String(hz) + " Hz"
    }
}

extension Project {
    var sample119: Bool { !done.contains("casse") && speaker.id == Project.start.speaker.id }
    var speaker119: String { sample119 ? L("Esempio") + " · " + speaker.name : speaker.label }
}
extension Room {
    var temperature119: Double { airCelsius ?? 20 }
    var temperatureLabel119: String {
        IT119.format("%.1f °C", temperature119) + (airCelsius == nil ? " · " + L("proposta") : "")
    }
}
extension NoteMap {
    // Colore e giudizio usano entrambi il riferimento alla seduta, mai la mediana della pianta.
    static func tint119(_ db: Double?) -> Double? {
        guard let db, db.isFinite else { return nil }
        switch state(db) {
        case .good: return 0
        case .boom: return min(1, 0.42 + (db - 4) / 10)
        case .gone: return -min(1, 0.42 + (-db - 5) / 10)
        }
    }
}
