import Foundation
import AVFoundation
import CoreMotion
import SwiftUI

struct TrialError: LocalizedError {
    let reason: String
    init(_ reason:String) { self.reason = reason }
    var errorDescription: String? { reason }
}

/// Una sola scrittura sequenziale. Il tap non esegue DSP o aggiornamenti UI.
private final class InputSink {
    let lock = NSLock()
    private var file: AVAudioFile?
    private let capture: AVAudioPCMBuffer
    var next: AVAudioFramePosition?
    var failure: String?
    var frames = 0
    var noise = 0.0
    let floorSamples: Int

    init(_ url: URL,_ format: AVAudioFormat, seconds: Double) throws {
        let capacity = ceil(format.sampleRate * seconds) + 8192
        guard capacity * Double(format.channelCount) * 4 <= 128 * 1024 * 1024,
              let pcm = AVAudioPCMBuffer(pcmFormat:format, frameCapacity:AVAudioFrameCount(capacity))
        else { throw TrialError("Formato o frequenza incompatibile con la misura.") }
        capture = pcm
        floorSamples = Int(format.sampleRate*5)
        file = try AVAudioFile(forWriting:url,settings:format.settings)
    }
    func ingest(_ b: AVAudioPCMBuffer,_ stamp: AVAudioTime) {
        lock.lock(); defer { lock.unlock() }
        guard file != nil, failure == nil else { return }
        if !stamp.isSampleTimeValid || (next != nil && stamp.sampleTime != next) {
            failure = "Perdita campioni o clock discontinuo. Ripeti."
        }
        next = stamp.sampleTime + Int64(b.frameLength)
        if frames < floorSamples, let p = b.floatChannelData?[0] {
            for i in 0..<min(floorSamples-frames,Int(b.frameLength)) { noise += Double(p[i])*Double(p[i]) }
        }
        guard frames + Int(b.frameLength) <= Int(capture.frameCapacity),
              let src = b.floatChannelData, let dst = capture.floatChannelData else {
            failure = "Flusso audio fermo"; return
        }
        for i in 0..<Int(b.format.channelCount) {
            dst[i].advanced(by:frames).update(from:src[i],count:Int(b.frameLength))
        }
        frames += Int(b.frameLength)
    }
    func status() -> (Int,Double,String?) {
        lock.lock(); defer { lock.unlock() }
        return (frames,10*log10(max(1e-14,noise/Double(floorSamples))),failure)
    }
    func close() -> String? {
        lock.lock(); defer { file = nil; lock.unlock() }
        capture.frameLength = AVAudioFrameCount(frames)
        do { if frames > 0 { try file?.write(from:capture) } }
        catch { return error.localizedDescription }
        return failure
    }
}

@MainActor final class PhoneAudio: ObservableObject {
    @Published var state = ""
    @Published var running = false
    private var engine: AVAudioEngine?
    private var sink: InputSink?
    private var observers = [NSObjectProtocol]()
    private var timer: Timer?
    private var done: ((String?) -> Void)?
    private var tapped = false
    private var sessionActive = false
    private var request = UUID()
    private var old: (AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions)?
    private let session = AVAudioSession.sharedInstance()

