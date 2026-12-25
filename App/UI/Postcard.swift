import SwiftUI
import UniformTypeIdentifiers

/// La stanza com'è adesso, col suo voto: un'immagine sola da mandare a un amico o da pubblicare.
struct Postcard: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { (_: Postcard) in
            guard let d = await MainActor.run(body: { Postcard.draw(Store.shared)?.pngData() }) else { throw CocoaError(.fileWriteUnknown) }; return d
        }.suggestedFileName("Sala.png")
    }
    @MainActor static func draw(_ store: Store) -> UIImage? {
        guard let room = store.portrait?() else { return nil }
        let W = 1080.0, H = 1350.0, p = store.project, b = p.room.bounds, dark = UITraitCollection.current.userInterfaceStyle == .dark, back = Theme.stage(dark), ink = UIColor(hex: dark ? 0xF3F0EA : 0x151515), soft = UIColor(hex: dark ? 0xA29E96 : 0x6B6862), ember = UIColor(hex: dark ? 0xF07A45 : 0xCB4A17)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: f).image { x in
            back.setFill(); x.fill(CGRect(x: 0, y: 0, width: W, height: H))
            // La stanza occupa la parte alta, senza tagli.
            let area = CGRect(x: 0, y: 40, width: W, height: 800), k = min(area.width / room.size.width, area.height / room.size.height), w = room.size.width * k, h = room.size.height * k; room.draw(in: CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h))
            // I bordi sfumano nello sfondo: l'ombra a terra non finisce con un taglio.
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [back.cgColor, back.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
                let x0 = area.midX - w / 2, x1 = area.midX + w / 2, y1 = area.midY + h / 2, y0 = area.midY - h / 2
                for (a, b) in [(CGPoint(x: x0 - 1, y: 0), CGPoint(x: x0 + 70, y: 0)), (CGPoint(x: x1 + 1, y: 0), CGPoint(x: x1 - 70, y: 0)), (CGPoint(x: 0, y: y1 + 1), CGPoint(x: 0, y: y1 - 50)), (CGPoint(x: 0, y: y0 - 1), CGPoint(x: 0, y: y0 + 30))] { x.cgContext.drawLinearGradient(g, start: a, end: b, options: []) }
            }
            func put(_ t: String, _ size: Double, _ weight: UIFont.Weight, _ c: UIColor, _ at: CGPoint, _ width: Double) {
                let s = NSMutableParagraphStyle(); s.lineBreakMode = .byTruncatingTail
                (t as NSString).draw(in: CGRect(x: at.x, y: at.y, width: width, height: size * 1.4), withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: weight), .foregroundColor: c, .paragraphStyle: s, .kern: size > 100 ? -6 : -0.5])
            }
            let left = 72.0, wide = W - 2 * left, n = store.score.map { "\($0.total)" }
            if let n { put(n, 190, .bold, ink, CGPoint(x: left - 8, y: 838), 400); let used = (n as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 190, weight: .bold), .kern: -6]).width; put(L("su 100"), 46, .medium, soft, CGPoint(x: left + used + 6, y: 976), 300) }
            put(p.speaker.label, 46, .bold, ink, CGPoint(x: left, y: 1068), wide)
            put(([p.subs.isEmpty ? nil : p.subModel?.label ?? L("sub fatto in casa"), p.amp.model?.label].compactMap { $0 } + ["\(num(b.x1 - b.x0, 2)) × \(num(b.y1 - b.y0, 2)) m"]).joined(separator: "  ·  "), 34, .regular, soft, CGPoint(x: left, y: 1130), wide)
            if let q = store.best, !q.act.isEmpty { ember.setFill(); UIBezierPath(ovalIn: CGRect(x: left, y: q.act.count < 49 ? 1217 : 1207, width: 16, height: 16)).fill(); let say: String = q.act.hasSuffix(".") ? String(q.act.dropLast()) : q.act
                // Un consiglio lungo va su due righe: tagliato non serve a nessuno.
                if say.count < 48 { put(say, 36, .semibold, ink, CGPoint(x: left + 32, y: 1202), wide - 32) } else { (say as NSString).draw(in: CGRect(x: left + 32, y: 1196, width: wide - 32, height: 80), withAttributes: [.font: UIFont.systemFont(ofSize: 30, weight: .semibold), .foregroundColor: ink, .kern: -0.4]) }
            }
            put("Sala", 30, .bold, ink, CGPoint(x: left, y: 1278), 100); put("@sala.la.app", 30, .regular, soft, CGPoint(x: left + 74, y: 1278), 400)
        }
    }
}
