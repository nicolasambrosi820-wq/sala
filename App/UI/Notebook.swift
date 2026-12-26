import CoreImage.CIFilterBuiltins
import SwiftUI
import UserNotifications
import Vision

/// I tuoi dischi e le schede dei pezzi. Restano su questo telefono: non vanno nella cartella condivisa né nei progetti che mandi.
@Observable final class Notebook {
    static let shared = Notebook()
    private(set) var book = Taccuino()
    /// Avvisi solo se li chiedi.
    var alerts = UserDefaults.standard.bool(forKey: "avvisi") { didSet { UserDefaults.standard.set(alerts, forKey: "avvisi"); if alerts { plan() } else { Remind.clear() } } }
    @ObservationIgnored private var kept: [String: UIImage] = [:]
    @ObservationIgnored private let demo = CommandLine.arguments.contains("-demo")
    private static var folder: URL { URL.applicationSupportDirectory.appending(path: "taccuino") }
    private static var file: URL { folder.appending(path: "taccuino.json") }
    private init() {
        try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        if demo { rehearse() } else if let d = try? Data(contentsOf: Self.file), let b = try? JSONDecoder().decode(Taccuino.self, from: d) { book = b }
    }
    func edit(_ f: (inout Taccuino) -> Void) { var b = book; f(&b); guard b != book else { return }; book = b; guard !demo, let d = try? JSONEncoder().encode(b) else { return }; try? d.write(to: Self.file, options: .atomic); if alerts { plan() } }
    func image(_ n: String?) -> UIImage? {
        guard let n else { return nil }; if let i = kept[n] { return i }; guard let i = UIImage(contentsOfFile: Self.folder.appending(path: n).path(percentEncoded: false)) else { return nil }; if kept.count > 80 { kept = [:] }; kept[n] = i; return i
    }
    /// Salva una foto rimpicciolita e dà il suo nome.
    func keep(_ i: UIImage, side: Double = 1200) -> String? {
        let k = min(1, side / max(1, Double(max(i.size.width, i.size.height)))), z = CGSize(width: i.size.width * k, height: i.size.height * k), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        let s = UIGraphicsImageRenderer(size: z, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: z)) }, n = UUID().uuidString + ".jpg"; guard let d = s.jpegData(compressionQuality: 0.82), (try? d.write(to: Self.folder.appending(path: n), options: .atomic)) != nil else { return nil }; kept[n] = s; return n
    }
    func drop(_ n: String?) { guard let n else { return }; kept[n] = nil; try? FileManager.default.removeItem(at: Self.folder.appending(path: n)) }
    func remove(_ r: Record) { drop(r.cover); edit { b in b.records.removeAll { $0.id == r.id }; b.diary.removeAll { $0.record == r.id }; if b.on == r.id { b.on = nil }; if b.playing == r.id { b.playing = nil } } }
    /// Via la foto della collezione, i dischi restano.
    func remove(_ w: Wall) { drop(w.photo); edit { b in b.walls.removeAll { $0.id == w.id }; for k in b.records.indices where b.records[k].wall == w.id { b.records[k].wall = nil; b.records[k].spot = nil } } }
    func wipe() { try? FileManager.default.removeItem(at: Self.folder); try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true); book = Taccuino(); kept = [:]; alerts = false }
    /// Quello che gira sul piatto, per il 3D.
    var vinyl: Vinyl? { book.records.first { $0.id == book.playing }.map { Vinyl(id: $0.id, hue: $0.hue, cover: image($0.cover)) } }
    func bind(_ p: GearPiece) -> Binding<Passport> { Binding(get: { self.book.card(p) }, set: { v in self.edit { $0.cards[p.id] = v } }) }

    // MARK: Avvisi
    /// Rimette in fila gli avvisi: la garanzia un mese prima, il resto la mattina dopo che serve.
    func plan() {
        Remind.clear(); let p = Store.shared.project, all = p.pieces, tubes = p.amp.model?.kind == .valvole
        for g in all { if let w = book.card(g).warranty { let d = w.addingTimeInterval(-30 * 86400); if d > .now { Remind.at(d, id: "garanzia " + g.id, L("Garanzia in scadenza"), L("\(g.name): manca un mese.")) } } }
        for d in book.dues(all, tubes: tubes) where d.kind != .garanzia { let c = Calendar.current; if let t = c.date(bySettingHour: 10, minute: 0, second: 0, of: .now.addingTimeInterval(86400)) { Remind.at(t, id: d.id, d.title, d.say) } }
    }

    // MARK: Copertine
    /// Trova la copertina nella foto, la raddrizza e la rende quadrata. Se non la trova usa il centro.
    static func square(_ i: UIImage) -> UIImage {
        guard let up = upright(i), let c = up.cgImage else { return i }; let r = VNDetectRectanglesRequest(); r.minimumAspectRatio = 0.75; r.maximumAspectRatio = 1; r.minimumSize = 0.3; r.minimumConfidence = 0.6; r.maximumObservations = 1; try? VNImageRequestHandler(cgImage: c).perform([r])
        let w = CGFloat(c.width), h = CGFloat(c.height); var out = CIImage(cgImage: c)
        if let q = r.results?.first { let f = CIFilter.perspectiveCorrection(); f.inputImage = out; func p(_ a: CGPoint) -> CGPoint { CGPoint(x: a.x * w, y: a.y * h) }; f.topLeft = p(q.topLeft); f.topRight = p(q.topRight); f.bottomLeft = p(q.bottomLeft); f.bottomRight = p(q.bottomRight); if let o = f.outputImage { out = o } }
        else { let s = min(w, h); out = out.cropped(to: CGRect(x: (w - s) / 2, y: (h - s) / 2, width: s, height: s)) }
        guard let g = CIContext().createCGImage(out, from: out.extent) else { return up }; let S = 700.0, f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: f).image { _ in UIImage(cgImage: g).draw(in: CGRect(x: 0, y: 0, width: S, height: S)) }
    }
    private static func upright(_ i: UIImage) -> UIImage? { let k = min(1, 1600 / max(i.size.width, i.size.height)), z = CGSize(width: i.size.width * k, height: i.size.height * k), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; return UIGraphicsImageRenderer(size: z, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: z)) } }
    /// Il colore medio, per l'etichetta e il dorso.
    static func tone(_ i: UIImage) -> UInt32 {
        guard let c = i.cgImage else { return 0x7A4E31 }; var p = [UInt8](repeating: 0, count: 4); guard let g = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return 0x7A4E31 }
        g.interpolationQuality = .medium; g.draw(c, in: CGRect(x: 0, y: 0, width: 1, height: 1)); return UInt32(p[0]) << 16 | UInt32(p[1]) << 8 | UInt32(p[2])
    }
    /// Solo nelle prove: copertine disegnate qui, inventate.
    private func rehearse() {
        guard CommandLine.arguments.contains("-shot") else { return }; let names = [("Notte in cantina", "Quartetto Lago"), ("Onde lunghe", "Marea"), ("Domenica", "Le Finestre"), ("Valvole calde", "Trio Ambra"), ("Km 41", "Statale"), ("Prima neve", "Alba Piano")], hue: [UInt32] = [0x22344C, 0x2F7F86, 0xE2B733, 0xB3532A, 0x6B2F45, 0xC9D3DA]
        for (n, t) in names.enumerated() {
            let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; let i = UIGraphicsImageRenderer(size: CGSize(width: 500, height: 500), format: f).image { x in
                UIColor(hex: hue[n]).setFill(); x.fill(CGRect(x: 0, y: 0, width: 500, height: 500)); for k in 0..<7 { UIColor(white: n % 2 == 0 ? 1 : 0, alpha: 0.08 + 0.03 * Double(k)).setFill(); switch n % 3 { case 0: x.cgContext.fillEllipse(in: CGRect(x: 60 + k * 26, y: 90 + k * 26, width: 380 - k * 52, height: 380 - k * 52)); case 1: x.fill(CGRect(x: 0, y: 160 + k * 46, width: 500, height: 14 + k * 3)); default: x.fill(CGRect(x: 40 + k * 60, y: 120 + (k * 83) % 200, width: 44, height: 300)) } }
                (t.0 as NSString).draw(at: CGPoint(x: 34, y: 30), withAttributes: [.font: UIFont.systemFont(ofSize: 40, weight: .bold), .foregroundColor: n == 5 || n == 2 ? UIColor.black : .white])
            }
            var r = Record(title: t.0, artist: t.1, cover: "prova\(n)", hue: hue[n]); r.dusty = n == 3 ? 22 : n; r.plays = r.dusty; kept["prova\(n)"] = i; book.records.append(r)
        }
        book.playing = book.records[0].id; book.on = book.playing; for (n, d) in [365, 9, 8, 6, 5, 3, 2, 1, 0].enumerated() { book.diary.append(Spin(record: book.records[n % 4].id, at: .now.addingTimeInterval(-Double(d) * 86400 - 60))) }
    }
}

