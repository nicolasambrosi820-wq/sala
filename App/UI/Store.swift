import AVFoundation
import SwiftUI

/// Un oggetto tenuto da parte per usarlo in un'altra stanza.
struct Favorite: Codable, Identifiable {
    enum Role: String, Codable { case mobile, cassa, sub }
    var id = UUID(); var name: String; var role: Role; var furniture: Furniture?; var speaker: SpeakerModel?; var finish: Finish?; var box: Box?; var woofer: Woofer?
}

@Observable final class Store {
    /// La stanza com'è adesso sullo schermo, per farne un'immagine.
    @ObservationIgnored var portrait: (() -> UIImage?)?
    /// La vista della sala, per il video.
    @ObservationIgnored var stage: (() -> StageView?)?
    /// Il rack con la fotocamera.
    var rackAR = false
    /// Il banco dell'ampli a valvole, a tutto schermo.
    var bench: Officina?
    /// Le cose da fare nelle stanze: il gioco aperto, la scheda in corso, il disco preso dalla parete e a che punto sei.
    var game: Gioco?
    var task: Cosa?
    var vinyl: Finto?
    var dressed = 0
    /// Il gioco del difetto: quale stanza, che mossa hai provato, i voti fatti dal motore.
    @ObservationIgnored var backShot: (() -> UIImage?)?
    var mystery: Caso?
    /// L'attività con le mani aperta.
    var mano: Mano?
    /// Da spendere meno: la sfida aperta, il suo risultato e la spesa migliore trovata dall'app.
    var gara: Gara?
    var esito: Gara.Esito?
    var rivale: (gara: Gara, mark: Int)?
    var struck = false
    var weighing = false
    var seeking = false
    var market = false
    var guess: Int?
    var marks: (now: Int, then: [Int])?
    static let shared = Store()
    private(set) var project = Project.start
    private(set) var solution: Solution?
    private(set) var curve: Curve?
    /// La curva di prima, quando cambi casse o sub: così vedi cosa è cambiato davvero.
    private(set) var ghost: Curve?
    private(set) var busy = false
    private(set) var undoStack: [Project] = []
    /// Per ogni passo indietro, cosa stavi guardando in Costruisci: annullando si torna anche lì.
    @ObservationIgnored private var undoShop: [Shop] = []
    private func remember() { undoStack.append(project); undoShop.append(shopWas ?? shop); shopWas = nil; if undoStack.count > 50 { undoStack.removeFirst(); undoShop.removeFirst() } }
    /// Il tipo da cui si partiva mentre l'app cerca la proposta.
    @ObservationIgnored private var shopWas: Shop?
    var selected: Item?
    /// Il rack aperto da vicino, il ripiano scelto, e il cavo che stai guardando da dietro.
    var rack: UUID?
    /// Il gesto in corso sul rack: il disco che si posa, il CD o la cassetta che entrano.
    var rite: Media?
    var riteStep = 0
    var riteKind = Rite.metti
    /// Il disco è sul lato B.
    var flipped = false
    /// Gli apparecchi accesi a mano, mentre si accende. E i cavi già attaccati, mentre si attaccano.
    var awake: Set<Gear>?
    /// Cambia ogni pochi minuti: serve alla luce che segue l'ora vera.
    var hour = 0
    var patch: Patch?
    /// Le prese giuste si accendono: l'aiuto mentre attacchi.
    var showing = false
    /// Com'era la sfida dei cavi all'inizio: da lì si legge cosa si sente.
    var start: [String: Foro]?
    var hint: String?
    var slot: Int?
    /// Quale collezione è aperta.
    var media = Media.vinile
    var behind = false
    var wire: String?
    /// La serata: luci basse e niente comandi.
    var evening = false
    /// In visita in una stanza pronta: i pezzi che vuoi copiare.
    var copies = Set<GearPiece.Kind>()
    var top = false { didSet { if top { seat = false } } }
    /// Stai sistemando la stanza. Fuori da qui niente si muove: il dito gira solo la vista.
    /// Scheda in colonna, con più spazio: iPad in orizzontale.
    var wide = false
    var arranging = false { didSet { guard arranging != oldValue else { return }; if arranging { sit(false); see(false); clearHeat(); film.stop() }; selected = nil } }
    /// Guardi la stanza da dove ascolti.
    private(set) var seat = false
    /// La grafica nuova. Spenta, l'app torna com'era nella 16.6.
    var nuova = !CommandLine.arguments.contains("-prima") && (UserDefaults.standard.object(forKey: "grafica") as? Bool ?? true) { didSet { UserDefaults.standard.set(nuova, forKey: "grafica"); Theme.nuova = nuova; scopri = false } }
    /// Nella grafica nuova: sei nella sala, non fra le mosse.
    var sala = true
    /// Nella grafica nuova: la pagina Scopri, che copre la stanza.
    var scopri = false
    func sit(_ on: Bool) { guard project.car == nil, on != seat else { return }; if on { top = false; arranging = false; selected = nil }; seat = on }
    let film = FilmPlayer()
    // Onda nell'abitacolo
    private(set) var cabin: Bubble?
    private(set) var cabinBusy = false
    @ObservationIgnored private var cabinKey: String?
    func seeCabin(_ on: Bool) {
        guard on, let c = project.car else { cabin = nil; cabinKey = nil; cabinBusy = false; return }; let k = "\(c.kind)\(c.model ?? "")\(c.sub)"; guard k != cabinKey else { return }; cabinKey = k; cabinBusy = true
        DispatchQueue.global(qos: .userInitiated).async { let w = Cabin.bubble(c); DispatchQueue.main.async { guard self.cabinKey == k else { return }; self.cabin = w; self.cabinBusy = false } }
    }
    // Preferiti: valgono in tutti i progetti
    private(set) var saved: [Favorite] = Store.favorites() { didSet { if let d = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(d, forKey: "preferiti") } } }
    private static func favorites() -> [Favorite] { UserDefaults.standard.data(forKey: "preferiti").flatMap { try? JSONDecoder().decode([Favorite].self, from: $0) } ?? [] }
    func keep(_ f: Favorite) { saved.removeAll { $0.name == f.name && $0.role == f.role }; saved.insert(f, at: 0) }
    func unkeep(_ f: Favorite) { saved.removeAll { $0.id == f.id } }
    func place(_ f: Favorite) {
        if let m = f.furniture { let id = UUID(); edit { p in p.add(m.kind, id: id); if let j = p.room.furniture.firstIndex(where: { $0.id == id }) { var c = m; c.id = id; c.x = p.room.furniture[j].x; c.y = p.room.furniture[j].y; c.turns = p.room.furniture[j].turns; p.room.furniture[j] = c }; p.tidy() }; selected = .furniture(id); return }
        edit { p in
            if f.role == .sub { if p.subs.isEmpty { let b = p.room.bounds; p.subs = [Sub(x: b.x1, y: b.y0)] }; p.subModel = f.speaker; if let b = f.box { p.box = b }; if let w = f.woofer { p.woofer = w }; if let q = f.finish { p.subFinish = q } }
            else if let m = f.speaker { p.speaker = m; if let q = f.finish { p.speakerFinish = q } }; p.tidy()
        }
    }
    /// Tutte le misure fatte in questa stanza, ognuna col suo punto.
    private(set) var takes: [Take] = []
    /// Quella fatta dove sei adesso. Altrove non vale: la curva cambia da un punto all'altro.
    var measured: [Double]? { takes.last {  $0.ear == project.ear && $0.holds(project) }?.data }
    /// La storia: ogni misura e ogni mossa fatta davvero.
    private(set) var diary: [Leaf] = []
    private func write(_ say: String, _ d: [Double]? = nil) { guard project.car == nil, let c = curve else { return }; if !visiting, Score(project, c).total >= 80 { Notebook.shared.edit { $0.feats.insert("ottanta") } }; diary.append(Leaf(date: .now, project, score: Score(project, c).total, flat: c.flat, data: d, say: say)); if diary.count > 60 { diary.removeFirst() } }
    func forget() { let e = project.ear
        if let i = takes.lastIndex(where: { $0.ear == e && $0.holds(project) }) { takes.remove(at:i); learned = nil; save() } }
    func remember(_ d: [Double], decay: DecayAudit? = nil) { takes.append(Take(ear: project.ear, z: project.earZ, data: d, spots: project.speakers + project.subs.map { Pt(x: $0.x, y: $0.y) }, decay: decay, setup: MeasurementSetup(project), timestamp: Date())); write("", d); learned = nil; save() }
    // Il suono in 3D
    private(set) var sight: Sight?
    private(set) var sightBusy = false
    var sightMode = SightMode.colpo
    var tone = 50.0 { didSet { if tone != oldValue { sight?.tone = tone; sight?.stamp += 1; billow() } } }
    var high = 2000.0 { didSet { if high != oldValue { sight?.tone = high; sight?.stamp += 1 } } }
    @ObservationIgnored private var sightJob = 0
    @ObservationIgnored private var sightKey: String?
    // La nota sotto il dito
    /// Tutte le note in tutta la stanza: si calcolano una volta, poi scorrere è immediato.
    private(set) var field: Tones?
    @ObservationIgnored private var fieldKey = ""
    @ObservationIgnored private var fieldJob = 0
    @ObservationIgnored private(set) var touched = false
    var hz = 45.0 { didSet { touched = true } }
    var pickedStamp: String { "\(fieldJob)-\(Int(hz * 4))-\(Int((curve?.mean ?? 0) * 10))" }
    var picked: NoteMap? { guard let f = field, let c = curve else { return nil }; let k = Sim.freqs.indices.min { abs(log(Sim.freqs[$0] / hz)) < abs(log(Sim.freqs[$1] / hz)) } ?? 0; return NoteMap(f, hz).level(c.mean + c.sum[k] - c.level[k]) }
    /// Prima nota mostrata: quella che disturba di più.
    private func listen() {
        guard project.car == nil else { field = nil; fieldKey = ""; return }; if !touched, let c = curve { let s = Sound(c.sum); if let q = s.peak ?? s.dip { hz = min(200, max(20, q.f)); touched = false } }
        let k = keyNoEar + "\(project.earZ)"; guard k != fieldKey else { return }; fieldKey = k; let p = project
        DispatchQueue.global(qos: .userInitiated).async { let t = Wave.tones(p); DispatchQueue.main.async { guard self.fieldKey == k else { return }; self.fieldJob += 1; self.field = t } }
    }
    /// Sposta una cassa lontano dal muro più vicino, o verso di lui.
    func nudge(_ i: Item, _ d: Double) {
        guard let q = project.position(i) else { return }; let r = project.room; var best = (9e9, Pt(x: 0, y: 0)); for k in r.poly.indices { let a = r.poly[k], b = r.poly[r.next(k)], l = max(1e-6, r.length(k)), t = max(0, min(1, ((q.x - a.x) * (b.x - a.x) + (q.y - a.y) * (b.y - a.y)) / (l * l))), o = Pt(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), m = hypot(q.x - o.x, q.y - o.y); if m < best.0 { best = (m, o) } }
        guard best.0 > 0.01 else { return }; let to = Pt(x: q.x + (q.x - best.1.x) / best.0 * d, y: q.y + (q.y - best.1.y) / best.0 * d); edit("sposta") { p in p.move(i, to: p.placed(i, to)); p.tidy() }
    }
    /// Il muro più vicino, quello da cui si conta la distanza.
    func wall(_ i: Item) -> String {
        let r = project.room; guard let q = project.position(i), let k = r.poly.indices.min(by: { Sim.segment(q.x, q.y, r.poly[$0], r.poly[r.next($0)]) < Sim.segment(q.x, q.y, r.poly[$1], r.poly[r.next($1)]) }) else { return "" }; let t = project.side(k).from; return t.prefix(1).uppercased() + t.dropFirst()
    }
    /// Dal muro al retro della cassa, come lo misuri col metro.
    func gap(_ i: Item) -> Double { max(0, middle(i) - project.body(i).d / 2) }
    func middle(_ i: Item) -> Double { guard let q = project.position(i) else { return 0 }; let r = project.room; return r.poly.indices.map { Sim.segment(q.x, q.y, r.poly[$0], r.poly[r.next($0)]) }.min() ?? 0 }
    /// La mappa delle note non dipende da dove sei seduto.
    private var keyNoEar: String { let p = project; return "\(p.room)\(p.earZ)\(p.speakers)\(p.speaker)\(p.subs)\(p.subLook)\(p.filter)\(p.rests)\(p.low)\(p.speakerZ)\(p.box)\(p.eqOn)\(p.eq)" }
    func see(_ on: Bool) {
        sightJob += 1; let job = sightJob, m = sightMode, p = project; guard on, p.car == nil else { sight = nil; sightBusy = false; return }
        let keep = m == .nota && sightKey == keyNoEar && sight?.mode == .nota ? sight?.tones : nil; if m == .nota { sightKey = keyNoEar }
        billowJob += 1; sight = Sight(mode: m, stamp: job * 1000, tone: m == .alti ? high : tone, bubble: nil, tones: keep, echoes: m == .rimbalzi ? Wave.echoes(p) : []); guard m == .colpo || m == .nota, keep == nil else { sightBusy = false; billow(); return }
        sightBusy = true; DispatchQueue.global(qos: .userInitiated).async { let u = m == .colpo ? Wave.bubble(p) : nil, t = m == .nota ? Wave.tones(p) : nil; DispatchQueue.main.async { guard self.sightJob == job else { return }; self.sightBusy = false; self.sight?.bubble = u; self.sight?.tones = t; self.sight?.stamp += 1; self.billow() } }
    }
    /// I volumi dei bassi per la nota scelta. Si aspetta che il cursore si fermi: intanto quelli di prima restano, più tenui.
    @ObservationIgnored private var billowJob = 0
    @ObservationIgnored private var billowBusy = false
    private func billow() {
        billowJob += 1; let job = billowJob; guard let s = sight, s.mode == .nota, s.tones != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.puff(job) }
    }
    private func puff(_ job: Int) {
        guard job == billowJob, !billowBusy, let s = sight, s.mode == .nota, let t = s.tones else { return }; billowBusy = true; let p = project, hz = s.tone
        DispatchQueue.global(qos: .userInitiated).async {
            let zero = NoteMap(t, hz, from: p.ear).zero, f = Wave.cloud(p, hz, zero: zero), a = f?.solid(4), b = f?.solid(-5, flip: true)
            DispatchQueue.main.async {
                self.billowBusy = false; guard job == self.billowJob else { self.puff(self.billowJob); return }
                self.sight?.boom = a; self.sight?.gone = b; self.sight?.cloudTone = hz; self.sight?.stamp += 1
            }
        }
    }
    /// Avanzamento e risultato dell'apprendimento.
    private(set) var learning: Double?
    private(set) var learned: String?
    func learn() {
        let good = takes.filter { $0.trains && $0.holds(project) }; guard learning == nil, !good.isEmpty else { return }; learning = 0; learned = nil; let p = project, t = Array(good.suffix(3)), id = current
        DispatchQueue.global(qos: .userInitiated).async {
            let r = Learn.fit(p, t) { v in DispatchQueue.main.async { if self.learning != nil { self.learning = v } } }
            DispatchQueue.main.async {
                self.learning = nil; guard self.current == id else { return }; var heard = ""
                if let e = Learn.echo(p, t) { self.edit { $0.room.extra = e.extra }; heard = " " + L("Eco: \(num(e.after, 2)) s misurata, \(num(e.before, 2)) s calcolata. Da adesso vale quella misurata.") }
                guard let r else { if !heard.isEmpty { self.learned = String(heard.dropFirst()) }; return }
                if r.after < r.before - 0.4 { self.edit { $0.room.damp = r.damp; $0.low = r.low; $0.eqOn = false; if let w = r.walls, w.count == $0.room.walls.count { $0.room.walls = w; $0.room.knock = true } }; self.learned = (r.walls.map { $0.contains(.gesso) ? L("Dalla misura i tuoi muri sembrano di cartongesso: li ho cambiati.") + " " : L("Dalla misura i tuoi muri sembrano pieni, non di cartongesso: li ho cambiati.") + " " } ?? "") + L("Fatto. Da adesso i consigli valgono per la tua stanza, non per una da manuale. Errore da \(num(r.before)) a \(num(r.after)) dB.") + heard }
                else { self.learned = L("Non riesco ad avvicinarmi alla misura. Controlla le misure della stanza, le casse scelte e il punto in cui hai messo il microfono.") + heard }
            }
        }
    }
    func unlearn() { edit { $0.room.damp = 1; $0.low = 1; $0.room.extra = nil }; learned = nil }
    var reference: Project?
    private(set) var referenceCurve: Curve?
    private(set) var heat: Project.Heat?
    @ObservationIgnored private var lastEdit = (key: AnyHashable(0), at: Date.distantPast)
    @ObservationIgnored private let queue = DispatchQueue(label: "sala.motore", qos: .userInitiated)
    @ObservationIgnored private var ticket = 0
    @ObservationIgnored private var solvedKey: Key?
    @ObservationIgnored private var saveTask: DispatchWorkItem?
    @ObservationIgnored private let stop = UnsafeMutablePointer<Int32>.allocate(capacity: 1)
    private struct Saved: Codable { var name: String? = nil; var project: Project; var measured: [Double]? = nil; var reference: Project? = nil; var takes: [Take]? = nil; var diary: [Leaf]? = nil; var pieces: [String: Cotta.Piece]? = nil; var speakers: [SpeakerModel]? = nil; var amps: [AmpModel]? = nil; var gara: Invito? = nil }
    private struct Key: Equatable { var poly: [Pt]; var drops: [Drop]?; var ceiling: Ceiling; var mats: [Mat]; var made: [String: String]?; var solid: [Furniture]; var pads: [AcousticPanel]; var ear: Pt; var z: [Double]; var holes: [Opening]; var damp: Double; var speed: Double }
    struct Entry: Identifiable, Equatable { var id: String; var name: String; var car = false }
    private static let folder = URL.documentsDirectory.appending(path: "progetti")
    private static func file(_ id: String) -> URL { folder.appending(path: id + ".json") }
    private(set) var entries: [Entry] = []
    private(set) var current = ""
    var name: String { entries.first { $0.id == current }?.name ?? L("Progetto") }
    private let demo = CommandLine.arguments.contains("-demo")

    init() {
        stop.pointee = 0; Cotta.recall(); let fm = FileManager.default; try? fm.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        // Il progetto unico delle versioni vecchie diventa il primo dell'elenco.
        let old = URL.documentsDirectory.appending(path: "progetto.json"); if !demo, fm.fileExists(atPath: old.path(percentEncoded: false)) { try? fm.moveItem(at: old, to: Self.file("primo")) }
        if demo { entries = [Entry(id: "demo", name: L("La mia stanza"))]; current = "demo" } else {
            let files = (try? fm.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
            entries = files.filter { $0.pathExtension == "json" }.compactMap { u in (try? Data(contentsOf: u)).flatMap(Self.read).flatMap { q -> Saved? in if q.project.visit == true { try? fm.removeItem(at: u); return nil }; return q }.map { Entry(id: u.deletingPathExtension().lastPathComponent, name: $0.name ?? L("La mia stanza"), car: $0.project.car != nil) } }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            let last = UserDefaults.standard.string(forKey: "progetto") ?? ""; current = entries.contains { $0.id == last } ? last : entries.first?.id ?? ""
            if current.isEmpty { current = UUID().uuidString; entries = [Entry(id: current, name: L("La mia stanza"))]; project = .fresh } else { load() }
        }
        project.tidy(); solve()
    }
    private func load() {
        let s = (try? Data(contentsOf: Self.file(current))).flatMap(Self.read); project = s?.project ?? .start; takes = s?.takes ?? s?.measured.map { [Take(ear: project.ear, z: project.earZ, data: $0)] } ?? []; for i in takes.indices {
            if takes[i].acquisitionID == nil { takes[i].acquisitionID = UUID() }
            if takes[i].role == nil { takes[i].role = .taratura }
        }
        diary = s?.diary ?? []; learned = nil; learning = nil; reference = s?.reference
        if !Room.valid(project.room.poly) { project.room = Room() }
    }
    private func show(_ id: String) {
        flush(); arranging = false; see(false); film.stop(); seat = false; seeCabin(false); panel = nil; tab = .better; sala = true; scopri = false; board = false; current = id; UserDefaults.standard.set(id, forKey: "progetto"); undoStack = []; undoShop = []; shopWas = nil; wanted = nil; designs = []; designJob += 1; designing = false; lastEdit = (0, .distantPast); selected = nil; heat = nil; fixes = nil; halt(); before = nil; note = nil; part = nil; step = nil; open = false; referenceCurve = nil; solution = nil; curve = nil; ghost = nil; solvedKey = nil; field = nil; fieldKey = ""; touched = false
        rack = nil; slot = nil; behind = false; wire = nil; evening = false; copies = []
        load(); project.tidy(); solve()
    }
    /// Solo per le foto di prova (-shot): due misure finte e una mossa in mezzo.
    func rehearse() {
        guard CommandLine.arguments.contains("-shot"), let c = curve else { return }; let m = Audio.mf.map { f in c.sum[Sim.freqs.firstIndex { $0 >= f } ?? c.sum.count - 1] }, now = Score(project, c).total
        var p = project; if !p.speakers.isEmpty { p.speakers[0].y += 0.3 }; let bad = zip(Audio.mf, m).map { $1 + 7 * exp(-pow(log($0 / 45) * 6, 2)) }
        diary = [Leaf(date: .now - 6 * 86400, p, score: max(1, now - 12), flat: 0, data: bad), Leaf(date: .now - 6 * 86400 + 900, project, score: now, flat: c.flat, say: L("Mossa fatta")), Leaf(date: .now, project, score: now, flat: 0, data: m)]; takes = [Take(ear: project.ear, z: project.earZ, data: m, spots: project.speakers + project.subs.map { Pt(x: $0.x, y: $0.y) })]
    }
    /// Le stanze salvate, come stanno sul telefono: servono alla cartella condivisa.
    func files() -> [String: Data] { demo ? [:] : Dictionary(uniqueKeysWithValues: entries.compactMap { e in visiting && e.id == current ? nil : (try? Data(contentsOf: Self.file(e.id))).map { (e.id, $0) } }) }
    /// Una stanza arrivata da un altro dispositivo. Se intanto qui è cambiata, aspetta il giro dopo.
    func take(_ id: String, _ d: Data, was: Data?, copy: Bool) -> Bool {
        guard !demo, let s = Self.read(d), Room.valid(s.project.room.poly) else { return false }; let n = s.name ?? L("La mia stanza"), car = s.project.car != nil
        if copy { let k = UUID().uuidString, t = free(n + L(" (altro dispositivo)")); var c = s; c.name = t; guard let w = try? JSONEncoder().encode(c), (try? w.write(to: Self.file(k), options: .atomic)) != nil else { return false }; entries.append(Entry(id: k, name: t, car: car)); return true }
        flush(); guard (try? Data(contentsOf: Self.file(id))) == was, (try? d.write(to: Self.file(id), options: .atomic)) != nil else { return false }
        if let k = entries.firstIndex(where: { $0.id == id }) { entries[k] = Entry(id: id, name: n, car: car) } else { entries.append(Entry(id: id, name: n, car: car)) }
        if id == current { show(id) }; return true
    }
    func openProject(_ id: String) { if id != current { show(id) } }
    private func add(_ s: Saved) { let id = UUID().uuidString; guard let d = try? JSONEncoder().encode(s) else { return }; try? d.write(to: Self.file(id), options: .atomic); entries.append(Entry(id: id, name: s.name ?? L("Progetto"), car: s.project.car != nil)); show(id) }
    private func free(_ n: String) -> String { var k = 2, r = n; while entries.contains(where: { $0.name == r }) { r = "\(n) \(k)"; k += 1 }; return r }
    func newProject() { let was = current; add(Saved(name: free(L("Nuova stanza")), project: .fresh)); came = was }
    /// La stanza in cui eri prima di farne una nuova.
    @ObservationIgnored private var came: String?
    /// Dalle domande si può uscire sempre, tranne la primissima volta: lì non c'è un'altra stanza in cui tornare.
    var canLeave: Bool { project.ask != nil && project.car == nil && (project.redo == true || entries.count > 1) }
    /// Chiude le domande. Una stanza nuova lasciata a metà si butta e si torna a quella di prima.
    func leave() {
        guard canLeave else { return }
        if project.redo == true { edit("domande") { $0.ask = nil; $0.redo = nil }; panel = nil; selected = nil; arranging = false; consult(); return }
        let back = came; came = nil; deleteCurrent(to: back)
    }
    /// Una stanza già arredata, con un problema vero da sistemare: si prova l'app prima di misurare la propria.
    func example() { add(Saved(name: free(L("Stanza di esempio")), project: .start)) }
    /// Entra in una stanza pronta. È solo una visita: uscendo si butta.
    func visit(_ r: Ready) { enter(r.name, r.project); Notebook.shared.edit { $0.feats.insert("stanza." + r.rawValue) } }
    func visit(_ d: Decade) { enter(d.name, d.project); Notebook.shared.edit { $0.feats.insert("museo." + d.rawValue) } }
    private func enter(_ n: String, _ p: Project) { if visiting { home() }; task = nil; vinyl = nil; flush(); let was = current; add(Saved(name: n, project: p)); came = was; tab = .room }
    func play(_ c: Caso) {
        enter(c.name, c.project); mystery = c; guess = nil; marks = nil
        Task { let m = await Task.detached(priority: .userInitiated) { Deep.run { c.marks } }.value; if mystery == c { withAnimation(.sala) { marks = m } } }
    }
    func start(_ g: Gara, again: Bool = false) { enter(g.chi.title, g.project); gara = g; esito = nil; rivale = nil; struck = false; weighing = false; seeking = false; if !again { Gara.save(g) } }
    /// Compra, rende o ripara: cambia i conti e la stanza insieme. Torna il motivo se non si può.
    func spend(_ f: (inout Gara) -> Gara.No?) -> Gara.No? {
        guard var g = gara else { return nil }; g.project = project; if let no = f(&g) { return no }; gara = g; esito = nil; edit { $0 = g.project }; gara?.project = project; undoStack = []; undoShop = []; Gara.save(gara); return nil
    }
    /// La prima volta arriva l'imprevisto, poi si ascolta. Il voto subito, la spesa migliore appena è trovata.
    func weigh() {
        guard var g = gara, g.missing == nil, !weighing else { return }
        if g.event == nil { g.strike(); gara = g; edit { $0 = g.project }; undoStack = []; undoShop = []; withAnimation(.sala) { struck = true }; Gara.save(gara); return }
        weighing = true; let look = rivale == nil && !seeking
        Task {
            let r = await Task.detached(priority: .userInitiated) { g.outcome() }.value; weighing = false; guard gara?.project == g.project, gara?.buys == g.buys else { return }
            if r.mark > (gara?.top ?? 0), r.happy == r.of { gara?.top = r.mark }; Gara.save(gara); withAnimation(.sala) { esito = r }
            if r.happy == r.of { Notebook.shared.edit { $0.feats.insert("sfida." + g.chi.rawValue); if let w = g.week { $0.feats.insert("settimana.\(w)") } } }
            guard look else { return }; seeking = true; let b = await Task.detached(priority: .utility) { Deep.run { g.best() } }.value; seeking = false
            guard let now = gara, now.seed == g.seed, now.chi == g.chi, now.budget == g.budget else { return }; withAnimation(.sala) { rivale = b.map { ($0.gara, Int($0.mark.rounded())) } }
        }
    }
    /// La sfida da mandare a un amico: stanza vuota, stessi soldi, il tuo voto da battere.
    func dare() -> URL? {
        guard let g = gara else { return nil }; var i = g.invito; i.mark = esito?.mark ?? g.top; let u = URL.temporaryDirectory.appending(path: "Sfida-Sala.sala")
        guard let d = try? JSONEncoder().encode(Saved(name: g.chi.title, project: Gara.empty(g.seed, g.chi), gara: i)) else { return nil }; do { try d.write(to: u, options: .atomic); return u } catch { return nil }
    }
    func attempt(_ n: Int?) { guard let c = mystery else { return }; guess = n; edit { $0 = n.map { c.after($0) } ?? c.project }; if n == 0 { Notebook.shared.edit { $0.feats.insert("difetto." + c.rawValue) } } }
    var visiting: Bool { project.visit == true }
    func home() { guard visiting else { return }; task = nil; vinyl = nil; game = nil; mystery = nil; guess = nil; marks = nil; if gara != nil { Gara.save(gara) }; gara = nil; esito = nil; rivale = nil; struck = false; market = false; arranging = false; let k = copies, r = Impianto(project), was = came; came = nil; deleteCurrent(to: was); tab = nuova ? .better : .room; sala = true; if !k.isEmpty { edit { $0.copy(k, from: r) } } }
    /// Cambia l'aspetto senza rifare i conti.
    func style(_ f: (inout Project) -> Void) { var p = project; f(&p); guard p != project else { return }; project = p; save() }
    func open(_ s: Famous) { add(Saved(name: free(s.name), project: s.project)) }
    func newCar() { var p = Project(); p.car = Car(); p.box = Build.sized(p.box, litres: 30); p.box.back = .vaschetta; p.box.watt = 300; panel = nil; add(Saved(name: free(L("La mia auto")), project: p)) }
    func duplicate() { flush(); add(Saved(name: free(name + L(" copia")), project: project, reference: reference, takes: takes, diary: diary)) }
    func rename(_ n: String) { let t = n.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, let k = entries.firstIndex(where: { $0.id == current }) else { return }; entries[k].name = t; save() }
    /// Riparte da zero: via progetti, preferiti e scelte. I modelli 3D già scaricati restano, non sono dati tuoi.
    func wipe() {
        saveTask?.cancel(); saveTask = nil; for e in entries { try? FileManager.default.removeItem(at: Self.file(e.id)) }; saved = []; for k in ["preferiti", "progetto", "esperto", "benvenuto", "piedi", "taratura", "microfono", "cartella", "cartellaNome", "cartellaData", "cartellaBasi"] { UserDefaults.standard.removeObject(forKey: k) }; expert = false; Notebook.shared.wipe()
        let id = UUID().uuidString; entries = [Entry(id: id, name: L("La mia stanza"))]; show(id); project = .fresh; save(); fresh += 1
    }
    func deleteCurrent(to back: String? = nil) { guard entries.count > 1 else { return }; saveTask?.cancel(); saveTask = nil; let id = current; entries.removeAll { $0.id == id }; current = ""; show(entries.first { $0.id == back }?.id ?? entries[0].id); try? FileManager.default.removeItem(at: Self.file(id)) }
    /// File da mandare a un amico.
    func export() -> URL? {
        let safe = name.map { $0.isLetter || $0.isNumber || $0 == " " ? $0 : "-" }, u = URL.temporaryDirectory.appending(path: String(safe) + ".sala")
        guard let d = try? JSONEncoder().encode(Saved(name: name, project: project, reference: reference, takes: takes, diary: diary, pieces: Cotta.pieces(project))) else { return nil }; do { try d.write(to: u, options: .atomic); return u } catch { return nil }
    }
    var problem: String?
    private(set) var opening = false
    /// Un file grande si legge senza fermare lo schermo.
    func receive(_ u: URL) {
        guard !opening else { return }; opening = true
        DispatchQueue.global(qos: .userInitiated).async {
            let ok = u.startAccessingSecurityScopedResource(); let d = try? Data(contentsOf: u); if ok { u.stopAccessingSecurityScopedResource() }
            let raw = d.flatMap { $0.count < 60_000_000 ? $0 : nil }
            let json = raw.flatMap { try? JSONSerialization.jsonObject(with:$0) as? [String:Any] }
            let external = json?["project"] == nil && (json?["polygon"] != nil || u.pathExtension.lowercased() == "json")
            let report = external ? raw.map { RoomImportValidator.validate($0) } : nil
            let s: Saved? = raw.flatMap { data in
                guard let report else { return Self.read(data) }
                guard let room = report.room, let model = RoomBridge.convert(room,raw:data) else { return nil }
                return Saved(name:u.deletingPathExtension().lastPathComponent,project:model)
            }
            DispatchQueue.main.async {
                self.opening = false
                guard let s, Room.valid(s.project.room.poly) else {
                    // Prima si chiude il pannello: un avviso sopra un pannello aperto non compare.
                    let wait = self.panel == nil ? 0.0 : 0.6; self.panel = nil; DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self.problem = report.map { r in
                        let errors = r.errors.isEmpty ? ["Verifica coppia L/R, altezza 1–10 m e geometria compatibile con Sala."] : r.errors
                        return (["Importazione bloccata"] + errors + r.warnings.map { "🟡 " + $0 }).joined(separator:"\n")
                    } ?? L("Questo file non è un progetto di Sala.") }; return
                }
                if let i = s.gara { self.panel = nil; self.start(Gara(i)); return }
                var q = s; Cotta.welcome(s.project, s.speakers ?? [], s.amps ?? [], s.pieces ?? [:]); q.pieces = nil; q.speakers = nil; q.amps = nil; q.project.invite(); q.name = self.free(s.name ?? L("Progetto ricevuto")); self.panel = nil; self.add(q)
                if let report {
                    var warnings = report.warnings
                    if report.room?.speakers.contains(where: { $0.role == .surround }) == true {
                        warnings.append("Surround conservati nel JSON, simulazione stereo.")
                    }
                    warnings.append("Verifica quote, centri, aperture e arredi importati. I tipi di arredo ignoti sono blocchi rigidi.")
                    let message = warnings.map { "🟡 " + $0 }.joined(separator:"\n")
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.6) { self.problem = message }
                }
            }
        }
    }
    /// I progetti salvati da versioni vecchie non hanno i campi nuovi: si riempiono con quelli di partenza.
    private static func read(_ d: Data) -> Saved? {
        // `car` manca nei progetti di casa: resta vuoto.
        func merge(_ base: Any, _ over: Any) -> Any { guard var b = base as? [String: Any], let o = over as? [String: Any] else { return over }; for (k, v) in o { b[k] = b[k].map { merge($0, v) } ?? v }; return b }
        guard let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Saved(project: Project()))), let old = try? JSONSerialization.jsonObject(with: d) else { return nil }
        guard var all = merge(base, old) as? [String: Any] else { return nil }
        if let r = (old as? [String: Any])?["reference"] as? [String: Any], let p = (base as? [String: Any])?["project"] { all["reference"] = merge(p, r) }
        guard let j = try? JSONSerialization.data(withJSONObject: all) else { return nil }; guard var r = try? JSONDecoder().decode(Saved.self, from: j) else { return nil }
        // Le casse del catalogo prendono sempre i dati aggiornati.
        r.project.adopt(); if let m = Catalog.built.first(where: { $0.id == r.project.speaker.id }) { r.project.speaker = m }; if let k = r.project.subModel, let m = Catalog.built.first(where: { $0.id == k.id }) { r.project.subModel = m }; return r
    }
    /// Cosa si sta guardando: un pannello solo alla volta, stesso posto per tutto.
    var panel: Panel?
    /// Da dove si è aperta la pagina: serve al tasto indietro.
    var back: Panel?
    var shop = Shop.sub
    var board = false
    /// In Costruisci: il fianco sparisce e si vede l'aria muoversi.
    var air = false
    /// Nella camera anecoica: di quanto è girata la cassa e alzato il microfono.
    var lab: Lab?
    /// Si sta caricando la curva del tweeter, non del woofer.
    var tracing = false
    var part: String?
    var open = false
    /// Passo del montaggio mostrato in 3D.
    var step: Int?
    var shopBox: Box { shop == .sub ? project.box : project.mainBox }
    var shopWoofer: Woofer { shop == .sub ? project.woofer : project.mainWoofer }
    /// In che parte dell'app sei.
    private(set) var tab = Tab.better
    /// Quanto è alto il contenuto del pannello aperto. Zero: non si sa, vale mezzo schermo.
    var panelNeed = 0.0
    /// Cambia quando l'app è stata azzerata: riparte il benvenuto.
    private(set) var fresh = 0
    var feet = Units.feet { didSet { Units.feet = feet; UserDefaults.standard.set(feet, forKey: "piedi") } }
    func go(_ t: Tab) {
        panel = nil; selected = nil; clearHeat(); arranging = false; board = false; step = nil; open = false; if t != .better { film.stop(); see(false); trail = nil }; if t == .build { sit(false) }; tab = t; sala = false; scopri = false; consult()
        if t == .build { let k = shop == .sub ? project.phaseSub : project.phaseMain, n = 3; if k == n { step = shop == .sub ? project.stepSub : project.stepMain }; board = false; prime() }
    }
    /// La prima volta la proposta si calcola davvero, per il tipo e la grandezza accesi. Una cassa già tua non si tocca.
    private func prime() {
        if shop == .casse, project.mainBox.tweeterRim == nil, project.madeMain == nil { let n = project.tweeter; DispatchQueue.global(qos: .utility).async { guard let t = Drivers.all.first(where: { $0.name == n && $0.out != nil }) else { return }; DispatchQueue.main.async { guard self.project.tweeter == n, self.project.mainBox.tweeterRim == nil else { return }; self.project.fit(tweeter: t); self.save() } } }
        guard !designing, project.untouched(kind) else { return }; design(kind, size(kind), quiet: true)
    }
    /// Tipo e grandezza accesi: quelli chiesti mentre cerca, poi quelli del progetto. Nessuna grandezza se la cassa l'hai cambiata tu.
    private(set) var wanted: (style: Style, size: Int)?
    var kind: Style { wanted?.style ?? (shop == .sub ? .sub : project.style ?? .scaffale) }
    var lit: Int? { wanted?.size ?? (project.custom(kind) ? nil : size(kind)) }
    /// Passa a un altro tipo. Se lì c'è già una cassa tua si torna a quella, senza rifarla.
    func turn(_ s: Style) {
        guard s != kind else { return }; let mine = s == .sub ? !project.untouched(.sub) : project.style == s && !project.untouched(s)
        if mine { designJob += 1; designing = false; wanted = nil; shopWas = nil; shop = s == .sub ? .sub : .casse; step = nil } else { design(s, size(s)) }
    }
    /// Le proposte per la tua stanza e quella che stai cercando adesso.
    private(set) var designs: [Design] = []
    private(set) var designing = false
    @ObservationIgnored private var designJob = 0
    func size(_ s: Style) -> Int { min(2, max(0, (s == .sub ? project.sizeSub : project.sizeMain) ?? 1)) }
    /// Tipo e grandezza bastano: woofer, tweeter, cassa e taglio li sceglie l'app provando tutto il catalogo.
    /// `quiet`: è l'app che parte da sola, quindi non entra in Annulla e non copre quello che hai fatto nel frattempo.
    func design(_ s: Style, _ k: Int, apply: Bool = true, quiet: Bool = false) {
        if apply { if !quiet { shopWas = shopWas ?? shop }; wanted = (s, k) }; shop = s == .sub ? .sub : .casse
        designJob += 1; let mine = designJob, p = project, sol = solution; designing = true; step = nil
        DispatchQueue.global(qos: .utility).async { let r = Designer.make(Drivers.all, s, size: k, p, sol, take: 40); DispatchQueue.main.async {
            guard self.designJob == mine else { return }; self.designing = false; self.wanted = nil; withAnimation { self.designs = r }; guard apply else { return }
            func put(_ q: inout Project) { if s == .sub { q.sizeSub = k } else { q.style = s; q.sizeMain = k }; if let f = r.first { q.use(f) } }
            if quiet { guard self.project.untouched(s) else { return }; put(&self.project); self.save() } else { self.edit("progetto \(mine)", put) }
        } }
    }
    func take(_ d: Design) { edit { $0.use(d) } }
    /// Solo per le foto di prova.
    func showSeat() { let a = project.ear; trail = Trail(from: a, to: Pt(x: a.x, y: a.y - 0.45), half: 0.3, you: project.earZ) }
    func openShop(_ s: Shop) { shop = s; go(.build) }
    /// Semplice: parole e centimetri. Esperto: anche numeri, curve ed esportazioni.
    var expert = UserDefaults.standard.bool(forKey: "esperto") || CommandLine.arguments.contains("-esperto") { didSet { UserDefaults.standard.set(expert, forKey: "esperto") } }
    var trust: Trust { Trust(project, measured: measured != nil) }
    /// Avanti o indietro nelle domande iniziali. L'ultima ti fa mettere le cose al loro posto.
    func ask(_ k: Int?) {
        if let old = project.ask, old < 5, (k ?? 9) > old { mark(["stanza", "casse", "sub", "ampli", "posto"][min(4, old)]) }
        edit("domande") { if k == nil { $0.redo = nil } else if $0.ask == nil { $0.redo = true }; $0.ask = k }; panel = nil; selected = nil; arranging = k == 4; if k == nil { go(.better); sala = true }
    }
    /// Il primo risultato con le sole misure della stanza. Casse e posizioni restano d'esempio, e la schermata lo dice.
    func quick() { mark("stanza"); edit("domande") { $0.redo = nil; $0.ask = nil }; panel = nil; selected = nil; arranging = false; go(.better); sala = true }
    /// Quello che hai costruito è già in uso?
    var placed: Bool { let p = project; if let c = p.car { return shop == .sub ? c.sub && p.subModel == nil : c.frontW == p.mainWoofer }; return shop == .sub ? p.subModel == nil && !p.subs.isEmpty : { var a = p.speaker; a.look = p.mainLook.look; return a == p.mainLook }() }
    func place() { let sub = shop == .sub; edit { p in if p.car != nil { if sub { p.car?.sub = true; p.subModel = nil } else { p.car?.frontW = p.mainWoofer; p.car?.front = p.mainWoofer.name }; return }; if sub { p.subModel = nil; p.subFinish = .legno; if p.subs.isEmpty { p.subs.append(Sub(x: p.room.bounds.x1, y: p.room.bounds.y0)) } } else { p.speaker = p.mainLook; p.speakerFinish = .legno; p.speakerZ = p.mainLook.form == "f" ? 0 : max(0.5, p.speakerZ) }; p.tidy() } }
    /// Segna un passo della guida come fatto, senza entrare in Annulla.
    func mark(_ id: String) { guard !project.done.contains(id) else { return }; project.done.append(id); save() }
    private(set) var fixes: [Project.Fix]?
    /// Di quanti centimetri si può sbagliare ogni posizione della mossa proposta.
    private(set) var slack: [String: Int] = [:]
    @ObservationIgnored private var slackJob = 0
    private func gauge() {
        slackJob += 1; let mine = slackJob; slack = [:]; guard let q = best, !q.buy, q.id != "dsp" else { return }; let p = q.project
        DispatchQueue.global(qos: .utility).async { let r = p.slack(); DispatchQueue.main.async { if self.slackJob == mine { withAnimation { self.slack = r } } } }
    }
    private(set) var fixing = false
    /// Richiude la proposta e torna al problema.
    func dropFixes() { fixes = nil; note = nil }
    /// Lo spostamento da mostrare sul pavimento.
    private(set) var trail: Trail?
    @ObservationIgnored private var consultJob: DispatchWorkItem?
    /// Quando la stanza sta ferma cerca da solo la mossa migliore. Solo se la stai guardando.
    func consult() {
        consultJob?.cancel(); if project.plan.isEmpty, trail != nil { trail = nil }
        guard tab == .better, project.car == nil, project.ask == nil, project.plan.isEmpty, fixes == nil else { return }
        // Già cercata per questa stessa disposizione (per esempio dopo un annulla): si rivede subito.
        if key == solvedKey, let f = found.first(where: { $0.0 == bare(project) }) { withAnimation { fixes = f.1 }; trail = best.flatMap { Store.trail(project, $0.project) }; gauge(); return }
        let w = DispatchWorkItem { [weak self] in guard let self, self.tab == .better, self.project.plan.isEmpty, self.fixes == nil, !self.fixing, !self.busy, self.key == self.solvedKey else { return }; self.compare() }; consultJob = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: w)
    }
    /// Le mosse già cercate, per disposizione: spunte, passi e fase di Costruisci non contano.
    @ObservationIgnored private var found: [(Project, [Project.Fix])] = []
    private func bare(_ p: Project) -> Project { var q = p; q.done = []; q.plan = []; q.phaseSub = 0; q.phaseMain = 0; q.stepSub = 0; q.stepMain = 0; q.sizeSub = nil; q.sizeMain = nil; return q }
    @ObservationIgnored private var hunt: Hunt?
    /// Quante posizioni ha provato finora la ricerca in corso.
    var tried: Int { hunt?.tried ?? 0 }
    /// Il voto prima dell'ultima mossa accettata.
    private(set) var before: Int?
    /// Il rimedio che rende di più per la fatica che chiede, se la differenza si sente.
    var best: Project.Fix? { guard let f = fixes, let c = curve else { return nil }; if let k = chosen, let q = f.first(where: { $0.id == k }) { return q }; return project.choose(f, now: Score(project, c)) }
    /// "Non posso": la mossa va via e si cerca la successiva. Per il sub si prova prima un altro punto.
    func cannot(_ f: Project.Fix) {
        edit("nonposso") { p in
            if f.id == "posto", !p.subs.isEmpty, let s = f.project.subs.first, (p.cantSpots ?? []).count < 3 { p.cantSpots = (p.cantSpots ?? []) + [Pt(x: s.x, y: s.y)] } else { p.cant = (p.cant ?? []) + [f.id] }
        }
    }
    var refused: Bool { !(project.cant ?? []).isEmpty || !(project.cantSpots ?? []).isEmpty }
    func reconsider() { edit { $0.cant = nil; $0.cantSpots = nil } }
    /// Cosa si sposta fra un progetto e l'altro.
    static func trail(_ a: Project, _ b: Project) -> Trail? {
        // Tutto quello che si sposta, insieme: prima si vedeva solo il sub anche quando andavano mosse le casse.
        var all: [(from: Pt?, to: Pt, half: Double)] = []; let half = b.subLook.w / 2000
        for (k, s) in b.subs.enumerated() { let to = Pt(x: s.x, y: s.y); if k >= a.subs.count { all.append((nil, to, half + 0.12)) } else if hypot(a.subs[k].x - s.x, a.subs[k].y - s.y) > 0.05 { all.append((Pt(x: a.subs[k].x, y: a.subs[k].y), to, half)) } }
        for (o, n) in zip(a.speakers, b.speakers) where hypot(o.x - n.x, o.y - n.y) > 0.05 { all.append((o, n, b.speaker.w / 2000)) }
        if let f = all.first { return Trail(from: f.from, to: f.to, half: f.half, more: all.dropFirst().compactMap { q in q.from.map { [$0, q.to] } }) }
        // Prima mancava proprio questo: se a spostarti sei tu, si deve vedere dove.
        if hypot(a.ear.x - b.ear.x, a.ear.y - b.ear.y) > 0.05 { return Trail(from: a.ear, to: b.ear, half: 0.25, you: b.earZ, couch: b.room.furniture.first { f in
                guard [.divano, .poltrona].contains(f.kind), let o = a.room.furniture.first(where: { $0.id == f.id }) else { return false }; return hypot(o.x - f.x, o.y - f.y) > 0.05
            }.map { f in f.turns % 2 == 0 ? [f.x, f.y, f.w, f.d] : [f.x, f.y, f.d, f.w] }) }
        return nil
    }
    func compare() {
        guard let s = solution, !fixing else { return }; mark("consigli"); fixing = true; fixes = nil; let p = project
        func put(_ f: [Project.Fix]) { withAnimation { self.fixes = f }; self.trail = self.best.flatMap { Store.trail(p, $0.project) } }
        // La mossa migliore si mostra appena c'è: le altre, che servono alla pagina del voto, arrivano dopo.
        let h = Hunt(); hunt = h; h.early = { f in DispatchQueue.main.async { if self.hunt === h, self.bare(self.project) == self.bare(p), self.fixes == nil { put([f]) } } }
        // Meno importante della grafica: la ricerca usa tutti i processori per qualche secondo, e a pari importanza la stanza andava a scatti proprio all'apertura.
        DispatchQueue.global(qos: .utility).async { let f = p.fixes(s, h); DispatchQueue.main.async {
            guard self.hunt === h else { return }; self.hunt = nil; self.fixing = false
            if self.bare(self.project) == self.bare(p) { self.found.removeAll { $0.0 == self.bare(p) }; self.found.append((self.bare(p), f)); if self.found.count > 8 { self.found.removeFirst() }; put(f); self.gauge() } else { self.consult() }
        } }
    }
    /// La stanza è cambiata: la ricerca vecchia non serve più e non deve far aspettare quella nuova.
    private func halt() { hunt?.stop = true; hunt = nil; fixing = false }
    private var key: Key { let p = project; return Key(poly: p.room.poly, drops: p.room.drops, ceiling: p.room.ceiling, mats: p.room.walls + [p.room.floor, p.room.top], made: p.room.made, solid: p.room.furniture.filter { !$0.things.isEmpty || $0.kind == .tappeto }.map { f in var f = f; f.color = nil; f.gear = nil; f.cabinet = nil; return f }, pads: p.room.panels, ear: p.ear, z: [p.earZ, p.speaker.h, p.subLook.h] + p.heights, holes: p.room.openings.map { o in var q = o; q.cloth = nil; return q }, damp: p.room.damp, speed: p.room.soundSpeed) }

    /// Unico punto da cui cambia il progetto: annulla, salvataggio e calcolo partono da qui.
    func edit(_ k: AnyHashable = UUID(), _ f: (inout Project) -> Void) {
        var p = project; f(&p); guard p != project else { return }
        if p.speaker != project.speaker || p.subModel != project.subModel || p.subs.count != project.subs.count { ghost = curve } else if p.room != project.room || p.speakers != project.speakers || p.subs != project.subs || p.ear != project.ear { ghost = nil }
        if k != lastEdit.key || Date.now.timeIntervalSince(lastEdit.at) > 1.2 { remember() }
        lastEdit = (k, .now); project = p; changed()
    }
    private(set) var placing = false
    /// Cosa ha trovato l'ultima ricerca del posto per le casse.
    private(set) var spot: String?
    func bestPlace() {
        guard let s = solution, !placing else { return }; placing = true; spot = nil; let p = project, old = curve?.flat ?? 0
        DispatchQueue.global(qos: .userInitiated).async { let f = p.bestSpeakers(s); DispatchQueue.main.async {
            self.placing = false; guard self.project == p, let f else { return }
            if f.project.speakers == p.speakers { self.spot = p.support(.speaker(0)) != nil ? L("Su questo mobile sono già nel posto migliore.") : L("Sono già nel posto migliore di questa stanza."); return }
            withAnimation { self.selected = nil; self.use(f); self.spot = nil }; self.note = L("Scarto da \(num(old)) a \(num(f.flat)) dB.")
        } }
    }
    /// Cosa è cambiato e perché, in due frasi.
    var swapped: String? {
        guard let a = ghost, let b = curve, !busy else { return nil }; let cut = Int(project.filter.fc.rounded()); if !expert { return (abs(b.flat - a.flat) < 0.5 ? L("Cambia poco: ") : b.flat < a.flat ? L("Meglio di prima: ") : L("Peggio di prima: ")) + (project.subs.isEmpty ? L("nei bassi decide soprattutto la stanza.") : L("sotto i \(cut) Hz suona il sub, sopra decide la stanza.")) }
        let d = b.flat - a.flat, first = abs(d) < 0.3 ? L("Con questi modelli lo scarto resta \(num(b.flat)) dB.") : L("Con questi modelli lo scarto passa da \(num(a.flat)) a \(num(b.flat)) dB.")
        return first + (project.subs.isEmpty ? L(" In questa zona cambia quanto scendono; il resto lo decide la stanza.") : L(" Sotto i \(cut) Hz suona il sub, sopra decide soprattutto la stanza.")) + L(" Il timbro di voci e alti qui non si vede.")
    }
    func undo() { guard var p = undoStack.popLast() else { return }; let was = undoShop.popLast(); designJob += 1; designing = false; wanted = nil; shopWas = nil; if tab == .build, let was, was != shop { shop = was; designs = []; step = nil }; p.done = project.done; lastEdit = (0, .distantPast); project = p; if let s = selected, p.position(s) == nil { selected = nil }; changed() }
    /// Durante il trascinamento: aggiorna la curva senza riempire "annulla".
    func dragging(_ i: Item, to p: Pt) -> Pt { let q = project.drop(i, at: p); project.move(i, to: q); if i != .ear, let s = solution { curve = project.curve(s) }; return q }
    func beginDrag(_ i: Item) { remember(); lastEdit = (0, .distantPast); selected = i; if heat != nil { heat = nil } }
    func endDrag() { if undoStack.last == project { undoStack.removeLast(); undoShop.removeLast() }; changed() }
    private func changed() { if gara != nil, gara?.project != project { gara?.project = project; esito = nil }; touched = false; gained = nil; chosen = nil;  if let i = selected, project.position(i) == nil { selected = nil }; note = nil; fixes = nil; halt(); spot = nil; if seat, project.car != nil { seat = false }; if cabinKey != nil { seeCabin(project.car != nil) }; if film.show != nil { film.stop() }; if heat != nil { heat = nil }; if sight != nil { see(true) }; save(); if key != solvedKey { solve() } else { refresh(); listen(); consult() } }
    /// Toglie proprio quel sub: gli altri restano dove sono, anche se stanno su un mobile.
    func remove(sub n: Int) { selected = nil; panel = nil; edit { p in guard p.subs.indices.contains(n) else { return }; p.subs.remove(at: n); let old = p.rests; p.rests = old.filter { !$0.key.hasPrefix("sub") }; for (k, r) in old { if k.hasPrefix("sub"), let i = Int(k.dropFirst(3)), i != n { p.rests["sub\(i > n ? i - 1 : i)"] = r } }; p.tidy() } }
    private func settle() { if let d = owed, curve != nil { owed = nil; write(d); save() } }
    private func refresh() { guard let s = solution else { return }; curve = project.curve(s) }
    private func solve() {
        // In auto la stanza non c'entra: niente calcolo inutile.
        if project.car != nil { ticket += 1; stop.pointee = 1; busy = false; solvedKey = key; return }
        ticket += 1; stop.pointee = 1; busy = true; let t = ticket, p = project, k = key, ref = reference, stop = stop
        queue.async { [weak self] in
            guard let self, DispatchQueue.main.sync(execute: { () -> Bool in guard t == self.ticket else { return false }; stop.pointee = 0; return true }) else { return }
            let s = Sim.solve(p, stop: UnsafePointer(stop)); let rc = self.referenceCurve == nil ? ref.flatMap { r in Sim.solve(r).map { r.curve($0) } } : nil
            DispatchQueue.main.async { guard t == self.ticket else { return }; self.busy = false; if s == nil { self.curve = nil }; if let rc { self.referenceCurve = rc }; if let s { self.solution = s; self.solvedKey = k; self.refresh(); self.settle(); self.listen(); self.consult() } }
        }
    }
    func save() { saveTask?.cancel(); guard !demo, !current.isEmpty else { return }; let w = DispatchWorkItem { [weak self] in self?.write() }; saveTask = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w) }
    private func write() { saveTask = nil; let s = Saved(name: name, project: project, reference: reference, takes: takes, diary: diary), u = Self.file(current); DispatchQueue.global(qos: .utility).sync { let e = JSONEncoder(); e.outputFormatting = .sortedKeys; if let d = try? e.encode(s) { try? d.write(to: u, options: .atomic) } } }
    /// Prima di cambiare progetto o uscire dall'app: niente modifiche perse.
    func flush() { if saveTask != nil { saveTask?.cancel(); write() } }

    /// Spunta una cosa fatta davvero. Quando sono tutte fatte l'elenco si chiude da solo.
    /// La mossa che si sta facendo, in parole: finisce nella storia.
    @ObservationIgnored private var did = ""
    func dropPlan() { project.plan = []; save(); trail = nil; consult() }
    /// "Fatto": la stanza prende le posizioni nuove, la mossa va nella storia e si passa alla prossima. Un tocco solo.
    func finish(_ f: Project.Fix? = nil) {
        let a = f == nil ? before ?? 0 : score?.total ?? 0; if let f { use(f) }; let b = f.map { Score($0).total } ?? score?.total ?? 0
        project.plan = []; if f == nil { write(did) } else { owed = did; if key == solvedKey { settle() } }; save(); trail = nil; gained = b > a ? L("Fatto. Il voto è passato da \(a) a \(b).") : L("Fatto."); consult()
    }
    /// Cosa ha dato l'ultima mossa: resta scritto finché non cambi altro.
    private(set) var gained: String?
    /// La mossa appena fatta si scrive nella storia quando il conto della stanza nuova è pronto.
    @ObservationIgnored private var owed: String?
    /// Una mossa scelta a mano dalla pagina del voto: si mostra al posto della migliore.
    private(set) var chosen: String?
    /// Dalla pagina del voto: porta quella mossa nella scheda Suono, con i suoi passi e le frecce.
    func pick(_ f: Project.Fix) { chosen = f.id; go(.better); trail = Store.trail(project, f.project) }
    /// La porta o la finestra che stai modificando: toccando un muro ci va sopra.
    @ObservationIgnored var hang: UUID?
    // Azioni
    var movingSub: Int { if case .sub(let n) = selected { n } else { 0 } }
    func toggleHeat() { if heat != nil { heat = nil } else if let s = solution { heat = project.heat(s, moving: movingSub) } }
    func clearHeat() { if heat != nil { heat = nil } }
    var note: String?
    var photo = false
    /// Scansione della stanza e mossa vista sul pavimento di casa.
    var scan = false
    var floor = false
    /// Apre subito il catalogo dentro la scheda della cassa.
    var showCatalog = false
    /// La foto crea un progetto nuovo solo se arrivi in fondo.
    var photoNew = false
    /// Si sta scegliendo il file di una stanza.
    var loading = false
    /// La domanda aperta: il muro o il mobile di cui parla si segna nella stanza.
    var asked: Query?
    var furnitureOpen: UUID?
    /// Posto, livello, ritardo e fase in un tocco solo.
    func optimize() {
        guard let s = solution, let old = curve?.flat else { return }; let n = movingSub, none = project.subs.isEmpty, had = project.subs, p = project.optimized(s, moving: n), was = project; edit { $0 = p; $0.plan = p.steps(from: was) }; let new = p.curve(s).flat
        note = none ? L("Aggiunto un sub nel posto migliore: scarto da \(num(old)) a \(num(new)) dB.") : old - new < 0.1 ? L("È già nel posto migliore.") : (p.subs == had ? L("Il posto andava bene, ho sistemato livello e ritardo") : L("Spostato e allineato")) + L(": scarto da \(num(old)) a \(num(new)) dB.")
    }
    /// Cambia formato e, se arrivano sub nuovi, li mette subito al posto giusto.
    func use(_ f: Format) {
        let had = project.subs.count, s = solution
        edit { p in p.apply(f); p.tidy(); if let s, p.subs.count > had { for k in had..<p.subs.count { p = p.optimized(s, moving: k) } } }
    }
    /// Usa un rimedio e dice cosa è cambiato.
    func use(_ f: Project.Fix) { did = f.act.isEmpty ? f.name : f.act; let old = curve?.flat ?? f.flat, was = project; before = score?.total; defer { trail = Store.trail(was, f.project) }; edit { p in p = f.project; p.done = was.done; p.phaseSub = was.phaseSub; p.phaseMain = was.phaseMain; p.stepSub = was.stepSub; p.stepMain = was.stepMain; p.sizeSub = was.sizeSub; p.sizeMain = was.sizeMain; p.plan = f.project.steps(from: was) }; note = L("\(f.name): fatto. Scarto da \(num(old)) a \(num(f.flat)) dB.") }
    func align() { guard let s = solution else { return }; let f = project.aligned(s); edit { $0.filter = f } }
    func correct() -> Bool {
        guard let s = solution else { return false }; var p = project; p.eqOn = false
        // Sotto il limite delle casse non c'è niente da tagliare: solo rumore del microfono.
        let floor = p.subs.isEmpty ? max(20, p.speaker.f3 * p.low * 0.75) : 20.0
        let b = measured.map { Audio.autoEQ(Audio.mf, $0, floor, 180) } ?? Audio.autoEQ(Sim.freqs, p.curve(s).sum, floor, 160); edit { $0.eq = b; $0.eqOn = !b.isEmpty }; return !b.isEmpty
    }
    func saveReference() { reference = project; referenceCurve = curve; save() }
    func swapReference() { guard let r = reference else { return }; let c = curve, p = project; edit { $0 = r }; reference = p; referenceCurve = c; selected = nil; save() }
    func dropReference() { reference = nil; referenceCurve = nil; save() }
    func bind<V: Equatable>(_ k: WritableKeyPath<Project, V>) -> Binding<V> { Binding(get: { self.project[keyPath: k] }, set: { v in self.edit(k) { $0[keyPath: k] = v; $0.tidy() } }) }
    func number(_ k: WritableKeyPath<Project, Double>, _ r: ClosedRange<Double>) -> Binding<Double> { Binding(get: { self.project[keyPath: k] }, set: { v in self.edit(k) { $0[keyPath: k] = min(r.upperBound, max(r.lowerBound, v)); if $0.room.ceiling.low > $0.room.ceiling.high { $0.room.ceiling.low = $0.room.ceiling.high }; $0.tidy() } }) }
}

