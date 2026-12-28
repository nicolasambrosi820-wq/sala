// Compile only with App/UI/SalaAdapters.swift. No device, project or recording is opened.
import Foundation

enum Panel { case more, measure, manage }
enum Tab { case better, room }
struct Project { let direction: Double }
struct Setup118 {
    var forward = 0.0
    static func direction(_ project: Project) -> Double { project.direction }
}

final class Store {
    struct Entry { let id: String }
    var entries = [Entry(id: "one")]
    var current = "one"
    var name = "Salotto"
    var panel: Panel?
    var back: Panel?
    var tab = Tab.better
    var clears = 0
    var received: URL?
    var writes = [String]()
    func go(_ value: Tab) { tab = value }
    func clearHeat() { clears += 1 }
    func newProject() { writes.append("new") }
    func openProject(_ id: String) { current = id }
    func rename(_ value: String) { writes.append(value); name = value }
    func duplicate() { writes.append("copy") }
    func deleteCurrent(to: String? = nil) { writes.append("delete") }
    func receive(_ file: URL) { received = file }
}

@MainActor final class PhoneAudio {
    var running = false
    var state = ""
    var stops = [String]()
    func stop(_ message: String?) { stops.append(message ?? "") }
}
@MainActor final class PhoneMotion {
    var stops = 0
    func stop() { stops += 1 }
}
@MainActor final class TrialBook {
    var busy = false
    var preferences = Setup118()
    var mode: String? = "old"
    var cal: String? = "old"
    var loaded = ""
    var resets = 0
    var calls = [(Double, PhoneAudio, URL?)]()
    func reset() { resets += 1 }
    func setup(_ id: String) {
        precondition(mode == nil && cal == nil && preferences.forward == 0)
        loaded = id
        mode = "direct"
        cal = "restored"
    }
    func begin(_ project: Project, audio: PhoneAudio, wav: URL? = nil) {
        calls.append((project.direction, audio, wav))
    }
}

@main enum AdapterChecks {
    @MainActor static func main() {
        let store = Store(), nav = store.routes, rooms = store.roomActions
        var checks = 0
        func check(_ ok: Bool, line: Int = #line) {
            precondition(ok, "Adapter failure at line \(line)")
            checks += 1
        }
        nav.select(.room)
        check(store.tab == .room)
        nav.show(.more)
        nav.show(.measure, keepingOrigin: true)
        check(nav.previous == .more && nav.current == .measure)
        nav.show(.manage)
        check(nav.previous == nil && nav.current == .manage)
        nav.close()
        check(nav.previous == nil && nav.current == nil && store.clears == 1)

        rooms.deleteCurrent()
        check(store.writes.isEmpty && !rooms.canDelete)
        rooms.rename("Salotto", for: "one")
        check(store.writes.isEmpty)
        rooms.rename("Studio", for: "one")
        check(store.name == "Studio")
        rooms.create()
        store.entries.append(.init(id: "two"))
        rooms.select("two")
        rooms.rename("stale", for: "one")
        check(rooms.currentID == "two" && store.name == "Studio")
        check(rooms.canDelete && rooms.entries.count == 2)
        rooms.duplicate()
        rooms.deleteCurrent()
        check(store.writes == ["Studio","new","copy","delete"])
        for ext in ["sala","json"] {
            let url = URL(fileURLWithPath: "/fixture/stanza."+ext)
            rooms.receive(url)
            check(store.received == url)
        }

        let book = TrialBook(), audio = PhoneAudio(), motion = PhoneMotion()
        let m = SalaMeasurement(book: book, audio: audio, motion: motion)
        let project = Project(direction: -1)
        for live in [true,false] {
            for busy in [true,false] {
                audio.running = live
                book.busy = busy
                check(m.recording == live && m.analyzing == busy && m.frozen == (live || busy))
            }
        }
        audio.state = "Inizio tra 3"
        check(m.status == audio.state)
        book.preferences.forward = 1
        m.restore(projectID: rooms.currentID, project: project)
        check(book.resets == 1 && book.loaded == "two" && book.preferences.forward == -1)
        check(book.mode == "direct" && book.cal == "restored")
        let wav = URL(fileURLWithPath: "/fixture/IR.wav")
        m.start(project)
        check(motion.stops == 1 && book.calls.count == 1 && book.calls[0].2 == nil)
        m.importImpulse(wav, project: project)
        check(motion.stops == 1 && book.calls.count == 2 && book.calls[1].2 == wav)
        check(book.calls.allSatisfy { $0.0 == -1 && $0.1 === audio })
        m.interrupt("cancel")
        check(motion.stops == 1 && audio.stops == ["cancel"])
        m.leave("exit")
        check(motion.stops == 2 && audio.stops == ["cancel","exit"])
        print("PASS Pre-B: \(checks) adapter checks")
    }
}
