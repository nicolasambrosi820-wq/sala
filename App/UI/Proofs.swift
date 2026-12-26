import AVFoundation
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

// MARK: Prima e dopo, misurati davvero
extension Store {
    /// L'ultima misura contro quella fatta prima di spostare qualcosa.
    var proof: Proof? {
        guard let b = diary.last(where: { $0.data != nil }), let a = diary.last(where: { q in q.data != nil && q.date < b.date && zip(q.spots, b.spots).contains { hypot($0.x - $1.x, $0.y - $1.y) > 0.04 } || q.data != nil && q.date < b.date && q.spots.count != b.spots.count }) else { return nil }
        return Proof(a, b)
    }
}
/// Cosa dice il microfono dopo la mossa. Se non c'è ancora una misura di prima, spiega in che ordine farle.
struct ProofSection: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let p = store.proof {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(p.gain >= 0 ? "−\(num(p.gain))" : "+\(num(-p.gain))").font(.largeTitle.weight(.bold)).monospacedDigit().foregroundStyle(p.gain > Proof.noise ? Theme.good : p.gain < -Proof.noise ? Theme.bad : Theme.ink); Text(L("dB di scarto")).font(.subheadline).foregroundStyle(Theme.soft)
                    }
                    Text(p.say).font(.subheadline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                }.padding(.vertical, 6).accessibilityElement(children: .combine)
            } header: { Text(L("Prima e dopo, misurati")) }
        } else if store.measured != nil, store.diary.contains(where: { $0.data != nil }) {
            Section { Label(L("Ora fai la mossa consigliata e misura di nuovo: ti dico di quanto è cambiato davvero."), systemImage: "arrow.triangle.2.circlepath").font(.subheadline).foregroundStyle(Theme.ink) }
        }
    }
}
/// Le pagine della storia, dalla più nuova.
struct DiaryPage: View {
    @Environment(Store.self) private var store
    @State private var asked: Bool?
    var body: some View {
        Page(title: L("Storia della stanza")) {
            if store.diary.isEmpty { Section { ContentUnavailableView(L("Ancora niente"), systemImage: "clock", description: Text(L("Qui restano le mosse che fai e le misure che prendi."))) } }
            else {
                if store.diary.count > 1 { Section { trend.frame(height: 120).padding(.vertical, 8) } header: { Text(L("Il voto nel tempo")) } }
                Section { ForEach(store.diary.reversed()) { d in
                    HStack(spacing: 13) {
                        Image(systemName: d.data == nil ? "arrow.up.and.down.and.arrow.left.and.right" : "mic.fill").foregroundStyle(Theme.blue).frame(width: 28)
                        VStack(alignment: .leading, spacing: 1) { Text(d.say.isEmpty ? L("Misura") : d.say).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true); Text(d.date.formatted(.dateTime.day().month().hour().minute().locale(Lingua.locale)) + (d.data == nil ? "" : "  ·  " + L("scarto \(num(d.flat)) dB"))).font(.footnote).foregroundStyle(Theme.soft) }
                        Spacer(minLength: 8); Text("\(d.score)").font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                    }.padding(.vertical, 3).accessibilityElement(children: .combine)
                } }
            }
            Section {
                Button { Remind.later { ok in asked = ok } } label: { HStack { Label(L("Ricordamelo fra 3 giorni"), systemImage: "bell"); Spacer(); if asked == true { Image(systemName: "checkmark").foregroundStyle(Theme.good) } } }.disabled(asked == true)
            } footer: { Text(asked == false ? L("Le notifiche sono spente. Le accendi in Impostazioni > Sala.") : L("L'orecchio si abitua: riascolta gli stessi brani dopo qualche giorno, poi decidi.")).font(.footnote).foregroundStyle(asked == false ? Theme.ember : Theme.soft) }
        }
    }
    private var trend: some View {
        Canvas { x, s in
            let v = store.diary.suffix(20).map { Double($0.score) }; guard v.count > 1 else { return }; let lo = max(0, v.min()! - 8), hi = min(100, v.max()! + 8), W = Double(s.width) - 28, H = Double(s.height) - 32
            func at(_ i: Int) -> CGPoint { CGPoint(x: 14 + W * Double(i) / Double(v.count - 1), y: 26 + H * (1 - (v[i] - lo) / max(1, hi - lo))) }
            var p = Path(); p.move(to: at(0)); for i in 1..<v.count { p.addLine(to: at(i)) }; var a = p; a.addLine(to: CGPoint(x: 14 + W, y: Double(s.height))); a.addLine(to: CGPoint(x: 14, y: Double(s.height))); a.closeSubpath()
            x.fill(a, with: .linearGradient(Gradient(colors: [Theme.blue.opacity(0.2), Theme.blue.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height))); x.stroke(p, with: .color(Theme.blue), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            for i in v.indices { let c = at(i); x.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(i == v.count - 1 ? Theme.blue : Theme.cell)); x.stroke(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 4, width: 8, height: 8)), with: .color(Theme.blue), lineWidth: 2)
                if i == 0 || i == v.count - 1 || v.count < 7 { x.draw(Text("\(Int(v[i]))").font(.footnote.weight(.semibold)).monospacedDigit().foregroundStyle(i == v.count - 1 ? Theme.blue : Theme.soft), at: CGPoint(x: c.x, y: c.y - 15)) } }
        }.accessibilityLabel(Text(L("Il voto nel tempo")))
    }
}
/// Un avviso solo, chiesto da te. Niente parte da solo.
enum Remind {
    static func later(_ done: @escaping (Bool) -> Void) {
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            guard ok else { DispatchQueue.main.async { done(false) }; return }
            let m = UNMutableNotificationContent(); m.title = L("Riascolta la tua stanza"); m.body = L("Sono passati tre giorni dalla mossa. Metti lo stesso brano di allora: ti piace di più?"); m.sound = .default
            c.add(UNNotificationRequest(identifier: "riascolta", content: m, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3 * 86400, repeats: false))) { e in DispatchQueue.main.async { done(e == nil) } }
        }
    }
}