enum Remind {
    static func later(_ done: @escaping (Bool) -> Void) {
        ask { ok in guard ok else { done(false); return }; at(.now.addingTimeInterval(3 * 86400), id: "riascolta", L("Riascolta la tua stanza"), L("Sono passati tre giorni dalla mossa. Metti lo stesso brano di allora: ti piace di più?")); done(true) }
    }
    static func ask(_ done: @escaping (Bool) -> Void) { UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in DispatchQueue.main.async { done(ok) } } }
    static func at(_ d: Date, id: String, _ title: String, _ body: String) {
        let m = UNMutableNotificationContent(); m.title = title; m.body = body; m.sound = .default; UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: m, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(60, d.timeIntervalSinceNow), repeats: false)))
    }
    /// Toglie gli avvisi della cura, non quello del riascolto.
    static func clear() { let c = UNUserNotificationCenter.current(); c.getPendingNotificationRequests { l in c.removePendingNotificationRequests(withIdentifiers: l.map(\.identifier).filter { $0 != "riascolta" }) } }
}
/// La fotocamera di sistema, per una foto sola.
struct Snap: UIViewControllerRepresentable {
    static var can: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    let done: (UIImage?) -> Void
    func makeCoordinator() -> Hand { Hand(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let c = UIImagePickerController(); c.sourceType = .camera; c.delegate = context.coordinator; return c }
    func updateUIViewController(_ c: UIImagePickerController, context: Context) {}
    final class Hand: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void; init(_ d: @escaping (UIImage?) -> Void) { done = d }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
    }
}
