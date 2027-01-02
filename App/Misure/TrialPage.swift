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
    private let titles = [L("Ingresso"),L("Stanza"),L("Misura"),L("Risultati")]
    private var last:TrialRow? { book.active.first { $0.point == book.point } }
    private var done:Bool { !retry && last?.usable118 == true }
    private var problem:String? {
        if book.mode == nil { return L("Scegli la modalità in Ingresso.") }
        if p.room.airCelsius == nil { return L("Conferma la temperatura in Stanza.") }
        if p.speakers.count < 2 { return L("Controlla le due casse in Stanza.") }
        if let message = book.orderingProblem { return message }
        do { _ = try book.configure(p) } catch { return error.localizedDescription }
        return nil
    }
    private func action(_ label:String,_ run:@escaping () -> Void) -> some View {
        Button(label,action:run).buttonStyle(Primary119())
    }
    private var tabs:some View {
        HStack(spacing:0) {
            ForEach(titles.indices,id:\.self) { i in
                Button { stage = i } label: {
                    VStack(spacing:6) {
                        Text(titles[i]).font(.subheadline.weight(stage == i ? .bold : .medium))
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                            .foregroundStyle(stage == i ? Theme.blue : Color.secondary)
                        Capsule().fill(stage == i ? Theme.blue : Color.clear).frame(height:3)
                    }.padding(.top,12).frame(maxWidth:.infinity,minHeight:46)
                }.buttonStyle(.plain).accessibilityAddTraits(stage == i ? .isSelected : [])
            }
        }.disabled(frozen).padding(.horizontal,10).background(Theme.cell)
    }
    var body: some View {
        VStack(spacing:0) {
            tabs
            ScrollView {
                VStack(alignment:.leading,spacing:Theme.gap) {
                    switch stage {
                    case 0: profile
                    case 1: checks
                    case 2: measure
                    default: results
                    }
                    if !frozen && !book.message.isEmpty && stage != 3 && last == nil {
                        Text(Lx(book.message)).font(.subheadline)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(Theme.rim)
            }.id("\(stage)-\(book.step)-\(frozen)").scrollDismissesKeyboard(.interactively).clipped()
            if stage != 3 || !failed { footer.fixedBar119() }
        }
        .background(Theme.form.ignoresSafeArea())
        .tint(Theme.blue).monospacedDigit()
        .navigationTitle(L("Misura in più punti")).navigationBarTitleDisplayMode(.inline)
        .cleanBar119()
        .sheet(isPresented:$settingsOpen) { sequence }
        .fileImporter(isPresented:$importing,allowedContentTypes:fileTypes,onCompletion:load)
        .onAppear {
            if !loaded {
                restore()
                #if targetEnvironment(simulator)
                let args = CommandLine.arguments
                if args.contains("119-room") { stage = 1 }
                if args.contains("119-measure") { stage = 2; book.mode = .stereo; book.step = 1 }
                if args.contains("119-results") {
                    stage = 3
                    var r = TrialRow(session:book.session,point:book.plan[0],channel:book.channel,moved:false,phone:true,rate:48000)
                    r.ready = true; r.snr = 38; r.firstHz = 60; r.stepHz = 1
                    r.levels = Array(repeating:0,count:141); r.levels[30] = -12
                    r.amplifierMode = .stereo; r.setup118 = book.preferences
                    book.rows = [r]
                }
                #endif
            }
        }
        .onChange(of:store.current) { _,_ in restore() }
        .onChange(of:p) { _,model in
            if !frozen { book.reset(); book.preferences.forward = Setup118.direction(model); book.preferences.followAmp(model); seat = "" }
        }
        .onDisappear { motion.stop(); audio.stop(L("Misura interrotta")) }
        .onChange(of:stage) { _,_ in motion.stop(); book.readyToRecord = false; details = false }
        .onChange(of:book.step) { _,_ in book.readyToRecord = false; retry = false }
        .onChange(of:book.rows.first?.id) { _,_ in retry = false }
    }
    private func restore() {
        loaded = true
        book.reset(); book.mode = nil; book.preferences = Setup118(); book.cal = nil
        book.setup(store.current)
        book.preferences.followAmp(p)
        book.preferences.forward = Setup118.direction(p)
    }
    @ViewBuilder private var footer:some View {
        switch stage {
        case 0: action(book.mode == nil ? L("Scegli la modalità per continuare") : L("Controlla la stanza")) { stage = 1 }.disabled(book.mode == nil)
        case 1:
            action(p.room.airCelsius == nil ? L("Usa 20 °C e continua") : L("Prepara la misura")) {
                if p.room.airCelsius == nil { store.edit { $0.room.airCelsius = 20 } }
                stage = 2
            }
        case 2: controls
        default: action(L("Torna alla misura")) { stage = 2 }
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
                Image(systemName:phone ? "iphone" : "mic").font(.title3).foregroundStyle(Theme.blue)
                VStack(alignment:.leading,spacing:5) {
                    Text(name).font(.body.weight(.semibold))
                    Text(note).font(.subheadline).foregroundStyle(.secondary)
                }.fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
                Image(systemName:on ? "checkmark.circle.fill" : "circle").foregroundStyle(Theme.blue)
            }.multilineTextAlignment(.leading).surface119()
                .overlay(RoundedRectangle(cornerRadius:Theme.mid).stroke(on ? Theme.blue : Color.clear,lineWidth:2))
        }.buttonStyle(.plain)
    }
    @ViewBuilder private var profile: some View {
        Text(L("Scegli il microfono")).font(.title2.bold())
        mic(true,L("Microfono iPhone"),L("Confronti rapidi da 60 Hz in su."))
        mic(false,L("Microfono calibrato"),L("Per i bassi profondi, con file di calibrazione o registrazione."))
        if !book.phone {
            VStack(alignment:.leading,spacing:12) {
                Text(L("Orientamento del microfono")).font(.body.weight(.semibold))
                Picker(L("Angolo"),selection:option(\.angle)) {
                    Text("0°").tag(0); Text("90°").tag(90)
                }.pickerStyle(.segmented)
                Button(book.cal == nil ? L("Carica .txt o .cal") : L("Sostituisci calibrazione")) { pick("cal") }
                Text(L("Puoi anche importare una risposta WAV nella schermata Misura. I livelli sono relativi.")).font(.subheadline)
            }.surface119()
        }
        VStack(alignment:.leading,spacing:12) {
            Text(L("Impianto")).font(.body.weight(.semibold))
            
            NavigationLink {
                CatalogView(title:L("Casse"),list:Catalog.speakers,current:p.speaker) { model in
                    store.edit {
                        $0.speaker = model; $0.speakerFinish = Dress.natural(model)
                        $0.speakerZ = model.form == "f" ? 0 : max(0.5,$0.speakerZ)
                        $0.tidy()
                    }
                    store.mark("casse")
                    book.preferences.woofer = 0; book.preferences.tweeter = 0; book.preferences.port = 0
                }
            } label: { choice(L("Casse"),p.speaker119,"chevron.right") }.buttonStyle(.plain)
            Divider()
            NavigationLink { AmpCatalog() } label: {
                choice(L("Amplificatore"),p.amp.model?.full ?? (p.speaker.active ? L("Casse attive") : L("Scegli il tuo")),"chevron.right")
            }.buttonStyle(.plain)
            Divider()
            Menu {
                Picker(L("Modalità attiva"),selection:option(\.mode)) {
                    Text(L("Scegli")).tag(AmpMode118?.none)
                    ForEach([AmpMode118.stereo,.direct,.pureAudio,.audyssey,.dynamicEQ],id:\.rawValue) { m in
                        Text(m.title).tag(Optional(m))
                    }
                }
            } label: { choice(L("Modalità attiva"),book.mode?.title ?? L("Scegli")) }
            Text(L("Per tarare la stanza usa Stereo o Direct. Spegni Audyssey e Dynamic EQ.")).font(.subheadline)
        }.surface119()
        Text(L("Cambiando impianto inizi una nuova serie. Lo storico resta disponibile.")).font(.footnote).foregroundStyle(.secondary)
    }
    private func choice(_ label:String,_ value:String,_ arrow:String = "chevron.up.chevron.down") -> some View {
        ViewThatFits(in:.horizontal) {
            HStack { Text(label).foregroundStyle(Theme.ink).fixedSize(); Spacer(); Text(value).fixedSize(); Image(systemName:arrow).font(.footnote) }
            VStack(alignment:.leading,spacing:6) {
                Text(label).foregroundStyle(Theme.ink)
                HStack { Text(value); Spacer(); Image(systemName:arrow).font(.footnote) }
            }
        }.foregroundStyle(Theme.blue).multilineTextAlignment(.leading)
            .frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
    }
    private var geometry: some View {
        let b = p.room.bounds
        return VStack(alignment:.leading,spacing:14) {
            Text(L("Dimensioni")).font(.body.weight(.semibold))
            LabeledContent(L("Larghezza"),value:IT119.format("%.2f m",b.x1-b.x0))
            LabeledContent(L("Lunghezza"),value:IT119.format("%.2f m",b.y1-b.y0))
            LabeledContent(L("Altezza"),value:IT119.format("%.2f m",p.room.ceiling.high))
            NavigationLink(L("Modifica la pianta")) { RoomPanel() }
            Divider()
            Temperature119()
        }.surface119()
    }
    private func position(_ i:Int,_ name:String) -> some View {
        let a = i < 0 ? p.ear : p.speakers[i]
        let b = p.room.bounds
        return DisclosureGroup(name+" · "+IT119.format("%.2f × %.2f m",a.x-b.x0,a.y-b.y0)) {
            ForEach(0..<2,id:\.self) { k in
                let v = k == 0 ? a.x-b.x0 : a.y-b.y0
                Stepper((k == 0 ? L("Da sinistra") : L("Dal bordo alto"))+IT119.format(" %.2f m",v),value:Binding(get:{v},set:{ value in
                    var next = a
                    if k == 0 { next.x = b.x0+value } else { next.y = b.y0+value }
                    guard p.room.contains(next.x,next.y) else { book.message = L("Fuori stanza"); return }
                    store.edit { q in
                        if i < 0 { q.ear = next } else if q.speakers.indices.contains(i) { q.speakers[i] = next }
                    }
                }),in:0...30,step:0.01)
            }
        }
    }
    @ViewBuilder private var checks: some View {
        HStack {
            Text(L("La tua stanza")).font(.title2.bold())
            Spacer()
            Button(L("Scegli stanza salvata")) { pick("room") }.font(.subheadline)
        }
        geometry
        VStack(alignment:.leading,spacing:14) {
            DisclosureGroup(L("Posizioni sulla pianta")) {
            VStack(alignment:.leading,spacing:14) {
            if p.speakers.count >= 2 {
                position(0,L("Sinistra")); position(1,L("Destra"))
            } else { Text(L("Mancano le casse. Scegli una stanza stereo.")).foregroundStyle(Theme.near) }
            position(-1,L("Seduta"))
            Stepper(L("Orecchie")+IT119.format(" %.2f m",p.earZ),value:store.number(\.earZ,0.4...2.5),in:0.4...2.5,step:0.01)
            Stepper(L("Supporto")+IT119.format(" %.2f m",p.speakerZ),value:store.number(\.speakerZ,0...2),in:0...2,step:0.01)
            }.padding(.top,12)
            }
        }.surface119()
        NavigationLink {
            SurveyPage(survey:p.survey ?? RoomSurvey())
        } label: { item119("ruler",L("Controlla le diagonali"),L("Distanze tra gli angoli e supporto del microfono")) }.buttonStyle(.plain).surface119()
        DisclosureGroup(L("Mobili, porte e tende")) {
            VStack(alignment:.leading,spacing:6) {
                ForEach(p.room.furniture) { f in
                    Divider()
                    NavigationLink { FurniturePage(id:f.id) } label: {
                        item119(f.kind.icon,f.kind.name,IT119.format("%.2f × %.2f m",f.w > 0 ? f.w : f.kind.size.w,f.d > 0 ? f.d : f.kind.size.d))
                    }
                }
                ForEach(p.room.openings) { o in
                    Divider()
                    NavigationLink { OpeningEditor(id:o.id) } label: {
                        item119(o.kind == .finestra ? "window.vertical.closed" : "door.left.hand.open",o.name,IT119.format("%.2f × %.2f m",o.w,o.h))
                    }
                }
                NavigationLink { OpeningsPage() } label: { item119("plus.circle",L("Gestisci le aperture"),L("Porte, finestre e passaggi")) }
                Text(L("Se il vetro riflette molto, prova anche con le tende chiuse.")).font(.footnote).foregroundStyle(Theme.soft)
            }.buttonStyle(.plain).padding(.top,10)
        }.surface119()
        DisclosureGroup(L("Inclinazione, pareti e seduta")) { tools }.surface119()
        advanced
    }
    private func item119(_ icon:String,_ title:String,_ detail:String) -> some View {
        HStack(spacing:12) {
            Image(systemName:icon).foregroundStyle(Theme.blue).frame(width:24)
            VStack(alignment:.leading,spacing:3) {
                Text(title).foregroundStyle(Theme.ink)
                Text(detail).font(.footnote).foregroundStyle(Theme.soft)
            }
            Spacer(minLength:0)
            Image(systemName:"chevron.right").font(.footnote.bold()).foregroundStyle(Theme.soft)
        }.multilineTextAlignment(.leading).frame(maxWidth:.infinity,minHeight:52,alignment:.leading).contentShape(Rectangle())
    }
    private var tools: some View {
        VStack(alignment:.leading,spacing:14) {
            Text(L("Azzera sul riferimento frontale. Tieni il telefono lontano dai magneti delle casse.")).font(.footnote)
            Button(L("Azzera orientamento e inclinazione")) { motion.orient() }
            Picker(L("Parete"),selection:$wall) {
                ForEach(p.room.walls.indices,id:\.self) { i in
                    Text(L("Parete \(i+1) · \(p.room.walls[i].name)")).tag(i)
                }
            }
            if p.room.walls.indices.contains(wall) {
                Button(L("Colpetto · 3 s")) { motion.knock(wall,p.room.walls[wall]) }
                if let (index,old,light) = motion.proposal, index == wall, old == p.room.walls[index] {
                    Text(L("Indizio in conflitto con \(old.name). Conferma solo se conosci la struttura. Si avvierà una nuova serie."))
                    Button(L("Confermo parete \(index+1) · \(light ? Mat.gesso.name : Mat.muro.name)")) {
                        store.edit { q in q.room = FieldTrial.wall(q.room,index:index,light:light,confirmed:true) }
                        motion.proposal = nil
                        seat = ""
                        book.reset()
                    }
                    Button(L("Mantieni materiale")) { motion.proposal = nil }
                }
            }
            Text(L("Appoggia il dorso al muro. Il colpetto non determina l’assorbimento.")).font(.footnote)
            if !motion.message.isEmpty {
                Text(Lx(motion.message)).monospacedDigit()
                Button(L("Ferma sensori")) { motion.stop() }
            }
            Button(calculating ? L("Ricerca…") : L("Cerca seduta entro 60 cm")) {
                calculating = true
                let model = p, overlay = book.approved(p)
                Task {
                    let result = await Task.detached { SeatField.shared.best(model,overlay:overlay) }.value
                    calculating = false
                    if let r = result {
                        seat = IT119.format("X %.2f · Y %.2f m · %d frequenze · dispersione ridotta di %.2f dB. Verifica gli ingombri.",r.position.x,r.position.y,r.bins,r.improvement)
                    } else { seat = L("Campo non disponibile. Controlla la seduta.") }
                }
            }.disabled(calculating)
            if !seat.isEmpty { Text(Lx(seat)) }
        }
    }
    private func adjust(_ title:String,_ key:WritableKeyPath<Setup118,Double>,_ range:ClosedRange<Double>,_ step:Double,_ unit:String) -> some View {
        let v = book.preferences[keyPath:key]
        return Stepper(title+" "+IT119.format("%g",v)+" "+unit,value:setting(key),in:range,step:step)
    }
    @ViewBuilder private var advanced:some View {
        DisclosureGroup(L("Cavi, volume e subwoofer")) {
            VStack(alignment:.leading,spacing:12) {
                Text(L("Ipotesi di ascolto per una cassa. I livelli non sono misurati dal telefono.")).font(.subheadline)
                adjust(L("Cavo"),\.meters,0...50,0.5,"m")
                adjust(L("Sezione"),\.section,0.5...10,0.25,"mm²")
                adjust(L("Livello medio"),\.average,40...110,1,"dB")
                adjust(L("Picchi oltre la media"),\.crest,0...30,1,"dB")
                adjust(L("Taglio"),\.cutoff,0...200,10,"Hz")
                Text(L("0 Hz indica nessun taglio. Usa il valore impostato sull’amplificatore.")).font(.footnote)
            }
        }.surface119()
        DisclosureGroup(L("Avanzate · quote della cassa")) {
            VStack(alignment:.leading,spacing:10) {
                Text(L("Dal fondo del mobile al centro di ogni elemento, in metri. Lascia 0 se non lo conosci. Le quote sono annotate e non cambiano la simulazione.")).font(.subheadline)
                adjust(L("Woofer"),\.woofer,0...2,0.01,"m")
                adjust(L("Tweeter"),\.tweeter,0...2,0.01,"m")
                adjust(L("Condotto"),\.port,0...2,0.01,"m")
            }
        }.surface119()
    }
    private var pointName:String {
        let a = book.point
        if book.moved { return L("Sposta la cassa") }
        if a.role == .ripetibilita { return L("Ripeti al centro") }
        if a.name == "P0" { return L("Punto base") }
        if a.name == "P4" && book.preferences.diagonal { return L("In diagonale") }
        if a.x < 0 { return book.dz > 0 ? L("A sinistra e più in alto") : L("A sinistra") }
        if a.x > 0 { return L("A destra") }
        if book.dz < 0 { return L("Avanti e più in basso") }
        return a.name == "P4" ? L("Dietro la seduta") : L("Verso le casse")
    }
    private var guidance:String {
        if book.moved { return L("Microfono a P0. Sposta la cassa di 30 cm ")+(book.preferences.forward < 0 ? L("verso la seduta.") : L("verso il davanti.")) }
        let a = book.point
        var parts = [String]()
        if a.x != 0 { parts.append(L("\(Int((100*abs(a.x)).rounded())) cm a ")+(a.x < 0 ? L("sinistra") : L("destra"))) }
        if a.y != 0 { parts.append(L("\(Int((100*abs(a.y)).rounded())) cm ")+(a.y*book.preferences.forward > 0 ? L("avanti") : L("indietro"))) }
        if book.dz != 0 { parts.append(book.dz > 0 ? L("20 cm più in alto") : L("20 cm più in basso")) }
        if parts.isEmpty { return book.step == 0 ? L("Metti il microfono dove tieni la testa quando ascolti.") : L("Torna a P0 alla stessa altezza e allo stesso volume.") }
        return parts.joined(separator:" · ")+L(" rispetto a P0")
    }
    @ViewBuilder private var measure:some View {
        let total = book.plan.count-1
        HStack {
            Text(book.moved ? L("Prova extra") : "\(book.step+1) / \(total)   ·   \(book.point.name)").bold()
            Spacer()
            Text(book.channel.rawValue).bold()
            if !frozen { Button { settingsOpen = true } label: { Label(L("Impostazioni"),systemImage:"slider.horizontal.3").labelStyle(.iconOnly).frame(width:44,height:44) } }
        }.foregroundStyle(Theme.blue)
        ProgressView(value:Double(min(total,book.step+1)),total:Double(total))
        if frozen {
            VStack(spacing:18) {
                if book.busy {
                    ProgressView().controlSize(.large)
                    Text(L("Analizzo la misura…")).font(.title3.weight(.bold))
                } else if audio.state.hasPrefix("Inizio tra") {
                    Text(L("Si parte tra")).font(.title3)
                    Text(String(audio.state.filter { $0.isNumber })).font(.system(size:94,weight:.bold,design:.rounded))
                } else {
                    Image(systemName:"waveform").font(.system(size:46))
                    Text(Lx(audio.state)).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                    Text(L("Resta fermo fino alla fine."))
                }
            }.foregroundStyle(Theme.blue).padding(.vertical,54).frame(maxWidth:.infinity)
        } else {
            VStack(alignment:.leading,spacing:10) {
                Text(pointName).font(.title3.weight(.bold))
                Text(guidance).font(.body.weight(.semibold))
                Guide118(points:Array(book.plan.prefix(book.precise ? 5 : 3)),current:book.point,front:book.preferences.forward)
                Label(Lx(IT119.format("Microfono a %.2f m da terra",p.earZ+book.dz)),systemImage:"arrow.up.and.down").font(.subheadline)
                if book.point.name == "P4" && !book.active.contains(where:{ $0.point.name == "P4" && $0.usable118 }) {
                    Button(book.preferences.diagonal ? L("Torna dietro alla seduta") : L("Poco spazio dietro? Usa la diagonale")) {
                        book.preferences.diagonal.toggle(); book.message = ""; book.readyToRecord = false; retry = false
                    }.frame(minHeight:44)
                }
            }.surface119()
            if !done {
                if let r = last,!r.usable118 && !retry { Text(Lx(r.failure118)).foregroundStyle(Theme.near) }
                if let r = last,!book.message.isEmpty && r.error != book.message && book.message != "Acquisizione salvata" && book.message != "Misura non valida, riprova." { Text(Lx(book.message)).foregroundStyle(Theme.near) }
                Text(L("Bluetooth spento · ampli acceso · silenzio")).font(.subheadline)
                Text(book.external ? L("Avvia il file solo quando richiesto.") : L("3 s per allontanarti, 5 s di silenzio, poi il suono.")).font(.footnote)
            }
            if !done { outputChoice }
        }
    }
    private var outputChoice: some View {
        VStack(alignment:.leading,spacing:12) {
            Picker(L("Riproduzione"),selection:option(\.external)) {
                Text(L("Da qui")).tag(false)
                Text(L("File esterno")).tag(true)
            }.pickerStyle(.segmented)
            if book.external {
                if let url = book.signal {
                    ShareLink(item:url) { Label(L("Condividi"),systemImage:"square.and.arrow.up") }
                } else {
                    Button(L("Prepara file WAV")) {
                        do { book.signal = try TrialAnalysis.exportSignal(channel:book.channel) }
                        catch { book.message = error.localizedDescription }
                    }
                }
                Text(L("Trasferisci il file al lettore. Avvialo entro 6 secondi dal messaggio.")).font(.footnote)
            } else {
                Label(L("Collega l’uscita audio all’amplificatore."),systemImage:"cable.connector").font(.subheadline)
            }
        }.surface119()
    }
    private var sequence:some View {
        NavigationStack {
            ScrollView {
            VStack(alignment:.leading,spacing:14) {
                Picker(L("Percorso"),selection:option(\.precise)) {
                    Text(L("Rapida (3 misure)")).tag(false)
                    Text(L("Scansione completa (6 misure)")).tag(true)
                }.pickerStyle(.inline)
                Toggle(L("Non ho spazio in altezza · usa il piano"),isOn:setting(\.flat))
                Text(L("Cambiare percorso o altezza inizia una nuova serie.")).font(.footnote)
                LabeledContent(L("Canale")) {
                    Picker(L("Canale"),selection:option(\.channel)) {
                        ForEach(TrialChannel.allCases,id:\.self) { c in Text(c.rawValue).tag(c) }
                    }.labelsHidden()
                }
                if book.channel.source == nil {
                    Text(L("Il segnale è stereo. Seleziona il sub sull’impianto. Per confrontare il modello misura prima L e R separatamente."))
                }
                LabeledContent(L("Cambia punto")) {
                    Picker(L("Punto"),selection:$book.step) {
                        ForEach(book.plan.indices,id:\.self) { i in
                            if i < book.plan.count-1 || book.channel.source != nil { Text(Lx(book.plan[i].name)).tag(i) }
                        }
                    }.labelsHidden()
                }
                if !book.phone {
                    Text(L("Risposta REW senza normalizzazione. Mantieni il riferimento temporale."))
                    TextField(L("Rapporto segnale/rumore in dB"),text:$book.rewSNR).keyboardType(.decimalPad)

                }
                Button(L("Nuova serie · conserva lo storico")) { book.reset(); retry = false }
            }.padding(20)
            }.navigationTitle(L("Impostazioni")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button(L("Fatto")) { settingsOpen = false } } }
        }
    }
    @ViewBuilder private var controls:some View {
        if audio.running {
            Button(L("Interrompi"),role:.destructive) { audio.stop(L("Misura interrotta")) }.frame(minHeight:50)
        } else if book.busy { EmptyView() }
        else if done {
            VStack(spacing:10) {
                Label(L("Valida · salvata"),systemImage:"checkmark.circle.fill").foregroundStyle(Theme.blue)
                if book.step < book.plan.count-2 {
                    action(L("Vai a ")+Lx(book.plan[book.step+1].name)) { book.step += 1; settingsOpen = false }
                } else {
                    action(L("Vedi risultati")) { stage = 3 }
                    if !book.moved && book.channel.source != nil { Button(L("Prova extra · sposta la cassa")) { book.step += 1 } }
                    if book.channel == .left { Button(L("Passa alla cassa destra")) { option(\.channel).wrappedValue = .right } }
                }
                if !(book.locked && book.point.role == .taratura) {
                    Button(L("Ripeti questo punto")) { retry = true; book.readyToRecord = false }
                }
            }
        } else if let problem {
            if book.mode == nil { action(L("Scegli la modalità dell’ampli")) { stage = 0 } }
            else if p.room.airCelsius == nil { action(L("Controlla la temperatura")) { stage = 1 } }
            else { Text(Lx(problem)).foregroundStyle(Theme.near).frame(maxWidth:.infinity,minHeight:50) }
        } else {
            VStack(spacing:8) {
                Toggle(L("Ho controllato posizione, uscita e volume"),isOn:$book.readyToRecord).font(.subheadline)
                if !book.phone && book.cal == nil {
                    Button(L("Importa risposta WAV")) { pick("wav") }.disabled(!book.readyToRecord)
                    Text(L("Per il file indica il rapporto segnale/rumore nelle impostazioni. Per registrare carica la calibrazione in Ingresso.")).font(.footnote)
                } else {
                    if !book.phone { Button(L("Importa risposta WAV")) { pick("wav") }.disabled(!book.readyToRecord) }
                    action(last == nil || retry ? L("Avvia misura") : L("Ripeti")) { motion.stop(); book.begin(p,audio:audio) }
                        .disabled(!book.readyToRecord)
                }
            }
        }
    }
    private var failed:Bool { book.active.first?.usable118 == false }
    @ViewBuilder private var results:some View {
        #if targetEnvironment(simulator)
        if CommandLine.arguments.contains("119-results") { Text("Esempio · dati sintetici").font(.footnote.bold()) }
        #endif
        if let row = book.active.first {
            if failed {
                VStack(alignment:.leading,spacing:16) {
                    Label(L("Misura non valida"),systemImage:"exclamationmark.circle").font(.body.weight(.semibold)).foregroundStyle(Theme.near)
                    Text(Lx(row.failure118))
                    action(L("Ripeti")) {
                        book.step = book.plan.firstIndex(of:row.point) ?? 0
                        book.readyToRecord = false
                        retry = true; stage = 2
                    }
                }.surface119()
            } else {
                verdict(row)
                advice(row)
            }
        } else {
            Text(L("Parti dal punto base. I risultati precedenti sono nello storico.")).surface119()
        }
        if book.active.first?.usable118 == true {
            DisclosureGroup(L("Dettagli scientifici"),isExpanded:$details) {
                if details { history }
            }.surface119()
        }
        if !book.rows.isEmpty {
            DisclosureGroup(L("Storico · \(book.rows.count)")) {
                LazyVStack(alignment:.leading,spacing:16) {
                    ForEach(book.rows) { r in entry(r) }
                }.padding(.top,12)
            }.surface119()
        }
    }
    private func verdict(_ row:TrialRow) -> some View {
        let checks = book.active.compactMap { $0.check }
        let worse = checks.contains { $0.worse }
        let active = book.approved(p) != nil
        let title = active ? L("Miglioramento verificato") : (worse ? L("Meglio il modello originale") : L("Da verificare"))
        return VStack(alignment:.leading,spacing:12) {
            Text(L("Quanto è affidabile il modello?")).font(.body.weight(.semibold))
            Label(title,systemImage:active ? "checkmark.circle.fill" : "info.circle")
                .font(.title3.weight(.bold)).foregroundStyle(worse ? Theme.near : Theme.blue)
            if row.channel.source == nil { Text(L("Per il confronto registra le casse una alla volta.")) }
            else if active { Text(L("Nei punti di controllo la curva calcolata è più vicina a quella misurata, in media.")) }
            else if worse { Text(L("La correzione peggiora almeno un punto di controllo. Verifica le distanze e riprova.")) }
            else if checks.isEmpty { Text(L("Completa i punti di controllo per confrontare previsione e misura.")) }
            else { Text(L("Non ci sono ancora prove sufficienti per cambiare il modello. Resta attiva la stanza originale.")) }
            if book.active.contains(where:{ $0.anomaly118 }) { Text(L("Alcune frequenze o riflessioni non tornano. Controlla le quote e riprova con la cassa spostata di 30 cm.")).foregroundStyle(Theme.near) }
            if row.phone { Text(L("Sotto 60 Hz il microfono dell’iPhone è poco affidabile. Questa parte è esclusa.")).font(.subheadline).foregroundStyle(Theme.near) }
        }.surface119()
    }
    private func advice(_ row:TrialRow) -> some View {
        let list = row.actions118(book.active)
        return VStack(alignment:.leading,spacing:14) {
            if !list.isEmpty { Text(L("Cosa fare adesso")).font(.body.weight(.semibold)) }
            ForEach(list.indices,id:\.self) { i in
                HStack(alignment:.top,spacing:12) {
                    Text("\(i+1)").bold().foregroundStyle(Theme.blue)
                    Text(Lx(list[i])).fixedSize(horizontal:false,vertical:true)
                }
            }
        }.surface119()
    }
    private var history:some View {
        VStack(alignment:.leading,spacing:14) {
            if let r = book.active.first,r.usable118 {
                if let test = book.active.first(where:{ $0.check != nil }),let c = test.check {
                    Text(L("Confronto · ")+test.point.name).font(.body.weight(.semibold))
                    LFPlot(data:c,phone:test.phone)
                    ForEach(book.result(test),id:\.self) { line in Text(Lx(line)).font(.subheadline) }
                } else { Text(L("Curve PRE/POST disponibili dopo una verifica L o R valida.")) }
                if let config = r.setup118 {
                    DisclosureGroup(L("Pilotaggio e sorgenti")) {
                        ForEach(config.notes118(),id:\.self) { line in Text(Lx(line)).font(.subheadline) }
                        if let report = r.suggestions(book.active) {
                            ForEach(report.details.warnings,id:\.self) { line in Text(Lx(line)) }
                            if let ratio = report.details.requestedPowerFactor { Text(Lx(IT119.format("Potenza richiesta × %.2f",ratio))) }
                        }
                    }
                }
            }

        }.padding(.top,16)
    }
    private func entry(_ r:TrialRow) -> some View {
        DisclosureGroup {
            VStack(alignment:.leading,spacing:10) {
                Text(r.id.uuidString).font(.footnote).textSelection(.enabled)
                Text(r.amplifierMode?.title ?? L("Modalità non registrata"))
                if r.usable118 {
                    if !r.source.isEmpty && r.rate > 0 { Text(r.source+" · \(Int(r.rate)) Hz") }
                    if !r.peaks.isEmpty { Text(L("Picchi (Hz)  ")+r.peaks.map { IT119.format("%.2f",$0) }.joined(separator:"  ")) }
                    if let check = r.check { LFPlot(data:check,phone:r.phone) }
                    ForEach(book.result(r),id:\.self) { line in Text(Lx(line)) }
                } else { Text(Lx(r.failure118)) }
                if let url = book.raw(r),FileManager.default.fileExists(atPath:url.path) {
                    ShareLink(item:url) { Text(L("Esporta originale")) }
                }
                if let url = book.metadata(r) { ShareLink(item:url) { Text(L("Esporta scheda con UUID")) } }
            }.font(.subheadline)
        } label: {
            VStack(alignment:.leading,spacing:4) {
                Text(r.channel.rawValue+" · "+r.point.name+" · "+r.date.formatted(date:.abbreviated,time:.shortened))
                Text(r.usable118 ? Lx(book.grade(r)) : L("Misura non valida, riprova")).font(.footnote)
            }
        }
    }
}

