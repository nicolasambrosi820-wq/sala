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
        case "room": return [.json]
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
    @State private var settingsOpen = true
    @State private var extras = false
    private var titles: [String] { ["Ingresso","Stanza","Misura","Risultati"] }
    @State private var retry = false
    private var done: Bool {
        !retry && book.active.first(where:{ $0.point.name == book.point.name })?.reliable == true
    }
    private var guidance: String {
        if book.moved { return "Torna al centro. Sposta solo la cassa di 30 cm verso +Y sulla pianta." }
        if book.point.x != 0 { return book.point.x < 0 ? "35 cm a sinistra di P0 sulla pianta." : "35 cm a destra di P0 sulla pianta." }
        if book.point.y != 0 { return book.point.y > 0 ? "Da P0 spostati di 40 cm verso +Y sulla pianta." : "Da P0 spostati di 40 cm verso −Y sulla pianta." }
        return book.step == 0 ? "Metti il microfono dove si trova la tua testa quando ascolti." : "Ripeti al centro, alla stessa altezza e allo stesso volume."
    }
    private func action(_ label:String,_ icon:String,_ run:@escaping () -> Void) -> some View {
        Button(action:run) {
            Label(label,systemImage:icon).frame(maxWidth:.infinity).padding(.vertical,5)
        }.buttonStyle(.borderedProminent).controlSize(.large)
    }
    private var header: some View {
        VStack(alignment:.leading,spacing:12) {
            Picker("Fase",selection:$stage) {
                ForEach(titles.indices,id:\.self) { i in Text(titles[i]).tag(i) }
            }.pickerStyle(.segmented).disabled(frozen)
            if stage == 2 {
                let total = book.plan.count-1
                Text(book.moved ? "Prova extra · facoltativa" : "Posizione \(book.step+1) di \(total) · \(book.channel.rawValue)")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                ProgressView(value:Double(min(total,book.step+1)),total:Double(total)).tint(.teal)
                Text(book.point.name).font(.title.bold())
                Text(guidance).font(.headline)
                if !frozen && !book.moved {
                    SeatGuide(steps:Array(book.plan.dropLast().prefix(book.precise ? 5 : 3)),current:book.point)
                }
                Text("Usa un supporto stabile all’altezza delle orecchie. Misura ogni spostamento dal centro P0.").font(.callout)
            } else {
                Text(["Come registri?","Prepara la stanza","","Le tue misure"][stage]).font(.title2.bold())
                Text(["Per iniziare basta l’iPhone. Scegli USB se hai un microfono esterno o un file REW.","Controlla le quote e lascia la stanza come durante l’ascolto.","","Apri una misura per vedere la curva e la qualità. Il confronto compare sui punti di verifica L o R."][stage]).foregroundStyle(.secondary)
            }
        }.padding(.vertical,6)
    }
    var body: some View {
        Form {
            header
            if stage == 0 {
                profile
                action("Controlla la stanza","arrow.right") { stage = 1 }
            } else if stage == 1 {
                checks
                Toggle("Strumenti facoltativi",isOn:$extras)
                if extras { tools }
                action("Prepara la misura","mic") { stage = 2 }
            } else if stage == 2 {
                if !frozen { sequence }
                record
            } else {
                if book.rows.isEmpty { Text("Nessuna registrazione. Inizia da P0.") }
                action("Torna alla misura","mic") { stage = 2 }
                history
            }
            if !book.message.isEmpty && stage != 3 { Text(book.message).font(.callout).foregroundStyle(.secondary) }
        }
        .tint(.teal)
        .onChange(of:stage) { _,_ in motion.stop(); book.readyToRecord = false }
        .navigationTitle("Misure sul campo")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented:$importing,allowedContentTypes:fileTypes,onCompletion:load)
        .onAppear { book.setup(store.current) }
        .onDisappear { motion.stop(); audio.stop("Misura interrotta") }
        .onChange(of:book.step) { _,_ in book.readyToRecord = false; retry = false }
        .onChange(of:book.rows.first?.id) { _,_ in closed = false; retry = false }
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
    private var profile: some View {
        Section("Ingresso") {
            Picker("Profilo",selection:option(\.phone)) {
                Text("Solo Smartphone").tag(true)
                Text("USB / XLR calibrato").tag(false)
            }
            .pickerStyle(.inline)
            if book.phone {
                Text("Triangolo stereo, riflessioni e confronti relativi. Sotto 60 Hz i bassi sono esclusi. Nessun SPL assoluto.")
                DisclosureGroup("Fase fine o EQ sotto 60 Hz") {
                    Text("Usa un microfono USB calibrato con adattatore compatibile oppure un’interfaccia XLR.")
                }
            } else {
                Picker("Incidenza del file",selection:option(\.angle)) {
                    Text("0°").tag(0); Text("90°").tag(90)
                }.pickerStyle(.segmented)
                Button(book.cal == nil ? "Carica .txt o .cal" : "Sostituisci calibrazione") { pick("cal") }
                Text("Canale 1. Punta il microfono secondo il file. Correzione dB additiva sulla curva dei bassi. Livelli relativi.")
            }
            Text("I dati grezzi restano sul dispositivo. Disattiva isolamento vocale, EQ e compressione. I filtri hardware possono restare attivi.").font(.footnote)
        }
    }
    private var checks: some View {
        Section("Geometria") {
            Button("Apri stanza JSON") { pick("room") }
            if p.survey?.mismatch(p.room) != false {
                NavigationLink("Controlla altezza e diagonali") { SurveyPage(survey:p.survey ?? RoomSurvey()) }
            }
            if p.room.airCelsius == nil { Text("Temperatura ignota. Impostala nella verifica acustica.").foregroundStyle(.orange) }
            if p.room.openings.isEmpty || p.room.openings.contains(where: { $0.kind == .finestra && $0.drawn == nil }) {
                Text("Controlla aperture, porte e tende prima di misurare.")
            }
            if p.speakers.count >= 2 {
                let l = p.speakers[0], r = p.speakers[1]
                Text(String(format:"Triangolo in pianta · L–R %.2f m · L–P0 %.2f m · R–P0 %.2f m",hypot(l.x-r.x,l.y-r.y),hypot(l.x-p.ear.x,l.y-p.ear.y),hypot(r.x-p.ear.x,r.y-p.ear.y)))
            }
            if p.room.openings.contains(where: { $0.curtain != nil }) {
                Text("Prova A/B se senti riflessioni dal vetro. Ripeti P0 con tende aperte e chiuse in due serie distinte.")
            }
            if p.subs.contains(where: { sub in p.room.poly.contains { hypot($0.x-sub.x,$0.y-sub.y) < 0.5 } }) {
                Text("Sub vicino a un angolo. Se i bassi rimbombano, confronta P0 dopo uno spostamento di 30 cm in una nuova serie.")
            }
            Text("Prendi le quote dal centro acustico, non dal bordo del mobile.").font(.footnote)
        }
    }
    private var tools: some View {
        Section("Strumenti") {
            Text("Azzera sul riferimento frontale. Tieni il telefono lontano dai magneti delle casse.").font(.footnote)
            Button("Azzera toe-in e inclinometro") { motion.orient() }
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
    private var sequence: some View {
        Section("Serie") {
            DisclosureGroup("Impostazioni · \(book.precise ? "Precisa" : "Rapida") · \(book.channel.rawValue)",isExpanded:$settingsOpen) {
                Text("Inizia dalla cassa sinistra. Ripeti la serie con la destra, poi prova il sub.").font(.callout)
            Picker("Percorso",selection:option(\.precise)) {
                Text("Rapida · 2+1").tag(false); Text("Precisa · 3+2 e replica").tag(true)
            }
            Picker("Segnale",selection:option(\.channel)) {
                ForEach(TrialChannel.allCases,id:\.self) { c in Text(c.rawValue).tag(c) }
            }
            if [.all,.sub,.pair].contains(book.channel) {
                Text("Uscita stereo identica sui due canali. Seleziona sub e crossover sull’impianto. Un sub isolato può tagliare i chirp. Usa REW se mancano.").foregroundStyle(.orange)
            } else { Text("Escludi sub e altri canali durante le prime misure.") }
            Toggle("Ascolta sweep esterno",isOn:option(\.external))
            if book.external {
                Button("Prepara WAV sincronizzato a 48 kHz") {
                    do { book.signal = try TrialAnalysis.exportSignal(channel:book.channel) }
                    catch { book.message = error.localizedDescription }
                }
                if let url = book.signal { ShareLink(item:url) }
                Text("Trasferisci il WAV sull’impianto. Avvialo entro 6 s dal messaggio dopo il silenzio.").font(.footnote)
            }
                Button("Nuova serie · conserva lo storico") { book.reset() }
            }
            Picker("Cambia punto",selection:$book.step) {
                ForEach(book.plan.indices,id:\.self) { i in Text(book.plan[i].name).tag(i) }
            }
            Text(book.point.role == .taratura ? "Taratura · adatta il modello" : (book.point.role == .ripetibilita ? "Ripetizione · controlla la stabilità" : "Verifica · il modello resta bloccato")).font(.callout)
            Text(String(format:"Microfono X %.2f · Y %.2f · Z %.2f m",p.ear.x+book.point.x,p.ear.y+book.point.y,p.earZ)).monospacedDigit()

            if let issue = book.orderingProblem { Text(issue).foregroundStyle(.orange) }
            if book.locked {
                Text(book.approved(p) == nil ? "Seduta · modello originale fino a miglioramento verificato" : "Seduta · taratura FDTD attiva")
            }
            if book.locked { Text("Taratura congelata · verifica indipendente") }
            if book.external && !done {
                Text("Prepara il WAV sul lettore. Premi Play solo quando compare il messaggio.").foregroundStyle(.orange)
            }
            if !done {
                Toggle("Posizione, uscita e volume controllati",isOn:$book.readyToRecord)
            }
        }
    }
    private var record: some View {
        Section("Acquisizione") {
            if audio.running {
                Text(audio.state).font(.title2.bold()).monospacedDigit().foregroundStyle(.teal)
                Button("Interrompi",role:.destructive) { audio.stop("Interrotto manualmente") }
            } else if book.busy { ProgressView("Analisi della risposta…") }
            else if done {
                Label("Misura salvata",systemImage:"checkmark.circle.fill").foregroundStyle(.green)
                if book.active.first(where:{ $0.point == book.point })?.check?.worse == true {
                    Text("⚠ Taratura non migliorativa. Controlla il risultato prima di continuare.").foregroundStyle(.orange)
                }
                if book.step < book.plan.count-2 {
                    action("Vai a "+book.plan[book.step+1].name,"arrow.right") { book.step += 1; settingsOpen = false }
                } else {
                    action("Vedi risultati","chart.xyaxis.line") { stage = 3 }
                    if !book.moved && book.channel.source != nil {
                        Button("Prova extra · sposta la cassa") { book.step += 1 }
                    }
                    if book.channel == .left {
                        Button("Passa alla cassa destra") {
                            book.channel = .right; book.step = 0; book.signal = nil
                            book.readyToRecord = false; settingsOpen = true
                        }
                    }
                }
                if !(book.locked && book.point.role == .taratura) {
                    Button("Ripeti questo punto") { retry = true; book.readyToRecord = false }
                }
            } else {
                Text("3 s per allontanarti, poi 5 s di silenzio. Resta fermo fino alla fine.")
                action("Avvia misura","waveform") {
                    motion.stop(); book.begin(p,audio:audio)
                }.disabled(!book.readyToRecord || book.orderingProblem != nil)
                if !book.phone {
                    Text("WAV REW originale, senza normalizzazione. Mantieni il riferimento temporale. Inserisci l’SNR misurato in REW per includerlo nella taratura.")
                    TextField("SNR REW in dB",text:$book.rewSNR).keyboardType(.decimalPad)
                    Button("Importa IR WAV") { pick("wav") }.disabled(!book.readyToRecord || book.orderingProblem != nil)
                }
            }
        }
    }
    private var history: some View {
        Section("Storico · \(book.rows.count)") {
            ForEach(book.rows) { r in
                DisclosureGroup(isExpanded:Binding(get:{ expanded.contains(r.id) || (book.rows.first?.id == r.id && !closed) },set:{ value in
                    if book.rows.first?.id == r.id { closed = !value }
                    if value { expanded.insert(r.id) } else { expanded.remove(r.id) }
                })) {
                    if let err = r.error { Text(err).foregroundStyle(.red) }
                    Text(r.source+" · \(Int(r.rate)) Hz")
                    Text(r.phone ? "Sotto 60 Hz escluso" : "Controlla i limiti di calibrazione del microfono")
                    Text("Picchi Hz · "+r.peaks.map { String(format:"%.1f",$0) }.joined(separator:"  "))
                    if let check = r.check { LFPlot(data:check,phone:r.phone) }
                    let lines = book.result(r)
                    ForEach(lines.indices,id:\.self) { index in
                        Text(lines[index]).foregroundStyle(lines[index].hasPrefix("⚠") ? Color.orange : Color.primary)
                    }
                    if let url = book.raw(r), FileManager.default.fileExists(atPath:url.path) {
                        ShareLink(item:url) { Text("Esporta originale") }
                    }
                } label: {
                    VStack(alignment:.leading) {
                        Text(r.channel.rawValue+" · "+r.point.name+" · "+r.point.role.rawValue)
                        Text(r.date,style:.time).font(.caption)
                        Text(book.grade(r)).font(.caption)
                    }
                }
            }
        }
    }
    @State private var expanded = Set<UUID>()
    @State private var closed = false
}

private struct LFPlot: View {
    let data: LFCheck
    let phone: Bool
    @State private var cursor = 100.0
    var body: some View {
        VStack(alignment:.leading) {
            Text("Misura blu · PRE grigio · POST arancio").font(.caption)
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
                let colors: [Color] = [.gray,.orange,.blue]
                for (j,values) in [data.pre,data.post,data.measured].enumerated() {
                    var path = Path()
                    for i in data.hz.indices {
                        let x = w*CGFloat(log10(data.hz[i]/20))
                        let y = h*CGFloat(0.5-values[i]/60)
                        let pt = CGPoint(x:x,y:y)
                        if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
                    }
                    context.stroke(path,with:.color(colors[j]),lineWidth:1.6)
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

private struct SeatGuide: View {
    let steps: [TrialPoint]
    let current: TrialPoint

    var body: some View {
        GeometryReader { geo in
            let mid = geo.size.width/2
            let dx = min(mid-28,CGFloat(90))
            ZStack {
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(width:2*dx,height:1).position(x:mid,y:72)
                Rectangle().fill(Color.secondary.opacity(0.25)).frame(width:1,height:100).position(x:mid,y:72)
                ForEach(steps.indices,id:\.self) { i in
                    let point = steps[i]
                    let selected = point.x == current.x && point.y == current.y
                    Text(point.name)
                        .font(.subheadline.bold())
                        .frame(width:42,height:42)
                        .background(selected ? Color.teal : Color(uiColor:.secondarySystemGroupedBackground),in:Circle())
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .overlay(Circle().stroke(Color.teal.opacity(0.45)))
                        .position(x:mid+dx*CGFloat(point.x/0.35),y:72+CGFloat(point.y*125))
                }
            }
        }
        .frame(height:144)
        .background(Color.teal.opacity(0.06),in:RoundedRectangle(cornerRadius:18))
        .accessibilityHidden(true)
    }
}
