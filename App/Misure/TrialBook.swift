import Foundation
import AVFoundation
import SwiftUI

@MainActor final class TrialBook: ObservableObject {
    @Published var rows: [TrialRow] = []
    @Published var session = UUID()
    @Published var message = ""
    @Published var busy = false
    @Published var cal: String?
    @Published var angle = 0
    @Published var phone = true
    @Published var precise = true
    @Published var channel = TrialChannel.left
    @Published var external = false
    @Published var step = 0
    @Published var signal: URL?
    @Published var rewSNR = ""
    @Published var readyToRecord = false
    private var directory: URL?
    @Published var preferences = Setup118()
    @Published var mode: AmpMode118?
    var plan: [TrialPoint] { preferences.points(precise) }
    var dz: Double { preferences.dz(point) }
    func metadata(_ r:TrialRow) -> URL? { directory?.appendingPathComponent(r.id.uuidString+".json") }
    var point: TrialPoint { plan[min(step,plan.count-1)] }
    var moved: Bool { step == plan.count-1 }
    var active: [TrialRow] { rows.filter { $0.session == session && $0.channel == channel && $0.phone == phone } }
    func approved(_ p:Project) -> LFOverlay? {
        guard let r = active.first, let url = raw(r),
              let data = try? Data(contentsOf:url.deletingPathExtension().appendingPathExtension("model")),
              let prior = try? JSONDecoder().decode(Project.self,from:data), prior == p else { return nil }
        return LFCheck.active(active,precise:precise)
    }
    var locked: Bool { active.contains { $0.point.role == .verifica_oos && $0.ready } }
    var completedTraining: Bool { Set(active.filter { $0.trains }.map { $0.point.name }).count >= (precise ? 3 : 2) }
    var orderingProblem: String? {
        if locked && point.role == .taratura { return "Taratura congelata. Avvia una nuova serie per modificarla." }
        if point.role == .verifica_oos && !completedTraining { return "Completa prima tutti i punti di taratura con un segnale chiaro." }
        return nil
    }
    func reset() { session = UUID(); step = 0; readyToRecord = false; signal = nil; message = "" }
    func setup(_ projectID: String) {
        do {
            let root = try FileManager.default.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
            let id = Data(projectID.utf8).base64EncodedString().replacingOccurrences(of:"/",with:"_")
            let folder = root.appendingPathComponent("Misure").appendingPathComponent(id)
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            directory = folder
            rows = []
            let files = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
            for u in files where u.pathExtension == "json" {
                do { rows.append(try JSONDecoder().decode(TrialRow.self,from:Data(contentsOf:u))) }
                catch { message = "Scheda illeggibile: "+u.lastPathComponent }
            }
            rows.sort { $0.date > $1.date }
            if let last = rows.first {
                session = last.session; channel = last.channel; phone = last.phone
                precise = last.precise
                angle = last.angle
                if let path = raw(last)?.deletingPathExtension().appendingPathExtension("cal") {
                    cal = try? String(contentsOf:path,encoding:.utf8)
                }
                external = last.external
                mode = last.amplifierMode
                if let setup = last.setup118, mode != nil {
                    preferences = setup
                    if last.point.name != "P4", let prior = active.first(where:{ $0.point.name == "P4" }) {
                        preferences.diagonal = prior.setup118?.diagonal ?? false
                    }
                    step = plan.firstIndex(of:last.point) ?? 0
                } else { reset() }
            }
        } catch { message = error.localizedDescription }
    }
    func raw(_ r:TrialRow) -> URL? {
        directory?.appendingPathComponent(r.id.uuidString).appendingPathExtension(r.rew ? "wav" : "caf")
    }
    private func persist(_ row: TrialRow) throws {
        guard let path = directory?.appendingPathComponent(row.id.uuidString+".json") else { throw TrialError("Archivio non disponibile") }
        try JSONEncoder().encode(row).write(to:path,options:.atomic)
        rows.removeAll { $0.id == row.id }; rows.insert(row,at:0)
    }
    func configure(_ project: Project) throws -> Project {
        var p = project
        p.ear.x += point.x; p.ear.y += point.y; p.earZ += dz
        guard p.earZ > 0, p.earZ < p.room.height(p.ear.x,p.ear.y) else { throw TrialError("Quota fuori stanza. Usa la scansione in piano.") }
        if moved {
            guard let n = channel.source, p.speakers.indices.contains(n) else { throw TrialError("Prova 30 cm solo per L o R.") }
            p.speakers[n].y += 0.30
            guard p.room.contains(p.speakers[n].x,p.speakers[n].y) else { throw TrialError("Cassa fuori stanza dopo lo spostamento.") }
        }
        guard p.room.contains(p.ear.x,p.ear.y) else { throw TrialError("Punto fuori stanza. Sposta P0 prima di iniziare la serie.") }
        return p
    }
    func importCalibration(_ url: URL) throws {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let bytes = try Data(contentsOf:url)
        guard bytes.count <= 4_000_000, let text = String(data:bytes,encoding:.utf8) ?? String(data:bytes,encoding:.isoLatin1) else { throw TrialError("File di calibrazione illeggibile") }
        let c = try CalibrationParser.parse(text,orientation:angle == 0 ? .axial : .grazing)
        cal = text; reset(); message = "\(c.rows.count) righe · \(angle)° · correzione in dB sommata alle basse frequenze."
    }
    func begin(_ project: Project, audio: PhoneAudio, wav: URL? = nil) {
        guard !busy && !audio.running else { return }
        do {
            guard let mode else { throw TrialError("Scegli la modalità dell’amplificatore in Ingresso.") }
            if let orderingProblem { throw TrialError(orderingProblem) }
            guard readyToRecord else { throw TrialError("Conferma posizione, ingresso e canale.") }
            if !phone && cal == nil && wav == nil { throw TrialError("Importa la calibrazione del microfono.") }
            let p = try configure(project)
            var r = TrialRow(session:session,point:point,channel:channel,moved:moved,phone:phone,rate:0)
            r.amplifierMode = mode; r.micOffsetZ = dz; r.setup118 = preferences.snapshot(p,channel)
            r.precise = precise; r.angle = angle; r.external = external; r.rew = wav != nil
            let model = JSONEncoder(); model.outputFormatting = [.sortedKeys]
            let snapshot = try model.encode(project)
            guard let out = raw(r) else { throw TrialError("Archivio non disponibile") }
            if let previous = active.first, let path = raw(previous) {
                let old = try Data(contentsOf:path.deletingPathExtension().appendingPathExtension("model"))
                if old != snapshot || previous.amplifierMode != mode || previous.rew != r.rew { throw TrialError("Progetto o sorgente cambiati. Avvia una nuova serie.") }
            }
            try snapshot.write(to:out.deletingPathExtension().appendingPathExtension("model"),options:.atomic)
            if let cal, !phone { try cal.write(to:out.deletingPathExtension().appendingPathExtension("cal"),atomically:true,encoding:.utf8) }
            r.error = "Acquisizione incompleta. Ripeti."
            try persist(r)
            readyToRecord = false; message = ""
            if let wav {
                let ok = wav.startAccessingSecurityScopedResource()
                defer { if ok { wav.stopAccessingSecurityScopedResource() } }
                do {
                    try FileManager.default.copyItem(at:wav,to:out)
                    r.source = "REW · "+wav.lastPathComponent
                    r.rate = try AVAudioFile(forReading:out).processingFormat.sampleRate
                    if let db = Double(rewSNR.replacingOccurrences(of:",",with:".")), (0...160).contains(db) { r.snr = db }
                    r.error = nil
                    analyze(r,out,p,project)
                } catch { r.error = error.localizedDescription; try persist(r); throw error }
            } else {
                audio.start(url:out,usb:!phone,external:external,channel:channel,ready:{ rate,source in
                    r.rate = rate; r.source = source
                },finish:{ reason in
                    r.error = reason
                    if let reason {
                        do { try self.persist(r); self.message = reason } catch { self.message = error.localizedDescription }
                    } else { self.analyze(r,out,p,project) }
                })
            }
        } catch { message = error.localizedDescription }
    }
    private func analyze(_ row: TrialRow,_ url: URL,_ project: Project,_ original: Project) {
        busy = true
        let text = cal, training = active.filter { $0.trains }
        Task {
            let processed = await Task.detached(priority:.userInitiated) { () -> TrialRow in
                do { var value = try TrialAnalysis.analyze(row,url:url,rew:row.rew,external:row.external,cal:text,angle:row.angle,project:project)
                    if value.reliable, value.point.role == .verifica_oos, let n = row.channel.source, original.speakers.indices.contains(n) {
                        let prior = training.contains { $0.bassT20 != nil } ? LFCheck.priorDecay(original,n) : nil
                        let candidate = LFOverlay.fit(original,training,priorT:prior)
                        value.check = LFCheck.run(project,value,candidate)
                    }
                    return value
                }
                catch {
                    var r = row
                    if let e = error as? SweepDSP.Failure {
                        r.error = "DSP \(e). Controlla marker, volume, coda e percorso. Per il sub filtrato importa REW."
                    } else { r.error = error.localizedDescription }
                    return r
                }
            }.value
            busy = false
            do {
                try persist(processed)
                message = processed.error ?? (processed.reliable ? "Acquisizione salvata" : "Misura non valida, riprova.")
            } catch { message = "Errore salvataggio: "+error.localizedDescription }
        }
    }
    func result(_ r: TrialRow) -> [String] {
        let same = rows.filter { $0.session == r.session && $0.channel == r.channel && $0.phone == r.phone }
        guard r.usable118 else { return [r.failure118] }
        var lines = r.summaries
        if let c = r.check {
            let stats = ModalMetrics(c)
            lines.append("Modi abbinati " + String(stats.count) + " su " + String(stats.total))
            if let a = stats.pre, let b = stats.post {
                lines.append(String(format:"Mediana PRE %.2f%% → POST %.2f%% · massimo %.2f%% → %.2f%%",a.median,b.median,a.maximum,b.maximum))
            } else { lines.append("Scarto modale non stimabile") }
        }
        for pair in FieldTrial.match(r.predicted,r.peaks) {
            lines.append(String(format:"Modo teorico %.2f Hz · misurato %.2f Hz · %.2f%%",pair.reference,pair.observed,pair.percent))
        }
        if r.point.role == .verifica_oos && r.ready {
            if let c = r.check {
                lines.append(String(format:"FDTD · errore medio relativo PRE %.2f → POST %.2f dB",c.error(c.pre),c.error(c.post)))
                if c.worse { lines.append("⚠ Non migliorativa / possibile overfitting. Mantieni il modello originale.") }
                for i in 0..<3 {
                    let axis = ["X","Y","Z"][i], v = c.candidate.stretch[i]
                    lines.append(v == 1 ? axis+" invariato · modi insufficienti, ambigui o già coerenti" : String(format:"✅ POST %@ %+.2f%%",axis,100*(v-1)))
                }
                lines.append(c.candidate.loss == 1 ? "Perdite invariate · T20 insufficiente o già coerente" : String(format:"✅ POST perdite globali %+.1f%%",100*(c.candidate.loss-1)))
                for i in 0..<3 {
                    let factor = c.candidate.groups[i], axis = ["X","Y","Z"][i]
                    lines.append(factor == 1 ? "Coppia "+axis+" · solo fattore globale, contrasto non identificato" : String(format:"✅ POST coppia %@ %+.1f%% rispetto al globale",axis,100*(factor-1)))
                }
            } else { lines.append("⚠ FDTD non disponibile. Serve una nuova verifica L o R con segnale valido.") }
            let times = FieldTrial.match(r.expectedMS,r.arrivals,time:true)
            let worst = times.map { abs($0.reference-$0.observed) }.max()
            if let worst { lines.append(String(format:"Arrivi geometrici · massimo %.2f ms",worst)) }
            let modes = FieldTrial.match(r.predicted,r.peaks)
            if (worst ?? 0) > 0.5 || modes.contains(where: { $0.percent > 4 }) {
                lines.append("⚠ Controlla porte e quote. Sposta la cassa di 30 cm e ripeti senza ritarare.")
            }
            if times.count < r.expectedMS.count || modes.count < r.predicted.count { lines.append("⚠ Eventi non abbinati") }
        }
        if let db = r.snr { lines.append(String(format:"SNR %.1f dB",db)) }
        if let ppm = r.ppm { lines.append(String(format:"Deriva %+.1f ppm",ppm)) }
        if let t = r.directSeconds { lines.append(String(format:"Diretto %.4f s",t)) }
        let base = same.first { $0.trains && $0.point.name == "P0" }
        let rep = same.first { $0.reliable && $0.point.role == .ripetibilita }
        if let a = base, let b = rep, let t = a.t20, let u = b.t20, t > 0 {
            lines.append(String(format:"Scarto T20 replica P0 %.1f%%",100*abs(u/t-1)))
        }
        for f in [25.0,31.5,40,50,63,80,100,125,160] {
            guard let db = r.bandLevel(f) else {
                continue
            }
            var marker = "🟡"
            if !r.reliable { marker = "🔴" }
            else if let a = base, let b = rep, let m = a.bandLevel(f), let n = b.bandLevel(f),
                    abs(m-n) <= 1.5, min(a.snr ?? 0,b.snr ?? 0) >= 30 { marker = "🟢" }
            let change = base?.bandLevel(f).map { String(format:" · Δ P0 %+.1f dB",db-$0) } ?? ""
            lines.append(String(format:"%@ %.1f Hz · %.1f dB rel.",marker,f,db)+change)
        }
        lines.append("Verde = ripetibile a P0 con SNR globale sufficiente, non accuratezza assoluta.")
        if r.arrivals.contains(where:{ $0 < 5 }) { lines.append("A/B · prova una coperta dietro la testa e ripeti P0.") }
        return lines
    }
    func grade(_ r: TrialRow) -> String {
        guard r.reliable else { return "Misura non valida, riprova" }
        let same = rows.filter { $0.session == r.session && $0.channel == r.channel && $0.reliable }
        guard !r.unstable, (r.snr ?? 0) >= 35, let a = same.first(where:{ $0.point.name == "P0" })?.t20,
              let b = same.first(where:{ $0.point.role == .ripetibilita })?.t20, abs(a-b) <= 0.1*a else {
            return "🟡 Decadimento da verificare"
        }
        return "🟢 T20 ripetibile a P0"
    }
}

extension TrialRow {
    func bandLevel(_ hz: Double) -> Double? {
        guard let start = firstHz, let step = stepHz, step > 0, !levels.isEmpty else { return nil }
        let factor = pow(2.0,1.0/6.0)
        let a = Int(ceil((hz/factor-start)/step)), b = Int(floor((hz*factor-start)/step))
        guard a >= 0, b < levels.count, b >= a else { return nil }
        let power = levels[a...b].reduce(0.0) { $0 + pow(10,$1/10) }
        return 10*log10(max(1e-20,power/Double(b-a+1)))
    }
}