private extension View {
    func surface119() -> some View {
        padding(16).frame(maxWidth:.infinity,alignment:.leading).background(Theme.cell,in:RoundedRectangle(cornerRadius:Theme.mid))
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
                Spacer(); Text(L("Casse · Davanti")); Spacer()
                Label("R",systemImage:"hifispeaker.fill")
            }.font(.subheadline.bold())
            GeometryReader { geo in
                let mid = CGPoint(x:geo.size.width/2,y:geo.size.height/2)
                let scale = min(geo.size.width-44,geo.size.height-44)/0.8
                let end = location(current,mid,scale)
                ZStack {
                    RoundedRectangle(cornerRadius:Theme.small).stroke(Theme.blue.opacity(0.35))
                    if current.x != 0 || current.y != 0 {
                        Path { path in path.move(to:mid); path.addLine(to:end) }.stroke(Theme.blue,lineWidth:2)
                        Image(systemName:"arrowtriangle.right.fill").font(.footnote).foregroundStyle(Theme.blue)
                            .rotationEffect(.radians(atan2(Double(end.y-mid.y),Double(end.x-mid.x))))
                            .position(x:(mid.x+end.x)/2,y:(mid.y+end.y)/2)
                    }
                    ForEach(points.indices,id:\.self) { i in
                        let pt = points[i]
                        let active = pt.x == current.x && pt.y == current.y
                        Text(pt.name).font(.system(size:14,weight:.bold)).frame(width:36,height:36)
                            .foregroundStyle(active ? Theme.onInk : Theme.blue)
                            .background(active ? Theme.blue : Theme.cell,in:Circle())
                            .overlay(Circle().stroke(Theme.blue,lineWidth:i == 0 ? 2 : 1))
                            .position(location(pt,mid,scale))
                    }
                }
            }.frame(height:184)
            Text(L("Dietro")).font(.footnote.bold())
        }.accessibilityElement(children:.ignore).accessibilityLabel(L("Mappa indicativa con casse davanti e P0 al centro"))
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
            Text(L("Misurata blu · originale grigia · calibrata tratteggiata")).font(.footnote)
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
                let colors: [Color] = [Theme.soft,Theme.ink,Theme.blue]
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
            Text(L("Scala log · ±30 dB relativi")).font(.footnote)
            Slider(value:$cursor,in:20...200,step:1)
            if let i = data.hz.indices.min(by:{ abs(data.hz[$0]-cursor) < abs(data.hz[$1]-cursor) }), abs(data.hz[i]-cursor) < 0.51 {
                Text(IT119.format("%.2f Hz · %.1f / %.1f / %.1f dB",data.hz[i],data.measured[i],data.pre[i],data.post[i])).font(.footnote.monospacedDigit())
            } else { Text(L("Fuori banda affidabile")) }
        }
    }
}
