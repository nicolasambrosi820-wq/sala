import SwiftUI
import UniformTypeIdentifiers

struct TrialPage: View {
    @Environment(Store.self) private var store
    @StateObject private var book = TrialBook()
    @StateObject private var audio = PhoneAudio()
    @StateObject private var motion = PhoneMotion()
    @State private var importing = false
    @State private var kind = "room"
    @State private var wall = 0
    @State private var seat = ""
    @State private var calculating = false
    private var p: Project { store.project }
    private var frozen: Bool { audio.running || book.busy }
    private var fileTypes: [UTType] {
        switch kind {
        case "wav": return [.wav]
        case "room": return [.json,UTType(filenameExtension:"sala") ?? .data]
        default: return [.plainText,UTType(filenameExtension:"cal") ?? .data]
        }
    }
    private func pick(_ value:String) { kind = value; importing = true }
    private func load(_ result: Result<URL,Error>) {
        do {
            let u = try result.get()
            switch kind {
            case "room": store.receive(u)
            case "wav": book.begin(p,audio:audio,wav:u)
            default: try book.importCalibration(u)
            }
        } catch { book.message = error.localizedDescription }
    }
    @State private var stage = 0
    @State private var settingsOpen = false
    @State private var retry = false
    @State private var loaded = false
    @State private var details = false
    private let titles = ["Ingresso","Stanza","Misura","Risultati"]
    private var last:TrialRow? { book.active.first { $0.point == book.point } }
    private var done:Bool { !retry && last?.usable118 == true }
    private var problem:String? {
        if book.mode == nil { return "Scegli la modalità in Ingresso." }
        if p.room.airCelsius == nil { return "Conferma la temperatura in Stanza." }
        if p.speakers.count < 2 { return "Controlla le due casse in Stanza." }
        if let message = book.orderingProblem { return message }
        do { _ = try book.configure(p) } catch { return error.localizedDescription }
        return nil
    }
    private func action(_ label:String,_ run:@escaping () -> Void) -> some View {
        Button(action:run) {
            Text(label).font(.headline).multilineTextAlignment(.center)
                .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,minHeight:54,alignment:.center)
                .foregroundStyle(.white).background(petrol118,in:RoundedRectangle(cornerRadius:17))
        }.buttonStyle(Press118())
    }
    private var tabs:some View {
        HStack(spacing:0) {
            ForEach(titles.indices,id:\.self) { i in
                Button { stage = i } label: {
                    VStack(spacing:6) {
                        Text(titles[i]).font(.subheadline.weight(stage == i ? .bold : .medium))
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            .foregroundStyle(stage == i ? petrol118 : Color.secondary)
                        Capsule().fill(stage == i ? petrol118 : Color.clear).frame(height:3)
                    }.padding(.top,12).frame(maxWidth:.infinity,minHeight:46)
                }.buttonStyle(.plain).accessibilityAddTraits(stage == i ? .isSelected : [])
            }
        }.disabled(frozen).padding(.horizontal,10).background(Color.white)
    }
    var body: some View {
        VStack(spacing:0) {
            tabs
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    switch stage {
                    case 0: profile
                    case 1: checks
                    case 2: measure
                    default: results
                    }
                    if !frozen && !book.message.isEmpty && stage != 3 && last == nil {
                        Text(book.message).font(.callout)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(18)
            }.id("\(stage)-\(book.step)-\(frozen)").scrollDismissesKeyboard(.interactively).clipped()
            if stage != 3 || !failed { footer.padding(.horizontal,18).padding(.vertical,10).background(Color.white) }
        }
        .background(Color(red:0.945,green:0.961,blue:0.957).ignoresSafeArea())
        .tint(petrol118).environment(\.colorScheme,.light).monospacedDigit()
        .navigationTitle("Misure sul campo").navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.white,for:.navigationBar).toolbarBackground(.visible,for:.navigationBar)
        .toolbarColorScheme(.light,for:.navigationBar)
        .fileImporter(isPresented:$importing,allowedContentTypes:fileTypes,onCompletion:load)
        .onAppear { if !loaded { restore() } }
        .onChange(of:store.current) { _,_ in restore() }
        .onChange(of:p) { _,model in
            if !frozen { book.reset(); book.preferences.forward = Setup118.direction(model); seat = "" }
        }
        .onDisappear { motion.stop(); audio.stop("Misura interrotta") }
        .onChange(of:stage) { _,_ in motion.stop(); book.readyToRecord = false; details = false }
        .onChange(of:book.step) { _,_ in book.readyToRecord = false; retry = false }
        .onChange(of:book.rows.first?.id) { _,_ in retry = false }
    }
    private func restore() {
        loaded = true
        book.reset(); book.mode = nil; book.preferences = Setup118(); book.cal = nil
        book.setup(store.current)
        book.preferences.forward = Setup118.direction(p)
    }
    @ViewBuilder private var footer:some View {
        switch stage {
        case 0: action(book.mode == nil ? "Scegli la modalità sopra" : "Controlla la stanza") { stage = 1 }.disabled(book.mode == nil)
        case 1: action(p.room.airCelsius == nil ? "Conferma la temperatura sopra" : "Prepara la misura") { stage = 2 }.disabled(p.room.airCelsius == nil)
        case 2: controls
        default: action("Torna alla misura") { stage = 2 }
        }
    }
    private func option<T: Equatable>(_ key: ReferenceWritableKeyPath<TrialBook,T>) -> Binding<T> {
        Binding(get: { book[keyPath:key] }, set: { v in
            guard v != book[keyPath:key] else { return }
            book[keyPath:key] = v
            if (key as AnyKeyPath) == \TrialBook.angle { book.cal = nil }
            if (key as AnyKeyPath) == \TrialBook.channel {
                book.step = 0; book.signal = nil; book.readyToRecord = false
            } else { book.reset() }
        })
    }
    private func setting<T:Equatable>(_ key:WritableKeyPath<Setup118,T>) -> Binding<T> {
        Binding(get:{ book.preferences[keyPath:key] },set:{ value in
            if book.preferences[keyPath:key] != value { book.preferences[keyPath:key] = value; book.reset() }
        })
    }
    private func mic(_ phone:Bool,_ name:String,_ note:String) -> some View {
        let on = book.phone == phone
        return Button { option(\.phone).wrappedValue = phone } label: {
            HStack(spacing:14) {
                Image(systemName:phone ? "iphone" : "mic").font(.title2).foregroundStyle(petrol118)
                VStack(alignment:.leading,spacing:5) {
                    Text(name).font(.headline)
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }.fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
                Image(systemName:on ? "checkmark.circle.fill" : "circle").foregroundStyle(petrol118)
            }.multilineTextAlignment(.leading).surface118()
                .overlay(RoundedRectangle(cornerRadius:20).stroke(on ? petrol118 : Color.clear,lineWidth:2))
        }.buttonStyle(.plain)
    }
    @ViewBuilder private var profile: some View {
        Text("Come vuoi misurare?").font(.title.bold())
        mic(true,"Microfono iPhone","Per confronti rapidi. Sotto 60 Hz i dati sono esclusi.")
        mic(false,"Microfono calibrato","Per i bassi profondi. Serve un file di calibrazione o una risposta registrata.")
        if !book.phone {
            VStack(alignment:.leading,spacing:12) {
                Text("Orientamento del microfono").font(.headline)
                Picker("Angolo",selection:option(\.angle)) {
                    Text("0°").tag(0); Text("90°").tag(90)
                }.pickerStyle(.segmented)
                Button(book.cal == nil ? "Carica .txt o .cal" : "Sostituisci calibrazione") { pick("cal") }
                Text("Puoi anche importare una risposta WAV nella schermata Misura. I livelli sono relativi.").font(.callout)
            }.surface118()
        }
        VStack(alignment:.leading,spacing:12) {
            Text("Impianto").font(.title3.bold())
            
            NavigationLink {
                CatalogView(title:"Casse",list:Catalog.speakers,current:p.speaker) { model in
                    store.edit { $0.speaker = model; $0.tidy() }
                    book.preferences.woofer = 0; book.preferences.tweeter = 0; book.preferences.port = 0
                }
            } label: { LabeledContent("Casse",value:p.speaker.name == "685 S2" ? "B&W DM685 S2" : p.speaker.brand+" "+p.speaker.name) }
            LabeledContent("Amplificatore") {
                Picker("Amplificatore",selection:setting(\.onkyo)) {
                    Text("Altro").tag(false); Text("Onkyo TX-SR608").tag(true)
                }.labelsHidden()
            }
            LabeledContent("Modalità attiva") {
                Picker("Modalità attiva",selection:option(\.mode)) {
                    Text("Scegli").tag(AmpMode118?.none)
                    ForEach([AmpMode118.stereo,.direct,.pureAudio,.audyssey,.dynamicEQ],id:\.rawValue) { m in
                        Text(m.title).tag(Optional(m))
                    }
                }.labelsHidden()
            }
            Text("Per tarare la stanza usa Stereo o Direct. Spegni Audyssey e Dynamic EQ.").font(.callout)
        }.surface118()
        Text("Se cambi configurazione inizi una nuova serie. Le misure precedenti restano nello storico.").font(.footnote).foregroundStyle(.secondary)
    }
    private var geometry: some View {
        let b = p.room.bounds
        return VStack(alignment:.leading,spacing:14) {
            Text("Dimensioni").font(.headline)
            LabeledContent("Larghezza",value:String(format:"%.2f m",b.x1-b.x0))
            LabeledContent("Lunghezza",value:String(format:"%.2f m",b.y1-b.y0))
            LabeledContent("Altezza",value:String(format:"%.2f m",p.room.ceiling.high))
            NavigationLink("Modifica la pianta") { RoomPanel() }
            if p.room.airCelsius == nil {
                Text("Manca la temperatura.").foregroundStyle(warn118)
                Button("Imposta 20 °C e regola") { store.edit { $0.room.airCelsius = 20 } }
            } else {
                Stepper(String(format:"Temperatura %.1f °C",p.room.airCelsius ?? 20),value:Binding(get:{ p.room.airCelsius ?? 20 },set:{ v in store.edit("temperature") { $0.room.airCelsius = v } }),in:0...40,step:0.5)
            }
        }.surface118()
    }
    private func position(_ i:Int,_ name:String) -> some View {
        let a = i < 0 ? p.ear : p.speakers[i]
        let b = p.room.bounds
        return DisclosureGroup(name+" · "+String(format:"%.2f × %.2f m",a.x-b.x0,a.y-b.y0)) {
            ForEach(0..<2,id:\.self) { k in
                let v = k == 0 ? a.x-b.x0 : a.y-b.y0
                Stepper((k == 0 ? "Da sinistra" : "Dal bordo alto")+String(format:" %.2f m",v),value:Binding(get:{v},set:{ value in
                    var next = a
                    if k == 0 { next.x = b.x0+value } else { next.y = b.y0+value }
                    guard p.room.contains(next.x,next.y) else { book.message = "Fuori stanza"; return }
                    store.edit { q in
                        if i < 0 { q.ear = next } else if q.speakers.indices.contains(i) { q.speakers[i] = next }
                    }
                }),in:0...30,step:0.01)
            }
        }
    }
    @ViewBuilder private var checks: some View {
        Text("La tua stanza").font(.title.bold())
        Button("Scegli stanza salvata") { pick("room") }
        geometry
        VStack(alignment:.leading,spacing:14) {
            Text("Posizioni sulla pianta").font(.headline)
            if p.speakers.count >= 2 {
                position(0,"Sinistra"); position(1,"Destra")
            } else { Text("Mancano le casse. Scegli una stanza stereo.").foregroundStyle(warn118) }
            position(-1,"Seduta")
            Stepper(String(format:"Orecchie %.2f m",p.earZ),value:store.number(\.earZ,0.4...2.5),in:0.4...2.5,step:0.01)
            Stepper(String(format:"Supporto %.2f m",p.speakerZ),value:store.number(\.speakerZ,0...2),in:0...2,step:0.01)
        }.surface118()
        DisclosureGroup("Mobili, porte e tende") {
            ForEach(p.room.furniture) { f in NavigationLink(f.kind.name) { FurniturePage(id:f.id) } }
            NavigationLink("Controlla diagonali e altezza") { SurveyPage(survey:p.survey ?? RoomSurvey()) }
            Text("Controlla porte e finestre. Se il vetro riflette molto, ripeti la misura con le tende chiuse.")
        }.surface118()
        DisclosureGroup("Inclinazione, pareti e seduta") { tools }.surface118()
        advanced
    }
    private var tools: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Azzera sul riferimento frontale. Tieni il telefono lontano dai magneti delle casse.").font(.footnote)
            Button("Azzera orientamento e inclinazione") { motion.orient() }
            Picker("Parete",selection:$wall) {
                ForEach(p.room.walls.indices,id:\.self) { i in
                    Text("Parete \(i+1) · \(p.room.walls[i].name)").tag(i)
                }
            }
            if p.room.walls.indices.contains(wall) {
                Button("Colpetto · 3 s") { motion.knock(wall,p.room.walls[wall]) }
                if let (index,old,light) = motion.proposal, index == wall, old == p.room.walls[index] {
                    Text("Indizio in conflitto con \(old.name). Conferma solo se conosci la struttura. Si avvierà una nuova serie.")
                    Button("Confermo parete \(index+1) · \(light ? Mat.gesso.name : Mat.muro.name)") {
                        store.edit { q in q.room = FieldTrial.wall(q.room,index:index,light:light,confirmed:true) }
                        motion.proposal = nil
                        seat = ""
                        book.reset()
                    }
                    Button("Mantieni materiale") { motion.proposal = nil }
                }
            }
            Text("Appoggia il dorso al muro. Il colpetto non determina l’assorbimento.").font(.footnote)
            if !motion.message.isEmpty {
                Text(motion.message).monospacedDigit()
                Button("Ferma sensori") { motion.stop() }
            }
            Button(calculating ? "Ricerca…" : "Cerca seduta entro 60 cm") {
                calculating = true
                let model = p, overlay = book.approved(p)
                Task {
                    let result = await Task.detached { SeatField.shared.best(model,overlay:overlay) }.value
                    calculating = false
                    if let r = result {
                        seat = String(format:"X %.2f · Y %.2f m · %d frequenze · dispersione ridotta di %.2f dB. Verifica gli ingombri.",r.position.x,r.position.y,r.bins,r.improvement)
                    } else { seat = "Campo non disponibile. Controlla la seduta." }
                }
            }.disabled(calculating)
            if !seat.isEmpty { Text(seat) }
        }
    }
    private func adjust(_ title:String,_ key:WritableKeyPath<Setup118,Double>,_ range:ClosedRange<Double>,_ step:Double,_ unit:String) -> some View {
        let v = book.preferences[keyPath:key]
        return Stepper(title+" "+String(format:"%g",v)+" "+unit,value:setting(key),in:range,step:step)
    }
    @ViewBuilder private var advanced:some View {
        DisclosureGroup("Cavi, volume e subwoofer") {
            VStack(alignment:.leading,spacing:12) {
                Text("Ipotesi di ascolto per una cassa. I livelli non sono misurati dal telefono.").font(.callout)
                adjust("Cavo",\.meters,0...50,0.5,"m")
                adjust("Sezione",\.section,0.5...10,0.25,"mm²")
                adjust("Livello medio",\.average,40...110,1,"dB")
                adjust("Picchi oltre la media",\.crest,0...30,1,"dB")
                adjust("Taglio",\.cutoff,0...200,10,"Hz")
                Text("0 Hz indica nessun taglio. Usa il valore impostato sull’amplificatore.").font(.footnote)
            }
        }.surface118()
        DisclosureGroup("Avanzate · quote della cassa") {
            VStack(alignment:.leading,spacing:10) {
                Text("Dal fondo del mobile al centro di ogni elemento, in metri. Lascia 0 se non lo conosci. Le quote sono annotate e non cambiano la simulazione.").font(.callout)
                adjust("Woofer",\.woofer,0...2,0.01,"m")
                adjust("Tweeter",\.tweeter,0...2,0.01,"m")
                adjust("Condotto",\.port,0...2,0.01,"m")
            }
        }.surface118()
    }
    private var pointName:String {
        let a = book.point
        if book.moved { return "Sposta la cassa" }
        if a.role == .ripetibilita { return "Ripeti al centro" }
        if a.name == "P0" { return "Punto base" }
        if a.name == "P4" && book.preferences.diagonal { return "In diagonale" }
        if a.x < 0 { return book.dz > 0 ? "A sinistra e più in alto" : "A sinistra" }
        if a.x > 0 { return "A destra" }
        if book.dz < 0 { return "Avanti e più in basso" }
        return a.name == "P4" ? "Dietro la seduta" : "Verso le casse"
    }
    private var guidance:String {
        if book.moved { return "Microfono a P0. Sposta la cassa di 30 cm "+(book.preferences.forward < 0 ? "verso la seduta." : "verso il davanti.") }
        let a = book.point
        var parts = [String]()
        if a.x != 0 { parts.append("\(Int((100*abs(a.x)).rounded())) cm a "+(a.x < 0 ? "sinistra" : "destra")) }
        if a.y != 0 { parts.append("\(Int((100*abs(a.y)).rounded())) cm "+(a.y*book.preferences.forward > 0 ? "avanti" : "indietro")) }
        if book.dz != 0 { parts.append(book.dz > 0 ? "20 cm più in alto" : "20 cm più in basso") }
        if parts.isEmpty { return book.step == 0 ? "Metti il microfono dove tieni la testa quando ascolti." : "Torna a P0 alla stessa altezza e allo stesso volume." }
        return parts.joined(separator:" · ")+" rispetto a P0"
    }
    @ViewBuilder private var measure:some View {
        let total = book.plan.count-1
        Text(book.moved ? "Prova extra" : "\(book.step+1) di \(total)   ·   \(book.point.name)   ·   \(book.channel.rawValue)").font(.headline).foregroundStyle(petrol118)
        ProgressView(value:Double(min(total,book.step+1)),total:Double(total))
        if frozen {
            VStack(spacing:18) {
                if book.busy {
                    ProgressView().controlSize(.large)
                    Text("Analizzo la misura…").font(.title2.bold())
                } else if audio.state.hasPrefix("Inizio tra") {
                    Text("Si parte tra").font(.title2)
                    Text(String(audio.state.filter { $0.isNumber })).font(.system(size:94,weight:.bold,design:.rounded))
                } else {
                    Image(systemName:"waveform").font(.system(size:46))
                    Text(audio.state).font(.largeTitle.bold()).multilineTextAlignment(.center)
                    Text("Resta fermo fino alla fine.")
                }
            }.foregroundStyle(petrol118).padding(.vertical,54).frame(maxWidth:.infinity)
        } else {
            VStack(alignment:.leading,spacing:10) {
                Text(pointName).font(.title2.bold())
                Text(guidance).font(.headline)
                Guide118(points:Array(book.plan.prefix(book.precise ? 5 : 3)),current:book.point,front:book.preferences.forward)
                Label(String(format:"Microfono a %.2f m da terra",p.earZ+book.dz),systemImage:"arrow.up.and.down").font(.subheadline)
                if book.point.name == "P4" && !book.active.contains(where:{ $0.point.name == "P4" && $0.usable118 }) {
                    Button(book.preferences.diagonal ? "Torna dietro alla seduta" : "Poco spazio dietro? Usa la diagonale") {
                        book.preferences.diagonal.toggle(); book.message = ""; book.readyToRecord = false; retry = false
                    }.frame(minHeight:44)
                }
            }.surface118()
            if !done {
                if let r = last,!r.usable118 && !retry { Text(r.failure118).foregroundStyle(warn118) }
                if let r = last,!book.message.isEmpty && r.error != book.message && book.message != "Acquisizione salvata" && book.message != "Misura non valida, riprova." { Text(book.message).foregroundStyle(warn118) }
                Text("Bluetooth spento · ampli acceso · silenzio").font(.callout)
                Text(book.external ? "Avvia il file solo quando richiesto." : "3 s per allontanarti, 5 s di silenzio, poi il suono.").font(.footnote)
            }
            sequence
        }
    }
    private var sequence:some View {
        DisclosureGroup("Impostazioni",isExpanded:$settingsOpen) {
            VStack(alignment:.leading,spacing:14) {
                Picker("Percorso",selection:option(\.precise)) {
                    Text("Rapida (3 misure)").tag(false)
                    Text("Scansione completa (6 misure)").tag(true)
                }.pickerStyle(.inline)
                Toggle("Non ho spazio in altezza · usa il piano",isOn:setting(\.flat))
                Text("Cambiare percorso o altezza inizia una nuova serie.").font(.footnote)
                LabeledContent("Canale") {
                    Picker("Canale",selection:option(\.channel)) {
                        ForEach(TrialChannel.allCases,id:\.self) { c in Text(c.rawValue).tag(c) }
                    }.labelsHidden()
                }
                if book.channel.source == nil {
                    Text("Il segnale è stereo. Seleziona il sub sull’impianto. Per confrontare il modello misura prima L e R separatamente.")
                }
                Toggle("Ascolta il segnale esterno",isOn:option(\.external))
                if book.external {
                    Button("Prepara file WAV") {
                        do { book.signal = try TrialAnalysis.exportSignal(channel:book.channel) }
                        catch { book.message = error.localizedDescription }
                    }
                    if let url = book.signal { ShareLink(item:url) }
                    Text("Trasferisci il file al lettore. Avvialo entro 6 secondi dal messaggio.")
                }
                LabeledContent("Cambia punto") {
                    Picker("Punto",selection:$book.step) {
                        ForEach(book.plan.indices,id:\.self) { i in
                            if i < book.plan.count-1 || book.channel.source != nil { Text(book.plan[i].name).tag(i) }
                        }
                    }.labelsHidden()
                }
                if !book.phone {
                    Text("Risposta REW senza normalizzazione. Mantieni il riferimento temporale.")
                    TextField("Rapporto segnale/rumore in dB",text:$book.rewSNR).keyboardType(.decimalPad)
                    Button("Importa risposta WAV") { pick("wav") }.disabled(!book.readyToRecord || problem != nil)
                }
                Button("Nuova serie · conserva lo storico") { book.reset(); retry = false }
            }.padding(.top,12)
        }.surface118()
    }
    @ViewBuilder private var controls:some View {
        if audio.running {
            Button("Interrompi",role:.destructive) { audio.stop("Misura interrotta") }.frame(minHeight:50)
        } else if book.busy { EmptyView() }
        else if done {
            VStack(spacing:10) {
                Label("Valida · salvata",systemImage:"checkmark.circle.fill").foregroundStyle(petrol118)
                if book.step < book.plan.count-2 {
                    action("Vai a "+book.plan[book.step+1].name) { book.step += 1; settingsOpen = false }
                } else {
                    action("Vedi risultati") { stage = 3 }
                    if !book.moved && book.channel.source != nil { Button("Prova extra · sposta la cassa") { book.step += 1 } }
                    if book.channel == .left { Button("Passa alla cassa destra") { option(\.channel).wrappedValue = .right } }
                }
                if !(book.locked && book.point.role == .taratura) {
                    Button("Ripeti questo punto") { retry = true; book.readyToRecord = false }
                }
            }
        } else if let problem {
            Text(problem).foregroundStyle(warn118).frame(maxWidth:.infinity,minHeight:50)
        } else {
            VStack(spacing:8) {
                Toggle("Ho controllato posizione, uscita e volume",isOn:$book.readyToRecord).font(.callout)
                if !book.phone && book.cal == nil {
                    Button("Importa risposta WAV") { pick("wav") }.disabled(!book.readyToRecord)
                    Text("Per il file indica il rapporto segnale/rumore nelle impostazioni. Per registrare carica la calibrazione in Ingresso.").font(.footnote)
                } else {
                    action(last == nil || retry ? "Avvia misura" : "Ripeti") { motion.stop(); book.begin(p,audio:audio) }
                        .disabled(!book.readyToRecord)
                }
            }
        }
    }
    private var failed:Bool { book.active.first?.usable118 == false }
    @ViewBuilder private var results:some View {
        Text("Risultati").font(.title.bold())
        if let row = book.active.first {
            if failed {
                VStack(alignment:.leading,spacing:16) {
                    Label("Misura non valida",systemImage:"exclamationmark.circle").font(.headline).foregroundStyle(warn118)
                    Text(row.failure118)
                    action("Ripeti") {
                        book.step = book.plan.firstIndex(of:row.point) ?? 0
                        retry = true; stage = 2
                    }
                }.surface118()
            } else {
                verdict(row)
                advice(row)
            }
        } else {
            Text("Parti dal punto base. I risultati precedenti sono nello storico.").surface118()
        }
        DisclosureGroup("Dettagli scientifici",isExpanded:$details) {
            if details { history }
        }.surface118()
    }
    private func verdict(_ row:TrialRow) -> some View {
        let checks = book.active.compactMap { $0.check }
        let worse = checks.contains { $0.worse }
        let active = book.approved(p) != nil
        let title = active ? "Miglioramento verificato" : (worse ? "Meglio il modello originale" : "Da verificare")
        return VStack(alignment:.leading,spacing:12) {
            Text("Quanto è affidabile il modello?").font(.headline)
            Label(title,systemImage:active ? "checkmark.circle.fill" : "info.circle")
                .font(.title3.bold()).foregroundStyle(worse ? warn118 : petrol118)
            if row.channel.source == nil { Text("Per il confronto registra le casse una alla volta.") }
            else if active { Text("Nei punti di controllo la curva calcolata è più vicina a quella misurata, in media.") }
            else if worse { Text("La correzione peggiora almeno un punto di controllo. Verifica le distanze e riprova.") }
            else if checks.isEmpty { Text("Completa i punti di controllo per confrontare previsione e misura.") }
            else { Text("Non ci sono ancora prove sufficienti per cambiare il modello. Resta attiva la stanza originale.") }
            if book.active.contains(where:{ $0.anomaly118 }) { Text("Alcune frequenze o riflessioni non tornano. Controlla le quote e riprova con la cassa spostata di 30 cm.").foregroundStyle(warn118) }
            if row.phone { Text("Sotto 60 Hz il microfono dell’iPhone è poco affidabile. Questa parte è esclusa.").font(.callout).foregroundStyle(warn118) }
        }.surface118()
    }
    private func advice(_ row:TrialRow) -> some View {
        let list = row.actions118(book.active)
        return VStack(alignment:.leading,spacing:14) {
            Text("Cosa fare adesso").font(.headline)
            ForEach(list.indices,id:\.self) { i in
                HStack(alignment:.top,spacing:12) {
                    Text("\(i+1)").bold().foregroundStyle(petrol118)
                    Text(list[i]).fixedSize(horizontal:false,vertical:true)
                }
            }
        }.surface118()
    }
    private var history:some View {
        VStack(alignment:.leading,spacing:14) {
            if let r = book.active.first,r.usable118 {
                if let test = book.active.first(where:{ $0.check != nil }),let c = test.check {
                    Text("Confronto · "+test.point.name).font(.headline)
                    LFPlot(data:c,phone:test.phone)
                    ForEach(book.result(test),id:\.self) { line in Text(line).font(.callout) }
                } else { Text("Curve PRE/POST disponibili dopo una verifica L o R valida.") }
                if let config = r.setup118 {
                    DisclosureGroup("Pilotaggio e sorgenti") {
                        ForEach(config.notes118(),id:\.self) { line in Text(line).font(.callout) }
                        if let report = r.suggestions(book.active) {
                            ForEach(report.details.warnings,id:\.self) { line in Text(line) }
                            if let ratio = report.details.requestedPowerFactor { Text(String(format:"Potenza richiesta × %.2f",ratio)) }
                        }
                    }
                }
            }
            Text("Storico · \(book.rows.count)").font(.headline)
            ForEach(book.rows) { r in entry(r) }
        }.padding(.top,16)
    }
    private func entry(_ r:TrialRow) -> some View {
        DisclosureGroup {
            VStack(alignment:.leading,spacing:10) {
                Text(r.id.uuidString).font(.caption).textSelection(.enabled)
                Text(r.amplifierMode?.title ?? "Modalità non registrata")
                if r.usable118 {
                    if !r.source.isEmpty && r.rate > 0 { Text(r.source+" · \(Int(r.rate)) Hz") }
                    if !r.peaks.isEmpty { Text("Picchi (Hz)  "+r.peaks.map { String(format:"%.2f",$0) }.joined(separator:"  ")) }
                    if let check = r.check { LFPlot(data:check,phone:r.phone) }
                    ForEach(book.result(r),id:\.self) { line in Text(line) }
                } else { Text(r.failure118) }
                if let url = book.raw(r),FileManager.default.fileExists(atPath:url.path) {
                    ShareLink(item:url) { Text("Esporta originale") }
                }
                if let url = book.metadata(r) { ShareLink(item:url) { Text("Esporta scheda con UUID") } }
            }.font(.callout)
        } label: {
            VStack(alignment:.leading,spacing:4) {
                Text(r.channel.rawValue+" · "+r.point.name+" · "+r.date.formatted(date:.abbreviated,time:.shortened))
                Text(r.usable118 ? book.grade(r) : "Misura non valida, riprova").font(.caption)
            }
        }
    }
}

