import SwiftUI

struct SurveyPage: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var survey: RoomSurvey
    private var room: Room { store.project.room }
    var body: some View {
        PanelForm {
            let expected = survey.diagonals(room)
            if expected.count == 2 {
                Section {
                    Text(L("Parti dal primo angolo della pianta e segui le pareti in ordine. Misura tra angoli opposti.")).font(.footnote).foregroundStyle(Theme.soft)
                    diagonal("A", "1 ↔ 3", expected[0], $survey.first)
                    diagonal("B", "2 ↔ 4", expected[1], $survey.second)
                    Stepper(L("Tolleranza") + " \(Int((survey.tolerance*100).rounded())) cm",value:$survey.tolerance,in:0.01...0.08,step:0.01)
                    if let bad = survey.mismatch(room) {
                        if bad { Text(L("Le diagonali non tornano. Controlla i vertici prima della posa.")).foregroundStyle(.orange) }
                        else { Text(L("Diagonali entro la tolleranza.")) }
                    }
                } header: { Text(L("Verifica della pianta")) }
            }
            Section {
                Toggle(L("Microfono su supporto alla quota delle orecchie"),isOn:$survey.onStand)

                if let cal = Mics.shared.cal {
                    Text(cal.name)
                    Picker(L("Orientamento del microfono"),selection:$survey.micAngle) { Text("0°").tag(0); Text("90°").tag(90) }
                    Picker(L("Orientamento del file"),selection:$survey.fileAngle) { Text("0°").tag(0); Text("90°").tag(90) }
                    if survey.micMismatch { Text(L("Scegli una calibrazione adatta all’orientamento.")).foregroundStyle(.orange) }
                }
            } header: { Text(L("Microfono")) } footer: {
                VStack(alignment:.leading,spacing:6) {
                    if !survey.onStand { Text(L("Allontanati dal microfono prima del suono di prova.")) }
                    if Mics.shared.cal == nil { Text(L("Senza calibrazione puoi confrontare i livelli tra loro.")) }
                }
            }
            if !store.project.subs.isEmpty {
                Section {
                    Toggle(L("Filtro passa-basso attivo anche sul sub"),isOn:$survey.extraLowpass)
                    if survey.extraLowpass {
                        Stepper("\(Int(survey.extraFilter)) Hz",value:$survey.extraFilter,in:30...250,step:5)
                        if store.project.filter.on {
                            Text(L("Possibile doppio taglio. Controlla il filtro del sub e quello del processore.")).foregroundStyle(.orange)
                        }
                    }
                } header: { Text(L("Filtri esterni")) }
            }
        }
        .scrollDismissesKeyboard(.interactively).monospacedDigit().cleanBar119()
        .safeAreaInset(edge:.bottom,spacing:0) {
            Button(L("Salva")) {
                survey.calibration = Mics.shared.cal?.name
                store.edit { $0.survey = survey }
                dismiss()
            }.buttonStyle(Primary119()).fixedBar119()
        }
        .navigationTitle(L("Rilievo e microfono"))
        .onAppear {
            if survey.measuredRoom != room.poly { survey.first = nil; survey.second = nil; survey.measuredRoom = room.poly }
        }
    }
    private func diagonal(_ id:String,_ corners:String,_ distance:Double,_ value:Binding<Double?>) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Label(L("Diagonale ") + id + "  ·  " + corners,systemImage:id == "A" ? "arrow.up.left.and.arrow.down.right" : "arrow.up.right.and.arrow.down.left").font(.body.weight(.semibold))
            Text(L("Sulla pianta") + IT119.format(" %.2f m",distance)).foregroundStyle(Theme.soft)
            TextField(L("Misura in metri"),value:value,format:.number.locale(Lingua.locale)).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
        }.padding(.vertical,6)
    }
}
