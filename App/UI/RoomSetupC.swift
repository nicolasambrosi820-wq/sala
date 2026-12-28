import SwiftUI
import UniformTypeIdentifiers

extension SalaRooms {
    func create(_ draft: RoomDraftC) { store.draftC = draft }
}

struct RoomSetupC: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @State var draft: RoomDraftC
    @State private var page = 0
    @State private var picker = false
    @State private var problem = ""
    @State private var preview: Project?
    @State private var warnings: [String] = []
    private var speaker: SpeakerModel? { Catalog.speakers.first { $0.id == draft.front } }
    private var bass: SpeakerModel? { Catalog.subs.first { $0.id == draft.sub } }
    private var amp: AmpModel? { Amps.all.first { $0.id == draft.amplifier } }

    private var title: LocalizedStringKey {
        switch page {
        case 0: return "Quali casse usi?"
        case 1: return "Come le piloti?"
        case 2: return "Com’è la stanza?"
        case 3: return "Dove ascolti?"
        case 4: return "Cosa puoi cambiare?"
        default: return "Prima di entrare"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProgressView(value:Double(page + 1),total:6)
                    Text("Passaggio \(page + 1) di 6").font(.caption).monospacedDigit()
                    Text(title).font(.title2.bold())
                }
                fields
                if !problem.isEmpty {
                    Text(problem).foregroundStyle(.red).accessibilityLabel(Text(problem))
                }
            }
            .id(page)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Nuova stanza")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    if page > 0 { Button("Indietro") { page -= 1; problem = ""; preview = nil } }
                }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Salva bozza") { if save() { store.draftC = nil } }
                }
                ToolbarItemGroup(placement:.keyboard) {
                    Spacer()
                    Button("Fine") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to:nil, from:nil, for:nil) }
                }
            }
            .safeAreaInset(edge:.bottom) {
                Button(action:next) {
                    Text(page == 5 ? LocalizedStringKey("Apri la mia stanza") : LocalizedStringKey("Continua"))
                        .font(.headline).frame(maxWidth:.infinity,minHeight:44)
                }
                .buttonBorderShape(.capsule).buttonStyle(.borderedProminent)
                .padding().background(.bar)
            }
        }
        .interactiveDismissDisabled()
        .onChange(of:phase) { _, state in if state == .background { _ = save() } }
        .fileImporter(isPresented:$picker, allowedContentTypes:[.json]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf:url)
                guard data.count < 60_000_000, let doc = try JSONSerialization.jsonObject(with:data) as? [String:Any],
                      doc["polygon"] is [[Double]], doc["project"] == nil else { throw CocoaError(.fileReadCorruptFile) }
                draft.source = data
                problem = ""
            } catch { problem = error.localizedDescription }
        }
    }

    @ViewBuilder private var fields: some View {
        switch page {
        case 0:
            Section {
                TextField("Nome della stanza",text:$draft.name)
                chooser("Casse",speaker?.full,Catalog.speakers.map { ($0.id,$0.full) },$draft.front)
            } footer: { Text("Puoi salvare e completare la stanza in seguito.") }
        case 1:
            Section {
                chooser("Amplificatore",amp?.full,Amps.all.map { ($0.id,$0.full) },$draft.amplifier)
                if amp != nil { Button("Rimuovi amplificatore") { draft.amplifier = "" } }
                if !draft.roles.contains("sub") {
                    chooser("Subwoofer",bass?.full,Catalog.subs.map { ($0.id,$0.full) },$draft.sub)
                    if bass != nil { Button("Senza subwoofer") { draft.sub = "" } }
                } else { Text("Subwoofer dal file") }
                Toggle("Ho un rack",isOn:$draft.limits.rack)
            } footer: { Text("Lascia vuoto ciò che non hai. Il rack si posiziona in seguito.") }
        case 2:
            Section {
                if draft.source == nil {
                    Button("Importa pianta da file") { picker = true }
                    field("Larghezza (m)",$draft.width)
                    field("Lunghezza (m)",$draft.depth)
                } else {
                    Label("Pianta dal file",systemImage:"doc")
                    Button("Usa misure manuali") { draft.source = nil }
                }
                if draft.needsHeight { field("Altezza (m)",$draft.height) }
            }
        case 3:
            Section {
                Text(draft.source == nil ? LocalizedStringKey("Parti dall’angolo anteriore sinistro. Misura verso destra, verso il fondo e dal pavimento.") : LocalizedStringKey("Usa l’origine e gli assi della pianta importata. Le posizioni già presenti restano nel file."))
                Text("Per le casse indica il centro del mobile. È una stima del centro acustico.").font(.footnote)
            }
            if !draft.roles.contains("L") { point("Cassa sinistra",$draft.left) }
            if !draft.roles.contains("R") { point("Cassa destra",$draft.right) }
            if draft.needsSeat { point("Orecchie da seduto",$draft.seat) }
            if bass != nil && !draft.roles.contains("sub") { point("Subwoofer",$draft.bass) }
        case 4: LimitsFormC(value:$draft.limits, sub:bass != nil || draft.roles.contains("sub"))
        default:
            Section {
                Text(draft.name).font(.headline)
                Text(speaker?.full ?? "")
                if let amp { Text(amp.full) }
                if let preview { Text("Pareti: \(preview.room.poly.count) · Arredi: \(preview.room.furniture.count)") }
                if draft.limits.rack { Text("Aggiungi il rack nella stanza quando ne conosci le misure.") }
                if !warnings.isEmpty {
                    DisclosureGroup("Dati da verificare (\(warnings.count))") {
                        ForEach(warnings.indices,id:\.self) { Text(warnings[$0]) }
                    }
                }
            }
        }
    }

    private func field(_ label:LocalizedStringKey,_ value:Binding<String>) -> some View {
        LabeledContent {
            TextField(label,text:value).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing)
        } label: { Text(label) }
    }
    private func point(_ name:LocalizedStringKey,_ p:Binding<RoomDraftC.Coordinates>) -> some View {
        Section {
            field("Destra · X (m)",p.x)
            field("Fondo · Y (m)",p.y)
            field("Altezza (m)",p.z)
        } header: { Text(name) }
    }
    private func chooser(_ title:LocalizedStringKey,_ selected:String?,_ list:[(String,String)],_ id:Binding<String>) -> some View {
        NavigationLink {
            CatalogC(items:list, selection:id).navigationTitle(title)
        } label: {
            LabeledContent { if let selected { Text(selected) } else { Text("Scegli") } } label: { Text(title) }
        }
    }

    private func save() -> Bool {
        do { try RoomFilesC.save(draft); return true }
        catch { problem = error.localizedDescription; return false }
    }

    private func next() {
        problem = ""
        guard let speaker, !draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {
            problem = String(localized:"Inserisci un nome e scegli le casse."); return
        }
        if page == 2 && draft.source == nil && (RoomDraftC.number(draft.width) ?? 0 < 1 || RoomDraftC.number(draft.depth) ?? 0 < 1) {
            problem = String(localized:"Controlla larghezza e lunghezza in metri."); return
        }
        if page == 3 || page == 4 {
            func size(_ m:SpeakerModel) -> [Double] { [m.w,m.d,m.h].map { $0 / 1000 } }
            guard let data = draft.completed(frontSize:size(speaker),bassSize:bass.map(size)) else {
                problem = String(localized:"Controlla tutte le quote. Usa metri e un’altezza tra 1 e 10 m."); return
            }
            let check = RoomImportValidator.validate(data)
            guard let room = check.room, var model = RoomBridge.convert(room,raw:draft.source ?? data),
                  model.speakers.count == 2, model.speakers[0] != model.speakers[1] else {
                problem = check.errors.isEmpty ? String(localized:"Verifica che le due casse siano distinte e dentro la stanza.") : check.errors.joined(separator:"\n"); return
            }
            model.speaker = speaker
            model.speakerFinish = Dress.natural(speaker)
            if let left = room.speakers.first(where:{ $0.role == .L }) {
                model.speakerZ = max(0,left.acousticCenter[2] - speaker.h * (draft.roles.contains("L") ? 0.0006 : 0.0005))
            }
            if !draft.roles.contains("sub") { model.subModel = bass }
            model.done = ["stanza","casse","posto"]
            if let amp { model.pick(amp); model.done.append("ampli") }
            warnings = check.warnings
            preview = model
        }
        if page == 5, let preview {
            do { try store.finishC(draft,model:preview) } catch { problem = error.localizedDescription }
        } else if page < 5 && save() { page += 1 }
    }
}

