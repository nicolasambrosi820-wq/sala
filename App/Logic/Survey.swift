import Foundation

struct RoomSurvey: Codable, Equatable {
    var first, second: Double?
    var tolerance = 0.02
    var micAngle = 0
    var fileAngle = 0
    var onStand = false
    var extraLowpass = false
    var measuredRoom: [Pt]?
    var calibration: String?
    var extraFilter: Double = 80
    var micMismatch: Bool { micAngle != fileAngle }
    func diagonals(_ room: Room) -> [Double] {
        let v = room.poly
        guard v.count == 4 else { return [] }
        return [hypot(v[0].x-v[2].x,v[0].y-v[2].y),hypot(v[1].x-v[3].x,v[1].y-v[3].y)]
    }
    func mismatch(_ room: Room) -> Bool? {
        let expected = diagonals(room)
        guard expected.count == 2, measuredRoom == room.poly, let first, let second, first > 0, second > 0 else { return nil }
        return abs(first-expected[0]) > tolerance || abs(second-expected[1]) > tolerance
    }
}