// MARK: Microfono
/// Quale microfono e con quale taratura. Vale per tutte le stanze.
@Observable final class Mics {
    static let shared = Mics()
    var cal: MicCal? { didSet { UserDefaults.standard.set(cal.flatMap { try? JSONEncoder().encode($0) }, forKey: "taratura") } }
    /// Il nome dell'ingresso scelto: vuoto vuol dire quello del telefono.
    var chosen: String { didSet { UserDefaults.standard.set(chosen, forKey: "microfono") } }
    private(set) var inputs: [(id: String, name: String, usb: Bool)] = []
    private init() { cal = UserDefaults.standard.data(forKey: "taratura").flatMap { try? JSONDecoder().decode(MicCal.self, from: $0) }; chosen = UserDefaults.standard.string(forKey: "microfono") ?? "" }
    /// Gli ingressi si vedono solo a sessione pronta. Un microfono USB appena collegato si sceglie da solo.
    func look() {
        let s = AVAudioSession.sharedInstance(); try? s.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowAirPlay, .allowBluetoothA2DP])
        inputs = (s.availableInputs ?? []).map { ($0.uid, $0.portName, $0.portType == .usbAudio) }
        if !inputs.contains(where: { $0.id == chosen }) { chosen = inputs.first { $0.usb }?.id ?? "" }
    }
    func use(_ s: AVAudioSession) { look(); if let p = s.availableInputs?.first(where: { $0.uid == chosen }) ?? s.availableInputs?.first(where: { $0.portType == .builtInMic }) { try? s.setPreferredInput(p) } }
}
struct MicSection: View {
    @State private var picking = false
    @State private var wrong = false
    var body: some View {
        let m = Mics.shared
        Section {
            if m.inputs.count > 1 { Picker(L("Microfono"), selection: Binding(get: { m.inputs.contains { $0.id == m.chosen } ? m.chosen : m.inputs.first?.id ?? "" }, set: { m.chosen = $0 })) { ForEach(m.inputs, id: \.id) { Text($0.name).tag($0.id) } } }
            if let c = m.cal {
                HStack { Label(c.name, systemImage: "checkmark.seal.fill").foregroundStyle(Theme.ink).lineLimit(1); Spacer(); Button(L("Togli")) { withAnimation { m.cal = nil } }.buttonStyle(.borderless) }
            } else { Button { picking = true } label: { Label(L("Aggiungi il file di taratura"), systemImage: "doc.badge.plus") } }
        } footer: { Text(wrong ? L("In questo file non trovo le note e i dB. Serve quello del tuo microfono, in formato testo.") : m.cal == nil ? L("Se hai un microfono da misura, il suo file rende i numeri più precisi. Senza, i bassi restano comunque attendibili.") : L("La taratura si applica a ogni misura da adesso.")).font(.footnote).foregroundStyle(wrong ? Theme.ember : Theme.soft) }
        .onAppear { m.look() }.onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification).receive(on: RunLoop.main)) { _ in m.look() }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText, .commaSeparatedText, .data]) { r in
            guard case .success(let u) = r else { return }; let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
            guard let d = try? Data(contentsOf: u), d.count < 2_000_000, let t = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1), let c = MicCal(name: u.deletingPathExtension().lastPathComponent, text: t) else { wrong = true; return }; wrong = false; withAnimation { m.cal = c }
        }
    }
}

