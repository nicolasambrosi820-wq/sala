import Foundation
import AVFoundation

enum TrialAnalysis {
    static func probe(_ rate: Double) throws -> SweepDSP.Probe {
        try SweepDSP.make(rate:rate,low:20,high:min(20000,0.44*rate),seconds:5,tail:3)
    }
    static func exportSignal(rate: Double = 48000, channel: TrialChannel) throws -> URL {
        let p = try probe(rate)
        let playback = Array(repeating:0.0,count:Int(rate)) + p.playback
        guard let onset = playback.firstIndex(where:{ abs($0) > 1e-8 }), (1.0...1.5).contains(Double(onset)/rate) else { throw TrialError("Silenzio HDMI fuori intervallo") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Sala-\(channel.rawValue)-48000.wav")
        guard let format = AVAudioFormat(standardFormatWithSampleRate:rate,channels:2),
              let b = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(playback.count)),
              let ptr = b.floatChannelData else { throw TrialError("Formato audio non disponibile") }
        b.frameLength = b.frameCapacity
        for i in playback.indices {
            let v = Float(0.35*playback[i])
            ptr[0][i] = channel == .right ? 0 : v
            ptr[1][i] = channel == .left ? 0 : v
        }
        let file = try AVAudioFile(forWriting:url,settings:format.settings)
        try file.write(from:b)
        return url
    }
    static func analyze(_ row: TrialRow, url: URL, rew: Bool, external: Bool, cal: String?, angle: Int, project: Project) throws -> TrialRow {
        var r = row
        if rew, let db = r.snr, db < 25 { r.error = "SNR REW insufficiente" }
        let file = try AVAudioFile(forReading:url,commonFormat:.pcmFormatFloat32,interleaved:false)
        let fmt = file.processingFormat, rate = fmt.sampleRate
        guard (32000...96000).contains(rate), file.length > Int64(rate*0.25), file.length <= Int64(rate*90),
              fmt.channelCount <= 8, let buf = AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:AVAudioFrameCount(min(file.length,Int64(rate*24)))) else {
            throw TrialError("Audio non valido. Usa PCM 32–96 kHz, durata 0,25–90 s.")
        }
        try file.read(into:buf)
        guard let samples = buf.floatChannelData?[0] else { throw TrialError("Canale microfono assente") }
        let x = UnsafeBufferPointer(start:samples,count:Int(buf.frameLength)).map(Double.init)
        guard x.allSatisfy(\.isFinite) else { throw TrialError("Campioni non finiti") }
        if fmt.channelCount > 1 { r.summaries.append("Analisi del canale 1. Tutti i canali conservati nel file.") }
        if file.length > Int64(buf.frameLength) { r.summaries.append("Analisi limitata ai primi 24 s.") }
        let ir: [Double], direct: Int
        if rew {
            guard let peak = x.indices.max(by:{ abs(x[$0]) < abs(x[$1]) }), abs(x[peak]) > 1e-10 else { throw TrialError("IR vuota") }
            direct = peak; ir = x
            let tail = x.suffix(max(1,x.count/10))
            let floor = tail.reduce(0.0) { $0+$1*$1 } / Double(tail.count)
            r.summaries.append(String(format:"REW · picco/fondo %.1f dB, tempo dal campione 0. Verifica il diretto e il riferimento originale.",10*log10(x[peak]*x[peak]/max(1e-20,floor))))
            if x.contains(where:{abs($0)>=0.999}) { r.error = "Fondo scala WAV. Riesporta senza normalizzazione e verifica clipping." }
        } else {
            guard !external || rate == 48000 else { throw TrialError("Il WAV esterno richiede ingresso a 48 kHz.") }
            let p = try probe(rate)
            let skip = Int(4.85*rate)
            guard x.count > skip else { throw TrialError("Acquisizione incompleta") }
            let m = try SweepDSP.measure(Array(x.dropFirst(skip)),probe:p,maxDelay:external ? 9 : 2)
            r.ppm = m.alignment.driftPPM; r.latency = m.alignment.latencySeconds-0.15
            let scale = 1 + m.alignment.driftPPM/1e6
            let begin = skip+Int((m.alignment.latencySeconds*rate+Double(p.start)*scale).rounded())
            guard begin >= skip else { throw TrialError("Sincronia non valida.") }
            let q = try SweepDSP.quality(x,signal:begin..<(begin+Int(Double(p.sweep.count)*scale)),noise:Int(0.2*rate)..<Int(4.8*rate))
            r.snr = q.snrDB
            if q.clipped { r.error = "Saturazione. Abbassa il livello e ripeti." }
            else if q.snrDB < 25 { r.error = "SNR sotto 25 dB. Riduci il rumore e ripeti." }
            if m.alignment.driftWarning { r.summaries.append("Deriva corretta. Ripeti via cavo in caso di instabilità.") }
            ir = m.ir
            direct = ir.indices.prefix(Int(0.003*rate)).max { abs(ir[$0]) < abs(ir[$1]) } ?? 0
        }
        r.directSeconds = Double(direct)/rate
        let v = Array(ir.dropFirst(direct))
        if r.snr == nil && rew { r.summaries.append("SNR sweep ignoto. Esclusa dalla taratura finché non confermi la qualità REW.") }
        let peaks = try SweepDSP.peaks(ir,rate:rate,direct:direct)
        let valid = peaks.filter { !$0.overlapsDirect }.sorted { $0.relativeDB > $1.relativeDB }
        r.arrivals = valid.prefix(10).map { $0.delayMS }
        for e in valid.prefix(4) {
            r.summaries.append(String(format:"Eco %.3f ms · %+.1f dB",e.delayMS,e.relativeDB)+(e.close ? " · vicina" : ""))
        }
        var curve: CalibrationParser.Curve?
        if !r.phone, let cal, !rew {
            curve = try CalibrationParser.parse(cal,orientation:angle == 0 ? .axial : .grazing)
        }
        if rew { r.summaries.append("IR REW già corretta in origine se previsto. Nessuna seconda calibrazione.") }
        let adjust: ((Double) -> Double?)? = curve.map { c in { f in try? c.value(at:f).db } }
        let spectrum = try SweepDSP.bass(v,rate:rate,profile:r.phone ? .phoneOnly : .calibrated,correction:adjust)
        guard spectrum.count > 25 else { throw TrialError("Banda calibrata insufficiente") }
        r.levels = spectrum.map { $0.db }
        r.firstHz = spectrum.first?.hz; r.stepHz = spectrum[1].hz-spectrum[0].hz
        var ranked = [(Double,Double)]()
        let radius = max(3,Int(3/(r.stepHz ?? 0.2)))
        if spectrum.count > 2*radius {
            for i in radius..<(spectrum.count-radius) {
                let b = spectrum[i]
                let local = spectrum[(i-radius)...(i+radius)]
                if local.allSatisfy({ $0.db <= b.db }), b.db-max(local.first!.db,local.last!.db) > 1.5 {
                    ranked.append((b.hz,b.db))
                }
            }
        }
        r.peaks = ranked.sorted { $0.1 > $1.1 }.prefix(15).map { $0.0 }
        if let n = r.channel.source {
            r.expectedMS = Wave.echoes(project).filter { $0.speaker == n && $0.ms >= 0.7 && $0.ms < 80 }
                .sorted { $0.db > $1.db }.prefix(6).map { $0.ms }
        }
        // Valuta l'accoppiamento delle sorgenti effettivamente attive.
        let bounds = project.room.bounds
        let dims = [bounds.x1-bounds.x0,bounds.y1-bounds.y0,project.room.ceiling.high]
        var sources = [[Double]]()
        if r.channel != .sub {
            for i in project.speakers.indices where r.channel.source == nil || r.channel.source == i {
                let v = project.speakers[i]
                sources.append([v.x-bounds.x0,v.y-bounds.y0,project.base(.speaker(i))+project.speaker.h*0.0006])
            }
        }
        if r.channel == .sub || r.channel == .all {
            guard !project.subs.isEmpty else { throw TrialError("Configura prima il sub nella stanza.") }
            for i in project.subs.indices {
                let v = project.subs[i]
                sources.append([v.x-bounds.x0,v.y-bounds.y0,project.base(.sub(i))+project.subLook.h/2000])
            }
        }
        let ear = [project.ear.x-bounds.x0,project.ear.y-bounds.y0,project.earZ]
        var modes = [(hz:Double,gain:Double)]()
        for m in RoomAudit.modes(project) where m.hz >= (spectrum.first?.hz ?? 60) && m.hz <= (spectrum.last?.hz ?? 200) {
            func shape(_ v:[Double]) -> Double {
                var out = 1.0
                for i in 0...2 { out *= cos(Double.pi*Double(m.order[i])*v[i]/dims[i]) }
                return out
            }
            let gain = abs(shape(ear))*(sources.map { abs(shape($0)) }.max() ?? 0)
            if gain > 0.1 { modes.append((m.hz,gain)) }
        }
        r.predicted = modes.sorted { $0.gain > $1.gain }.prefix(10).map { $0.hz }
        if modes.isEmpty { r.summaries.append("Modi analitici non verificabili in questa geometria o banda.") }
        if let d = try? SweepDSP.decay(v,rate:rate) {
            r.t20 = d.rt20?.seconds
            if d.rt20 != nil, (r.snr ?? 0) >= 35 { r.bassT20 = LFCheck.decay(v,1/rate) }
            for (name,fit) in [("EDT",d.edt),("T20",d.rt20),("T30",d.rt30)] {
                guard let f = fit else { r.summaries.append(name+" inaffidabile · estendi la coda"); continue }
                let span = (f.range.upperBound-f.range.lowerBound)/f.seconds
                if span > 0.08 { r.unstable = true }
                let flag = f.screened95 == nil ? " · IC omesso, residui correlati o incerti" : ""
                r.summaries.append(String(format:"%@ %.3f s · sensibilità %.1f%%",name,f.seconds,span*100)+flag)
            }
        } else { r.summaries.append("Decadimento non misurabile"); r.unstable = true }
        r.ready = true
        r.modalRatios = LFOverlay.contrasts(project,r,v,rate:rate)
        return r
    }
}
