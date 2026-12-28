import XCTest
import SalaCore

final class KnockClassifierTests: XCTestCase {
    func testHits() {
        typealias Label = KnockClassifier.Label
        let cases: [(Double,[Int],Double,Label,Int)] = [
            (0.01,[40,110,180],1,.probabile_rigida,0),
            (0.2,[40,110,180],1,.probabile_cava_leggera,0),
            (0.08,[40,110],1,.inconcludente,0),
            (0.01,[40,60,180],1,.inconcludente,2),
            (0.01,[40,110,180],2,.inconcludente,3),
            (0.01,[],1,.inconcludente,0)
        ]
        for (tail,indices,amp,label,rejected) in cases {
            var a = Array(repeating: 0.0,count: 250)
            for k in indices {
                a[k] = amp
                for j in (k+1)...(k+15) { a[j] = tail }
            }
            let result = KnockClassifier.classify(a)
            XCTAssertEqual(result.nyquistHz,50)
            XCTAssertEqual(result.rejected,rejected)
            XCTAssertEqual(result.label,label)
            XCTAssertEqual(result.confidence,label == .inconcludente ? 0 : 0.79,accuracy: 1e-8)
        }
    }
}
