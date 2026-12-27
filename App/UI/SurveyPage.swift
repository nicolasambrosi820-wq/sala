import SwiftUI

struct SurveyPage: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var survey: RoomSurvey
    private var room: Room { store.project.room }
    var body: some View {
        Form {
            let expected = survey.diagonals(room)
            if expected.count == 2 {
                Section {
                    Text("1 ↔ 3 · " + String(format:"%.3f m",expected[0]))
                    TextField(L("Prima diagonale misurata (m)"),value:$survey.first,format:.number).keyboardType(.decimalPad)
                    Text("2 ↔ 4 · " + String(format:"%.3f m",expected[1]))
                    TextField(L("Seconda diagonale misurata (m)"),value:$survey.second,format:.number).keyboardType(.decimalPad)
                    Stepper(L("Tolleranza") + " \(Int((survey.tolerance*100).rounded())) cm",value:$survey.tolerance,in:0.01...0.08,step:0.01)
                    if let bad = survey.mismatch(room) {
                        if bad { Text(L("Le diagonali non tornano. Controlla i vertici prima della posa.")).foregroundStyle(.orange) }
                        else { Text(L("Diagonali entro la tolleranza.")) }
                    }
                } header: { Text(L("Verifica della pianta")) }
            }
            Section {
                Toggle(L("Microfono su supporto alla quota delle orecchie"),isOn:$survey.onStand)
                if !survey.onStand { Text(L("Allontanati dalla capsula durante la misura.")) }
                if let cal = Mics.shared.cal {
                    Text(cal.name)
                    Picker(L("Orientamento della capsula"),selection:$survey.micAngle) { Text("0°").tag(0); Text("90°").tag(90) }
                    Picker(L("Orientamento del file"),selection:$survey.fileAngle) { Text("0°").tag(0); Text("90°").tag(90) }
                    if survey.micMismatch { Text(L("Scegli una calibrazione adatta all’orientamento.")).foregroundStyle(.orange) }
                } else { Text(L("Nessuna taratura attiva. I livelli sono relativi.")) }
            } header: { Text(L("Prima dello sweep")) }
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
            Button(L("Salva")) {
                survey.calibration = Mics.shared.cal?.name
                store.edit { $0.survey = survey }
                dismiss()
            }
        }
        .navigationTitle(L("Rilievo e microfono"))
        .onAppear {
            if survey.measuredRoom != room.poly { survey.first = nil; survey.second = nil; survey.measuredRoom = room.poly }
        }
    }
}