    func start(url: URL, usb: Bool, external: Bool, channel: TrialChannel,
               ready: @escaping (Double,String) -> Void, finish: @escaping (String?) -> Void) {
        guard !running else { return }
        running = true; state = "Accesso al microfono…"; done = finish
        let key = UUID(); request = key
        Task {
            let allowed = await AVAudioApplication.requestRecordPermission()
            guard request == key else { return }
            guard allowed else { stop("Accesso al microfono negato"); return }
            for i in (1...3).reversed() {
                state = "Inizio tra \(i) s"
                try? await Task.sleep(nanoseconds:1_000_000_000)
                guard request == key else { return }
            }
            do {
                old = (session.category,session.mode,session.categoryOptions)
                try session.setCategory(.playAndRecord,mode:.measurement,options:[.allowBluetoothA2DP,.allowAirPlay])
                sessionActive = true
                try? session.setPreferredSampleRate(48000)
                try? session.setPreferredIOBufferDuration(0.023)
                try session.setActive(true)
                let wanted: AVAudioSession.Port = usb ? .usbAudio : .builtInMic
                guard let port = session.availableInputs?.first(where: { $0.portType == wanted }) else {
                    throw TrialError(usb ? "Collega il microfono USB o l’interfaccia XLR." : "Microfono interno assente.")
                }
                try session.setPreferredInput(port)
                let route = session.currentRoute
                guard route.inputs.first?.portType == wanted,
                      !(route.inputs+route.outputs).contains(where: { $0.portType == .bluetoothHFP }) else {
                    throw TrialError("Ingresso diverso dal profilo o Bluetooth HFP. Verifica e riprova.")
                }
                if !external && route.outputs.contains(where:{ [.builtInReceiver,.builtInSpeaker].contains($0.portType) }) {
                    throw TrialError("Collega l’impianto o scegli il segnale esterno.")
                }
                let e = AVAudioEngine(), input = e.inputNode
                engine = e
                let fmt = input.outputFormat(forBus:0), rate = fmt.sampleRate
                guard (32000...96000).contains(rate), fmt.channelCount > 0, !fmt.isInterleaved,
                      fmt.commonFormat == .pcmFormatFloat32, rate == session.sampleRate else {
                    throw TrialError("Formato o frequenza incompatibile con la misura.")
                }
                guard session.mode == .measurement, !input.isVoiceProcessingEnabled else {
                    throw TrialError("Elaborazione vocale attiva. Disabilita i filtri.")
                }
                let routeText = port.portName + " → " + route.outputs.map { $0.portName }.joined(separator:", ")
                ready(rate,routeText)
                let probe = try TrialAnalysis.probe(rate)
                let limit = Double(probe.playback.count)/rate + (external ? 14 : 8)
                let writer = try InputSink(url,fmt,seconds:limit+3); sink = writer
                let player = AVAudioPlayerNode()
                var buffer: AVAudioPCMBuffer?
                if !external {
                    guard e.outputNode.outputFormat(forBus:0).channelCount >= 2,
                          let stereo = AVAudioFormat(standardFormatWithSampleRate:rate,channels:2),
                          let b = AVAudioPCMBuffer(pcmFormat:stereo,frameCapacity:AVAudioFrameCount(writer.floorSamples + probe.playback.count)),
                          let planes = b.floatChannelData else { throw TrialError("Serve un’uscita stereo.") }
                    b.frameLength = b.frameCapacity
                    for c in 0..<2 { planes[c].update(repeating:0,count:writer.floorSamples) }
                    for j in probe.playback.indices {
                        let i = writer.floorSamples + j
                        let y = Float(probe.playback[j])*0.35
                        planes[0][i] = channel == .right ? 0 : y
                        planes[1][i] = channel == .left ? 0 : y
                    }
                    buffer = b
                    e.attach(player); e.connect(player,to:e.mainMixerNode,format:stereo)
                }
                input.installTap(onBus:0,bufferSize:1024,format:fmt) { b,t in writer.ingest(b,t) }
                tapped = true
                e.prepare()
                if let buffer { player.scheduleBuffer(buffer, at:nil, options:[], completionHandler:nil) }
                try e.start()
                if !external { player.play() }
                let routeIDs = (route.inputs + route.outputs).map { $0.uid }
                for event in [AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification,
                              AVAudioSession.mediaServicesWereResetNotification, UIApplication.willResignActiveNotification] {
                    observers.append(NotificationCenter.default.addObserver(forName:event,object:nil,queue:.main) { [weak self] _ in
                        Task { @MainActor in
                            guard let self, self.request == key else { return }
                            if event == AVAudioSession.routeChangeNotification {
                                let now = self.session.currentRoute
                                if (now.inputs + now.outputs).map({ $0.uid }) == routeIDs,
                                   self.session.sampleRate == rate, self.engine?.isRunning == true { return }
                            }
                            self.stop("Interruzione o cambio percorso. Ripeti lo sweep.")
                        }
                    })
                }
                let startTime = Date()
                var started = false
                state = "Silenzio per 5 secondi"
                timer = Timer.scheduledTimer(withTimeInterval:0.15,repeats:true) { [weak self] _ in
                    MainActor.assumeIsolated {
                        guard let self, self.request == key else { return }
                        let (count,_,err) = writer.status()
                        if let err { self.stop(err); return }
                        if Date().timeIntervalSince(startTime) > limit+3 { self.stop("Flusso audio fermo"); return }
                        if !started && count >= writer.floorSamples {
                            started = true
                            self.state = external ? "Avvia ora il file esterno" : "Suono di prova"

                        }
                        if started && !external && Double(count-writer.floorSamples)/rate >= Double(probe.start+probe.sweep.count)/rate {
                            self.state = "Ascolto la coda"
                        }
                        if started && external && count-writer.floorSamples >= Int(6*rate) {
                            self.state = "Ascolto il file e la coda"
                        }
                        if Double(count) >= limit*rate { self.stop(nil) }
                    }
                }
            } catch { stop(error.localizedDescription) }
        }
    }

