import SwiftUI

enum DestinationB {
    case panel(Panel), visit(Ready), evening, classic, edit, speakersDIY, subDIY, car, audit, porous, survey
}

private struct ToolB: Identifiable {
    let title: String
    let route: DestinationB
    var id: String { title }
    init(_ title: String, _ route: DestinationB) {
        self.title = title
        self.route = route
    }
}

private struct SectionB: Identifiable {
    let title: String
    let icon: String
    let tools: [ToolB]
    var id: String { icon }
}

struct ExploreB: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var audit = false
    @State private var confirmCar = false
    let open: (DestinationB) -> Void

    private var groups: [SectionB] {
        [
            SectionB(title: String(localized: "Ascolta"), icon: "headphones", tools: [
                ToolB(String(localized: "Comincia la serata"), .evening),
                ToolB(String(localized: "Ascolta prima e dopo"), .panel(.listen)),
                ToolB(String(localized: "Dischi"), .panel(.records)),
                ToolB(String(localized: "Atmosfera"), .panel(.mood)),
                ToolB(String(localized: "Impianto e rack"), .panel(.gear)),
                ToolB(String(localized: "Suggerimenti di oggi"), .panel(.today)),
                ToolB(String(localized: "Indovina il disco"), .panel(.quiz)),
                ToolB(String(localized: "Il tuo mese"), .panel(.recap)),
                ToolB(String(localized: "Video da condividere"), .panel(.clip))
            ]),
            SectionB(title: String(localized: "Visita"), icon: "building.columns", tools: [
                ToolB(String(localized: "Visita una sala"), .panel(.explore)),
                ToolB(String(localized: "Sala delle valvole"), .visit(.valvole)),
                ToolB(String(localized: "Salotto anni 70"), .visit(.settanta)),
                ToolB(String(localized: "Essenziale"), .visit(.essenziale)),
                ToolB(String(localized: "Cinema personale"), .visit(.cinema)),
                ToolB(String(localized: "Impianto dei sogni"), .panel(.dream))
            ]),
            SectionB(title: String(localized: "Migliora"), icon: "slider.horizontal.3", tools: [
                ToolB(String(localized: "Misura la stanza"), .panel(.measure)),
                ToolB(String(localized: "Verifica acustica"), .audit),
                ToolB(String(localized: "Rilievo e microfono"), .survey),
                ToolB(String(localized: "Vedi il suono"), .panel(.sound)),
                ToolB(String(localized: "Punteggio"), .panel(.score)),
                ToolB(String(localized: "Consigli"), .panel(.improve)),
                ToolB(String(localized: "Azioni"), .panel(.todo)),
                ToolB(String(localized: "Diario"), .panel(.story)),
                ToolB(String(localized: "Dimensioni e pareti"), .panel(.room)),
                ToolB(String(localized: "Porte e finestre"), .panel(.doors)),
                ToolB(String(localized: "Mobili"), .panel(.things)),
                ToolB(String(localized: "Le tue casse"), .panel(.pickSpeaker)),
                ToolB(String(localized: "Posizione delle casse"), .panel(.speakers)),
                ToolB(String(localized: "Amplificatore"), .panel(.amp)),
                ToolB(String(localized: "Subwoofer"), .panel(.sub)),
                ToolB(String(localized: "Surround e guida film"), .panel(.format)),
                ToolB(String(localized: "Modifica la stanza"), .edit),
                ToolB(String(localized: "Auto"), .car),
                ToolB(String(localized: "Suono e strumenti classici"), .classic),
                ToolB(String(localized: "Prima di comprare"), .panel(.spot(.buy))),
                ToolB(String(localized: "Materiali delle pareti"), .panel(.spot(.materials))),
                ToolB(String(localized: "Pannelli acustici"), .panel(.spot(.pads))),
                ToolB(String(localized: "Altri strumenti"), .panel(.more)),
                ToolB(String(localized: "Gestisci progetto"), .panel(.manage)),
                ToolB(String(localized: "Impostazioni"), .panel(.settings))
            ]),
            SectionB(title: String(localized: "Costruisci"), icon: "hammer", tools: [
                ToolB(String(localized: "Costruisci le casse"), .speakersDIY),
                ToolB(String(localized: "Costruisci il sub"), .subDIY),
                ToolB(String(localized: "Pannelli fai da te"), .panel(.recipes)),
                ToolB(String(localized: "Materiali porosi"), .porous)
            ])
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    ForEach(groups) { group in
                        NavigationLink {
                            List { rows(group.tools) }.navigationTitle(group.title)
                        } label: { Label(group.title, systemImage: group.icon) }
                    }
                    Section {
                        NavigationLink {
                            List { grouped }.navigationTitle("Tutti gli strumenti")
                        } label: { Label("Tutti gli strumenti", systemImage: "square.grid.2x2") }
                    }
                } else { grouped }
            }
            .overlay {
                if !query.isEmpty && groups.allSatisfy({ matches($0).isEmpty }) {
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Cerca in Sala")
            .navigationTitle("Esplora")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
        }
        .sheet(isPresented: $audit) { RoomAuditPage().environment(store) }
        .confirmationDialog("Modalità auto", isPresented: $confirmCar, titleVisibility: .visible) {
            ForEach(store.roomActions.entries.filter { $0.car }) { entry in
                Button(entry.name) { store.roomActions.select(entry.id); dismiss() }
            }
            Button("Nuova auto") { open(.car) }
            Button("Annulla", role: .cancel) {}
        }
    }

    private func matches(_ group: SectionB) -> [ToolB] {
        if query.isEmpty || group.title.localizedStandardContains(query) { return group.tools }
        return group.tools.filter { $0.title.localizedStandardContains(query) }
    }

    private var grouped: some View {
        ForEach(groups) { group in
            let tools = matches(group)
            if !tools.isEmpty { Section(group.title) { rows(tools) } }
        }
    }

    private func rows(_ tools: [ToolB]) -> some View {
        ForEach(tools) { tool in
            switch tool.route {
            case .survey:
                NavigationLink(tool.title) { SurveyPage(survey: store.project.survey ?? RoomSurvey()) }
            case .porous:
                NavigationLink(tool.title) { PorousPage(c: store.project.room.soundSpeed) }
            case .audit: Button(tool.title) { audit = true }
            case .car: Button(tool.title) { confirmCar = true }
            default: Button(tool.title) { open(tool.route) }
            }
        }
    }
}
