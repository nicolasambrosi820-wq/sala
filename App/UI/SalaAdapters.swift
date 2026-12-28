import Foundation

// Thin references only. Store and the view-owned StateObjects remain authoritative.
extension Store {
    var routes: SalaRoutes { SalaRoutes(store: self) }
    var roomActions: SalaRooms { SalaRooms(store: self) }
}

struct SalaRoutes {
    let store: Store

    var current: Panel? { store.panel }
    var previous: Panel? { store.back }

    func select(_ tab: Tab) { store.go(tab) }

    func show(_ destination: Panel, keepingOrigin: Bool = false) {
        store.back = keepingOrigin ? store.panel : nil
        store.panel = destination
    }

    func close() {
        store.panel = nil
        store.back = nil
        store.clearHeat()
    }
}

struct SalaRooms {
    let store: Store

    var currentID: String { store.current }
    var entries: [Store.Entry] { store.entries }
    var canDelete: Bool { entries.count > 1 }

    func create() { store.newProject() }
    func select(_ id: String) { store.openProject(id) }
    func receive(_ file: URL) { store.receive(file) }

    // A closing editor must never rename the project just opened by another view.
    func rename(_ name: String, for id: String) {
        guard id == currentID, name != store.name else { return }
        store.rename(name)
    }

    func duplicate() { store.duplicate() }
    func deleteCurrent() {
        guard canDelete else { return }
        store.deleteCurrent()
    }
}

@MainActor
struct SalaMeasurement {
    let book: TrialBook
    let audio: PhoneAudio
    let motion: PhoneMotion

    var recording: Bool { audio.running }
    var analyzing: Bool { book.busy }
    var frozen: Bool { recording || analyzing }
    var status: String { audio.state }

    func restore(projectID: String, project: Project) {
        book.reset()
        book.mode = nil
        book.preferences = Setup118()
        book.cal = nil
        book.setup(projectID)
        book.preferences.forward = Setup118.direction(project)
    }

    func start(_ project: Project) {
        motion.stop()
        book.begin(project, audio: audio)
    }

    func importImpulse(_ file: URL, project: Project) {
        book.begin(project, audio: audio, wav: file)
    }

    func interrupt(_ reason: String) { audio.stop(reason) }

    func leave(_ reason: String) {
        motion.stop()
        interrupt(reason)
    }
}
