import Foundation
@main enum DraftChecks {
    static func main() throws {
        var d = RoomDraftC()
        d.width = "4,20"; d.depth = "5"; d.height = "2,7"
        d.left = .init(x:"1",y:"1",z:"1")
        d.right = .init(x:"3",y:"1",z:"1")
        let dimensions = [0.2,0.3,0.4]
        func complete() -> Data? { d.completed(frontSize:dimensions,bassSize:nil) }
        precondition(complete() == nil)
        d.seat = .init(x:"2",y:"3",z:"1,1")
        let good = complete()!
        precondition(RoomImportValidator.validate(good).valid)
        precondition(!RoomDraftC.incomplete(good))
        var json = try JSONSerialization.jsonObject(with:good) as! RoomDraftC.Object
        json["p0"] = nil
        json["speakers"] = [(json["speakers"] as! [RoomDraftC.Object])[0]]
        let raw = try JSONSerialization.data(withJSONObject:json)
        precondition(RoomDraftC.incomplete(raw))
        d.source = raw
        d.left = .init()
        precondition(RoomImportValidator.validate(complete()!).valid && d.source == raw)
        d.right.x = "8"
        precondition(!RoomImportValidator.validate(complete()!).valid)
        d.right.x = "nan"
        precondition(complete() == nil)
        var limits = RoomLimitsC()
        limits.speakersCM = 35
        precondition(limits.allows(speakers:0.35,seat:0,sub:0))
        precondition(!limits.allows(speakers:0.36,seat:0,sub:0))
        precondition(!limits.allows(speakers:0,seat:0.01,sub:0))
        let copy = try JSONDecoder().decode(RoomDraftC.self,from:JSONEncoder().encode(d))
        precondition(copy.id == d.id && copy.source == raw)
        print("PASS C: draft, original bytes, placement, limits")
    }
}
