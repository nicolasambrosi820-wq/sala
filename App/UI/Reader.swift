import SwiftUI
import Vision

/// Legge i dorsi in una foto, sul telefono e senza internet. Prova la foto dritta e girata dai due lati, e tiene il verso in cui legge di più.
enum Reader {
    static func scan(_ i: UIImage) -> SpineScan {
        let photo = shrink(i, 4000); guard let c = photo.cgImage else { return SpineScan(photo: photo, finds: []) }; let W = Double(c.width), H = Double(c.height)
        var best: (turn: Spines.Turn, words: [Spines.Word], score: Double) = (.none, [], 0)
        for t in Spines.Turn.allCases {
            let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = false; r.recognitionLanguages = ["it-IT", "en-US"]; r.minimumTextHeight = 0.004
            let o: CGImagePropertyOrientation = switch t { case .none: .up; case .right: .right; case .left: .left }; try? VNImageRequestHandler(cgImage: c, orientation: o).perform([r])
            let l = (r.results ?? []).compactMap { q -> (Spines.Word, Float)? in guard let s = q.topCandidates(1).first, s.confidence > 0.3 else { return nil }; let b = q.boundingBox; return (Spines.Word(text: s.string, x: b.minX, y: 1 - b.maxY, w: b.width, h: b.height), s.confidence) }
            // Conta quante lettere legge con sicurezza: di traverso ne esce poca roba e sbagliata.
            let score = l.reduce(0.0) { $0 + Double($1.0.text.filter(\.isLetter).count) * Double($1.1) }; if score > best.score { best = (t, l.map(\.0), score) }
        }
        let shape = best.turn == .none ? W / H : H / W, found = Spines.group(best.words, best.turn, shape: shape).prefix(200)
        return SpineScan(photo: photo, finds: found.map { f in
            let pad = 0.004, x = max(0, f.box[0] - pad), y = max(0, f.box[1] - pad), r = CGRect(x: x * W, y: y * H, width: min(1 - x, f.box[2] + pad * 2) * W, height: min(1 - y, f.box[3] + pad * 2) * H), k = c.cropping(to: r)
            let strip = k.map { shrink(UIImage(cgImage: $0, scale: 1, orientation: best.turn == .none ? .up : best.turn == .right ? .right : .left), 700) }
            return SpineScan.Find(title: f.title, artist: f.artist, box: f.box, strip: strip, hue: strip.map(Notebook.tone) ?? 0x7A4E31)
        })
    }
    /// Raddrizza e rimpicciolisce.
    private static func shrink(_ i: UIImage, _ side: Double) -> UIImage { let k = min(1, side / max(1, Double(max(i.size.width, i.size.height)) * i.scale)) * i.scale, z = CGSize(width: max(1, i.size.width * k), height: max(1, i.size.height * k)), f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; return UIGraphicsImageRenderer(size: z, format: f).image { _ in i.draw(in: CGRect(origin: .zero, size: z)) } }
    /// Solo nelle prove: due ripiani di dorsi inventati.
    static func sample() -> UIImage {
        let l = [("Quartetto Lago", "Notte in cantina"), ("Marea", "Onde lunghe"), ("Le Finestre", "Domenica"), ("Trio Ambra", "Valvole calde"), ("Statale", "Chilometro zero"), ("Alba Piano", "Prima neve"), ("I Cortili", "Biciclette"), ("Radio Collina", "Frequenze"), ("Nina Ferro", "Senza fretta"), ("Orchestra Molo", "Grandi navi"), ("Sale e Vento", "Dune"), ("Officina", "Rumori belli"), ("Lanterna", "Dopo cena"), ("Quinto Piano", "Ascensore")], hue: [UInt32] = [0x22344C, 0xE8E5DC, 0xB3532A, 0x1C1D20, 0x2F7F86, 0xD9B45B, 0x7A2E3A]
        let f = UIGraphicsImageRendererFormat.plain(); f.scale = 1; f.opaque = true; let W = 1500.0, H = 1300.0
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: f).image { x in let g = x.cgContext; UIColor(hex: 0x5A3A28).setFill(); g.fill(CGRect(x: 0, y: 0, width: W, height: H))
            for (n, t) in (l + l.reversed().map { ($0.1, $0.0) }).enumerated().prefix(14) { let w = 98.0, X = 60 + Double(n) * w, h = 1130.0 - Double(n % 3) * 22, c = hue[n % 7], ink = c == 0xE8E5DC || c == 0xD9B45B ? UIColor.black : .white
                UIColor(hex: c).setFill(); g.fill(CGRect(x: X, y: H - 60 - h, width: w - 5, height: h)); g.saveGState(); g.translateBy(x: X + w / 2, y: H - 60 - h + 60); g.rotate(by: .pi / 2)
                (t.0 as NSString).draw(at: CGPoint(x: 0, y: -24), withAttributes: [.font: UIFont.systemFont(ofSize: 40, weight: .semibold), .foregroundColor: ink]); (t.1 as NSString).draw(at: CGPoint(x: 440, y: -24), withAttributes: [.font: UIFont.systemFont(ofSize: 40, weight: .bold), .foregroundColor: ink]); g.restoreGState() }
        }
    }
}
