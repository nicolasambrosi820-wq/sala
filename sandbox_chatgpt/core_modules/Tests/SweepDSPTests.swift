import Foundation
import XCTest
import SalaCore

final class SweepDSPTests: XCTestCase {
    let fs = 48000.0

    func testSweepSyncAndReflections() throws {
        let p = try SweepDSP.make(seconds: 1, tail: 0.4)
        XCTAssertEqual(p.sweep.first, 0)
        XCTAssertEqual(p.sweep.last, 0)
        XCTAssertThrowsError(try SweepDSP.make(high: 24000))
        var rec = [Double](repeating: 0, count: p.playback.count + 5400)
        let taps: [(Int,Double)] = [(0,1),(240,0.5),(576,-0.3),(600,0.22)]
        for (lag,amp) in taps {
            for i in p.playback.indices { rec[4800+lag+i] += amp * p.playback[i] }
        }
        let a = try SweepDSP.align(rec, probe: p)
        XCTAssertEqual(a.latencySeconds, 0.1, accuracy: 1/fs)
        XCTAssertEqual(a.driftPPM, 0, accuracy: 1)
        let ir = try SweepDSP.impulse(a.corrected, probe: p)
        XCTAssertEqual(ir[0], 1, accuracy: 0.002)
        let peaks = try SweepDSP.peaks(ir, rate: fs)
        for (lag,gain) in taps.dropFirst() {
            let item = try XCTUnwrap(peaks.first { $0.sample == lag })
            XCTAssertEqual(item.delayMS, Double(lag)/48, accuracy: 0.001)
            XCTAssertEqual(item.relativeDB, 20 * log10(abs(gain)), accuracy: 0.2)
            XCTAssertEqual(item.close, lag >= 576)
        }
    }

    func testClockAndMissingMarkers() throws {
        let p = try SweepDSP.make(seconds: 1, tail: 0.4)
        let ratio = 1.0003
        var rec = [Double](repeating: 0, count: 4800)
        for i in 0..<Int(Double(p.playback.count)*ratio) {
            let x = Double(i)/ratio, j = Int(x)
            let next = min(p.playback.count-1,j+1)
            rec.append(p.playback[j]+(x-Double(j))*(p.playback[next]-p.playback[j]))
        }
        let a = try SweepDSP.align(rec, probe: p)
        XCTAssertEqual(a.driftPPM, 300, accuracy: 20)
        XCTAssertEqual(a.latencySeconds, 0.1, accuracy: 2/fs)
        XCTAssertTrue(a.driftWarning)
        var silent = [Double](repeating: 0, count: p.playback.count)
        XCTAssertThrowsError(try SweepDSP.align(silent, probe: p))
        silent.replaceSubrange(0..<p.end, with: p.playback.prefix(p.end))
        XCTAssertThrowsError(try SweepDSP.align(silent, probe: p))
    }

    func testQuality() throws {
        let x = Array(repeating: 0.001, count: 200) + Array(repeating: 0.1, count: 200) + [1.0]
        let q = try SweepDSP.quality(x, signal: 200..<400, noise: 0..<200)
        XCTAssertEqual(q.snrDB, 39.999565684, accuracy: 1e-6)
        XCTAssertTrue(q.clipped)
        let flat = try SweepDSP.quality([0.001,0.001,0.85,0.85,0.85,0.85],signal: 2..<6,noise: 0..<2)
        XCTAssertTrue(flat.clipped)
        XCTAssertThrowsError(try SweepDSP.quality(x, signal: 0..<20, noise: 5..<10))
        XCTAssertTrue(SweepDSP.Profile.phoneOnly.masked(hz: 59))
        XCTAssertFalse(SweepDSP.Profile.phoneOnly.masked(hz: 60))
        XCTAssertFalse(SweepDSP.Profile.calibrated.masked(hz: 20))
    }

    func testDecayAndTruncation() throws {
        let cases: [(Double,Double)] = [(0.6,1.2),(1.2,2.4),(6.8,8),(6.8,2)]
        for (rt,duration) in cases {
            let x = (0..<Int(duration*8000)).map { i -> Double in
                let t = Double(i)/8000
                return exp(-log(1000.0)*t/rt) + (i % 2 == 0 ? -0.0001 : 0.0001)
            }
            let d = try SweepDSP.decay(x,rate: 8000)
            XCTAssertEqual(d.curveDB.first,0)
            if duration < rt {
                XCTAssertNil(d.rt20); XCTAssertNil(d.rt30)
            } else {
                for value in [d.edt,d.rt20,d.rt30] {
                    let fit = try XCTUnwrap(value)
                    XCTAssertEqual(fit.seconds,rt,accuracy: rt*0.01)
                    XCTAssertTrue(fit.range.contains(fit.seconds))
                    XCTAssertTrue(fit.approximate95.contains(fit.seconds))
                }
            }
        }
        XCTAssertThrowsError(try SweepDSP.decay(Array(repeating: 0,count: 8000),rate: 8000))
    }
}

