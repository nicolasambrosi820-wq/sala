import Foundation

enum RoomBridge {
    static func convert(_ r: RoomImportValidator.Room, raw: Data) -> Project? {
        var p = Project()
        let poly = r.polygon.dropLast().map { Pt(x:$0[0],y:$0[1]) }
        guard Room.valid(poly), poly.allSatisfy({ abs($0.x) < 100 && abs($0.y) < 100 }),
              (1...10).contains(r.height ?? 3) else { return nil }
        p.room.poly = poly
        p.room.ceiling.high = r.height ?? 3
        p.room.walls = poly.indices.map { i -> Mat in
            switch r.materials?[i] {
            case .legno: return .legno
            case .leggero,.cartongesso: return .gesso
            default: return .muro
            }
        }
        p.room.openings = (r.openings ?? []).map { o in
            var a = Opening()
            a.wall = o.wall; a.w = o.width; a.s = o.offset + o.width/2
            a.kind = o.kind == .porta ? .porta : (o.kind == .finestra ? .finestra : .varco)
            a.z = o.sill ?? 0; a.h = o.height ?? min(2.1,p.room.ceiling.high-a.z)
            a.open = o.state == .aperta
            if let state = o.curtain { a.curtain = .media; a.drawn = state == .chiusa }
            return a
        }
        p.room.furniture = (r.furniture ?? []).map { obj in
            var f = Furniture(kind:FurnitureKind(rawValue:obj.name) ?? .armadio,x:obj.center[0],y:obj.center[1])
            f.w = obj.size[0]; f.d = obj.size[1]; f.h = obj.size[2]; f.z = obj.center[2]-f.h/2
            return f
        }
        let mains = r.speakers.filter { $0.role == .L || $0.role == .R }.sorted { $0.role == .L && $1.role == .R }
        guard mains.count == 2, mains.first?.role == .L, mains.last?.role == .R else { return nil }
        p.speakers = mains.map { Pt(x:$0.acousticCenter[0],y:$0.acousticCenter[1]) }
        p.speakerZ = max(0,mains[0].acousticCenter[2]-p.speaker.h*0.0006)
        p.subs = r.speakers.filter { $0.role == .sub }.map { Sub(x:$0.acousticCenter[0],y:$0.acousticCenter[1]) }
        p.ear = Pt(x:r.p0[0],y:r.p0[1]); p.earZ = r.p0[2]
        var survey = RoomSurvey()
        survey.measuredRoom = poly
        survey.first = r.diagonals?.first; survey.second = r.diagonals?.last
        p.survey = survey; p.measurementSource = raw
        return p
    }
}
