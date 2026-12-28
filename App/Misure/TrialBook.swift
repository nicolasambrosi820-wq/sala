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
    var plan: [TrialPoint] { TrialPoint.plan(precise:precise) }
    var point: TrialPoint { plan[min(step,plan.count-1)] }
    var moved: Bool { step == plan.count-1 }
    var active: [TrialRow] { rows.filter { $0.session == session && $0.channel == channel && $0.phone == phone } }
    var scale: Double? { FieldTrial.scale(active) }
    var locked: Bool { active.contains { $0.point.role == .verifica_oos && $0.ready } }
    var completedTraining: Bool { Set(active.filter { $0.trains }.map { $0.point.name }).count >= (precise ? 3 : 2) }
    var orderingProblem: String? {
        if locked && point.role == .taratura { return "Taratura congelata. Avvia una nuova serie per modificarla." }
        if point.role == .verifica_oos && !completedTraining { return "Completa prima tutti i punti di taratura con SNR sufficiente." }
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
                step = plan.firstIndex(of:last.point) ?? 0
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
        p.ear.x += point.x; p.ear.y += point.y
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
            if let orderingProblem { throw TrialError(orderingProblem) }
            guard readyToRecord else { throw TrialError("Conferma posizione, ingresso e canale.") }
            if !phone && cal == nil && wav == nil { throw TrialError("Importa la calibrazione del microfono.") }
            let p = try configure(project)
            var r = TrialRow(session:session,point:point,channel:channel,moved:moved,phone:phone,rate:0)
            r.precise = precise; r.angle = angle; r.external = external; r.rew = wav != nil
            let model = JSONEncoder(); model.outputFormatting = [.sortedKeys]
            let snapshot = try model.encode(project)
            guard let out = raw(r) else { throw TrialError("Archivio non disponibile") }
            if let previous = active.first, let path = raw(previous) {
                let old = try Data(contentsOf:path.deletingPathExtension().appendingPathExtension("model"))
                if old != snapshot || previous.rew != r.rew { throw TrialError("Progetto o sorgente cambiati. Avvia una nuova serie.") }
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
                    analyze(r,out,p)
                } catch { r.error = error.localizedDescription; try persist(r); throw error }
            } else {
                audio.start(url:out,usb:!phone,external:external,channel:channel,ready:{ rate,source in
                    r.rate = rate; r.source = source
                },finish:{ reason in
                    r.error = reason
                    if let reason {
                        do { try self.persist(r); self.message = reason } catch { self.message = error.localizedDescription }
                    } else { self.analyze(r,out,p) }
                })
            }
        } catch { message = error.localizedDescription }
    }
    private func analyze(_ row: TrialRow,_ url: URL,_ project: Project) {
        busy = true
        let text = cal
        Task {
            let processed = await Task.detached(priority:.userInitiated) { () -> TrialRow in
                do { return try TrialAnalysis.analyze(row,url:url,rew:row.rew,external:row.external,cal:text,angle:row.angle,project:project) }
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
                message = processed.error ?? (processed.reliable ? "Acquisizione salvata" : "Qualità insufficiente o SNR ignoto.")
            } catch { message = "Errore salvataggio: "+error.localizedDescription }
        }
    }
    func result(_ r: TrialRow) -> [String] {
        let same = rows.filter { $0.session == r.session && $0.channel == r.channel && $0.phone == r.phone }
        var lines = r.summaries
        if r.point.role == .verifica_oos && r.ready {
            if let k = FieldTrial.scale(same), r.reliable {
                lines = FieldTrial.compare(r,scale:k)+lines
            } else { lines.insert("⚠ OOS non verificabile. Servono SNR e modi abbinati sufficienti.",at:0) }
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
                lines.append(String(format:"%.1f Hz · fuori banda / non verificabile",f)); continue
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
        guard r.reliable else { return "🔴 Scarta o verifica SNR" }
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