// MARK: Tutto il divano
struct SofaSection: View {
    @Environment(Store.self) private var store
    @State private var busy = false
    @State private var now: Sofa?
    @State private var better: (fix: Project.Fix, before: Sofa, after: Sofa)?
    @State private var done = false
    @State private var job: Task<Void, Never>?
    let close: () -> Void
    var body: some View {
        if store.project.places.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                if let s = now {
                    HStack(spacing: 8) { ForEach(s.seats) { q in seat(q, better?.after.seats.first { $0.id == q.id }, s.seats.count) } }
                    if let b = better {
                        Text(L("Con questa mossa stanno meglio tutti: ") + (b.fix.act.isEmpty ? b.fix.name : b.fix.act)).font(.subheadline).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        BigButton(title: L("Usa questa")) { store.go(.better); withAnimation { store.use(b.fix) }; close() }
                    } else if done { Text(L("Fra le mosse gratis nessuna migliora tutti i posti.")).font(.subheadline).foregroundStyle(Theme.soft) }
                } else { Text(L("Il voto vale per il posto dove siedi. Qui vedi come arrivano i bassi a chi ti sta accanto.")).font(.subheadline).foregroundStyle(Theme.soft).fixedSize(horizontal: false, vertical: true) }
                if !done { BigButton(title: busy ? L("Provo ogni posto") : L("Controlla tutti i posti"), icon: busy ? nil : "person.3", main: false, busy: busy) { run() } }
            }
            .onChange(of: store.project) { _, _ in job?.cancel(); now = nil; better = nil; done = false; busy = false }.onDisappear { job?.cancel(); busy = false }
        }
    }
    private func seat(_ q: Sofa.Seat, _ n: Sofa.Seat?, _ count: Int) -> some View {
        VStack(spacing: 4) {
            Text(q.id == 0 ? L("Sinistra") : q.id == count - 1 ? L("Destra") : count == 3 ? L("Centro") : "\(q.id + 1)").font(.footnote).foregroundStyle(Theme.soft)
            Text("\(q.points)").font(.title2.weight(.bold)).monospacedDigit().foregroundStyle(q.points < 45 ? Theme.ember : Theme.ink)
            if let n { Label("\(n.points)", systemImage: n.points >= q.points ? "arrow.up" : "arrow.down").font(.footnote.weight(.semibold)).foregroundStyle(n.points >= q.points ? Theme.good : Theme.bad) }
        }.frame(maxWidth: .infinity).padding(.vertical, 12).background(Theme.cell, in: .rect(cornerRadius: 16)).accessibilityElement(children: .combine)
    }
    private func run() {
        busy = true; let p = store.project, f = store.fixes ?? [], score = store.score
        job = Task.detached(priority: .userInitiated) {
            let a = Sofa(p) { Task.isCancelled }; await MainActor.run { if !Task.isCancelled { withAnimation { now = a } } }
            let b = score.flatMap { p.forAll(f, now: $0) { Task.isCancelled } }; await MainActor.run { if !Task.isCancelled { withAnimation { better = b; done = a != nil; busy = false } } }
        }
    }
}