    func stop(_ message: String?) {
        guard running else { return }
        request = UUID()
        timer?.invalidate(); timer = nil
        for o in observers { NotificationCenter.default.removeObserver(o) }
        observers.removeAll()
        if tapped { engine?.inputNode.removeTap(onBus:0); tapped = false }
        engine?.stop(); engine = nil
        let writeIssue = sink?.close(); sink = nil
        let reason = writeIssue ?? message
        if sessionActive {
            try? session.setActive(false,options:.notifyOthersOnDeactivation)
            if let old { try? session.setCategory(old.0,mode:old.1,options:old.2) }
            sessionActive = false
        }
        running = false; state = reason ?? "Acquisizione conclusa"
        let cb = done; done = nil; cb?(reason)
    }
}

@MainActor final class PhoneMotion: ObservableObject {
    private let motion = CMMotionManager()
    @Published var message = ""
    @Published var proposal: (Int, Mat, Bool)?
    func stop() { motion.stopDeviceMotionUpdates(); motion.stopAccelerometerUpdates() }
    func orient() {
        stop()
        guard motion.isDeviceMotionAvailable else { message = "Sensori non disponibili"; return }
        motion.deviceMotionUpdateInterval = 0.05
        var zero: Double?
        motion.startDeviceMotionUpdates(using:.xArbitraryZVertical,to:.main) { [weak self] d,_ in
            guard let d else { return }
            let yaw = d.attitude.yaw
            if zero == nil { zero = yaw }
            let angle = (yaw-(zero ?? yaw)).remainder(dividingBy:2 * Double.pi)
            let label = String(format:"Toe-in relativo %.1f° · inclinazione %.1f°",angle*180/Double.pi,d.attitude.pitch*180/Double.pi)
            Task { @MainActor in self?.message = label }
        }
    }
    func knock(_ wall:Int,_ material:Mat) {
        proposal = nil
        stop()
        guard motion.isAccelerometerAvailable else { message = "Accelerometro non disponibile"; return }
        message = "Fermo 0,3 s, poi 3 colpi distanziati"
        motion.accelerometerUpdateInterval = 0.01
        var samples = [Double](), first: Double?
        motion.startAccelerometerUpdates(to:.main) { [weak self] a,_ in
            guard let a else { return }
            if first == nil { first = a.timestamp }
            samples.append(a.acceleration.z)
            let elapsed = a.timestamp-(first ?? a.timestamp)
            guard elapsed >= 3 else { return }
            let result = KnockClassifier.classify(samples,rate:Double(samples.count-1)/elapsed)
            let text = String(format:"%@ · indice %.2f · Nyquist %.1f Hz",result.label.rawValue,result.confidence,result.nyquistHz)
            Task { @MainActor in self?.stop(); self?.message = text
                let light = result.label == .probabile_cava_leggera
                if (light && (material == .muro || material == .mattone)) || (result.label == .probabile_rigida && material == .gesso) { self?.proposal = (wall,material,light) } }
        }
    }
}