/// Suona lo sweep, registra e ricava la curva della stanza.
@Observable final class Meter {
    enum Phase: Equatable { case idle, running(Double), failed(String), done }
    var phase = Phase.idle
    @ObservationIgnored private var ticket = UUID()
    @ObservationIgnored private var watchdog: Timer?
    @ObservationIgnored private var hasTap = false
    @ObservationIgnored private var engine: AVAudioEngine?
    /// Chi vuole la curva per sé, come la misura ripetuta, la riceve qui e non finisce tra le misure salvate.
    @ObservationIgnored var keep: (([Double]) -> Void)?
    var running: Bool { if case .running = phase { true } else { false } }

    func start(play: Bool) {
        guard !running else { return }; phase = .running(0)
        let key = UUID(); ticket = key
        AVAudioApplication.requestRecordPermission { ok in DispatchQueue.main.async { guard self.ticket == key, self.running else { return }; if ok { self.record(play) } else { self.phase = .failed(L("Il microfono non è permesso. Lo attivi in Impostazioni > Sala.")) } } }
    }
    /// Se esci a metà il microfono si spegne subito.
    func cancel() { ticket = UUID(); if running { finish(.idle) } }
    private func finish(_ p: Phase) {
        watchdog?.invalidate(); watchdog = nil
        if hasTap { engine?.inputNode.removeTap(onBus:0); hasTap = false }
        engine?.stop(); engine = nil
        try? AVAudioSession.sharedInstance().setActive(false, options:.notifyOthersOnDeactivation)
        phase = p
    }
    private func record(_ play: Bool) {
        do {
            let s = AVAudioSession.sharedInstance(); Mics.shared.use(s); try? s.setPreferredIOBufferDuration(0.023); try s.setActive(true)
            let key = ticket
            let e = AVAudioEngine(); engine = e; let input = e.inputNode, f = input.outputFormat(forBus: 0), fs = f.sampleRate; guard (32000...192000).contains(fs), f.channelCount > 0, f.commonFormat == .pcmFormatFloat32, !f.isInterleaved else { throw CocoaError(.featureUnsupported) }
            let x = Audio.sweep(fs), total = Int(fs * (play ? 10 : 20)), box = Tape(total)
            input.installTap(onBus: 0, bufferSize: 4096, format: f) { [weak self] b, _ in
                guard let d = b.floatChannelData?[0] else { return }; let full = box.add(d, Int(b.frameLength)), part = Double(box.count) / Double(total)
                DispatchQueue.main.async { guard let self, self.ticket == key, self.running, self.engine != nil else { return }; if full { self.finish(.running(1)); self.analyse(box.data, x, fs) } else { self.phase = .running(part) } }
            }
            hasTap = true
            watchdog = Timer.scheduledTimer(withTimeInterval:play ? 15 : 25,repeats:false) { [weak self] _ in
                guard let self, self.ticket == key, self.engine != nil else { return }
                self.finish(.failed(L("Flusso audio fermo")))
            }
            if play {
                let n = AVAudioPlayerNode(); e.attach(n); let pf = AVAudioFormat(standardFormatWithSampleRate: fs, channels: 1)!; e.connect(n, to: e.mainMixerNode, format: pf)
                let pad = Int(1.15 * fs)
                guard let b = AVAudioPCMBuffer(pcmFormat:pf,frameCapacity:AVAudioFrameCount(pad+x.count)),
                      let data = b.floatChannelData?[0] else { throw CocoaError(.featureUnsupported) }
                b.frameLength = b.frameCapacity
                data.update(repeating:0,count:pad)
                x.withUnsafeBufferPointer { data.advanced(by:pad).update(from:$0.baseAddress!,count:x.count) }
                e.prepare(); n.scheduleBuffer(b); try e.start(); n.play()
            } else { try e.start() }
        } catch { finish(.failed(L("Non riesco ad aprire l'audio. Chiudi le altre app che lo usano e riprova."))) }
    }
    private func analyse(_ r: [Float], _ x: [Float], _ fs: Double) {
        let key = ticket, cal = Mics.shared.cal
        DispatchQueue.global(qos: .userInitiated).async {
            let w = Int(fs * 0.4); var mx: Float = 0, mn = Float.infinity, pk: Float = 0, i = w
            while i + w < r.count { var q: Float = 0; for k in i..<(i + w) { q += r[k] * r[k]; pk = max(pk, abs(r[k])) }; q = (q / Float(w)).squareRoot(); mx = max(mx, q); mn = min(mn, q); i += w }
            let bad = mx < mn * 4 || mx < 1e-5 ? L("Segnale troppo debole. Alza un po' il volume e riprova.") : pk > 0.98 ? L("Troppo forte: il microfono distorce. Abbassa il volume e riprova.") : nil
            var result: DecayAudit?
            let raw = bad == nil ? Audio.analyse(r, x, fs, decay: { result = $0 }) : [], c = raw.isEmpty ? raw : cal?.fix(raw) ?? raw
            let stats = result
            DispatchQueue.main.async { guard self.ticket == key, self.running else { return }; if let bad { self.phase = .failed(bad) } else { self.phase = .done; if let k = self.keep { k(c) } else { Store.shared.remember(c, decay: stats) } } }
        }
    }
    private final class Tape { var data: [Float]; private(set) var count = 0; init(_ n: Int) { data = [Float](repeating: 0, count: n) }; func add(_ p: UnsafePointer<Float>, _ n: Int) -> Bool { for i in 0..<n where count < data.count { data[count] = p[i]; count += 1 }; return count >= data.count } }
    /// File WAV dello sweep, da far suonare a un altro apparecchio.
    static func file() -> URL? {
        let u = URL.temporaryDirectory.appending(path: "sweep-sala-172.wav"); if FileManager.default.fileExists(atPath: u.path()) { return u }
        let x = [Float](repeating:0,count:55200) + Audio.sweep(48000); var d = Data(); func a<T: FixedWidthInteger>(_ v: T) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append(Data("RIFF".utf8)); a(UInt32(36 + x.count * 2)); d.append(Data("WAVEfmt ".utf8)); a(UInt32(16)); a(UInt16(1)); a(UInt16(1)); a(UInt32(48000)); a(UInt32(96000)); a(UInt16(2)); a(UInt16(16)); d.append(Data("data".utf8)); a(UInt32(x.count * 2)); for v in x { a(Int16(v * 32767)) }
        do { try d.write(to: u); return u } catch { return nil }
    }
}
