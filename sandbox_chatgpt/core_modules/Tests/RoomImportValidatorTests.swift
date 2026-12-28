import Foundation
import XCTest
import SalaCore

final class RoomImportValidatorTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module
        #else
        let bundle = Bundle(for: Self.self)
        #endif
        let url = bundle.url(forResource: name,withExtension: "json",subdirectory: "Fixtures")
            ?? bundle.url(forResource: name,withExtension: "json")
        return try Data(contentsOf: XCTUnwrap(url))
    }
    func testRooms() throws {
        for (name,valid,warnings) in [("01_quasi_quadrata",true,2),("02_obliqua",true,0),
                                     ("03_aperta",false,0),("04_incrocio",false,0),("05_incompleta",false,8)] {
            let r = RoomImportValidator.validate(try fixture(name))
            XCTAssertEqual(r.valid,valid,name)
            XCTAssertEqual(r.warnings.count,warnings,name)
            if !valid { XCTAssertNil(r.room); XCTAssertFalse(r.errors.isEmpty) }
        }
    }
    func testLegacyAndBadBox() {
        let legacy = #"{"unit":"m","polygon":[[0,0],[4,0],[4,4],[0,4],[0,0]],"speakers":[],"p0":[1,1,1],"extra":true}"#
        XCTAssertTrue(RoomImportValidator.validate(Data(legacy.utf8)).valid)
        let notch = #"{"unit":"m","polygon":[[0,0],[4,0],[4,4],[1.6,4],[1.6,2],[1.4,2],[1.4,4],[0,4],[0,0]],"p0":[2,2,1],"speakers":[],"furniture":[{"name":"box","center":[2,2,0.5],"size":[2,2,1]}]}"#
        let r = RoomImportValidator.validate(Data(notch.utf8))
        XCTAssertTrue(r.errors.contains { $0.contains("attraversa") })
        XCTAssertFalse(RoomImportValidator.validate(Data("{}".utf8)).valid)
    }
}
