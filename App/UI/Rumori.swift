import AVFoundation

/// I rumori degli oggetti: scatti, fruscii, scoppi, il Morse della radio. Tutti fatti dal calcolo, nessuna musica. Col telefono in silenzioso tacciono.
final class Rumori {
    static let shared = Rumori()
    private let engine = AVAudioEngine(), fs = 44100.0; private var nodes: [String: AVAudioPlayerNode] = [:], store: [String: AVAudioPCMBuffer] = [:], live = Set<String>(), up = false
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: fs, channels: 2)
    private func start() -> Bool {
        if up, engine.isRunning { return true }
        do { let s = AVAudioSession.sharedInstance(); try s.setCategory(.ambient, options: [.mixWithOthers]); try s.setActive(true); _ = engine.mainMixerNode; try engine.start(); up = true; return true } catch { up = false; return false }
    }
    private func node(_ k: String) -> AVAudioPlayerNode { if let n = nodes[k] { return n }; let n = AVAudioPlayerNode(); engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format); nodes[k] = n; return n }
    private func buffer(_ l: [Float], _ r: [Float]) -> AVAudioPCMBuffer? { guard let format, !l.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(l.count)), let d = b.floatChannelData else { return nil }; b.frameLength = AVAudioFrameCount(l.count); for i in l.indices { d[0][i] = l[i]; d[1][i] = r[i] }; return b }
    private func sound(_ k: String, _ sec: Double, _ f: (Double, inout Foley.Noise) -> Double) -> AVAudioPCMBuffer? {
        if let b = store[k] { return b }; var r = Foley.Noise(s: 97); let x = (0..<Int(sec * fs)).map { Float(max(-1, min(1, f(Double($0) / fs, &r)))) }; let b = buffer(x, x); store[k] = b; return b
    }
    private func hit(_ k: String, _ b: AVAudioPCMBuffer?, _ v: Float = 1) { guard let b else { return }; let n = node(k); guard start() else { return }; n.volume = v; n.stop(); n.scheduleBuffer(b); n.play() }
    /// Un ciclo che continua: `v` è quanto si sente.
    func loop(_ k: String, _ v: Double) {
        let b: AVAudioPCMBuffer?
        switch k {
        case "fruscio": var a = 0.0; b = sound(k, 2.5) { t, r in a += (r.next() - a) * 0.35; return a * 0.4 }
        case "orario": b = sound(k, 2) { t, _ in let s = t.truncatingRemainder(dividingBy: 1); guard s < 0.1 else { return 0 }; let edge: Double = min(1, min(s, 0.1 - s) / 0.004), tone: Double = sin(2 * .pi * 1000 * t); return tone * 0.35 * edge }
        case "morse": b = morse(k)
        case "nave": b = sound(k, 4) { t, r in let w: Double = 0.5 - 0.5 * cos(2 * .pi * t / 4), a: Double = sin(2 * .pi * 180 * t), o: Double = 0.4 * sin(2 * .pi * 360 * t); return (a + o) * 0.18 * w + r.next() * 0.02 }
        case "solco": var a = 0.0; b = sound(k, 1.333) { t, r in a += (r.next() - a) * 0.2; let c = r.next(); return a * 0.12 + (abs(c) > 0.9994 ? c * 0.5 : 0) }
        case "nastro": var a = 0.0; b = sound(k, 2) { t, r in a += (r.next() - a) * 0.6; return a * 0.07 + sin(2 * .pi * 50 * t) * 0.02 }
        case "stagno": var a = 0.0; b = sound(k, 1.5) { t, r in let n = r.next(); a = n - a * 0.4; return a * 0.10 * (0.7 + 0.3 * sin(2 * .pi * 13 * t)) }
        case "ronzio": b = sound(k, 1) { t, _ in let a: Double = sin(2 * .pi * 100 * t), c: Double = 0.4 * sin(2 * .pi * 200 * t), d: Double = 0.2 * sin(2 * .pi * 300 * t); return (a + c + d) * 0.09 }
        case "padella": var a = 0.0; b = sound(k, 1.5) { t, r in let n = r.next(); a += (n - a) * 0.5; return (n - a) * 0.09 }
        default: return
        }
        guard let b else { return }; let n = node(k); if v <= 0.001 { if live.remove(k) != nil { n.stop() }; return }; guard start() else { return }; n.volume = Float(min(1, v)); if live.insert(k).inserted { n.scheduleBuffer(b, at: nil, options: .loops); n.play() }
    }
    /// SALA in codice Morse.
    private func morse(_ k: String) -> AVAudioPCMBuffer? {
        let u = 0.085; var on: [(a: Double, b: Double)] = [], at = 0.3
        for c in "... .- .-.. .-" { if c == "." { on.append((at, at + u)); at += 2 * u } else if c == "-" { on.append((at, at + 3 * u)); at += 4 * u } else { at += 2 * u } }
        return sound(k, at + 0.7) { t, _ in
            guard let q = on.first(where: { t >= $0.a && t < $0.b }) else { return 0 }
            let edge: Double = min(1, min(t - q.a, q.b - t) / 0.005), tone: Double = sin(2 * .pi * 640 * t); return tone * 0.35 * edge
        }
    }
    func click() { hit("scatto", sound("scatto", 0.05) { t, r in r.next() * exp(-t * 180) * 0.6 }) }
    /// Il fusibile che salta: uno schiocco secco e basso.
    func snap() { hit("botto", sound("botto", 0.35) { t, r in let low: Double = sin(2 * .pi * 120 * t) * exp(-t * 18), crack: Double = r.next() * exp(-t * 60); return (low * 0.6 + crack * 0.8) * 0.9 }) }
    func thump() { hit("tonfo", sound("tonfo", 0.25) { t, r in let low: Double = sin(2 * .pi * 95 * t) * exp(-t * 22), tap: Double = r.next() * exp(-t * 90) * 0.3; return (low + tap) * 0.7 }) }
    func pop() { let k = "pop\(Int.random(in: 0..<4))", f = 380 + Double(k.last?.wholeNumberValue ?? 0) * 90; hit(k, sound(k, 0.09) { t, r in let w: Double = 2 * .pi * f * (1 + 6 * t) * t, body: Double = sin(w) * 0.5, air: Double = r.next() * 0.5; return (body + air) * exp(-t * 70) * 0.8 }, Float.random(in: 0.5...1)) }
    /// Il palloncino nella stanza: la coda la fa il motore.
    func burst(_ r: Room) { DispatchQueue.global(qos: .userInitiated).async { let s = Scoppio.make(r, self.fs); DispatchQueue.main.async { self.hit("scoppio", self.buffer(s.l, s.r)) } } }
    func hush() { nodes.values.forEach { $0.stop() }; live = []; if up { engine.pause(); up = false } }
}