extension SweepDSPTests {
    func testColoredNoiseWithClockCorrection() throws {
        let p = try SweepDSP.make(seconds: 1, tail: 0.4)
        let taps: [(Int,Double)] = [(0,1),(240,0.5),(576,-0.3),(600,0.22)]
        var source = [Double](repeating: 0, count: p.playback.count+600)
        for (lag,amp) in taps {
            for i in p.playback.indices { source[lag+i] += amp*p.playback[i] }
        }
        let cases: [(Double,Double)] = [(25,0),(27,300),(30,-300)]
        for (caseIndex,pair) in (cases + [(27,300)]).enumerated() {
            let (snr,ppm) = pair
            let limited = caseIndex == 3
            var wave = source
            if limited {
                var prev = 0.0
                for i in wave.indices {
                    var y = 0.0
                    for j in 0...min(3,i) { y += source[i-j]*[0.125,0.375,0.375,0.125][j] }
                    prev += 0.011*(y-prev)
                    wave[i] = y-prev
                }
            }
            let ratio = 1+ppm/1e6
            var clean = [Double](repeating: 0, count: 4800)
            for i in 0..<Int(Double(source.count)*ratio) {
                let t = Double(i)/ratio, j = Int(t)
                let next = min(source.count-1,j+1)
                clean.append(wave[j]+(t-Double(j))*(wave[next]-wave[j]))
            }
            var state: UInt32 = 1234567
            var memory = 0.0
            let noise = clean.map { _ -> Double in
                state = (1664525 &* state) &+ 1013904223
                memory = 0.82*memory + (Double(state)/2147483648.0-1)
                return memory
            }
            let start = 4800+Int((Double(p.start)*ratio).rounded())
            let end = 4800+Int((Double(p.start+p.sweep.count)*ratio).rounded())
            func energy(_ x: [Double]) -> Double { x[start..<end].reduce(0.0) { $0+$1*$1 } }
            let gain = sqrt(energy(clean)/energy(noise))*pow(10.0,-snr/20)
            let mixed = clean.indices.map { 0.5*(clean[$0]+noise[$0]*gain) }
            let measurement = try SweepDSP.measure(mixed, probe: p)
            XCTAssertEqual(measurement.alignment.driftPPM, ppm, accuracy: 4)
            XCTAssertEqual(measurement.alignment.latencySeconds, 0.1, accuracy: 2/fs)
            let ir = measurement.ir
            let direct = try XCTUnwrap(ir.indices.prefix(32).max { abs(ir[$0]) < abs(ir[$1]) })
            let candidates = try SweepDSP.peaks(ir, rate: fs, direct: direct)
            XCTAssertTrue(candidates.filter { $0.delayMS < 0.5 }.allSatisfy { $0.overlapsDirect })
            let resolved = candidates.filter { !$0.overlapsDirect }
            XCTAssertEqual(resolved.count,3)
            for (lag,amp) in taps.dropFirst() {
                let echo = try XCTUnwrap(resolved.first { abs($0.sample-direct-lag) <= 1 })
                XCTAssertEqual(echo.relativeDB,20*log10(abs(amp)),accuracy: 0.5)
                XCTAssertEqual(echo.close,lag >= 576)
            }
        }
    }

    func testCorrelatedSchroederResiduals() throws {
        let ir = (0..<16000).map { i -> Double in
            let t = Double(i)/8000
            let modulation = 1.0 + 0.15*sin(2*Double.pi*12*t)
            return modulation*exp(-log(1000.0)*t/0.85)
        }
        let d = try SweepDSP.decay(ir,rate: 8000)
        for candidate in [d.edt,d.rt20,d.rt30] {
            let fit = try XCTUnwrap(candidate)
            XCTAssertGreaterThan(try XCTUnwrap(fit.residualLag1),0.5)
            XCTAssertTrue(fit.correlationWarning)
            XCTAssertNil(fit.screened95)
        }
    }
}
