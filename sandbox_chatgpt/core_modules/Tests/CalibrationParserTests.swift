import XCTest
import SalaCore

final class CalibrationParserTests: XCTestCase {
    func testFormatsAndUnwrap() throws {
        let inputs = ["# test\n*90\nHz dB phase\n100,0\t-2,0\t170\n10000 4 -170",
                      "100,-2,170\n10000,4,-170", "100;-2,0;170\n10000;4;-170"]
        for text in inputs {
            let curve = try CalibrationParser.parse(text,orientation: .grazing)
            XCTAssertEqual(curve.orientation.rawValue,90)
            let row = try curve.value(at: 1000)
            XCTAssertEqual(row.db,1,accuracy: 1e-10)
            XCTAssertEqual(try XCTUnwrap(row.phaseDegrees),180,accuracy: 1e-10)
            XCTAssertThrowsError(try curve.value(at: 1))
        }
        let c = try CalibrationParser.parse("10 1\n100 3",orientation: .axial)
        XCTAssertNil(try c.value(at: 20).phaseDegrees)
        XCTAssertEqual(try c.value(at: 10).db,1)
    }
    func testBadRows() {
        for text in ["10 0\n10 1","10 0\n9 1","10 nan\n20 1","10 0\n20 inf",
                     "NaN 2\n20 0","10 121\n20 0","10 0","10 0\n20 0 0 2"] {
            XCTAssertThrowsError(try CalibrationParser.parse(text,orientation: .axial))
        }
    }
}