private let petrol118 = Color(red:0.01,green:0.36,blue:0.34)
private let warn118 = Color(red:0.54,green:0.28,blue:0.025)
private struct Press118:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.saturation(enabled ? 1 : 0).opacity(configuration.isPressed ? 0.8 : 1)
    }
}
private extension View {
    func surface118() -> some View {
        padding(18).frame(maxWidth:.infinity,alignment:.leading).background(Color.white,in:RoundedRectangle(cornerRadius:20))
    }
}

private struct Guide118:View {
    let points:[TrialPoint]
    let current:TrialPoint
    let front:Double
    var body:some View {
        VStack(spacing:4) {
            HStack {
                Label("L",systemImage:"hifispeaker.fill")
                Spacer(); Text("Casse · Davanti"); Spacer()
                Label("R",systemImage:"hifispeaker.fill")
            }.font(.subheadline.bold())
            GeometryReader { geo in
                let mid = CGPoint(x:geo.size.width/2,y:geo.size.height/2)
                let scale = min(geo.size.width-44,geo.size.height-44)/0.8
                let end = location(current,mid,scale)
                ZStack {
                    RoundedRectangle(cornerRadius:12).stroke(petrol118.opacity(0.35))
                    if current.x != 0 || current.y != 0 {
                        Path { path in path.move(to:mid); path.addLine(to:end) }.stroke(petrol118,lineWidth:2)
                        Image(systemName:"arrowtriangle.right.fill").font(.caption).foregroundStyle(petrol118)
                            .rotationEffect(.radians(atan2(Double(end.y-mid.y),Double(end.x-mid.x))))
                            .position(x:(mid.x+end.x)/2,y:(mid.y+end.y)/2)
                    }
                    ForEach(points.indices,id:\.self) { i in
                        let pt = points[i]
                        let active = pt.x == current.x && pt.y == current.y
                        Text(pt.name).font(.system(size:14,weight:.bold)).frame(width:36,height:36)
                            .foregroundStyle(active ? Color.white : petrol118)
                            .background(active ? petrol118 : Color.white,in:Circle())
                            .overlay(Circle().stroke(petrol118,lineWidth:i == 0 ? 2 : 1))
                            .position(location(pt,mid,scale))
                    }
                }
            }.frame(height:184)
            Text("Dietro").font(.caption.bold())
        }.accessibilityElement(children:.ignore).accessibilityLabel("Mappa indicativa con casse davanti e P0 al centro")
    }
    func location(_ pt:TrialPoint,_ center:CGPoint,_ k:CGFloat)->CGPoint {
        CGPoint(x:center.x+CGFloat(pt.x)*k,y:center.y-CGFloat(pt.y*front)*k)
    }
}
private struct LFPlot: View {
    let data: LFCheck
    let phone: Bool
    @State private var cursor = 100.0
    var body: some View {
        VStack(alignment:.leading) {
            Text("Misurata verde · originale grigia · calibrata nera tratteggiata").font(.caption)
            Canvas { context,size in
                let w = size.width, h = size.height
                if phone {
                    let rect = CGRect(x:0,y:0,width:w*CGFloat(log10(3.0)),height:h)
                    context.fill(Path(rect),with:.color(.gray.opacity(0.18)))
                }
                for k in 0...4 {
                    let y = h*CGFloat(k)/4
                    context.fill(Path(CGRect(x:0,y:y,width:w,height:1)),with:.color(.secondary.opacity(0.25)))
                }
                let colors: [Color] = [Color(white:0.38),.black,petrol118]
                for (j,values) in [data.pre,data.post,data.measured].enumerated() {
                    var path = Path()
                    for i in data.hz.indices {
                        let x = w*CGFloat(log10(data.hz[i]/20))
                        let y = h*CGFloat(0.5-values[i]/60)
                        let pt = CGPoint(x:x,y:y)
                        if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                    }
                    context.stroke(path,with:.color(colors[j]),style:StrokeStyle(lineWidth:1.8,dash:j == 1 ? [6,4] : []))
                }
                let x = w*CGFloat(log10(cursor/20))
                context.fill(Path(CGRect(x:x,y:0,width:1,height:h)),with:.color(.primary))
            }.frame(height:155).clipped()
            HStack { Text("20 Hz"); Spacer(); Text("63"); Spacer(); Text("200 Hz") }
            Text("Scala log · ±30 dB relativi").font(.caption)
            Slider(value:$cursor,in:20...200,step:1)
            if let i = data.hz.firstIndex(of:cursor) {
                Text(String(format:"%.0f Hz · %.1f / %.1f / %.1f dB",cursor,data.measured[i],data.pre[i],data.post[i])).font(.caption.monospacedDigit())
            } else { Text("Fuori banda affidabile") }
        }
    }
}