// MARK: Relazione
/// Due pagine A4 da mandare all'installatore o a un forum: la stanza, i numeri, le misure e la mossa.
enum Report {
    static func make(_ store: Store) -> URL? {
        guard let s = store.score, let c = store.curve else { return nil }
        let p = store.project, b = p.room.bounds, W = 595.0, H = 842.0, m = 44.0, ink = UIColor(hex: 0x111214), soft = UIColor(hex: 0x5F646C), blue = UIColor(hex: 0x0A62DE), u = URL.temporaryDirectory.appending(path: "Sala.pdf"), light = UITraitCollection(userInterfaceStyle: .light)
        let r = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: W, height: H)); var y = m
        func ok(_ x: UIGraphicsPDFRendererContext) {
            func space(_ h: Double) { if y + h > H - 60 { foot(); x.beginPage(); y = m } }
            func foot() { ("Sala  ·  " + L("Numeri calcolati su una stanza disegnata: sono stime, tranne dove c'è scritto misurato.") as NSString).draw(in: CGRect(x: m, y: H - 40, width: W - 2 * m, height: 24), withAttributes: [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: soft]) }
            func text(_ t: String, _ size: Double, _ w: UIFont.Weight = .regular, _ col: UIColor? = nil, gap: Double = 6) {
                let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: w), .foregroundColor: col ?? ink], h = Double((t as NSString).boundingRect(with: CGSize(width: W - 2 * m, height: 2000), options: .usesLineFragmentOrigin, attributes: a, context: nil).height.rounded(.up)); space(h); (t as NSString).draw(with: CGRect(x: m, y: y, width: W - 2 * m, height: h), options: .usesLineFragmentOrigin, attributes: a, context: nil); y += h + gap
            }
            func row(_ k: String, _ v: String) {
                let a: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: soft], z: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10, weight: .medium), .foregroundColor: ink], h = max(14, Double((v as NSString).boundingRect(with: CGSize(width: W - 2 * m - 170, height: 900), options: .usesLineFragmentOrigin, attributes: z, context: nil).height.rounded(.up)))
                space(h + 5); (k as NSString).draw(at: CGPoint(x: m, y: y), withAttributes: a); (v as NSString).draw(with: CGRect(x: m + 170, y: y, width: W - 2 * m - 170, height: h), options: .usesLineFragmentOrigin, attributes: z, context: nil); y += h + 5
            }
            func title(_ t: String) { y += 10; space(60); text(t, 14, .bold, nil, gap: 8) }
            x.beginPage(); text(store.name, 24, .bold, nil, gap: 2); text(Date.now.formatted(.dateTime.day().month(.wide).year().locale(Lingua.locale)), 10, .regular, soft, gap: 10)
            if let i = store.portrait?() { let w = W - 2 * m, h = min(280, w * i.size.height / i.size.width), k = min(w / i.size.width, h / i.size.height), g = CGSize(width: i.size.width * k, height: i.size.height * k), box = CGRect(x: m + (w - g.width) / 2, y: y, width: g.width, height: g.height); x.cgContext.saveGState(); x.cgContext.setFillColor(Theme.stage(Surf.night).cgColor); UIBezierPath(roundedRect: CGRect(x: m, y: y, width: w, height: g.height), cornerRadius: 14).addClip(); x.fill(CGRect(x: m, y: y, width: w, height: g.height)); i.draw(in: box); x.cgContext.restoreGState(); y += g.height + 14 }
            text(L("Voto \(s.total) su 100, più o meno \(Trust.margin(p))"), 16, .bold); text(s.name, 11, .regular, soft)
            title(L("Da cosa è fatto")); for q in s.parts { row("\(q.name)  \(q.points)", q.say) }
            title(L("Impianto")); row(L("Casse"), p.speaker.full); if !p.subs.isEmpty { row("Sub", (p.subModel?.full ?? L("Fatto in casa")) + (p.subs.count > 1 ? " × \(p.subs.count)" : "")) }; if let a = p.amp.model { row(L("Ampli"), a.full) }
            title(L("Stanza")); row(L("Misure"), "\(Units.long(b.x1 - b.x0)) × \(Units.long(b.y1 - b.y0)), \(L("altezza")) \(Units.long(p.room.ceiling.high))"); row(L("Superfici"), "\(p.room.floor.name), \(Set(p.room.walls.map(\.name)).sorted().joined(separator: ", "))"); row(L("Riverbero"), "\(num(p.room.reverb, 2)) s"); if !p.room.openings.isEmpty { row(L("Porte e finestre"), p.room.openings.map(\.name).joined(separator: ", ")) }
            title(L("Posizioni, dal muro a sinistra e dal muro davanti")); for (i, q) in p.speakers.enumerated() { row(i == 0 ? L("Cassa sinistra") : L("Cassa destra"), "\(Units.long(q.x - b.x0)), \(Units.long(q.y - b.y0))") }; for q in p.subs { row("Sub", "\(Units.long(q.x - b.x0)), \(Units.long(q.y - b.y0))") }; row(L("Dove ascolti"), "\(Units.long(p.ear.x - b.x0)), \(Units.long(p.ear.y - b.y0))")
            title(L("I bassi dove ascolti")); space(170); let g = CGRect(x: m, y: y, width: W - 2 * m, height: 140), q = x.cgContext; UIColor(hex: 0xF2F4F7).setFill(); UIBezierPath(roundedRect: g, cornerRadius: 8).fill()
            func line(_ f: [Double], _ d: [Double], _ col: UIColor, _ w: Double) { let z = UIBezierPath(); for (f, v) in zip(f, d) where f >= 20 && f <= 200 { let at = CGPoint(x: Double(g.minX) + Double(g.width) * log(f / 20) / log(10), y: min(Double(g.maxY) - 2, max(Double(g.minY) + 2, Double(g.midY) - v * 3.2))); if z.isEmpty { z.move(to: at) } else { z.addLine(to: at) } }; col.setStroke(); z.lineWidth = w; z.stroke() }
            q.saveGState(); let e = Learn.soft(c.sum, 3), le = Audio.level(Sim.freqs, e); line(Sim.freqs, e.map { $0 - le }, blue, 2); if let v = store.measured { let lv = Audio.level(Audio.mf, v); line(Audio.mf, v.map { $0 - lv }, ink, 1.4) }; q.restoreGState(); y += 146; for (t, x0) in [("20 Hz", 0.0), ("50 Hz", log(2.5) / log(10)), ("100 Hz", log(5) / log(10)), ("200 Hz", 0.93)] { (t as NSString).draw(at: CGPoint(x: m + (W - 2 * m) * x0, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: 8), .foregroundColor: soft]) }; y += 14
            text(store.measured == nil ? L("Blu: calcolo.") : L("Blu: calcolo. Nero: misurato col microfono."), 9, .regular, soft)
            if let f = store.best { title(L("La mossa consigliata")); text(f.act.isEmpty ? f.name : f.act, 11, .semibold); text(f.say, 10, .regular, soft) }; if let z = store.proof { title(L("Prima e dopo, misurati")); text(z.say, 11) }; foot()
        }
        do { var bad: Error?; light.performAsCurrent { do { try r.writePDF(to: u) { ok($0) } } catch { bad = error } }; if let bad { throw bad }; return u } catch { return nil }
    }
}
struct ReportButton: View {
    @Environment(Store.self) private var store
    @State private var url: URL?
    @State private var busy = false
    var body: some View {
        Group {
            if let url { ShareLink(item: url) { label(L("Condividi la relazione"), "square.and.arrow.up") } }
            else { Button { busy = true; Task { try? await Task.sleep(for: .milliseconds(60)); url = Report.make(store); busy = false } } label: { label(L("Prepara la relazione in PDF"), "doc.richtext") }.disabled(busy || store.score == nil) }
        }.buttonStyle(.plain).onChange(of: store.project) { _, _ in url = nil }
    }
    private func label(_ t: String, _ i: String) -> some View { HStack(spacing: 13) { if busy { ProgressView().frame(width: 28) } else { Image(systemName: i).frame(width: 28) }; Text(t); Spacer(minLength: 0) }.foregroundStyle(Theme.ink).contentShape(.rect) }
}
