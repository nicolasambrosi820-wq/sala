import AVFoundation
import SwiftUI

/// Ascolta la musica dal microfono e la passa a lancette e barre. Non registra e non tiene niente.
@Observable final class Ears {
    static let shared = Ears()
    private(set) var on = false
    private(set) var say: String?
    @ObservationIgnored private var engine: AVAudioEngine?
    @ObservationIgnored private var ear = Ear()
    func toggle() { if on { stop() } else { start() } }
    private func start() {
        say = nil; AVAudioApplication.requestRecordPermission { ok in DispatchQueue.main.async { if ok { self.open() } else { self.say = L("Il microfono non è permesso. Lo attivi in Impostazioni > Sala.") } } }
    }
    private func open() {
        guard engine == nil else { return }
        do {
            // La musica di un'altra app continua a suonare.
            let s = AVAudioSession.sharedInstance(); try s.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP]); try s.setActive(true)
            let e = AVAudioEngine(), i = e.inputNode, f = i.outputFormat(forBus: 0), fs = f.sampleRate; guard fs > 0, f.channelCount > 0 else { throw CocoaError(.featureUnsupported) }; ear = Ear()
            i.installTap(onBus: 0, bufferSize: 2048, format: f) { [weak self] b, _ in
                guard let d = b.floatChannelData?[0] else { return }; let n = min(2048, Int(b.frameLength)), x = Array(UnsafeBufferPointer(start: d + (Int(b.frameLength) - n), count: n))
                DispatchQueue.main.async { guard let self, self.on else { return }; self.ear.hear(x, fs); Objects3D.feed(self.ear) }
            }
            try e.start(); engine = e; on = true
        } catch { stop(); say = L("Il microfono non parte adesso. Riprova.") }
    }
    func stop() { engine?.inputNode.removeTap(onBus: 0); engine?.stop(); if engine != nil { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }; engine = nil; on = false; say = nil; Objects3D.feed(nil) }
}