private struct CatalogC: View {
    let items: [(String,String)]
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    var body: some View {
        List(items.indices.filter { search.isEmpty || items[$0].1.localizedStandardContains(search) },id:\.self) { i in
            Button { selection = items[i].0; dismiss() } label: {
                HStack {
                    Text(items[i].1)
                    if selection == items[i].0 { Spacer(); Image(systemName:"checkmark") }
                }
            }
        }.searchable(text:$search,prompt:"Marca o modello")
    }
}

struct LimitsFormC: View {
    @Binding var value: RoomLimitsC
    let sub: Bool
    @Environment(\.locale) private var locale

    private func movement(_ name:LocalizedStringKey,_ cm:Binding<Int>) -> some View {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .short
        let formatted = formatter.string(from:Measurement(value:Double(cm.wrappedValue),unit:UnitLength.centimeters))
        return Stepper(value:cm,in:0...500,step:5) {
            VStack(alignment:.leading) {
                Text(name)
                if cm.wrappedValue == 0 { Text("Posizione fissa").foregroundStyle(.secondary) }
                else { Text(formatted).monospacedDigit() }
            }
        }
    }

    var body: some View {
        Section {
            movement("Casse",$value.speakersCM)
            movement("Seduta",$value.seatCM)
            if sub { movement("Subwoofer",$value.subCM) }
        } header: { Text("Spostamento massimo") }
        Section {
            Picker("Pannelli",selection:$value.panels) {
                Text("Nessuno").tag(RoomLimitsC.Panels.none)
                Text("Pronti").tag(RoomLimitsC.Panels.ready)
                Text("Fai da te").tag(RoomLimitsC.Panels.diy)
                Text("Entrambi").tag(RoomLimitsC.Panels.either)
            }
            if value.panels != .none {
                Toggle("Posso forare le pareti",isOn:$value.drilling)
                Stepper("Budget: \(value.budget) €",value:$value.budget,in:0...10000,step:25)
            }
        } footer: { Text("Queste preferenze restano sul dispositivo. I vecchi strumenti non applicano automaticamente i limiti.") }
    }
}
